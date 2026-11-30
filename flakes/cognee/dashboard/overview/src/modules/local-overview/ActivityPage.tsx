"use client";

// /activity on a self-hosted server: the whole activity feed, one row per
// operation, filterable by agent type, work, result, dataset, account and
// session. Upstream ships the route as a Cognee Cloud notice; its links in
// (`?via=` from an agent's dialog, `?session=` from Connections, the
// Overview's full-log link) land here. The filters live in the query string,
// so a filtered view is a link too.

import React, { Suspense, useCallback, useMemo, useState } from "react";
import { useInfiniteQuery } from "@tanstack/react-query";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { activityRows, clock, latestRecords, RESULT_STYLE, resultOf } from "./ActivityLog";
import type { ActivityRow } from "./ActivityLog";
import {
  childRuns,
  countBy,
  filtersQuery,
  isFiltered,
  mergePages,
  NO_FILTERS,
  parseFilters,
  rowMatches,
  sameVia,
  shortSession,
} from "./activityFilters";
import type { ActivityFilters } from "./activityFilters";
import { ACCOUNT_NAME_CHARS, middleEllipsis, useAccountEmails } from "./accounts";
import { RetryError, useRetries, useRetryable } from "./retry";
import type { RetryState, RetryVerdict } from "./retry";
import { formatCount, formatSeconds, formatTokens, kindDef, operationLabel, parseUtc, TABULAR, WORK_KINDS } from "./usage";
import { AsciiFrame, FONT, normalizeActivityRows, T, timeAgo, useCogniInstance, useFilter } from "./upstream";
import type { Agent, Dataset, PipelineRun } from "./upstream";

/** The feed's largest page. Older records load a page at a time. */
export const FEED_PAGE = 500;
const SHOWN = 100;
const POLL_MS = 30_000;

function useActivityFeed(session: string | null, dataset: string | null) {
  const { cogniInstance } = useCogniInstance();
  return useInfiniteQuery({
    queryKey: ["local-activity", cogniInstance?.instanceId ?? null, session, dataset],
    initialPageParam: 0,
    queryFn: async ({ pageParam, signal }) => {
      const query = new URLSearchParams({ limit: String(FEED_PAGE), offset: String(pageParam) });
      // The feed filters these two itself, so a session's or dataset's whole
      // history is reachable, not just what the newest pages hold.
      if (session) query.set("session_id", session);
      if (dataset) query.set("dataset_id", dataset);
      const response = await cogniInstance!.fetch(`/v1/activity/pipeline-runs?${query}`, { signal, timeoutMs: 25_000 });
      if (!response.ok) throw new Error(`pipeline-runs answered ${response.status}`);
      return normalizeActivityRows(await response.json());
    },
    getNextPageParam: (last, _pages, offset) => (last.length === FEED_PAGE ? offset + FEED_PAGE : undefined),
    enabled: !!cogniInstance,
    refetchInterval: POLL_MS,
  });
}

export default function ActivityPage(): React.ReactElement {
  // useSearchParams needs a boundary, or the build bails the route out.
  return (
    <Suspense fallback={null}>
      <ActivityRoute />
    </Suspense>
  );
}

function ActivityRoute(): React.ReactElement {
  const params = useSearchParams();
  const router = useRouter();
  const pathname = usePathname();
  const filters = useMemo(() => parseFilters(params), [params]);
  const { agents, datasets } = useFilter();
  const feed = useActivityFeed(filters.session, filters.dataset);
  const runs = useMemo(() => mergePages(feed.data?.pages ?? []), [feed.data]);

  // Retry is offered on failed operations whose input the server still holds;
  // the server says which, and only to a superuser (anyone else gets none).
  const failedIds = useMemo(
    () =>
      runs
        .filter((run) => !run.parent_operation_id && run.outcome === "failed" && run.pipeline_run_id)
        .map((run) => run.pipeline_run_id!),
    [runs],
  );
  const verdicts = useRetryable(failedIds);
  // Every account's name for a superuser; otherwise only the viewer's agents.
  const accountEmails = useAccountEmails();
  const retries = useRetries();
  const mayRetry = !(verdicts.error instanceof RetryError && verdicts.error.status === 403);

  const onFiltersChange = useCallback(
    (next: ActivityFilters) => {
      const query = filtersQuery(next);
      router.replace(query ? `${pathname}?${query}` : pathname, { scroll: false });
    },
    [router, pathname],
  );

  return (
    <div style={{ minHeight: "100%", padding: "24px clamp(12px, 4vw, 32px) 32px" }}>
      <ActivityExplorer
        runs={runs}
        agents={agents ?? []}
        datasets={datasets ?? []}
        filters={filters}
        onFiltersChange={onFiltersChange}
        loading={feed.isPending}
        error={feed.isError}
        hasOlder={!!feed.hasNextPage}
        loadingOlder={feed.isFetchingNextPage}
        onLoadOlder={() => void feed.fetchNextPage()}
        onOpenSession={(id) => router.push(`/sessions?session=${encodeURIComponent(id)}`)}
        accountEmails={accountEmails}
        retryable={mayRetry ? verdicts.data : undefined}
        retries={retries.states}
        onRetry={mayRetry ? (id) => void retries.start(id) : undefined}
      />
    </div>
  );
}

export interface ActivityExplorerProps {
  runs: PipelineRun[];
  agents: Agent[];
  datasets: Dataset[];
  filters: ActivityFilters;
  onFiltersChange: (filters: ActivityFilters) => void;
  loading: boolean;
  error: boolean;
  hasOlder: boolean;
  loadingOlder: boolean;
  onLoadOlder: () => void;
  onOpenSession: (sessionId: string) => void;
  /** Every account's email by id, where the viewer may read them. */
  accountEmails?: ReadonlyMap<string, string>;
  /** Per failed operation id: whether the server can run it again, and why not. */
  retryable?: Record<string, RetryVerdict>;
  /** Retries started from this page, by operation id. */
  retries?: Record<string, RetryState>;
  onRetry?: (operationId: string) => void;
}

const LINK: React.CSSProperties = { ...FONT, background: "none", border: "none", padding: 0, fontSize: 12, color: T.lavender, cursor: "pointer" };
const CELL: React.CSSProperties = { padding: "7px 12px 7px 0", whiteSpace: "nowrap", verticalAlign: "top" };
const ROW_LABEL: React.CSSProperties = { ...FONT, fontSize: 11, color: T.faint, minWidth: 64, textTransform: "uppercase", letterSpacing: "0.08em" };
const FILTER_ROW: React.CSSProperties = { display: "flex", flexWrap: "wrap", alignItems: "center", gap: 4 };
const SELECT: React.CSSProperties = { ...FONT, fontSize: 12, background: T.panel, color: T.text, border: `1px solid ${T.frame}`, padding: "3px 6px", maxWidth: 220 };

/** A value in a cell that, clicked, narrows the page to it. */
function CellFilter({ label, title, onClick }: { label: string; title: string; onClick: () => void }): React.ReactElement {
  return (
    <button
      type="button"
      onClick={onClick}
      title={title}
      className="local-activity-link"
      style={{ ...FONT, background: "none", border: "none", padding: 0, fontSize: 12, color: "inherit", cursor: "pointer", textDecoration: "underline", textDecorationColor: T.ghost, textUnderlineOffset: 3 }}
    >
      {label}
    </button>
  );
}

function Chip({
  active,
  color,
  count,
  onClick,
  children,
  label,
  title,
}: {
  active: boolean;
  color?: string;
  count?: number;
  onClick: () => void;
  children: React.ReactNode;
  label?: string;
  title?: string;
}): React.ReactElement {
  return (
    <button
      type="button"
      aria-pressed={active}
      aria-label={label}
      title={title}
      onClick={onClick}
      className="local-activity-chip"
      style={{
        ...FONT,
        ...TABULAR,
        display: "inline-flex",
        alignItems: "center",
        gap: 6,
        fontSize: 12,
        padding: "3px 9px",
        border: `1px solid ${active ? color ?? T.lavender : T.frame}`,
        background: active ? "rgba(255,255,255,0.04)" : "transparent",
        color: active ? T.text : T.muted,
        cursor: "pointer",
      }}
    >
      {color && <span aria-hidden style={{ width: 6, height: 6, background: color }} />}
      {children}
      {count !== undefined && <span style={{ color: T.faint }}>{formatCount(count)}</span>}
    </button>
  );
}

function ChildRuns({ runs, colSpan }: { runs: PipelineRun[]; colSpan: number }): React.ReactElement {
  return (
    <tr>
      <td colSpan={colSpan} style={{ padding: "0 0 10px 18px" }}>
        <table style={{ ...TABULAR, width: "100%", borderCollapse: "collapse", fontSize: 11, color: T.muted }}>
          <caption style={{ ...FONT, textAlign: "left", fontSize: 11, color: T.faint, padding: "2px 0 4px" }}>Pipeline runs it launched</caption>
          <tbody>
            {runs.map((run) => {
              const result = RESULT_STYLE[resultOf(run)];
              const started = parseUtc(run.started_at ?? run.created_at);
              const ended = parseUtc(run.ended_at);
              const tokens = run.tokens_in == null && run.tokens_out == null ? null : (run.tokens_in ?? 0) + (run.tokens_out ?? 0);
              return (
                <tr key={run.id} style={{ borderTop: `1px solid ${T.frame}` }}>
                  <td style={{ ...CELL, padding: "5px 12px 5px 0" }}>{Number.isFinite(started) ? clock(started) : "–"}</td>
                  <td style={{ ...CELL, padding: "5px 12px 5px 0", color: T.text }}>{operationLabel(run.pipeline_name ?? run.operation_name)}</td>
                  <td style={{ ...CELL, padding: "5px 12px 5px 0" }}>{run.dataset_name ?? "–"}</td>
                  <td style={{ ...CELL, padding: "5px 12px 5px 0", color: result.color }}>
                    {result.word}
                    {run.error_class && <span style={{ color: T.faint, marginLeft: 6 }}>{run.error_class}</span>}
                  </td>
                  <td style={{ ...CELL, padding: "5px 12px 5px 0", textAlign: "right" }}>{tokens == null ? "–" : formatTokens(tokens)}</td>
                  <td style={{ ...CELL, padding: "5px 0", textAlign: "right" }}>
                    {formatSeconds(Number.isFinite(started) && Number.isFinite(ended) ? Math.max(0, (ended - started) / 1000) : null)}
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </td>
    </tr>
  );
}

const COLUMNS = ["When", "Agent", "Account", "Operation", "Dataset", "Session", "Result", "Tokens", "Took"];

export function ActivityExplorer({
  runs,
  agents,
  datasets,
  filters,
  onFiltersChange,
  loading,
  error,
  hasOlder,
  loadingOlder,
  onLoadOlder,
  onOpenSession,
  accountEmails,
  retryable,
  retries,
  onRetry,
}: ActivityExplorerProps): React.ReactElement {
  const rows = useMemo(() => activityRows(runs, agents, datasets, accountEmails), [runs, agents, datasets, accountEmails]);
  const children = useMemo(() => childRuns(latestRecords(runs)), [runs]);
  const matching = useMemo(() => rows.filter((row) => rowMatches(row, filters)), [rows, filters]);
  const [shown, setShown] = useState(SHOWN);
  const [open, setOpen] = useState<ReadonlySet<string>>(() => new Set());

  const change = (patch: Partial<ActivityFilters>) => {
    setShown(SHOWN);
    onFiltersChange({ ...filters, ...patch });
  };
  const toggle = (id: string) =>
    setOpen((previous) => {
      const next = new Set(previous);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });

  // Each filter's counts leave out that filter itself, so a chip says what
  // picking it would show.
  const viaCounts = useMemo(() => countBy(rows, filters, "via", (row) => row.via), [rows, filters]);
  const viaOptions = useMemo(() => {
    const names = [...viaCounts.entries()].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0])).map(([name]) => name);
    if (filters.via && !names.some((name) => sameVia(name, filters.via!))) names.unshift(filters.via);
    return names;
  }, [viaCounts, filters.via]);
  const kindCounts = useMemo(() => countBy(rows, filters, "kind", (row) => row.kind), [rows, filters]);
  const failedCount = useMemo(() => countBy(rows, filters, "failed", (row) => row.result === "failed").get(true) ?? 0, [rows, filters]);

  const datasetOptions = useMemo(() => {
    const names = new Map<string, string>(datasets.map((d) => [d.id, d.name]));
    for (const row of rows) if (row.datasetId && !names.has(row.datasetId)) names.set(row.datasetId, row.dataset ?? row.datasetId.slice(0, 8));
    if (filters.dataset && !names.has(filters.dataset)) names.set(filters.dataset, filters.dataset.slice(0, 8));
    return [...names.entries()].sort((a, b) => a[1].localeCompare(b[1]));
  }, [datasets, rows, filters.dataset]);
  const accountOptions = useMemo(() => {
    const names = new Map<string, string>();
    for (const row of rows) if (row.userId && !names.has(row.userId)) names.set(row.userId, row.account ?? `Account ${row.userId.slice(0, 8)}`);
    if (filters.account && !names.has(filters.account)) names.set(filters.account, `Account ${filters.account.slice(0, 8)}`);
    return [...names.entries()].sort((a, b) => a[1].localeCompare(b[1]));
  }, [rows, filters.account]);

  const failed = matching.filter((row) => row.result === "failed").length;
  const oldest = rows.length ? rows[rows.length - 1].at : null;
  const meta = rows.length
    ? `${formatCount(matching.length)} operations${failed ? `, ${formatCount(failed)} failed` : ""}${oldest && Number.isFinite(oldest) ? ` since ${clock(oldest)}` : ""}`
    : null;

  let empty: React.ReactNode = null;
  if (error && rows.length === 0) {
    empty = (
      <p role="alert" style={{ margin: "12px 0", fontSize: 13, color: T.red }}>
        The activity feed didn’t load. The page retries every 30 seconds.
      </p>
    );
  } else if (rows.length === 0) {
    empty = (
      <p style={{ margin: "12px 0", fontSize: 13, color: T.muted }}>
        {loading
          ? "Loading activity"
          : filters.session || filters.dataset
            ? `Nothing is recorded for this ${filters.session ? "session" : "dataset"}.`
            : "Nothing has happened yet. Operations appear here as agents remember and recall."}
      </p>
    );
  } else if (matching.length === 0) {
    empty = <p style={{ margin: "12px 0", fontSize: 13, color: T.muted }}>No operations match these filters.</p>;
  }

  return (
    <AsciiFrame label="Activity" meta={meta} minHeight={320}>
      <div style={{ display: "flex", flexDirection: "column", gap: 10, minWidth: 0 }}>
        <div role="group" aria-label="Agent type" style={FILTER_ROW}>
          <span style={ROW_LABEL}>Agent</span>
          <Chip active={!filters.via} count={[...viaCounts.values()].reduce((a, b) => a + b, 0)} onClick={() => change({ via: null })}>
            All
          </Chip>
          {viaOptions.map((name) => {
            const active = !!filters.via && sameVia(name, filters.via);
            return (
              <Chip key={name} active={active} count={viaCounts.get(name) ?? 0} onClick={() => change({ via: active ? null : name })}>
                {name}
              </Chip>
            );
          })}
        </div>

        <div role="group" aria-label="Operation" style={FILTER_ROW}>
          <span style={ROW_LABEL}>Work</span>
          <Chip active={!filters.kind} count={[...kindCounts.values()].reduce((a, b) => a + b, 0)} onClick={() => change({ kind: null })}>
            All
          </Chip>
          {WORK_KINDS.map((def) => {
            const active = filters.kind === def.kind;
            const count = kindCounts.get(def.kind) ?? 0;
            if (!active && count === 0) return null;
            return (
              <Chip key={def.kind} active={active} color={def.color} count={count} onClick={() => change({ kind: active ? null : def.kind })}>
                {def.label}
              </Chip>
            );
          })}
          <Chip active={filters.failed} color={T.red} count={failedCount} onClick={() => change({ failed: !filters.failed })}>
            Failed only
          </Chip>
        </div>

        <div style={{ ...FILTER_ROW, gap: 12 }}>
          <label style={{ display: "inline-flex", alignItems: "center", gap: 6 }}>
            <span style={ROW_LABEL}>Dataset</span>
            <select value={filters.dataset ?? ""} onChange={(e) => change({ dataset: e.target.value || null })} style={SELECT}>
              <option value="">All datasets</option>
              {datasetOptions.map(([id, name]) => (
                <option key={id} value={id}>
                  {name}
                </option>
              ))}
            </select>
          </label>
          <label style={{ display: "inline-flex", alignItems: "center", gap: 6 }}>
            <span style={{ ...ROW_LABEL, minWidth: 0 }}>Account</span>
            <select value={filters.account ?? ""} onChange={(e) => change({ account: e.target.value || null })} style={SELECT}>
              <option value="">All accounts</option>
              {accountOptions.map(([id, name]) => (
                <option key={id} value={id}>
                  {name}
                </option>
              ))}
            </select>
          </label>
          {filters.session && (
            <Chip active onClick={() => change({ session: null })} label="Show every session" title={filters.session}>
              {`Session ${shortSession(filters.session)}`}
              <span aria-hidden>×</span>
            </Chip>
          )}
          {isFiltered(filters) && (
            <button
              type="button"
              onClick={() => {
                setShown(SHOWN);
                onFiltersChange(NO_FILTERS);
              }}
              style={LINK}
            >
              Clear filters
            </button>
          )}
        </div>

        {empty ?? (
          <div style={{ overflowX: "auto", margin: "0 -16px", padding: "0 16px" }}>
            <table style={{ ...TABULAR, width: "100%", minWidth: 900, borderCollapse: "collapse", fontSize: 12 }}>
              <thead>
                <tr style={{ color: T.faint, textAlign: "left" }}>
                  {COLUMNS.map((h, i) => (
                    <th key={h} scope="col" style={{ fontWeight: 500, padding: "6px 12px 6px 0", textAlign: i >= 7 ? "right" : "left", whiteSpace: "nowrap" }}>
                      {h}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {matching.slice(0, shown).map((row) => (
                  <OperationRow
                    key={row.id}
                    row={row}
                    childRows={row.runId ? children.get(row.runId) ?? [] : []}
                    open={open.has(row.id)}
                    onToggle={() => toggle(row.id)}
                    onFilter={change}
                    onOpenSession={onOpenSession}
                    verdict={row.runId ? retryable?.[row.runId] : undefined}
                    retry={row.runId ? retries?.[row.runId] : undefined}
                    onRetry={onRetry && row.runId ? () => onRetry(row.runId!) : undefined}
                  />
                ))}
              </tbody>
            </table>
          </div>
        )}

        <div style={{ display: "flex", flexWrap: "wrap", alignItems: "center", gap: 16, fontSize: 12, color: T.faint }}>
          {matching.length > 0 && <span style={TABULAR}>{`Showing ${formatCount(Math.min(shown, matching.length))} of ${formatCount(matching.length)}`}</span>}
          {matching.length > shown && (
            <button type="button" onClick={() => setShown((n) => n + SHOWN)} style={LINK}>
              {`Show ${formatCount(Math.min(SHOWN, matching.length - shown))} more`}
            </button>
          )}
          {hasOlder && (
            <button type="button" onClick={onLoadOlder} disabled={loadingOlder} style={{ ...LINK, opacity: loadingOlder ? 0.6 : 1 }}>
              {loadingOlder ? "Loading older activity" : `Load ${formatCount(FEED_PAGE)} older records`}
            </button>
          )}
          {error && rows.length > 0 && <span style={{ color: T.amber }}>The last refresh failed; showing what loaded before.</span>}
        </div>
        <p style={{ margin: 0, fontSize: 11, color: T.faint }}>
          {`One row per operation, newest first, from the newest ${formatCount(runs.length)} activity records`}
          {hasOlder ? " (older ones load on request)" : ""}
          {". The agent is the client a session id names, else the account’s client, else how the call arrived. Refreshes every 30 seconds."}
        </p>
      </div>
      <style>{`
        .local-activity-chip:focus-visible, .local-activity-link:focus-visible { outline: 1px solid ${T.lavender}; outline-offset: 2px; }
      `}</style>
    </AsciiFrame>
  );
}

const RETRY_WORDS: Record<RetryState["phase"], string> = {
  sending: "Retrying…",
  queued: "Retry queued",
  running: "Retrying",
  started: "Retry started",
  done: "",
  error: "",
};

/** Retry on a failed row: the server's verdict, then the retry's progress. */
function RetryControl({ verdict, state, onRetry }: { verdict?: RetryVerdict; state?: RetryState; onRetry: () => void }): React.ReactElement | null {
  let progress: React.ReactNode = null;
  if (state?.phase === "done") {
    const ok = state.outcome === "succeeded";
    const word = ok ? "Retried ✓" : state.outcome === "noop" ? "Retried: nothing to do" : "Failed again";
    progress = <span style={{ color: ok ? T.green : state.outcome === "noop" ? T.muted : T.red }}>{word}</span>;
  } else if (state?.phase === "error") {
    progress = <span style={{ color: T.amber }} title={state.message}>{`Retry failed: ${state.message}`}</span>;
  } else if (state) {
    progress = <span role="status" style={{ color: T.cyan }}>{RETRY_WORDS[state.phase]}</span>;
  }
  // A finished or failed retry may be tried again, while the server still can.
  const again = !state || state.phase === "done" || state.phase === "error";
  const button =
    verdict && again && !(state?.phase === "done" && state.outcome === "succeeded") ? (
      <button
        type="button"
        onClick={onRetry}
        disabled={!verdict.retryable}
        title={verdict.reason}
        className="local-activity-link"
        style={{
          ...FONT,
          background: "none",
          border: `1px solid ${verdict.retryable ? T.frameStrong : T.frame}`,
          padding: "0 6px",
          fontSize: 11,
          color: verdict.retryable ? T.lavender : T.ghost,
          cursor: verdict.retryable ? "pointer" : "not-allowed",
        }}
      >
        Retry
      </button>
    ) : null;
  if (!progress && !button) return null;
  return (
    <span style={{ display: "inline-flex", gap: 8, alignItems: "baseline", marginLeft: 10 }}>
      {progress}
      {button}
    </span>
  );
}

function OperationRow({
  row,
  childRows,
  open,
  onToggle,
  onFilter,
  onOpenSession,
  verdict,
  retry,
  onRetry,
}: {
  row: ActivityRow;
  childRows: PipelineRun[];
  open: boolean;
  onToggle: () => void;
  onFilter: (patch: Partial<ActivityFilters>) => void;
  onOpenSession: (sessionId: string) => void;
  verdict?: RetryVerdict;
  retry?: RetryState;
  onRetry?: () => void;
}): React.ReactElement {
  const def = kindDef(row.kind);
  const result = RESULT_STYLE[row.result];
  const extraSessions = row.sessionIds.length - 1;
  return (
    <>
      <tr style={{ borderTop: `1px solid ${T.frame}` }}>
        <td style={{ ...CELL, color: T.muted }} title={`${new Date(row.at).toString()} (${timeAgo(new Date(row.at).toISOString())})`}>
          {clock(row.at)}
        </td>
        <td style={{ ...CELL, color: T.text }}>
          <CellFilter label={row.via} title={`Only ${row.via}`} onClick={() => onFilter({ via: row.via })} />
        </td>
        <td style={{ ...CELL, color: row.account ? T.muted : T.faint }}>
          {row.userId ? (
            <CellFilter
              label={middleEllipsis(row.account ?? `Account ${row.userId.slice(0, 8)}`, ACCOUNT_NAME_CHARS)}
              title={`Only ${row.accountEmail ?? row.account ?? row.userId}`}
              onClick={() => onFilter({ account: row.userId })}
            />
          ) : (
            "–"
          )}
        </td>
        <td style={CELL}>
          <span style={{ display: "inline-flex", alignItems: "center", gap: 7, color: def.color }}>
            <span aria-hidden style={{ width: 6, height: 6, background: def.color }} />
            {operationLabel(row.name)}
          </span>
          {row.children > 0 && (
            <button
              type="button"
              aria-expanded={open}
              onClick={onToggle}
              title={open ? "Hide the pipeline runs" : "Show the pipeline runs it launched"}
              className="local-activity-link"
              style={{ ...FONT, background: "none", border: "none", padding: 0, marginLeft: 8, fontSize: 12, color: T.faint, cursor: "pointer" }}
            >
              {`${open ? "▾" : "▸"} ${row.children} runs`}
            </button>
          )}
        </td>
        <td style={{ ...CELL, color: row.dataset ? T.muted : T.faint, maxWidth: 180, overflow: "hidden", textOverflow: "ellipsis" }}>
          {row.datasetId ? <CellFilter label={row.dataset ?? row.datasetId.slice(0, 8)} title="Only this dataset" onClick={() => onFilter({ dataset: row.datasetId })} /> : row.dataset ?? "–"}
        </td>
        <td style={{ ...CELL, color: T.muted }}>
          {row.sessionId ? (
            <span style={{ display: "inline-flex", gap: 6, alignItems: "baseline" }}>
              <CellFilter label={shortSession(row.sessionId)} title={`Only session ${row.sessionId}`} onClick={() => onFilter({ session: row.sessionId })} />
              {extraSessions > 0 && <span style={{ color: T.faint }} title={row.sessionIds.join("\n")}>{`+${extraSessions}`}</span>}
              <button
                type="button"
                onClick={() => onOpenSession(row.sessionId!)}
                aria-label={`Open session ${row.sessionId}`}
                title="Open this session"
                className="local-activity-link"
                style={{ ...FONT, background: "none", border: "none", padding: 0, fontSize: 12, color: T.lavender, cursor: "pointer" }}
              >
                ↗
              </button>
            </span>
          ) : (
            <span style={{ color: T.faint }}>–</span>
          )}
        </td>
        <td style={{ ...CELL, color: result.color }} title={row.error ?? undefined}>
          {result.word}
          {row.error && <span style={{ color: T.faint, marginLeft: 6 }}>{row.error}</span>}
          {row.result === "failed" && onRetry && <RetryControl verdict={verdict} state={retry} onRetry={onRetry} />}
        </td>
        <td style={{ ...CELL, textAlign: "right", color: row.tokens ? T.text : T.faint }}>{row.tokens == null ? "–" : formatTokens(row.tokens)}</td>
        <td style={{ ...CELL, padding: "7px 0", textAlign: "right", color: T.muted }}>{formatSeconds(row.seconds)}</td>
      </tr>
      {open && childRows.length > 0 && <ChildRuns runs={childRows} colSpan={COLUMNS.length} />}
    </>
  );
}
