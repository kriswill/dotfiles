import React from "react";
import { fireEvent, render as renderPlain, screen, within } from "@testing-library/react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { ActivityLog, activityRows } from "../ActivityLog";

// The panel reads every account's email (for a superuser); here, none.
function render(ui: React.ReactElement) {
  const client = new QueryClient();
  client.setQueryData(["local-overview-account-emails"], []);
  const wrapper = ({ children }: { children: React.ReactNode }) => <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  return renderPlain(ui, { wrapper });
}
import type { Agent, PipelineRun } from "../upstream";

const run = (over: Partial<PipelineRun>): PipelineRun => ({
  id: over.id ?? Math.random().toString(36),
  pipeline_name: null, status: "", dataset_id: null, dataset_name: null, owner_id: null, owner_email: null,
  created_at: "2026-11-30T17:00:00", pipeline_run_id: null, kind: "operation", operation_name: null,
  origin: "api", outcome: "succeeded", error_class: null, tokens_in: 0, tokens_out: 0,
  started_at: "2026-11-30T16:59:59", ended_at: "2026-11-30T17:00:00", user_id: null, session_ids: [],
  parent_operation_id: null, background: null,
  ...over,
});

const hermes: Agent = { id: "u-hermes", email: "hermes-mini+x@cognee.agent", agent_type: "hermes mini", agent_short_id: "x", is_agent: true, is_default: false, status: "LIVE" };

const runs = [
  run({ id: "improve", operation_name: "improve", pipeline_run_id: "op-1", outcome: "failed", dataset_name: "notes",
        session_ids: ["claude_abc"], tokens_in: 900, tokens_out: 100, ended_at: "2026-11-30T17:05:00" }),
  run({ id: "child-1", kind: "pipeline", pipeline_name: "memify_pipeline", parent_operation_id: "op-1", outcome: "failed", error_class: "LookupError" }),
  run({ id: "child-2", kind: "pipeline", pipeline_name: "memify_pipeline", parent_operation_id: "op-1" }),
  run({ id: "recall", operation_name: "recall", user_id: "u-hermes", tokens_in: null, tokens_out: null, ended_at: "2026-11-30T17:04:00" }),
  run({ id: "accepted", operation_name: "remember", background: true, origin: "mcp", ended_at: "2026-11-30T17:03:00" }),
];

it("lists operations once, newest first, with what they launched and why they failed", () => {
  const rows = activityRows(runs, [hermes], []);
  expect(rows.map((r) => r.id)).toEqual(["improve", "recall", "accepted"]);
  expect(rows[0]).toMatchObject({ agent: "Claude Code", children: 2, result: "failed", error: "LookupError", tokens: 1000, dataset: "notes" });
  // No session: the account that ran it, then the surface it came in through.
  expect(rows[1]).toMatchObject({ agent: "hermes-mini", account: "hermes-mini", tokens: null, kind: "recall" });
  expect(rows[2]).toMatchObject({ agent: "MCP", result: "started" });
});

it("names another account by its email, for a viewer who may read it", () => {
  const [row] = activityRows([run({ operation_name: "recall", user_id: "u-other" })], [], [],
    new Map([["u-other", "coordinator-worker-wowdps@mini.home.lan"]]));
  expect(row).toMatchObject({ account: "coordinator-worker-wowdps", accountEmail: "coordinator-worker-wowdps@mini.home.lan" });
});

it("keeps one record per run: a pipeline's start record is not an operation of its own", () => {
  const records = [
    run({ id: "op", operation_name: "remember", pipeline_run_id: "op-r" }),
    // The feed's start record has no parent and no outcome; its terminal twin has both.
    run({ id: "start", kind: "pipeline", pipeline_name: "cognify_pipeline", pipeline_run_id: "p1",
          outcome: null, parent_operation_id: null, created_at: "2026-11-30T16:59:00" }),
    run({ id: "end", kind: "pipeline", pipeline_name: "cognify_pipeline", pipeline_run_id: "p1",
          outcome: "succeeded", parent_operation_id: "op-r", created_at: "2026-11-30T17:00:00" }),
  ];
  const rows = activityRows(records, [], []);
  expect(rows.map((r) => r.id)).toEqual(["op"]);
  expect(rows[0].children).toBe(1);
  // A run that has not finished yet keeps its start record.
  expect(activityRows([records[1]], [], []).map((r) => r.result)).toEqual(["running"]);
});

it("reads a background improve's success as done: its record is written when the run ends", () => {
  const [row] = activityRows([run({ operation_name: "improve", background: true, outcome: "succeeded" })], [], []);
  expect(row.result).toBe("succeeded");
});

describe("a background remember", () => {
  // The record hermes-mini's remember wrote at launch (04:13:12, 7 ms), and the
  // runs it started, which ended up to 28 s later.
  const launch = run({ id: "remember", operation_name: "remember", pipeline_run_id: "op-r", background: true,
    started_at: "2026-11-30T16:13:12.000", ended_at: "2026-11-30T16:13:12.007", created_at: "2026-11-30T16:13:12.007" });
  const stage = (id: string, name: string, ended: string, over: Partial<PipelineRun> = {}) =>
    run({ id, kind: "pipeline", pipeline_name: name, pipeline_run_id: `p-${id}`, parent_operation_id: "op-r",
      started_at: "2026-11-30T16:13:12.100", ended_at: ended, created_at: ended, ...over });
  const work = [
    stage("add", "add_pipeline", "2026-11-30T16:13:12.470"),
    stage("cognify", "cognify_pipeline", "2026-11-30T16:13:27.000", { tokens_in: 3000, tokens_out: 355 }),
    run({ id: "improve", operation_name: "improve", pipeline_run_id: "p-improve", parent_operation_id: "op-r",
      started_at: "2026-11-30T16:13:28.000", ended_at: "2026-11-30T16:13:56.000", created_at: "2026-11-30T16:13:56.000",
      tokens_in: 10000, tokens_out: 1500 }),
  ];

  it("reads as done once the runs it started have finished, with their tokens and time", () => {
    const [row] = activityRows([launch, ...work], [], []);
    expect(row).toMatchObject({ id: "remember", result: "succeeded", children: 3, tokens: 14855 });
    expect(row.seconds).toBeCloseTo(44, 0);
  });

  it("fails when a stage of its own failed, not when the improve it started did", () => {
    const failedCognify = work.map((r) => (r.id === "cognify" ? { ...r, outcome: "failed", error_class: "LLMAPIError" } : r));
    expect(activityRows([launch, ...failedCognify], [], [])[0]).toMatchObject({ result: "failed", error: "LLMAPIError" });
    const failedImprove = work.map((r) => (r.id === "improve" ? { ...r, outcome: "failed" } : r));
    expect(activityRows([launch, ...failedImprove], [], [])[0]).toMatchObject({ result: "succeeded", error: null });
  });

  it("stays started while nothing it started has finished", () => {
    expect(activityRows([launch], [], [])[0].result).toBe("started");
  });

  it("takes a record written when the work ended as it stands", () => {
    const closedLate = { ...launch, ended_at: "2026-11-30T16:13:56.500", tokens_in: 13000, tokens_out: 1855 };
    expect(activityRows([closedLate, ...work], [], [])[0]).toMatchObject({ result: "succeeded", tokens: 14855 });
  });

  it("shows the finished stages on their own until its record is written", () => {
    const rows = activityRows(work.slice(0, 2), [], []);
    expect(rows.map((r) => r.id)).toEqual(["cognify", "add"]);
  });
});

it("filters by work and failure, and opens an agent's session", () => {
  const onOpenSession = jest.fn();
  render(
    <ActivityLog runs={runs} sessions={[]} agents={[hermes]} datasets={[]} loading={false} error={false}
      partial={false} onViewFullLog={jest.fn()} onOpenSession={onOpenSession} />,
  );
  const table = screen.getByRole("table");
  expect(within(table).getAllByRole("row")).toHaveLength(4);

  fireEvent.click(screen.getByRole("button", { name: /^Failed/ }));
  expect(within(table).getAllByRole("row")).toHaveLength(2);
  expect(within(table).getByText("LookupError")).toBeInTheDocument();

  fireEvent.click(within(table).getByRole("button", { name: "Claude Code" }));
  expect(onOpenSession).toHaveBeenCalledWith("claude_abc");

  fireEvent.click(screen.getByRole("button", { name: /^Recall/ }));
  expect(within(table).getByText("hermes-mini")).toBeInTheDocument();
});

it("tells an outage apart from a quiet server", () => {
  const props = { runs: [], sessions: [], agents: [], datasets: [], partial: false, onViewFullLog: jest.fn(), onOpenSession: jest.fn() };
  const { rerender } = render(<ActivityLog {...props} loading={false} error />);
  expect(screen.getByRole("alert")).toHaveTextContent("didn’t load");
  rerender(<ActivityLog {...props} loading={false} error={false} />);
  expect(screen.getByText(/Nothing has happened yet/)).toBeInTheDocument();
});
