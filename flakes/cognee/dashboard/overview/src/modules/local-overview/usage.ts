// Data and vocabulary shared by the self-hosted Overview panels: the usage
// totals route this flake adds to the backend (backend/local_overview.py),
// the dataset health reads, and the names and colours each operation and
// agent is shown with.

import { useQuery } from "@tanstack/react-query";
import { T, useCogniInstance } from "./upstream";
import type { CogneeInstance } from "./upstream";

export type UsageRange = "24h" | "7d" | "30d" | "all";

export interface Tally {
  calls: number;
  failed: number;
  noop: number;
  tokens_in: number;
  tokens_out: number;
  embedding_tokens: number;
  cost_usd: number;
  // The part of the above that operations which failed spent. Optional: a
  // server from before they were added sends none, which reads as zero.
  failed_tokens_in?: number;
  failed_tokens_out?: number;
  failed_embedding_tokens?: number;
  failed_cost_usd?: number;
}

export interface OperationTally extends Tally {
  name: string;
  median_s: number | null;
  p95_s: number | null;
}

export interface SeriesBar {
  t: string;
  ops: Record<string, { calls: number; failed: number; tokens: number; cost_usd: number; failed_tokens?: number; failed_cost_usd?: number }>;
}

export interface Usage {
  range: UsageRange;
  since: string | null;
  until: string;
  bucket_seconds: number;
  llm_model: string;
  embedding_model: string | null;
  rates: { input_per_m: number; output_per_m: number } | null;
  totals: Tally;
  operations: OperationTally[];
  series: SeriesBar[];
  datasets: (Tally & { dataset_id: string; last_at: string | null; last_error: string | null })[];
  agents: (Tally & { type: string; last_at: string | null })[];
}

/** How often the panels re-read totals. The rows behind them land in seconds. */
export const USAGE_POLL_MS = 30_000;

async function getJson<R>(instance: CogneeInstance, path: string, signal?: AbortSignal): Promise<R> {
  const response = await instance.fetch(path, { signal, timeoutMs: 25_000 });
  if (!response.ok) throw new Error(`${path} answered ${response.status}`);
  return (await response.json()) as R;
}

export function useLocalUsage(range: UsageRange) {
  const { cogniInstance } = useCogniInstance();
  // The viewer's offset, so daily bars start at local midnight.
  const offset = -new Date().getTimezoneOffset();
  return useQuery({
    queryKey: ["local-overview-usage", cogniInstance?.instanceId ?? null, range, offset],
    queryFn: ({ signal }) =>
      getJson<Usage>(cogniInstance!, `/v1/local-overview/usage?range=${range}&utc_offset_minutes=${offset}`, signal),
    enabled: !!cogniInstance,
    refetchInterval: USAGE_POLL_MS,
    placeholderData: (previous) => (previous?.range === range ? previous : undefined),
  });
}

export interface GraphSummary {
  datasetId: string;
  numNodes: number;
  numEdges: number;
  computedAt: string | null;
}

export interface MemoryStatus {
  state: string;
  search_level: string;
  searchable: boolean;
  message: string;
  error_class: string | null;
  error_message: string | null;
}

export interface DatasetHealth {
  graph: Record<string, GraphSummary>;
  status: Record<string, MemoryStatus>;
}

/** Graph size and searchability of every readable dataset. Both reads are cached server-side per cognify run. */
export function useDatasetHealth() {
  const { cogniInstance } = useCogniInstance();
  return useQuery({
    queryKey: ["local-overview-dataset-health", cogniInstance?.instanceId ?? null],
    queryFn: async ({ signal }): Promise<DatasetHealth> => {
      const [summaries, status] = await Promise.all([
        getJson<GraphSummary[]>(cogniInstance!, "/v1/datasets/graph-summary", signal),
        getJson<Record<string, MemoryStatus>>(cogniInstance!, "/v1/datasets/status/memory", signal),
      ]);
      return { graph: Object.fromEntries(summaries.map((s) => [s.datasetId, s])), status };
    },
    enabled: !!cogniInstance,
    refetchInterval: 60_000,
  });
}

export interface ServerHealth {
  status: string;
  health: string;
  version: string;
}

export function useServerHealth() {
  const { cogniInstance } = useCogniInstance();
  return useQuery({
    queryKey: ["local-overview-health", cogniInstance?.instanceId ?? null],
    queryFn: ({ signal }) => getJson<ServerHealth>(cogniInstance!, "/health", signal),
    enabled: !!cogniInstance,
    refetchInterval: 30_000,
  });
}

// ── Operations ──

export type WorkKind = "recall" | "remember" | "improve" | "forget" | "other";

export interface WorkKindDef {
  kind: WorkKind;
  label: string;
  /** What the kind covers, for a tooltip. */
  detail: string;
  color: string;
}

// Upstream's activity feed already gives each action its hue (recall green,
// remember blue, improve purple, forget amber); the panels keep that
// vocabulary so a colour means the same thing on every page.
export const WORK_KINDS: WorkKindDef[] = [
  { kind: "improve", label: "Improve", detail: "Background enrichment of the graph from sessions (improve, memify)", color: T.lavender },
  { kind: "remember", label: "Remember", detail: "Adding data and building its graph (remember, add, cognify, index)", color: T.blue },
  { kind: "recall", label: "Recall", detail: "Answering agents from memory (recall, search)", color: T.green },
  { kind: "forget", label: "Forget", detail: "Removing data (forget, delete, prune)", color: T.amber },
  { kind: "other", label: "Other", detail: "Operations not listed above", color: T.slate },
];

const KIND_OF: Record<string, WorkKind> = {
  recall: "recall",
  search: "recall",
  remember: "remember",
  add: "remember",
  add_pipeline: "remember",
  cognify: "remember",
  cognify_pipeline: "remember",
  indexing_pipeline: "remember",
  incremental_update_pipeline: "remember",
  improve: "improve",
  memify: "improve",
  memify_pipeline: "improve",
  forget: "forget",
  delete: "forget",
  prune: "forget",
};

export function workKind(operation: string | null | undefined): WorkKind {
  return (operation && KIND_OF[operation]) || "other";
}

export function kindDef(kind: WorkKind): WorkKindDef {
  return WORK_KINDS.find((k) => k.kind === kind)!;
}

/** A pipeline or operation name as a person reads it: "cognify_pipeline" is "Cognify". */
export function operationLabel(name: string | null | undefined): string {
  if (!name) return "Unknown";
  const base = name.replace(/_pipeline$/, "").replace(/_/g, " ");
  return base.charAt(0).toUpperCase() + base.slice(1);
}

export interface KindTotal {
  kind: WorkKind;
  calls: number;
  failed: number;
  tokens: number;
  cost_usd: number;
  /** What the kind's failed operations spent, part of tokens and cost_usd. */
  failed_tokens: number;
  failed_cost_usd: number;
}

/** The tokens a tally's failed operations spent. */
export function failedTokens(t: Pick<Tally, "failed_tokens_in" | "failed_tokens_out">): number {
  return (t.failed_tokens_in ?? 0) + (t.failed_tokens_out ?? 0);
}

/** Operation totals folded into work kinds, largest cost (then tokens) first, empty kinds dropped. */
export function totalsByKind(operations: OperationTally[]): KindTotal[] {
  const totals = new Map<WorkKind, KindTotal>();
  for (const op of operations) {
    const kind = workKind(op.name);
    const total = totals.get(kind) ?? { kind, calls: 0, failed: 0, tokens: 0, cost_usd: 0, failed_tokens: 0, failed_cost_usd: 0 };
    total.calls += op.calls;
    total.failed += op.failed;
    total.tokens += op.tokens_in + op.tokens_out;
    total.cost_usd += op.cost_usd;
    total.failed_tokens += failedTokens(op);
    total.failed_cost_usd += op.failed_cost_usd ?? 0;
    totals.set(kind, total);
  }
  return [...totals.values()]
    .filter((t) => t.calls > 0)
    .sort((a, b) => b.cost_usd - a.cost_usd || b.tokens - a.tokens);
}

export interface StackedBar {
  t: string;
  /** Per work kind, in dollars when priced and tokens otherwise. */
  values: Record<WorkKind, number>;
  /** The part of each value that operations which failed spent. */
  failed: Record<WorkKind, number>;
  total: number;
  failedTotal: number;
  calls: number;
}

/** Each bar's value per work kind, in dollars when priced and tokens otherwise, and the failed part of it. */
export function stackSeries(series: SeriesBar[], priced: boolean): StackedBar[] {
  return series.map((bar) => {
    const values = { recall: 0, remember: 0, improve: 0, forget: 0, other: 0 } as Record<WorkKind, number>;
    const failed = { ...values };
    let calls = 0;
    for (const [name, op] of Object.entries(bar.ops)) {
      const kind = workKind(name);
      values[kind] += priced ? op.cost_usd : op.tokens;
      failed[kind] += (priced ? op.failed_cost_usd : op.failed_tokens) ?? 0;
      calls += op.calls;
    }
    const sum = (r: Record<WorkKind, number>) => Object.values(r).reduce((a, b) => a + b, 0);
    return { t: bar.t, values, failed, total: sum(values), failedTotal: sum(failed), calls };
  });
}

// ── Agents ──

export interface AgentDef {
  type: string;
  name: string;
  logo: string | null;
}

// Connection types as the backend names them, and the dashboard's own name and
// logo for each (public/visuals/logos). The names match the channel names the
// rest of the dashboard derives from session ids.
export const AGENTS: AgentDef[] = [
  { type: "claude_code", name: "Claude Code", logo: "claude" },
  { type: "codex", name: "Codex", logo: "codex" },
  { type: "hermes_agent", name: "Hermes Agent", logo: "hermes" },
  { type: "openclaw", name: "OpenClaw", logo: "openclaw" },
  { type: "opencode", name: "OpenCode", logo: null },
  { type: "cursor", name: "Cursor", logo: "cursor" },
  { type: "gemini_cli", name: "Gemini CLI", logo: "gemini" },
  { type: "claude_desktop", name: "Claude Desktop", logo: "claude" },
  { type: "dashboard", name: "This dashboard", logo: "cognee" },
  { type: "other", name: "API and scripts", logo: null },
];

export function agentByType(type: string): AgentDef {
  return AGENTS.find((a) => a.type === type) ?? { type, name: operationLabel(type), logo: null };
}

// ── Formatting ──

/** Timestamps from the activity feed are UTC without a zone suffix; read them as UTC, not local time. */
export function parseUtc(value: string | null | undefined): number {
  if (!value) return Number.NaN;
  return Date.parse(/[zZ]|[+-]\d\d:?\d\d$/.test(value) ? value : `${value}Z`);
}

const compact = new Intl.NumberFormat("en-US", { notation: "compact", maximumFractionDigits: 1 });
const whole = new Intl.NumberFormat("en-US");

export function formatTokens(n: number): string {
  return n < 10_000 ? whole.format(n) : compact.format(n);
}

export function formatCount(n: number): string {
  return whole.format(n);
}

/** Dollars with as many decimals as a small figure needs to say something. */
export function formatUsd(n: number): string {
  if (n === 0) return "$0";
  if (n < 0.01) return `$${n.toFixed(4)}`;
  if (n < 10) return `$${n.toFixed(2)}`;
  return `$${whole.format(Math.round(n))}`;
}

export function formatSeconds(s: number | null | undefined): string {
  if (s == null || !Number.isFinite(s)) return "–";
  if (s < 1) return `${Math.max(1, Math.round(s * 1000))} ms`;
  if (s < 60) return `${s < 10 ? s.toFixed(1) : Math.round(s)} s`;
  const minutes = Math.floor(s / 60);
  if (minutes < 60) return `${minutes}m ${Math.round(s % 60)}s`;
  return `${Math.floor(minutes / 60)}h ${minutes % 60}m`;
}

export const TABULAR = { fontVariantNumeric: "tabular-nums" } as const;
