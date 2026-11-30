"use client";

// The Overview's memory map on a self-hosted server: datasets on the left,
// this Cognee server in the middle, the agents that use it on the right.
// Wires are as thick as the last day's traffic over them, and a dot runs
// along one only when a new operation lands on it.

import Link from "next/link";
import React, { useLayoutEffect, useMemo, useRef, useState } from "react";
import {
  agentByType,
  formatCount,
  formatSeconds,
  parseUtc,
  TABULAR,
  useDatasetHealth,
  useLocalUsage,
  useServerHealth,
} from "./usage";
import type { MemoryStatus } from "./usage";
import { FONT, T, timeAgo, useFilter } from "./upstream";
import type { FlowAgent, MemoryFlowDiagram, NodeStatus } from "./upstream";

type Props = React.ComponentProps<typeof MemoryFlowDiagram>;

/** Below this width the three columns stack and the wires are left out. */
const STACK_BELOW_PX = 760;
/**
 * The side columns are as wide as their rows and the three stay together in
 * the middle; on a wide screen the gaps the wires cross grow instead, so
 * datasets and agents are never left at the far edges.
 */
const COLUMNS = "minmax(0, max-content) minmax(220px, 260px) minmax(0, max-content)";
/** Percentages are of the map's own width, so the sidebar doesn't count. */
const WIRE_GAP = "clamp(40px, calc(16% - 80px), 260px)";
const MAX_DATASETS = 6;
const PULSE_MS = 1400;

export interface MapDataset {
  id: string;
  name: string;
  nodes: number | null;
  edges: number | null;
  state: string;
  calls: number;
  lastAt: string | null;
}

export interface MapAgent {
  key: string;
  name: string;
  logo: string | null;
  status: NodeStatus | "used";
  calls: number;
  lastAt: string | null;
  flow: FlowAgent | null;
}

/** Agents that have ever connected, or did work in the window, busiest first. */
export function mapAgents(flowAgents: FlowAgent[], used: { type: string; calls: number; last_at: string | null }[]): MapAgent[] {
  const byName = new Map<string, MapAgent>();
  for (const flow of flowAgents) {
    if (flow.status === "disconnected" || flow.status === "unknown") continue;
    byName.set(flow.name, { key: flow.name, name: flow.name, logo: flow.logo, status: flow.status, calls: 0, lastAt: null, flow });
  }
  for (const usage of used) {
    const def = agentByType(usage.type);
    const known = byName.get(def.name);
    if (known) {
      known.calls += usage.calls;
      known.lastAt = usage.last_at;
    } else if (usage.calls > 0) {
      byName.set(def.name, { key: def.name, name: def.name, logo: def.logo, status: "used", calls: usage.calls, lastAt: usage.last_at, flow: null });
    }
  }
  const rank = (a: MapAgent) => (a.status === "live" ? 0 : 1);
  return [...byName.values()].sort((a, b) => rank(a) - rank(b) || b.calls - a.calls || a.name.localeCompare(b.name));
}

const STATE_WORDS: Record<string, { word: string; color: string }> = {
  // The normal state stays quiet so that only a dataset needing attention stands out.
  ready: { word: "Searchable", color: T.faint },
  indexed: { word: "Chunks only", color: T.amber },
  indexing: { word: "Indexing", color: T.amber },
  extracting: { word: "Building graph", color: T.amber },
  staged: { word: "Queued", color: T.slate },
  indexing_failed: { word: "Indexing failed", color: T.red },
  extraction_failed: { word: "Graph failed", color: T.red },
  empty: { word: "Empty", color: T.faint },
};

export function stateWord(status: MemoryStatus | undefined): { word: string; color: string } {
  if (!status) return { word: "Checking", color: T.faint };
  return STATE_WORDS[status.state] ?? { word: status.state, color: T.muted };
}

// ── Constellation glyph ──

function seeded(id: string): () => number {
  let h = 2166136261;
  for (let i = 0; i < id.length; i++) h = Math.imul(h ^ id.charCodeAt(i), 16777619);
  return () => {
    h = Math.imul(h ^ (h >>> 15), 2246822507);
    h = Math.imul(h ^ (h >>> 13), 3266489909);
    return ((h ^= h >>> 16) >>> 0) / 4294967296;
  };
}

/**
 * A dataset's graph drawn small: one star per doubling of its node count and
 * each star tied to its nearest neighbours, more of them the denser the
 * graph. The same dataset always draws the same shape.
 */
export function Constellation({ id, nodes, edges, color }: { id: string; nodes: number | null; edges: number | null; color: string }) {
  const { points, links } = useMemo(() => {
    const random = seeded(id);
    const count = nodes ? Math.max(2, Math.min(15, Math.round(Math.log2(nodes + 1) * 1.15))) : 0;
    const pts = Array.from({ length: count }, () => [4 + random() * 40, 4 + random() * 20] as const);
    const density = nodes && edges ? edges / nodes : 0;
    const k = Math.max(1, Math.min(3, Math.round(density / 2)));
    const seen = new Set<string>();
    const lines: [number, number][] = [];
    pts.forEach((p, i) => {
      pts
        .map((q, j) => [j, (p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2] as const)
        .filter(([j]) => j !== i)
        .sort((a, b) => a[1] - b[1])
        .slice(0, k)
        .forEach(([j]) => {
          const key = i < j ? `${i}-${j}` : `${j}-${i}`;
          if (!seen.has(key)) {
            seen.add(key);
            lines.push([i, j]);
          }
        });
    });
    return { points: pts, links: lines };
  }, [id, nodes, edges]);

  return (
    <svg width={48} height={28} viewBox="0 0 48 28" aria-hidden style={{ flexShrink: 0, overflow: "visible" }}>
      {links.map(([i, j]) => (
        <line key={`${i}-${j}`} x1={points[i][0]} y1={points[i][1]} x2={points[j][0]} y2={points[j][1]} stroke={color} strokeOpacity={0.35} strokeWidth={0.75} />
      ))}
      {points.map(([x, y], i) => (
        <circle key={i} cx={x} cy={y} r={i === 0 ? 1.9 : 1.3} fill={color} fillOpacity={i === 0 ? 1 : 0.8} />
      ))}
      {points.length === 0 && <circle cx={24} cy={14} r={1.5} fill={color} fillOpacity={0.5} />}
    </svg>
  );
}

// ── Wires ──

interface Wire {
  id: string;
  d: string;
  width: number;
  color: string;
  opacity: number;
  dashed: boolean;
  /** The dot runs from the core outward (true) or toward it. */
  outward: boolean;
}

function wireWidth(calls: number): number {
  return calls > 0 ? Math.min(4.5, 1.25 + Math.log10(1 + calls) * 1.4) : 1;
}

function curve(x1: number, y1: number, x2: number, y2: number): string {
  const mid = (x1 + x2) / 2;
  return `M ${x1} ${y1} C ${mid} ${y1}, ${mid} ${y2}, ${x2} ${y2}`;
}

function usePrefersReducedMotion(): boolean {
  const [reduced, setReduced] = useState(false);
  useLayoutEffect(() => {
    if (typeof window === "undefined" || !window.matchMedia) return;
    const query = window.matchMedia("(prefers-reduced-motion: reduce)");
    setReduced(query.matches);
    const update = () => setReduced(query.matches);
    query.addEventListener?.("change", update);
    return () => query.removeEventListener?.("change", update);
  }, []);
  return reduced;
}

/**
 * Wire ids whose node recorded a newer operation since the last poll. The
 * first answer only sets the baseline, so opening the page sends no dots.
 */
function useArrivals(lastSeen: Record<string, string | null>): Record<string, number> {
  const previous = useRef<Record<string, number> | null>(null);
  const [pulses, setPulses] = useState<Record<string, number>>({});
  const signature = JSON.stringify(lastSeen);
  useLayoutEffect(() => {
    const current = Object.fromEntries(Object.entries(lastSeen).map(([k, v]) => [k, parseUtc(v)]));
    if (previous.current) {
      const arrived = Object.keys(current).filter((k) => current[k] > (previous.current![k] ?? Number.NEGATIVE_INFINITY));
      if (arrived.length) setPulses((p) => ({ ...p, ...Object.fromEntries(arrived.map((k) => [k, (p[k] ?? 0) + 1])) }));
    }
    previous.current = current;
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [signature]);
  return pulses;
}

// ── Map ──

export function MemoryMap({ agents: flowAgents, healthy, onCoreClick, onNodeNavigate }: Props): React.ReactElement {
  const { datasets: datasetList, loading: datasetsLoading, datasetsUnavailable } = useFilter();
  const health = useDatasetHealth();
  const usage = useLocalUsage("24h");
  const server = useServerHealth();
  const reducedMotion = usePrefersReducedMotion();

  const usageByDataset = useMemo(
    () => new Map((usage.data?.datasets ?? []).map((d) => [d.dataset_id, d])),
    [usage.data],
  );

  const datasets: MapDataset[] = useMemo(() => {
    const rows = datasetList.map((d) => {
      const graph = health.data?.graph[d.id];
      const used = usageByDataset.get(d.id);
      return {
        id: d.id,
        name: d.name,
        nodes: graph ? graph.numNodes : null,
        edges: graph ? graph.numEdges : null,
        state: health.data?.status[d.id]?.state ?? "unknown",
        calls: used?.calls ?? 0,
        lastAt: used?.last_at ?? null,
      };
    });
    return rows.sort((a, b) => (b.nodes ?? -1) - (a.nodes ?? -1) || a.name.localeCompare(b.name));
  }, [datasetList, health.data, usageByDataset]);
  const shownDatasets = datasets.slice(0, MAX_DATASETS);

  const agents = useMemo(() => mapAgents(flowAgents, usage.data?.agents ?? []), [flowAgents, usage.data]);

  const recall = usage.data?.operations.find((o) => o.name === "recall");
  const totalCalls = usage.data?.totals.calls ?? null;
  const failedCalls = usage.data?.totals.failed ?? 0;

  // ── Geometry ──
  const container = useRef<HTMLDivElement>(null);
  const core = useRef<HTMLDivElement>(null);
  const anchors = useRef(new Map<string, HTMLElement>());
  const [width, setWidth] = useState(0);
  const [geometry, setGeometry] = useState<{ w: number; h: number; wires: Wire[] }>({ w: 0, h: 0, wires: [] });
  const stacked = width > 0 && width < STACK_BELOW_PX;

  const layoutKey = `${shownDatasets.map((d) => `${d.id}:${d.calls}:${d.state}`).join("|")}#${agents.map((a) => `${a.key}:${a.calls}:${a.status}`).join("|")}`;

  useLayoutEffect(() => {
    const box = container.current;
    if (!box) return;
    const measure = () => {
      const outer = box.getBoundingClientRect();
      setWidth(outer.width);
      const coreBox = core.current?.getBoundingClientRect();
      if (!coreBox || outer.width < STACK_BELOW_PX) {
        setGeometry({ w: outer.width, h: outer.height, wires: [] });
        return;
      }
      const cy = coreBox.top - outer.top + coreBox.height / 2;
      const left = coreBox.left - outer.left;
      const right = coreBox.right - outer.left;
      const fan = (i: number, n: number) => cy + (i - (n - 1) / 2) * Math.min(10, 80 / Math.max(1, n));
      const wires: Wire[] = [];
      // Rows are as wide as their content, so a wire starts where its
      // dataset's text ends and ends at its agent's logo, however wide the
      // columns are.
      shownDatasets.forEach((d, i) => {
        const el = anchors.current.get(`dataset:${d.id}`);
        if (!el) return;
        const r = el.getBoundingClientRect();
        const failed = d.state.endsWith("failed");
        wires.push({
          id: `dataset:${d.id}`,
          d: curve(r.right - outer.left + 4, r.top - outer.top + r.height / 2, left, fan(i, shownDatasets.length)),
          width: wireWidth(d.calls),
          color: failed ? T.red : T.lavender,
          opacity: d.calls > 0 ? 0.75 : 0.28,
          dashed: d.calls === 0,
          outward: true,
        });
      });
      agents.forEach((a, i) => {
        const el = anchors.current.get(`agent:${a.key}`);
        if (!el) return;
        const r = el.getBoundingClientRect();
        wires.push({
          id: `agent:${a.key}`,
          d: curve(r.left - outer.left - 4, r.top - outer.top + r.height / 2, right, fan(i, agents.length)),
          width: wireWidth(a.calls),
          color: a.status === "live" ? T.green : T.lavender,
          opacity: a.calls > 0 || a.status === "live" ? 0.75 : 0.28,
          dashed: a.calls === 0 && a.status !== "live",
          outward: false,
        });
      });
      setGeometry({ w: outer.width, h: outer.height, wires });
    };
    measure();
    // The rows too: a row widens without the map resizing when a count
    // arrives or a web font loads, and its wire has to follow its edge.
    const observer = typeof ResizeObserver !== "undefined" ? new ResizeObserver(measure) : null;
    observer?.observe(box);
    if (core.current) observer?.observe(core.current);
    anchors.current.forEach((el) => observer?.observe(el));
    return () => observer?.disconnect();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [layoutKey]);

  const lastSeen = useMemo(
    () => ({
      ...Object.fromEntries(shownDatasets.map((d) => [`dataset:${d.id}`, d.lastAt])),
      ...Object.fromEntries(agents.map((a) => [`agent:${a.key}`, a.lastAt])),
    }),
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [layoutKey, usage.dataUpdatedAt],
  );
  const pulses = useArrivals(lastSeen);

  const anchor = (key: string) => (el: HTMLElement | null) => {
    if (el) anchors.current.set(key, el);
    else anchors.current.delete(key);
  };

  // Unknown until the first probe answers, so a slow first load never reads as an outage.
  const serverState: "up" | "down" | "checking" =
    healthy || server.data?.health === "healthy" ? "up" : server.isError || server.data ? "down" : "checking";
  const serverUp = serverState !== "down";
  const serverColor = serverState === "up" ? T.green : serverState === "down" ? T.red : T.faint;

  return (
    <div
      ref={container}
      style={{
        ...FONT,
        position: "relative",
        display: "grid",
        gridTemplateColumns: stacked ? "1fr" : COLUMNS,
        justifyContent: "center",
        columnGap: stacked ? 72 : WIRE_GAP,
        rowGap: 28,
        alignItems: "start",
        padding: stacked ? "4px 0" : "8px 4px",
        minHeight: stacked ? undefined : 260,
      }}
    >
      {!stacked && (
        <svg
          aria-hidden
          width={geometry.w}
          height={geometry.h}
          style={{ position: "absolute", inset: 0, pointerEvents: "none", overflow: "visible" }}
        >
          {geometry.wires.map((wire) => (
            <g key={wire.id}>
              <path
                d={wire.d}
                fill="none"
                stroke={wire.color}
                strokeOpacity={wire.opacity}
                strokeWidth={wire.width}
                strokeDasharray={wire.dashed ? "3 5" : undefined}
                strokeLinecap="round"
              />
              {!reducedMotion && pulses[wire.id] ? (
                <circle key={pulses[wire.id]} r={3.2} fill={wire.color} opacity={0}>
                  <animateMotion
                    dur={`${PULSE_MS}ms`}
                    fill="freeze"
                    path={wire.d}
                    keyPoints={wire.outward ? "1;0" : "0;1"}
                    keyTimes="0;1"
                    calcMode="linear"
                  />
                  <animate attributeName="opacity" values="0;1;1;0" keyTimes="0;0.1;0.8;1" dur={`${PULSE_MS}ms`} fill="freeze" />
                </circle>
              ) : null}
            </g>
          ))}
        </svg>
      )}

      {/* Datasets */}
      <section aria-label="Datasets" style={{ position: "relative", display: "flex", flexDirection: "column", gap: 6, minWidth: 0 }}>
        <ColumnHeading>Datasets</ColumnHeading>
        {datasets.length === 0 && (
          <p style={{ margin: 0, fontSize: 13, color: T.muted }}>
            {datasetsLoading
              ? "Loading datasets"
              : datasetsUnavailable
                ? "The dataset list didn\u2019t load. Retrying in the background."
                : "No datasets yet. An agent\u2019s first remember creates one."}
          </p>
        )}
        {shownDatasets.map((d) => {
          const word = stateWord(health.data?.status[d.id]);
          return (
            <Link
              key={d.id}
              href={`/datasets/${encodeURIComponent(d.id)}`}
              ref={anchor(`dataset:${d.id}`)}
              title={`${d.name}: ${word.word}`}
              className="local-overview-node"
              style={{ display: "flex", alignItems: "center", gap: 10, padding: "6px 8px", margin: "0 -8px", color: T.text, textDecoration: "none", minWidth: 0, alignSelf: "flex-start", maxWidth: "calc(100% + 16px)" }}
            >
              <Constellation id={d.id} nodes={d.nodes} edges={d.edges} color={d.state === "ready" ? T.lavender : word.color} />
              <span style={{ display: "flex", flexDirection: "column", minWidth: 0, flex: "0 1 auto" }}>
                <span style={{ fontSize: 13, fontWeight: 500, overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}>{d.name}</span>
                <span style={{ ...TABULAR, fontSize: 12, color: T.muted, whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                  {d.nodes != null ? `${formatCount(d.nodes)} nodes` : health.isLoading ? "Measuring graph" : "No graph yet"}
                  {d.calls > 0 && <span style={{ color: T.faint }}>{`, ${formatCount(d.calls)} ops in 24h`}</span>}
                </span>
              </span>
              {d.state !== "ready" && d.state !== "unknown" && (
                <span style={{ fontSize: 11, color: word.color, whiteSpace: "nowrap" }}>{word.word}</span>
              )}
            </Link>
          );
        })}
        {datasets.length > MAX_DATASETS && (
          <Link href="/datasets" style={{ fontSize: 12, color: T.lavender, textDecoration: "none", paddingTop: 2 }}>
            {`${datasets.length - MAX_DATASETS} more datasets`}
          </Link>
        )}
      </section>

      {/* This server */}
      <div
        ref={core}
        style={{
          position: "relative",
          background: "#000",
          border: `1px solid ${serverUp ? "rgba(188,155,255,0.55)" : "rgba(240,128,138,0.6)"}`,
          boxShadow: serverUp ? "0 0 0 4px rgba(188,155,255,0.06), 0 0 48px rgba(188,155,255,0.10)" : "none",
          padding: "16px 18px 14px",
          display: "flex",
          flexDirection: "column",
          gap: 12,
          alignSelf: "center",
          order: stacked ? -1 : 0,
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/visuals/logos/cognee.svg" alt="" width={22} height={22} style={{ opacity: 0.95 }} />
          <div style={{ display: "flex", flexDirection: "column", lineHeight: 1.2 }}>
            <span style={{ fontSize: 14, fontWeight: 600, color: T.text }}>Cognee memory</span>
            <span style={{ fontSize: 12, color: serverColor, display: "flex", alignItems: "center", gap: 6 }}>
              <span aria-hidden style={{ width: 6, height: 6, borderRadius: "50%", background: serverColor }} />
              {serverState === "up" ? "Healthy" : serverState === "down" ? "Not answering" : "Checking"}
              {server.data?.version && <span style={{ color: T.faint }}>{`v${server.data.version}`}</span>}
            </span>
          </div>
        </div>
        <dl style={{ ...TABULAR, margin: 0, display: "grid", gridTemplateColumns: "auto 1fr", columnGap: 14, rowGap: 5, fontSize: 12 }}>
          <Stat term="Operations, 24h" value={totalCalls == null ? "…" : formatCount(totalCalls)} />
          {failedCalls > 0 && <Stat term="Failed, 24h" value={formatCount(failedCalls)} color={T.red} />}
          <Stat term="Recall median" value={recall ? formatSeconds(recall.median_s) : "–"} />
          {usage.data && <Stat term="LLM" value={usage.data.llm_model.split("/").pop() ?? usage.data.llm_model} />}
          {usage.data?.embedding_model && <Stat term="Embeddings" value={usage.data.embedding_model.split("/").pop() ?? ""} />}
        </dl>
        <button
          type="button"
          onClick={onCoreClick}
          className="local-overview-link"
          style={{ ...FONT, alignSelf: "flex-start", background: "none", border: "none", padding: 0, fontSize: 12, color: T.lavender, cursor: "pointer" }}
        >
          Explore the graph
        </button>
      </div>

      {/* Agents */}
      <section aria-label="Agents" style={{ position: "relative", display: "flex", flexDirection: "column", gap: 6, minWidth: 0 }}>
        <ColumnHeading>Agents</ColumnHeading>
        {agents.length === 0 &&
          (!usage.data || flowAgents.some((a) => a.status === "unknown") ? (
            <p style={{ margin: 0, fontSize: 13, color: T.muted }}>Checking agents</p>
          ) : (
            <p style={{ margin: 0, fontSize: 13, color: T.muted }}>
              No agent has connected yet.{" "}
              <Link href="/integrations" style={{ color: T.lavender, textDecoration: "none" }}>
                Set one up
              </Link>
            </p>
          ))}
        {agents.map((a) => {
          const counted = !!usage.data;
          const dot = a.status === "live" ? T.green : a.calls > 0 ? T.lavender : T.faint;
          const state = a.status === "live" ? "Live" : a.calls > 0 ? "Active" : counted ? "Idle" : "";
          const body = (
            <>
              <span style={{ width: 22, height: 22, display: "grid", placeItems: "center", background: a.logo ? "rgba(237,236,234,0.92)" : T.chrome, flexShrink: 0 }}>
                {a.logo ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img src={`/visuals/logos/${a.logo}.svg`} alt="" width={14} height={14} />
                ) : (
                  <span aria-hidden style={{ fontSize: 11, color: T.muted }}>{a.name.charAt(0)}</span>
                )}
              </span>
              <span style={{ display: "flex", flexDirection: "column", minWidth: 0, flex: "0 1 auto", textAlign: "left" }}>
                <span style={{ fontSize: 13, fontWeight: 500, color: T.text, overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}>{a.name}</span>
                <span style={{ ...TABULAR, fontSize: 12, color: T.muted, whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                  {a.calls > 0 ? `${formatCount(a.calls)} ops in 24h` : counted ? "No ops in 24h" : "Counting activity"}
                  {a.lastAt && <span style={{ color: T.faint }}>{`, last ${timeAgo(new Date(parseUtc(a.lastAt)).toISOString())}`}</span>}
                </span>
              </span>
              <span style={{ display: "flex", flexShrink: 0, alignItems: "center", gap: 6, marginLeft: 4, fontSize: 11, color: dot === T.faint ? T.faint : T.muted, whiteSpace: "nowrap" }}>
                {state && <span aria-hidden style={{ width: 6, height: 6, borderRadius: "50%", background: dot }} />}
                {state}
              </span>
            </>
          );
          // As wide as its content, so the status sits by the name and not at the far edge.
          const rowStyle: React.CSSProperties = { ...FONT, display: "flex", alignItems: "center", gap: 10, padding: "6px 8px", margin: "0 -8px", minWidth: 0, background: "none", border: "none", alignSelf: "flex-start", maxWidth: "calc(100% + 16px)" };
          return a.flow && onNodeNavigate ? (
            <button
              key={a.key}
              type="button"
              ref={anchor(`agent:${a.key}`)}
              onClick={() => onNodeNavigate(a.flow!)}
              title={`Open ${a.name} setup`}
              className="local-overview-node"
              style={{ ...rowStyle, cursor: "pointer" }}
            >
              {body}
            </button>
          ) : (
            <div key={a.key} ref={anchor(`agent:${a.key}`)} style={rowStyle}>
              {body}
            </div>
          );
        })}
      </section>
      <style>{`
        .local-overview-node:hover, .local-overview-node:focus-visible { background: rgba(255,255,255,0.04) !important; }
        .local-overview-node:focus-visible, .local-overview-link:focus-visible { outline: 1px solid ${T.lavender}; outline-offset: 2px; }
      `}</style>
    </div>
  );
}

function ColumnHeading({ children }: { children: React.ReactNode }) {
  return <h3 style={{ margin: "0 0 4px", fontSize: 12, fontWeight: 500, color: T.faint }}>{children}</h3>;
}

function Stat({ term, value, color }: { term: string; value: string; color?: string }) {
  return (
    <>
      <dt style={{ color: T.muted }}>{term}</dt>
      <dd style={{ margin: 0, color: color ?? T.text, textAlign: "right", overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}>{value}</dd>
    </>
  );
}
