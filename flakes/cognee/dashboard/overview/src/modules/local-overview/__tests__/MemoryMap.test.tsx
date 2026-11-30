import { fireEvent, render, screen } from "@testing-library/react";
import { mapAgents, MemoryMap } from "../MemoryMap";
import type { FlowAgent } from "../upstream";

const state = {
  usage: {} as { data?: unknown },
  health: {} as { data?: unknown },
  server: {} as { data?: unknown; isError?: boolean },
  filter: { datasets: [] as { id: string; name: string }[], loading: false, datasetsUnavailable: false },
};

jest.mock("../usage", () => ({
  ...jest.requireActual("../usage"),
  useLocalUsage: () => state.usage,
  useDatasetHealth: () => state.health,
  useServerHealth: () => state.server,
}));
jest.mock("../upstream", () => ({
  ...jest.requireActual("../upstream"),
  useFilter: () => state.filter,
}));

const flow = (name: string, status: FlowAgent["status"]): FlowAgent => ({ name, logo: "x", status });

it("shows agents that connected or did work, live first, and never ones that didn't", () => {
  const agents = mapAgents(
    [flow("Claude Code", "connected"), flow("OpenClaw", "disconnected"), flow("Codex", "live")],
    [
      { type: "claude_code", calls: 13, last_at: "2026-11-30T07:53:44+00:00" },
      { type: "hermes_agent", calls: 55, last_at: null },
      { type: "cursor", calls: 0, last_at: null },
    ],
  );
  expect(agents.map((a) => [a.name, a.calls])).toEqual([["Codex", 0], ["Hermes Agent", 55], ["Claude Code", 13]]);
  expect(agents[1].flow).toBeNull();
});

it("draws datasets, the server and agents from live reads", () => {
  state.filter = { datasets: [{ id: "d1", name: "notes" }, { id: "d2", name: "drafts" }], loading: false, datasetsUnavailable: false };
  state.health = { data: {
    graph: { d1: { datasetId: "d1", numNodes: 7456, numEdges: 34031, computedAt: null } },
    status: { d1: { state: "ready" }, d2: { state: "extraction_failed" } },
  } };
  state.server = { data: { status: "ready", health: "healthy", version: "1.6.11" } };
  state.usage = { data: {
    llm_model: "openai/gpt-5.6-luna", embedding_model: "BAAI/bge-small-en-v1.5",
    totals: { calls: 191, failed: 11 },
    operations: [{ name: "recall", median_s: 0.065 }],
    datasets: [{ dataset_id: "d1", calls: 62, last_at: null }],
    agents: [{ type: "codex", calls: 5, last_at: null }],
  } };
  const onNodeNavigate = jest.fn();
  render(<MemoryMap sources={[]} agents={[flow("Codex", "connected")]} healthy onNodeNavigate={onNodeNavigate} />);

  expect(screen.getByRole("link", { name: /notes/ })).toHaveAttribute("href", "/datasets/d1");
  expect(screen.getByText("7,456 nodes")).toBeInTheDocument();
  expect(screen.getByText("Graph failed")).toBeInTheDocument();
  expect(screen.getByText("v1.6.11")).toBeInTheDocument();
  expect(screen.getByText("65 ms")).toBeInTheDocument();
  expect(screen.getByText("gpt-5.6-luna")).toBeInTheDocument();

  fireEvent.click(screen.getByRole("button", { name: /Codex/ }));
  expect(onNodeNavigate).toHaveBeenCalledWith(expect.objectContaining({ name: "Codex" }));
});

it("says it is checking until reads answer, rather than claiming nothing is there", () => {
  state.filter = { datasets: [], loading: true, datasetsUnavailable: false };
  state.health = {};
  state.server = {};
  state.usage = {};
  render(<MemoryMap sources={[]} agents={[flow("Codex", "unknown")]} healthy={false} />);
  expect(screen.getByText("Loading datasets")).toBeInTheDocument();
  expect(screen.getByText("Checking agents")).toBeInTheDocument();
  expect(screen.getByText("Checking")).toBeInTheDocument();
  expect(screen.queryByText(/Not answering|No agent has connected/)).not.toBeInTheDocument();
});

it("runs a dot along a wire only when a newer operation lands on it", () => {
  // jsdom lays nothing out; give every box a desktop size so the wires draw.
  const rect = jest.spyOn(Element.prototype, "getBoundingClientRect").mockReturnValue({
    x: 0, y: 0, top: 0, left: 0, right: 1200, bottom: 300, width: 1200, height: 300, toJSON: () => ({}),
  });
  state.filter = { datasets: [{ id: "d1", name: "notes" }], loading: false, datasetsUnavailable: false };
  state.health = { data: { graph: {}, status: {} } };
  state.server = { data: { status: "ready", health: "healthy", version: "1.6.11" } };
  const usageAt = (lastAt: string) => ({
    data: {
      llm_model: "m", embedding_model: null, totals: { calls: 1, failed: 0 }, operations: [],
      datasets: [{ dataset_id: "d1", calls: 1, last_at: lastAt }], agents: [],
    },
    dataUpdatedAt: Date.parse(lastAt),
  });

  state.usage = usageAt("2026-11-30T17:00:00+00:00");
  const { container, rerender } = render(<MemoryMap sources={[]} agents={[]} healthy />);
  expect(container.querySelectorAll("path").length).toBeGreaterThan(0);
  expect(container.querySelector("animateMotion")).toBeNull();

  state.usage = usageAt("2026-11-30T17:00:30+00:00");
  rerender(<MemoryMap sources={[]} agents={[]} healthy />);
  expect(container.querySelector("animateMotion")).not.toBeNull();
  rect.mockRestore();
});
