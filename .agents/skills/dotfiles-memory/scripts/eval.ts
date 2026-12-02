#!/usr/bin/env -S bun --use-system-ca
// eval.ts [--dataset ID] [--questions FILE] [--sets note,two] [--out FILE] [RUN ...]
// Score the fixed question set against a store, read only (bun port of the coordinator's store-eval.py).
// A question passes when every expected entry appears in the response: a note id (n- and 10 hex digits)
// matched as its own `id:` line, else a literal phrase. RUN is NAME[@SET+SET]-K with NAME one of
//   chunks (CHUNKS), lexical (CHUNKS_LEXICAL), hybrid (chunk lane only), hybrid-full (server default lanes),
//   deep (HYBRID_COMPLETION_DECOMPOSITION, chunk lane only); @SET restricts to those node sets (OR),
//   as the plugin's COGNEE_RECALL_PROJECT_NODE_SET does.
// Writes memory/results/<date>-<store>.json unless --out is given.
import { readFileSync, writeFileSync } from "node:fs";
import { api, NOTES_STORE, NOTES_NODE_SET, repoRoot } from "./lib.ts";

const args = process.argv.slice(2);
const opt = (f: string) => { const i = args.indexOf(f); return i >= 0 ? args.splice(i, 2)[1] : undefined; };
const ds = opt("--dataset") ?? NOTES_STORE;
const root = repoRoot();
const qfile = opt("--questions") ?? `${root}/memory/questions.json`;
const sets = opt("--sets")?.split(",");
const out = opt("--out") ?? `${root}/memory/results/${new Date().toISOString().slice(0, 10)}-${ds.slice(0, 8)}.json`;
const runs = args.length ? args : [`chunks@${NOTES_NODE_SET}-6`, "chunks-6", "lexical-4", "hybrid-5", "deep-4"];
const TYPES: Record<string, string> = {
  chunks: "CHUNKS", lexical: "CHUNKS_LEXICAL", hybrid: "HYBRID_COMPLETION", "hybrid-full": "HYBRID_COMPLETION",
  deep: "HYBRID_COMPLETION_DECOMPOSITION",
};
type Q = { id: string; set: string; question: string; expect: string[] };
const questions: Q[] = JSON.parse(readFileSync(qfile, "utf8")).filter((q: Q) => !sets || sets.includes(q.set));

const strings = (v: unknown): string[] =>
  typeof v === "string" ? [v] : Array.isArray(v) ? v.flatMap(strings) : v && typeof v === "object" ? Object.values(v).flatMap(strings) : [];
const found = (x: string, txt: string) =>
  /^n-[0-9a-f]{10}$/.test(x) ? new RegExp(`^\\s*id:\\s*\`?${x}\`?\\s*$`, "m").test(txt) : txt.includes(x);

const results: Record<string, unknown> = {};
for (const run of runs) {
  const m = run.match(/^([a-z-]+)(?:@([\w+]+))?-(\d+)$/);
  if (!m || !(m[1] in TYPES)) { console.error(`bad run ${run}`); process.exit(2); }
  const [, name, nodes, kStr] = m, k = Number(kStr);
  const totals: Record<string, [number, number]> = {}, misses: string[] = [];
  let bytes = 0, secs = 0;
  for (const q of questions) {
    const onlyContext = !["chunks", "lexical"].includes(name);
    const body: Record<string, unknown> = {
      query: q.question, dataset_ids: [ds], top_k: k, record_context_usage: false, scope: ["graph"],
      search_type: TYPES[name], only_context: onlyContext,
    };
    if (nodes) { body.node_name = nodes.split("+"); body.node_name_filter_operator = "OR"; }
    if (onlyContext && name !== "hybrid-full") body.retriever_specific_config = { chunks_top_k: k, entities_top_k: 0, facts_top_k: 0 };
    if (onlyContext) body.session_id = `memory-eval-${crypto.randomUUID()}`;
    const t = performance.now();
    const r = await api("POST", "/api/v1/recall", { json: body, timeoutMs: 120_000 });
    secs += (performance.now() - t) / 1000;
    bytes += Buffer.byteLength(JSON.stringify(r));
    const txt = strings(r).join("\n");
    const ok = q.expect.every((x) => found(x, txt));
    const [h, c] = totals[q.set] ?? [0, 0];
    totals[q.set] = [h + Number(ok), c + 1];
    if (!ok) misses.push(q.id);
  }
  results[run] = {
    totals: Object.fromEntries(Object.entries(totals).map(([s, [h, c]]) => [s, `${h}/${c}`])),
    kb: Math.round((bytes / questions.length / 1024) * 10) / 10,
    s: Math.round((secs / questions.length) * 100) / 100,
    misses,
  };
  console.log(run, JSON.stringify(results[run]));
}
writeFileSync(out, JSON.stringify({ dataset: ds, questions: qfile.replace(`${root}/`, ""), at: new Date().toISOString(), runs: results }, null, 1) + "\n");
console.log(`wrote ${out.replace(`${root}/`, "")}`);
