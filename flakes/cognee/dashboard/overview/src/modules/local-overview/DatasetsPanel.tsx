"use client";

// Memory by dataset. Cognee Cloud scores coverage here with an LLM judge
// replaying real recall questions; that service is not part of the
// self-hosted server. What the server can say for certain is how large each
// dataset's graph is, whether a search can use it now, and what work and
// failures it saw in the last day.

import Link from "next/link";
import React, { useMemo, useState } from "react";
import { Constellation, stateWord } from "./MemoryMap";
import { formatCount, TABULAR, useDatasetHealth, useLocalUsage } from "./usage";
import { AsciiFrame, T, useFilter } from "./upstream";
import type { PerformancePanel } from "./upstream";

type Props = React.ComponentProps<typeof PerformancePanel>;

const COLLAPSED_ROWS = 5;

// Takes the stub's props so OverviewPage passes them unchanged; it reads its own data.
// eslint-disable-next-line @typescript-eslint/no-unused-vars
export function DatasetsPanel(_props: Props): React.ReactElement {
  const { datasets, loading: datasetsLoading, datasetsUnavailable } = useFilter();
  const health = useDatasetHealth();
  const usage = useLocalUsage("24h");
  const [expanded, setExpanded] = useState(false);

  const rows = useMemo(() => {
    const work = new Map((usage.data?.datasets ?? []).map((d) => [d.dataset_id, d]));
    return datasets
      .map((d) => ({
        id: d.id,
        name: d.name,
        graph: health.data?.graph[d.id],
        status: health.data?.status[d.id],
        work: work.get(d.id),
      }))
      .sort((a, b) => (b.graph?.numNodes ?? -1) - (a.graph?.numNodes ?? -1) || a.name.localeCompare(b.name));
  }, [datasets, health.data, usage.data]);

  const largest = Math.max(...rows.map((r) => r.graph?.numNodes ?? 0), 1);
  const totalNodes = rows.reduce((sum, r) => sum + (r.graph?.numNodes ?? 0), 0);
  const totalEdges = rows.reduce((sum, r) => sum + (r.graph?.numEdges ?? 0), 0);
  const searchable = rows.filter((r) => r.status?.searchable).length;
  const shown = expanded ? rows : rows.slice(0, COLLAPSED_ROWS);

  return (
    <AsciiFrame label="Memory by dataset" meta="Activity over 24 hours" minHeight={260}>
      {rows.length === 0 && (datasetsLoading || datasetsUnavailable) ? (
        <div style={{ flex: 1, display: "grid", placeItems: "center", fontSize: 13, color: datasetsUnavailable ? T.amber : T.muted }}>
          {datasetsUnavailable ? "The dataset list didn\u2019t load. Retrying in the background." : "Loading datasets"}
        </div>
      ) : rows.length === 0 ? (
        <div style={{ flex: 1, display: "grid", placeItems: "center", textAlign: "center", fontSize: 13, color: T.muted, padding: 20 }}>
          <p style={{ margin: 0, maxWidth: 320 }}>
            No datasets yet. Connect an agent, or add files on{" "}
            <Link href="/datasets" style={{ color: T.lavender, textDecoration: "none" }}>
              Datasets
            </Link>
            .
          </p>
        </div>
      ) : (
        <div style={{ display: "flex", flexDirection: "column", gap: 2, minWidth: 0 }}>
          {health.isError && (
            <p role="alert" style={{ margin: "0 0 8px", fontSize: 12, color: T.amber }}>
              Graph sizes didn’t load. Showing names and activity only.
            </p>
          )}
          <ul style={{ listStyle: "none", margin: 0, padding: 0, display: "flex", flexDirection: "column" }}>
            {shown.map((row) => {
              const word = stateWord(row.status);
              const nodes = row.graph?.numNodes ?? 0;
              // Log scale: one dataset is often a hundred times another.
              const size = nodes > 0 ? Math.log10(nodes + 1) / Math.log10(largest + 1) : 0;
              const failed = row.work?.failed ?? 0;
              return (
                <li key={row.id} style={{ borderTop: `1px solid ${T.frame}`, padding: "9px 0" }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 10, minWidth: 0 }}>
                    <Constellation id={row.id} nodes={row.graph?.numNodes ?? null} edges={row.graph?.numEdges ?? null} color={row.status?.state === "ready" ? T.lavender : word.color} />
                    <div style={{ flex: 1, minWidth: 0, display: "flex", flexDirection: "column", gap: 4 }}>
                      <div style={{ display: "flex", alignItems: "baseline", justifyContent: "space-between", gap: 10, minWidth: 0 }}>
                        <Link
                          href={`/datasets/${encodeURIComponent(row.id)}`}
                          style={{ fontSize: 13, fontWeight: 500, color: T.text, textDecoration: "none", overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}
                        >
                          {row.name}
                        </Link>
                        <span title={row.status?.message} style={{ fontSize: 11, color: word.color, whiteSpace: "nowrap" }}>
                          {word.word}
                        </span>
                      </div>
                      <div aria-hidden style={{ height: 3, background: T.chromeAlt }}>
                        <div style={{ height: "100%", width: `${size * 100}%`, background: row.status?.state === "ready" ? T.lavender : word.color, opacity: 0.6 }} />
                      </div>
                      <div style={{ ...TABULAR, display: "flex", flexWrap: "wrap", columnGap: 14, rowGap: 2, fontSize: 12, color: T.muted }}>
                        {row.graph ? (
                          <>
                            <span>{`${formatCount(row.graph.numNodes)} nodes`}</span>
                            <span>{`${formatCount(row.graph.numEdges)} edges`}</span>
                          </>
                        ) : (
                          <span>{health.isLoading ? "Measuring graph" : "No graph yet"}</span>
                        )}
                        {row.work && row.work.calls > 0 ? (
                          <span style={{ color: T.faint }}>{`${formatCount(row.work.calls)} ops`}</span>
                        ) : null}
                        {failed > 0 && (
                          <span style={{ color: T.red }} title={row.work?.last_error ?? undefined}>
                            {`${formatCount(failed)} failed${row.work?.last_error ? `, last ${row.work.last_error}` : ""}`}
                          </span>
                        )}
                      </div>
                      {row.status?.error_message && (
                        <p style={{ margin: 0, fontSize: 12, color: T.red, overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }} title={row.status.error_message}>
                          {row.status.error_message}
                        </p>
                      )}
                    </div>
                  </div>
                </li>
              );
            })}
          </ul>
          {rows.length > COLLAPSED_ROWS && (
            <button
              type="button"
              onClick={() => setExpanded((v) => !v)}
              style={{ alignSelf: "flex-start", background: "none", border: "none", padding: "6px 0 0", fontSize: 12, color: T.lavender, cursor: "pointer" }}
            >
              {expanded ? "Show fewer" : `Show all ${rows.length} datasets`}
            </button>
          )}
          <p style={{ ...TABULAR, margin: "10px 0 0", fontSize: 11, color: T.faint }}>
            {`${formatCount(totalNodes)} nodes and ${formatCount(totalEdges)} edges across ${rows.length} datasets. ${searchable === rows.length ? "All" : formatCount(searchable)} searchable now.`}
          </p>
        </div>
      )}
    </AsciiFrame>
  );
}
