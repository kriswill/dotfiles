// The /activity page's filters, kept in its query string so a link can open
// it filtered: `?via=Claude%20Code` from an agent's dialog and
// `?session=<id>` from Connections are upstream's own links.

import type { ActivityRow } from "./ActivityLog";
import type { PipelineRun } from "./upstream";
import type { WorkKind } from "./usage";

export interface ActivityFilters {
  /** The kind of agent, as ActivityRow.via names it. */
  via: string | null;
  kind: WorkKind | null;
  failed: boolean;
  /** A dataset id. The server filters on it too. */
  dataset: string | null;
  /** An account's user id. */
  account: string | null;
  /** A session-cache id. The server filters on it too. */
  session: string | null;
}

export type FilterKey = keyof ActivityFilters;

export const NO_FILTERS: ActivityFilters = {
  via: null,
  kind: null,
  failed: false,
  dataset: null,
  account: null,
  session: null,
};

const KINDS: readonly WorkKind[] = ["recall", "remember", "improve", "forget", "other"];

export function parseFilters(params: Pick<URLSearchParams, "get">): ActivityFilters {
  const text = (key: string) => params.get(key)?.trim() || null;
  const op = text("op");
  return {
    via: text("via"),
    kind: op && (KINDS as readonly string[]).includes(op) ? (op as WorkKind) : null,
    failed: params.get("result") === "failed",
    dataset: text("dataset"),
    account: text("account"),
    session: text("session"),
  };
}

export function filtersQuery(filters: ActivityFilters): string {
  const query = new URLSearchParams();
  if (filters.via) query.set("via", filters.via);
  if (filters.kind) query.set("op", filters.kind);
  if (filters.failed) query.set("result", "failed");
  if (filters.dataset) query.set("dataset", filters.dataset);
  if (filters.account) query.set("account", filters.account);
  if (filters.session) query.set("session", filters.session);
  return query.toString();
}

export function isFiltered(filters: ActivityFilters): boolean {
  return filtersQuery(filters) !== "";
}

/** "claude-code", "Claude Code" and "claude_code" name one agent type. */
export function sameVia(a: string, b: string): boolean {
  const norm = (s: string) => s.trim().toLowerCase().replace(/[\s_-]+/g, " ");
  return norm(a) === norm(b);
}

/** Whether a row passes every filter, or every filter but `skip` (for that filter's own counts). */
export function rowMatches(row: ActivityRow, filters: ActivityFilters, skip?: FilterKey): boolean {
  if (skip !== "via" && filters.via && !sameVia(row.via, filters.via)) return false;
  if (skip !== "kind" && filters.kind && row.kind !== filters.kind) return false;
  if (skip !== "failed" && filters.failed && row.result !== "failed") return false;
  if (skip !== "dataset" && filters.dataset && row.datasetId !== filters.dataset) return false;
  if (skip !== "account" && filters.account && row.userId !== filters.account) return false;
  if (skip !== "session" && filters.session && !row.sessionIds.includes(filters.session)) return false;
  return true;
}

/** How many rows each value of one filter would leave, given the others. */
export function countBy<K>(rows: ActivityRow[], filters: ActivityFilters, skip: FilterKey, key: (row: ActivityRow) => K): Map<K, number> {
  const counts = new Map<K, number>();
  for (const row of rows) {
    if (!rowMatches(row, filters, skip)) continue;
    const k = key(row);
    counts.set(k, (counts.get(k) ?? 0) + 1);
  }
  return counts;
}

/** Pages of the feed as one list, each record once: a new row shifts the offsets of older pages. */
export function mergePages(pages: PipelineRun[][]): PipelineRun[] {
  const seen = new Set<string>();
  const merged: PipelineRun[] = [];
  for (const page of pages) {
    for (const run of page) {
      if (seen.has(run.id)) continue;
      seen.add(run.id);
      merged.push(run);
    }
  }
  return merged;
}

/** The pipeline runs each operation launched, oldest first, by the operation's run id. */
export function childRuns(runs: PipelineRun[]): Map<string, PipelineRun[]> {
  const children = new Map<string, PipelineRun[]>();
  for (const run of runs) {
    if (!run.parent_operation_id) continue;
    const list = children.get(run.parent_operation_id) ?? [];
    list.push(run);
    children.set(run.parent_operation_id, list);
  }
  for (const list of children.values()) {
    list.sort((a, b) => (a.started_at ?? a.created_at ?? "").localeCompare(b.started_at ?? b.created_at ?? ""));
  }
  return children;
}

/** A session id short enough for a table cell: "claude_c89b9e39-e60d-…" reads "c89b9e39". */
export function shortSession(sessionId: string): string {
  return sessionId.replace(/^[a-z]+(?:_[a-z]+)?_(?=[0-9a-f]{8})/i, "").slice(0, 8);
}
