"use client";

// The Overview's activity log on a self-hosted server: one row per operation
// an agent or person started, newest first. Pipeline runs an operation
// launched are folded into its row as a count, the way the feed's own
// parent_operation_id nests them, so an improve reads as one event and not
// twenty.

import React, { useMemo, useState } from "react";
import {
  formatCount,
  formatSeconds,
  formatTokens,
  kindDef,
  operationLabel,
  parseUtc,
  TABULAR,
  workKind,
} from "./usage";
import type { WorkKind } from "./usage";
import { ACCOUNT_NAME_CHARS, emailName, middleEllipsis, useAccountEmails } from "./accounts";
import { agentDisplayName, AsciiFrame, channelDisplayName, channelForSessionId, FONT, T, timeAgo, viaChannel } from "./upstream";
import type { ActivityPanel, Agent, Dataset, PipelineRun } from "./upstream";

type Props = React.ComponentProps<typeof ActivityPanel>;

const PAGE = 15;

export type Result = "succeeded" | "failed" | "noop" | "started" | "running";

export interface ActivityRow {
  id: string;
  at: number;
  name: string;
  kind: WorkKind;
  /** Who, as the Overview names it: the client, else the account, else the surface. */
  agent: string;
  /** The kind of agent, as the dashboard's `?via=` links name it ("Claude Code"). */
  via: string;
  /** The account that ran it, by name (its email without the domain), when known. */
  account: string | null;
  /** That account's whole email, when known. */
  accountEmail: string | null;
  userId: string | null;
  sessionId: string | null;
  sessionIds: string[];
  dataset: string | null;
  datasetId: string | null;
  /** The id the pipeline runs it launched carry as parent_operation_id. */
  runId: string | null;
  result: Result;
  error: string | null;
  tokens: number | null;
  seconds: number | null;
  children: number;
}

/** Rows with nothing that names their surface. */
export const UNKNOWN_VIA = "Unknown";

/**
 * The kind of agent behind a row. A session id names its client by prefix,
 * the same table the rest of the dashboard reads; a run with no session falls
 * back to its account's client type, then to the surface it came in through.
 */
export function viaOf(run: Pick<PipelineRun, "origin" | "session_ids">, account?: Agent): string {
  const channels = new Set(run.session_ids.map(channelForSessionId));
  if (channels.size === 1) {
    const [channel] = channels;
    if (channel !== "API") return channel;
  }
  const accountChannel = account ? channelDisplayName(account.agent_type) : undefined;
  if (accountChannel) return accountChannel;
  return viaChannel({ origin: run.origin, session_ids: [] }) ?? UNKNOWN_VIA;
}

export function accountName(agent: Agent): string {
  return agent.is_default ? "You" : emailName(agent.email) ?? agentDisplayName(agent.agent_type);
}

export const RESULT_STYLE: Record<Result, { word: string; color: string }> = {
  succeeded: { word: "Done", color: T.muted },
  failed: { word: "Failed", color: T.red },
  noop: { word: "Nothing to do", color: T.faint },
  started: { word: "Started", color: T.cyan },
  running: { word: "Running", color: T.amber },
};

/**
 * Operations whose background run writes its record when the work ends
 * (``defer_close`` / ``finish_operation`` on the server), so its outcome is
 * the finished run's even when it launched nothing.
 */
const CLOSES_WHEN_DONE = new Set(["improve"]);

/**
 * A record on its own. A background call's "succeeded" with nothing it
 * started in view was written at launch: accepted, not finished.
 */
export function resultOf(run: PipelineRun): Result {
  if (run.outcome === "failed") return "failed";
  if (run.outcome === "noop") return "noop";
  if (run.outcome === "succeeded") {
    return run.background && !CLOSES_WHEN_DONE.has(run.operation_name ?? "") ? "started" : "succeeded";
  }
  return "running";
}

/** What a top-level record says once the runs it started are read with it. */
interface Settled {
  result: Result;
  /** Tokens the runs it started spent after its record was written. */
  laterTokens: number;
  /** When the last of those runs ended, if one ended after the record. */
  endedAt: number | null;
  /** The error class of a stage of its own that failed after it. */
  error: string | null;
}

/**
 * A background call's record is written either when its work ends (improve,
 * and remember since the server deferred its close) or at launch (remember
 * before that, and a session remember whose improve bridges the session).
 * The runs it started tell the two apart: a launch record closed before they
 * finished, so its result, end time and tokens are theirs. Its own stages
 * failing fails it, as they fail a remember the server closes when done; a
 * failed improve it started does not, the same as there.
 */
export function settledResult(run: PipelineRun, launched: readonly PipelineRun[]): Settled {
  const own: Settled = { result: resultOf(run), laterTokens: 0, endedAt: null, error: null };
  if (own.result !== "started" || launched.length === 0) return own;
  const closed = parseUtc(run.ended_at ?? run.created_at);
  const later = launched.filter((child) => child.outcome != null && parseUtc(child.ended_at) > closed);
  if (later.length === 0) return { ...own, result: "succeeded" };
  const failedStage = later.find((child) => child.kind === "pipeline" && child.outcome === "failed");
  return {
    result: failedStage ? "failed" : "succeeded",
    laterTokens: later.reduce((sum, child) => sum + (child.tokens_in ?? 0) + (child.tokens_out ?? 0), 0),
    endedAt: Math.max(...later.map((child) => parseUtc(child.ended_at))),
    error: failedStage?.error_class ?? null,
  };
}

/**
 * One record per run. The feed returns a pipeline run's start record and its
 * terminal record under one pipeline_run_id, and only the terminal one carries
 * the outcome, tokens and, for a run an operation launched, its
 * parent_operation_id. Without this the start record read as an operation of
 * its own, still running. A run with no terminal record yet keeps its latest.
 */
export function latestRecords(runs: PipelineRun[]): PipelineRun[] {
  const kept = new Map<string, PipelineRun>();
  const better = (a: PipelineRun, b: PipelineRun) =>
    (a.outcome != null) !== (b.outcome != null) ? a.outcome != null : (a.created_at ?? "") > (b.created_at ?? "");
  for (const run of runs) {
    const key = run.pipeline_run_id ?? run.id;
    const current = kept.get(key);
    if (!current || better(run, current)) kept.set(key, run);
  }
  return runs.filter((run) => kept.get(run.pipeline_run_id ?? run.id) === run);
}

/**
 * Top-level operations, newest first, each with the count of pipeline runs
 * it launched. Agent: the client its session names, else the account that
 * ran it, else the surface it came in through.
 */
/**
 * ``emails``: every account's email by id where the viewer may read them
 * (a superuser, ``useAccountEmails``); the dashboard's own agent list names
 * only the viewer's agents.
 */
export function activityRows(
  feed: PipelineRun[],
  agents: Agent[],
  datasets: Dataset[],
  emails: ReadonlyMap<string, string> = new Map(),
): ActivityRow[] {
  const runs = latestRecords(feed);
  const accountById = new Map(agents.map((a) => [a.id, a]));
  const datasetName = new Map(datasets.map((d) => [d.id, d.name]));
  const launched = new Map<string, PipelineRun[]>();
  // A failed improve often records no error class itself; the pipeline run
  // that failed under it does.
  const childError = new Map<string, string>();
  for (const run of runs) {
    if (!run.parent_operation_id) continue;
    launched.set(run.parent_operation_id, [...(launched.get(run.parent_operation_id) ?? []), run]);
    if (run.outcome === "failed" && run.error_class && !childError.has(run.parent_operation_id)) {
      childError.set(run.parent_operation_id, run.error_class);
    }
  }
  // A run whose operation has no record yet stands on its own until it does:
  // an operation that writes its record when its work ends (a background
  // improve or remember) has none while its stages finish.
  const recorded = new Set(runs.map((run) => run.pipeline_run_id).filter(Boolean));
  return runs
    .filter((run) => !run.parent_operation_id || !recorded.has(run.parent_operation_id))
    .map((run) => {
      const name = run.operation_name || run.pipeline_name || "unknown";
      const sessionId = run.session_ids[0] ?? null;
      const channel = sessionId ? channelForSessionId(sessionId) : null;
      const kids = run.pipeline_run_id ? launched.get(run.pipeline_run_id) ?? [] : [];
      const settled = settledResult(run, kids);
      const started = parseUtc(run.started_at);
      const ended = settled.endedAt ?? parseUtc(run.ended_at);
      const ownTokens = run.tokens_in == null && run.tokens_out == null ? null : (run.tokens_in ?? 0) + (run.tokens_out ?? 0);
      const tokens = settled.laterTokens ? (ownTokens ?? 0) + settled.laterTokens : ownTokens;
      const accountAgent = run.user_id ? accountById.get(run.user_id) : undefined;
      const accountEmail = accountAgent?.email ?? (run.user_id ? emails.get(run.user_id) ?? null : null);
      const account = accountAgent ? accountName(accountAgent) : emailName(accountEmail);
      return {
        id: run.id,
        at: parseUtc(run.ended_at ?? run.created_at),
        name,
        kind: workKind(name),
        agent: (channel && channel !== "API" ? channel : null) ?? account ?? (run.origin ? run.origin.toUpperCase() : "API"),
        via: viaOf(run, accountAgent),
        account,
        accountEmail,
        userId: run.user_id,
        sessionId,
        sessionIds: run.session_ids,
        dataset: run.dataset_name ?? (run.dataset_id ? datasetName.get(run.dataset_id) ?? null : null),
        datasetId: run.dataset_id,
        runId: run.pipeline_run_id,
        result: settled.result,
        error:
          run.error_class ??
          settled.error ??
          (run.outcome === "failed" && run.pipeline_run_id ? childError.get(run.pipeline_run_id) ?? null : null),
        tokens,
        seconds: Number.isFinite(started) && Number.isFinite(ended) ? Math.max(0, (ended - started) / 1000) : null,
        children: kids.length,
      };
    })
    .sort((a, b) => b.at - a.at);
}

type Filter = WorkKind | "all" | "failed";

const FILTERS: { key: Filter; label: string }[] = [
  { key: "all", label: "All" },
  { key: "recall", label: "Recall" },
  { key: "remember", label: "Remember" },
  { key: "improve", label: "Improve" },
  { key: "forget", label: "Forget" },
  { key: "failed", label: "Failed" },
];

function matches(row: ActivityRow, filter: Filter): boolean {
  if (filter === "all") return true;
  if (filter === "failed") return row.result === "failed";
  return row.kind === filter;
}

export function clock(ms: number): string {
  const date = new Date(ms);
  const sameDay = new Date().toDateString() === date.toDateString();
  const time = date.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit", second: "2-digit" });
  return sameDay ? time : `${date.toLocaleDateString([], { month: "short", day: "numeric" })} ${time}`;
}

export function ActivityLog({ runs, agents, datasets, loading, error, partial, onViewFullLog, onOpenSession }: Props): React.ReactElement {
  const emails = useAccountEmails();
  const rows = useMemo(() => activityRows(runs, agents, datasets, emails), [runs, agents, datasets, emails]);
  const [filter, setFilter] = useState<Filter>("all");
  const [limit, setLimit] = useState(PAGE);
  const counts = useMemo(() => Object.fromEntries(FILTERS.map((f) => [f.key, rows.filter((r) => matches(r, f.key)).length])), [rows]);
  const visible = rows.filter((r) => matches(r, filter));
  const oldest = rows.length ? rows[rows.length - 1].at : null;
  const failed = counts.failed ?? 0;

  const meta = rows.length
    ? `${formatCount(rows.length)} operations${failed ? `, ${formatCount(failed)} failed` : ""}${oldest ? ` in the last ${timeAgo(new Date(oldest).toISOString()).replace(" ago", "")}` : ""}`
    : null;

  return (
    <AsciiFrame label="Activity" meta={meta} minHeight={260}>
      <div style={{ display: "flex", flexDirection: "column", gap: 10, minWidth: 0 }}>
        <div role="group" aria-label="Filter activity" style={{ display: "flex", flexWrap: "wrap", gap: 4 }}>
          {FILTERS.map((f) => {
            const active = f.key === filter;
            const count = counts[f.key] ?? 0;
            if (f.key !== "all" && f.key !== filter && count === 0) return null;
            const color = f.key === "failed" ? T.red : f.key === "all" ? T.lavender : kindDef(f.key).color;
            return (
              <button
                key={f.key}
                type="button"
                aria-pressed={active}
                onClick={() => {
                  setFilter(f.key);
                  setLimit(PAGE);
                }}
                className="local-overview-chip"
                style={{
                  ...FONT,
                  ...TABULAR,
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 6,
                  fontSize: 12,
                  padding: "3px 9px",
                  border: `1px solid ${active ? color : T.frame}`,
                  background: active ? "rgba(255,255,255,0.04)" : "transparent",
                  color: active ? T.text : T.muted,
                  cursor: "pointer",
                }}
              >
                {f.key !== "all" && <span aria-hidden style={{ width: 6, height: 6, background: color }} />}
                {f.label}
                <span style={{ color: T.faint }}>{formatCount(count)}</span>
              </button>
            );
          })}
        </div>

        {error && rows.length === 0 ? (
          <p role="alert" style={{ margin: "12px 0", fontSize: 13, color: T.red }}>
            The activity feed didn’t load. The page retries every 15 seconds.
          </p>
        ) : rows.length === 0 ? (
          <p style={{ margin: "12px 0", fontSize: 13, color: T.muted }}>
            {loading ? "Loading activity" : "Nothing has happened yet. Operations appear here as agents remember and recall."}
          </p>
        ) : (
          <div style={{ overflowX: "auto", margin: "0 -16px", padding: "0 16px" }}>
            <table style={{ ...TABULAR, width: "100%", minWidth: 680, borderCollapse: "collapse", fontSize: 12 }}>
              <thead>
                <tr style={{ color: T.faint, textAlign: "left" }}>
                  {["When", "Agent", "Operation", "Dataset", "Result", "Tokens", "Took"].map((h, i) => (
                    <th key={h} scope="col" style={{ fontWeight: 500, padding: "6px 10px 6px 0", textAlign: i >= 5 ? "right" : "left", whiteSpace: "nowrap" }}>
                      {h}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {visible.slice(0, limit).map((row) => {
                  const def = kindDef(row.kind);
                  const result = RESULT_STYLE[row.result];
                  return (
                    <tr key={row.id} style={{ borderTop: `1px solid ${T.frame}` }}>
                      <td style={{ padding: "7px 10px 7px 0", color: T.muted, whiteSpace: "nowrap" }} title={new Date(row.at).toString()}>
                        {clock(row.at)}
                      </td>
                      <td style={{ padding: "7px 10px 7px 0", whiteSpace: "nowrap" }}>
                        {row.sessionId ? (
                          <button
                            type="button"
                            onClick={() => onOpenSession(row.sessionId!)}
                            title="Open this session"
                            className="local-overview-link"
                            style={{ ...FONT, background: "none", border: "none", padding: 0, fontSize: 12, color: T.text, cursor: "pointer", textDecoration: "underline", textDecorationColor: T.ghost, textUnderlineOffset: 3 }}
                          >
                            {middleEllipsis(row.agent, ACCOUNT_NAME_CHARS)}
                          </button>
                        ) : (
                          <span style={{ color: T.text }} title={row.accountEmail ?? row.agent}>
                            {middleEllipsis(row.agent, ACCOUNT_NAME_CHARS)}
                          </span>
                        )}
                      </td>
                      <td style={{ padding: "7px 10px 7px 0", whiteSpace: "nowrap" }}>
                        <span style={{ display: "inline-flex", alignItems: "center", gap: 7, color: def.color }}>
                          <span aria-hidden style={{ width: 6, height: 6, background: def.color }} />
                          {operationLabel(row.name)}
                        </span>
                        {row.children > 0 && (
                          <span style={{ color: T.faint, marginLeft: 8 }} title={`Launched ${row.children} pipeline runs`}>
                            {`+${row.children} runs`}
                          </span>
                        )}
                      </td>
                      <td style={{ padding: "7px 10px 7px 0", color: row.dataset ? T.muted : T.faint, maxWidth: 180, overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}>
                        {row.dataset ?? "Not recorded"}
                      </td>
                      <td style={{ padding: "7px 10px 7px 0", color: result.color, whiteSpace: "nowrap" }} title={row.error ?? undefined}>
                        {result.word}
                        {row.error && <span style={{ color: T.faint, marginLeft: 6 }}>{row.error}</span>}
                      </td>
                      <td style={{ padding: "7px 10px 7px 0", textAlign: "right", color: row.tokens ? T.text : T.faint }}>
                        {row.tokens == null ? "–" : formatTokens(row.tokens)}
                      </td>
                      <td style={{ padding: "7px 0", textAlign: "right", color: T.muted, whiteSpace: "nowrap" }}>{formatSeconds(row.seconds)}</td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}

        <div style={{ display: "flex", flexWrap: "wrap", gap: 16 }}>
          {visible.length > limit && (
            <button
              type="button"
              onClick={() => setLimit((l) => l + PAGE)}
              style={{ ...FONT, background: "none", border: "none", padding: 0, fontSize: 12, color: T.lavender, cursor: "pointer" }}
            >
              {`Show ${Math.min(PAGE, visible.length - limit)} more`}
            </button>
          )}
          <button
            type="button"
            onClick={onViewFullLog}
            className="local-overview-link"
            style={{ ...FONT, background: "none", border: "none", padding: 0, fontSize: 12, color: T.lavender, cursor: "pointer" }}
          >
            Open the full log →
          </button>
        </div>
        {partial && (
          <p style={{ margin: 0, fontSize: 11, color: T.amber }}>Sessions didn’t load, so agent names may fall back to account names.</p>
        )}
        <p style={{ margin: 0, fontSize: 11, color: T.faint }}>
          The newest 500 activity records, grouped by the operation that started them. Pick an agent with a session to open it.
        </p>
      </div>
      <style>{`
        .local-overview-chip:focus-visible, .local-overview-link:focus-visible { outline: 1px solid ${T.lavender}; outline-offset: 2px; }
      `}</style>
    </AsciiFrame>
  );
}
