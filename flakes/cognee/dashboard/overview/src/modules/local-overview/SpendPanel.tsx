"use client";

// LLM spend on a self-hosted server. Cognee Cloud's panel weighs a credit
// balance against an estimated "without Cognee" baseline; a server that calls
// its own model provider has no balance, and its real cost is the tokens its
// own operations send. So this panel totals those, priced at the configured
// model's list rate, and shows which kind of work they went to.

import React, { useState } from "react";
import {
  formatCount,
  formatTokens,
  formatUsd,
  kindDef,
  parseUtc,
  stackSeries,
  TABULAR,
  totalsByKind,
  useLocalUsage,
  WORK_KINDS,
} from "./usage";
import type { Usage, WorkKind } from "./usage";
import { AsciiFrame, FONT, RangeToggle, T } from "./upstream";
import type { CostPanel } from "./upstream";

type Props = React.ComponentProps<typeof CostPanel>;

const CHART_HEIGHT = 112;
/** Bottom to top: the background work that dominates spend sits on the baseline. */
const STACK_ORDER: WorkKind[] = ["improve", "remember", "recall", "forget", "other"];
const RANGE_WORDS: Record<string, string> = { "24h": "last 24 hours", "7d": "last 7 days", "30d": "last 30 days", all: "all time" };

/** An axis tick: the hour for hourly bars, the date otherwise. */
function tickLabel(iso: string, bucketSeconds: number): string {
  const date = new Date(parseUtc(iso));
  return bucketSeconds <= 3600
    ? date.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })
    : date.toLocaleDateString([], { month: "short", day: "numeric" });
}

function barLabel(iso: string, bucketSeconds: number): string {
  const date = new Date(parseUtc(iso));
  if (bucketSeconds < 86_400) {
    const time = date.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" });
    return bucketSeconds <= 3600 ? time : `${date.toLocaleDateString([], { month: "short", day: "numeric" })}, ${time}`;
  }
  return date.toLocaleDateString([], { month: "short", day: "numeric" });
}

export function SpendPanel({ range, onRangeChange }: Props): React.ReactElement {
  const usage = useLocalUsage(range);
  return (
    <AsciiFrame label="LLM spend" meta={<RangeToggle value={range} onChange={onRangeChange} />} minHeight={260}>
      {usage.data ? (
        <SpendBody usage={usage.data} />
      ) : usage.isError ? (
        <Notice tone="error">
          Usage totals didn’t load: {usage.error instanceof Error ? usage.error.message : "unknown error"}. Retrying every 30 seconds.
        </Notice>
      ) : (
        <Notice>Loading usage totals</Notice>
      )}
    </AsciiFrame>
  );
}

function Notice({ children, tone }: { children: React.ReactNode; tone?: "error" }) {
  return (
    <div style={{ flex: 1, display: "grid", placeItems: "center", textAlign: "center", padding: 20, fontSize: 13, color: tone === "error" ? T.red : T.muted }}>
      <p style={{ margin: 0, maxWidth: 360 }}>{children}</p>
    </div>
  );
}

export function SpendBody({ usage }: { usage: Usage }): React.ReactElement {
  const priced = usage.rates !== null;
  const kinds = totalsByKind(usage.operations);
  const bars = stackSeries(usage.series, priced);
  const tokens = usage.totals.tokens_in + usage.totals.tokens_out;
  const model = usage.llm_model.split("/").pop() ?? usage.llm_model;
  const words = RANGE_WORDS[usage.range];

  if (usage.totals.calls === 0) {
    return <Notice>{`No operations in the ${words}.`}</Notice>;
  }

  const shareBase = priced ? usage.totals.cost_usd : tokens;
  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 14, minWidth: 0 }}>
      <div style={{ display: "flex", alignItems: "baseline", gap: 14, flexWrap: "wrap" }}>
        <span style={{ ...TABULAR, fontSize: 30, fontWeight: 400, letterSpacing: "-0.02em", color: T.text }}>
          {priced ? formatUsd(usage.totals.cost_usd) : formatTokens(tokens)}
        </span>
        <span style={{ ...TABULAR, fontSize: 13, color: T.muted }}>
          {priced ? `${formatTokens(tokens)} tokens` : "tokens"}
          {` over ${formatCount(usage.totals.calls)} operations, ${words}`}
        </span>
      </div>

      <SpendChart bars={bars} bucketSeconds={usage.bucket_seconds} priced={priced} />

      <ul style={{ listStyle: "none", margin: 0, padding: 0, display: "flex", flexDirection: "column", gap: 7 }}>
        {kinds.map((k) => {
          const def = kindDef(k.kind);
          const value = priced ? k.cost_usd : k.tokens;
          const share = shareBase > 0 ? value / shareBase : 0;
          return (
            <li
              key={k.kind}
              title={def.detail}
              style={{ ...TABULAR, display: "grid", gridTemplateColumns: "minmax(78px, auto) minmax(40px, 1fr) 64px 56px", alignItems: "center", columnGap: 12, fontSize: 12 }}
            >
              <span style={{ display: "flex", alignItems: "center", gap: 8, color: T.text }}>
                <span aria-hidden style={{ width: 8, height: 8, background: def.color, flexShrink: 0 }} />
                {def.label}
              </span>
              <span aria-hidden style={{ height: 4, background: T.chromeAlt, position: "relative" }}>
                <span style={{ position: "absolute", inset: 0, width: `${Math.max(share * 100, value > 0 ? 1 : 0)}%`, background: def.color, opacity: 0.7 }} />
              </span>
              <span style={{ textAlign: "right", color: T.text }}>{priced ? formatUsd(k.cost_usd) : formatTokens(k.tokens)}</span>
              <span style={{ textAlign: "right", color: T.muted }}>{share >= 0.995 ? "100%" : `${(share * 100).toFixed(share < 0.1 ? 1 : 0)}%`}</span>
            </li>
          );
        })}
      </ul>

      <p style={{ margin: 0, fontSize: 11, lineHeight: 1.5, color: T.faint }}>
        {priced
          ? `Estimated from recorded tokens at ${model} list rates ($${usage.rates!.input_per_m.toFixed(2)} in, $${usage.rates!.output_per_m.toFixed(2)} out per million).`
          : `Cognee's price table has no rate for ${model}, so spend is shown in tokens.`}
        {usage.totals.failed > 0 && ` ${formatCount(usage.totals.failed)} of these operations failed; their tokens still count.`}
      </p>
    </div>
  );
}

function SpendChart({ bars, bucketSeconds, priced }: { bars: ReturnType<typeof stackSeries>; bucketSeconds: number; priced: boolean }) {
  const [hover, setHover] = useState<number | null>(null);
  const max = Math.max(...bars.map((b) => b.total), 0);
  const n = Math.max(bars.length, 1);
  const slot = 100 / n;
  const gap = n > 40 ? 0.15 : 0.6;
  const format = priced ? formatUsd : formatTokens;
  const busiest = bars.reduce((best, b, i) => (b.total > (bars[best]?.total ?? -1) ? i : best), 0);
  const ticks = bars.length > 2 ? [0, Math.floor((bars.length - 1) / 2), bars.length - 1] : bars.map((_, i) => i);
  const shown = hover ?? null;

  return (
    <div style={{ position: "relative" }} onMouseLeave={() => setHover(null)}>
      <div style={{ ...TABULAR, display: "flex", justifyContent: "space-between", fontSize: 11, color: T.faint, marginBottom: 4 }}>
        <span>{max > 0 ? `${format(max)} peak` : ""}</span>
        <span>{max > 0 && `Busiest ${barLabel(bars[busiest].t, bucketSeconds)}`}</span>
      </div>
      <svg
        role="img"
        aria-label={`Spend per ${bucketSeconds <= 3600 ? "hour" : bucketSeconds < 86_400 ? "six hours" : "day"}, peaking at ${format(max)}`}
        width="100%"
        height={CHART_HEIGHT}
        viewBox={`0 0 100 ${CHART_HEIGHT}`}
        preserveAspectRatio="none"
        style={{ display: "block", overflow: "visible" }}
      >
        <line x1={0} x2={100} y1={CHART_HEIGHT - 0.5} y2={CHART_HEIGHT - 0.5} stroke={T.frame} vectorEffect="non-scaling-stroke" />
        {bars.map((bar, i) => {
          let y = CHART_HEIGHT;
          const x = i * slot + gap / 2;
          const w = Math.max(slot - gap, 0.2);
          return (
            <g key={bar.t} onMouseEnter={() => setHover(i)} opacity={shown === null || shown === i ? 1 : 0.45}>
              <rect x={i * slot} y={0} width={slot} height={CHART_HEIGHT} fill="transparent" />
              {STACK_ORDER.map((kind) => {
                const value = bar.values[kind];
                if (!value || max === 0) return null;
                const h = Math.max((value / max) * (CHART_HEIGHT - 4), 0.75);
                y -= h;
                return <rect key={kind} x={x} y={y} width={w} height={h} fill={kindDef(kind).color} />;
              })}
            </g>
          );
        })}
      </svg>
      <div style={{ ...TABULAR, position: "relative", height: 16, marginTop: 4, fontSize: 11, color: T.faint }}>
        {ticks.map((i) => (
          <span
            key={i}
            style={{
              position: "absolute",
              // The end ticks sit flush with the chart's edges; the rest centre on their bar.
              ...(i === 0
                ? { left: 0 }
                : i === bars.length - 1
                  ? { right: 0 }
                  : { left: `${(i + 0.5) * slot}%`, transform: "translateX(-50%)" }),
              whiteSpace: "nowrap",
            }}
          >
            {tickLabel(bars[i].t, bucketSeconds)}
          </span>
        ))}
      </div>
      {shown !== null && bars[shown] && (
        <div
          role="status"
          style={{
            ...FONT,
            ...TABULAR,
            position: "absolute",
            top: 18,
            // Beside the bar, never over it.
            ...((shown + 0.5) * slot < 55
              ? { left: `calc(${(shown + 1) * slot}% + 8px)` }
              : { right: `calc(${100 - shown * slot}% + 8px)` }),
            background: "#0d0d10",
            border: `1px solid ${T.frameStrong}`,
            padding: "8px 10px",
            fontSize: 12,
            color: T.text,
            pointerEvents: "none",
            minWidth: 150,
            zIndex: 2,
          }}
        >
          <div style={{ color: T.muted, marginBottom: 4 }}>{barLabel(bars[shown].t, bucketSeconds)}</div>
          {WORK_KINDS.filter((k) => bars[shown].values[k.kind] > 0).map((k) => (
            <div key={k.kind} style={{ display: "flex", justifyContent: "space-between", gap: 12 }}>
              <span style={{ display: "flex", alignItems: "center", gap: 6 }}>
                <span aria-hidden style={{ width: 6, height: 6, background: k.color }} />
                {k.label}
              </span>
              <span>{format(bars[shown].values[k.kind])}</span>
            </div>
          ))}
          <div style={{ color: T.muted, marginTop: 4 }}>{bars[shown].calls === 0 ? "No operations" : `${formatCount(bars[shown].calls)} operations`}</div>
        </div>
      )}
    </div>
  );
}
