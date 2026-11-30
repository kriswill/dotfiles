import { cleanup, fireEvent, render, screen, within } from "@testing-library/react";
import { viaOf } from "../ActivityLog";
import { ActivityExplorer } from "../ActivityPage";
import type { ActivityExplorerProps } from "../ActivityPage";
import { filtersQuery, mergePages, NO_FILTERS, parseFilters, sameVia, shortSession } from "../activityFilters";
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

const hermes: Agent = { id: "u-hermes", email: "hermes-agent+x@cognee.agent", agent_type: "hermes agent", agent_short_id: "x", is_agent: true, is_default: false, status: "LIVE" };
const SESSION = "claude_c89b9e39-e60d-478b-8d84-851e68d90716";

const runs = [
  run({ id: "improve", operation_name: "improve", pipeline_run_id: "op-1", outcome: "failed", dataset_id: "ds-1", dataset_name: "notes",
        session_ids: [SESSION], user_id: "u-claude", tokens_in: 900, tokens_out: 100, ended_at: "2026-11-30T17:05:00" }),
  run({ id: "child-1", kind: "pipeline", pipeline_name: "memify_pipeline", parent_operation_id: "op-1", outcome: "failed", error_class: "LookupError", session_ids: [SESSION] }),
  run({ id: "child-2", kind: "pipeline", pipeline_name: "cognify_pipeline", parent_operation_id: "op-1", session_ids: [SESSION] }),
  run({ id: "recall", operation_name: "recall", user_id: "u-hermes", ended_at: "2026-11-30T17:04:00" }),
  run({ id: "script", operation_name: "remember", ended_at: "2026-11-30T17:03:00" }),
];

function renderExplorer(over: Partial<ActivityExplorerProps> = {}) {
  const props: ActivityExplorerProps = {
    runs, agents: [hermes], datasets: [{ id: "ds-1", name: "notes" } as ActivityExplorerProps["datasets"][number]],
    filters: NO_FILTERS, onFiltersChange: jest.fn(), loading: false, error: false,
    hasOlder: false, loadingOlder: false, onLoadOlder: jest.fn(), onOpenSession: jest.fn(),
    ...over,
  };
  render(<ActivityExplorer {...props} />);
  return props;
}

const bodyRows = () => within(screen.getAllByRole("table")[0]).getAllByRole("row").slice(1);

it("reads and writes its filters as the links in name them", () => {
  const filters = parseFilters(new URLSearchParams("via=Claude%20Code&op=improve&result=failed&session=s1&op2=x"));
  expect(filters).toEqual({ ...NO_FILTERS, via: "Claude Code", kind: "improve", failed: true, session: "s1" });
  expect(parseFilters(new URLSearchParams(filtersQuery(filters)))).toEqual(filters);
  expect(parseFilters(new URLSearchParams("op=bogus&via="))).toEqual(NO_FILTERS);
  expect(sameVia("claude-code", "Claude Code")).toBe(true);
  expect(shortSession(SESSION)).toBe("c89b9e39");
  expect(mergePages([[runs[0], runs[3]], [runs[3], runs[4]]]).map((r) => r.id)).toEqual(["improve", "recall", "script"]);
});

it("names the kind of agent from the session, else the account, else the surface", () => {
  expect(viaOf({ origin: "api", session_ids: [SESSION] })).toBe("Claude Code");
  expect(viaOf({ origin: "api", session_ids: [] }, hermes)).toBe("Hermes Agent");
  expect(viaOf({ origin: "mcp", session_ids: [] })).toBe("MCP");
  expect(viaOf({ origin: null, session_ids: [] })).toBe("Unknown");
});

it("shows only the agent type a ?via= link names, and offers the others", () => {
  const props = renderExplorer({ filters: { ...NO_FILTERS, via: "Claude Code" } });
  expect(bodyRows()).toHaveLength(1);
  expect(screen.getByRole("button", { name: /^Claude Code/, pressed: true })).toBeInTheDocument();

  fireEvent.click(screen.getByRole("button", { name: /^Hermes Agent/, pressed: false }));
  expect(props.onFiltersChange).toHaveBeenCalledWith({ ...NO_FILTERS, via: "Hermes Agent" });
});

it("opens the pipeline runs an operation launched, and why they failed", () => {
  renderExplorer();
  expect(bodyRows()).toHaveLength(3);
  fireEvent.click(screen.getByRole("button", { name: /2 runs/ }));
  const runsTable = screen.getByRole("table", { name: "Pipeline runs it launched" });
  expect(within(runsTable).getAllByRole("row")).toHaveLength(2);
  expect(within(runsTable).getByText("LookupError")).toBeInTheDocument();
  expect(within(runsTable).getByText("Memify")).toBeInTheDocument();
});

it("narrows to a session, a dataset or failures from the table and the chips", () => {
  const props = renderExplorer();
  fireEvent.click(screen.getByRole("button", { name: "c89b9e39" }));
  expect(props.onFiltersChange).toHaveBeenLastCalledWith({ ...NO_FILTERS, session: SESSION });
  fireEvent.click(screen.getByRole("button", { name: `Open session ${SESSION}` }));
  expect(props.onOpenSession).toHaveBeenCalledWith(SESSION);
  fireEvent.click(within(bodyRows()[0]).getByRole("button", { name: "notes" }));
  expect(props.onFiltersChange).toHaveBeenLastCalledWith({ ...NO_FILTERS, dataset: "ds-1" });
  fireEvent.click(screen.getByRole("button", { name: /^Failed only/ }));
  expect(props.onFiltersChange).toHaveBeenLastCalledWith({ ...NO_FILTERS, failed: true });
});

it("says when nothing matches, keeps the asked-for type on offer, and loads older records", () => {
  const props = renderExplorer({ filters: { ...NO_FILTERS, via: "Codex" }, hasOlder: true });
  expect(screen.getByText("No operations match these filters.")).toBeInTheDocument();
  expect(screen.getByRole("button", { name: /^Codex/, pressed: true })).toHaveTextContent("0");
  fireEvent.click(screen.getByRole("button", { name: "Load 500 older records" }));
  expect(props.onLoadOlder).toHaveBeenCalled();
  fireEvent.click(screen.getByRole("button", { name: "Clear filters" }));
  expect(props.onFiltersChange).toHaveBeenLastCalledWith(NO_FILTERS);
});

it("tells an outage apart from a quiet server", () => {
  renderExplorer({ runs: [], error: true });
  expect(screen.getByRole("alert")).toHaveTextContent("didn’t load");
});

it("offers Retry on a failed operation the server can run again, and says why not otherwise", () => {
  const onRetry = jest.fn();
  renderExplorer({
    retryable: { "op-1": { retryable: true, kind: "improve", reason: "Runs the improve again for its session." } },
    onRetry,
  });
  const button = screen.getByRole("button", { name: "Retry" });
  expect(button).toBeEnabled();
  expect(button).toHaveAttribute("title", "Runs the improve again for its session.");
  fireEvent.click(button);
  expect(onRetry).toHaveBeenCalledWith("op-1");
  cleanup();

  renderExplorer({
    retryable: { "op-1": { retryable: false, reason: "Its session is no longer in the server's cache." } },
    onRetry: jest.fn(),
  });
  expect(screen.getByRole("button", { name: "Retry" })).toBeDisabled();
  expect(screen.getByRole("button", { name: "Retry" })).toHaveAttribute("title", "Its session is no longer in the server's cache.");
});

it("shows a retry's progress, and lets a failed retry be tried again", () => {
  const show = (state: object) => {
    cleanup();
    renderExplorer({
      retryable: { "op-1": { retryable: true, kind: "improve", reason: "Runs the improve again." } },
      retries: { "op-1": state as never },
      onRetry: jest.fn(),
    });
  };

  show({ phase: "queued", ticket: "t1" });
  expect(screen.getByRole("status")).toHaveTextContent("Retry queued");
  expect(screen.queryByRole("button", { name: "Retry" })).toBeNull();

  show({ phase: "done", outcome: "failed" });
  expect(screen.getByText("Failed again")).toBeInTheDocument();
  expect(screen.getByRole("button", { name: "Retry" })).toBeEnabled();

  show({ phase: "done", outcome: "succeeded" });
  expect(screen.getByText("Retried ✓")).toBeInTheDocument();
  expect(screen.queryByRole("button", { name: "Retry" })).toBeNull();
});

it("names accounts by email, shortened from the middle, with the whole email on hover", () => {
  renderExplorer({ accountEmails: new Map([["u-claude", "coordinator-worker-wowdps@mini.home.lan"]]) });
  const cell = screen.getByRole("button", { name: "coordi…-wowdps" });
  expect(cell).toHaveAttribute("title", "Only coordinator-worker-wowdps@mini.home.lan");
});

it("offers no Retry where the page was given no way to retry", () => {
  renderExplorer({ retryable: { "op-1": { retryable: true, reason: "x" } } });
  expect(screen.queryByRole("button", { name: "Retry" })).toBeNull();
});
