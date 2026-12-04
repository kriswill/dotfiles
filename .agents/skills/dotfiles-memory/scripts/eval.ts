#!/usr/bin/env -S bun --use-system-ca
// eval.ts [--dataset ID] [--questions FILE.jsonl] [--sets note,two] [--out FILE] [RUN ...]
// Score the fixed question set against a store, read only (bun port of the coordinator's store-eval.py).
// A question passes when every expected entry appears in the response: a note id (n- and 10 hex digits)
// matched as its own `id:` line, else a literal phrase. RUN is NAME[@SET+SET]-K with NAME one of
//   chunks (CHUNKS), lexical (CHUNKS_LEXICAL), hybrid (chunk lane only), hybrid-full (server default lanes),
//   deep (HYBRID_COMPLETION_DECOMPOSITION, chunk lane only), merged (CHUNKS K + CHUNKS_LEXICAL K without
//   duplicates, what search.ts does); @SET restricts to those node sets (OR),
//   as the plugin's COGNEE_RECALL_PROJECT_NODE_SET does.
// Writes memory/results/<date>-<store>.json unless --out is given.
import { writeFileSync } from "node:fs";
import { api, NOTES_STORE, NOTES_NODE_SET, QUESTIONS_FILE, readQuestions, repoRoot } from "./lib.ts";

const args = process.argv.slice(2);
const opt = (f: string) => { const i = args.indexOf(f); return i >= 0 ? args.splice(i, 2)[1] : undefined; };
const ds = opt("--dataset") ?? NOTES_STORE;
const root = repoRoot();
const qfile = opt("--questions") ?? `${root}/${QUESTIONS_FILE}`;
const sets = opt("--sets")?.split(",");
const out = opt("--out") ?? `${root}/memory/results/${new Date().toISOString().slice(0, 10)}-${ds.slice(0, 8)}.json`;
const runs = args.length ? args : [`chunks@${NOTES_NODE_SET}-6`, "chunks-6", "lexical-4", "hybrid-5", "deep-4"];
const TYPES: Record<string, string> = {
  chunks: "CHUNKS", lexical: "CHUNKS_LEXICAL", hybrid: "HYBRID_COMPLETION", "hybrid-full": "HYBRID_COMPLETION",
  deep: "HYBRID_COMPLETION_DECOMPOSITION", merged: "CHUNKS+CHUNKS_LEXICAL",
};
// CHUNKS_LEXICAL refuses node_name (422): with @SET it over-fetches and keeps hits in the sets.
async function recall(body: Record<string, unknown>, sets: string[]): Promise<any[]> {
  const lexical = body.search_type === "CHUNKS_LEXICAL";
  const b = { ...body };
  if (sets.length && !lexical) { b.node_name = sets; b.node_name_filter_operator = "OR"; }
  if (sets.length && lexical) b.top_k = Number(body.top_k) * 5;
  const r = await api("POST", "/api/v1/recall", { json: b, timeoutMs: 120_000 });
  if (!sets.length || !lexical || !Array.isArray(r)) return r;
  return r.filter((h: any) => (h.raw?.belongs_to_set ?? []).some((s: string) => sets.includes(s))).slice(0, Number(body.top_k));
}
const parsed = readQuestions(qfile);
if (parsed.problems.length) { console.error(`${qfile}:\n  ${parsed.problems.join("\n  ")}`); process.exit(2); }
const questions = parsed.questions.filter((q) => !sets || sets.includes(q.set));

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
    const onlyContext = !["chunks", "lexical", "merged"].includes(name);
    const sets = nodes ? nodes.split("+") : [];
    const body: Record<string, unknown> = {
      query: q.question, dataset_ids: [ds], top_k: k, record_context_usage: false, scope: ["graph"],
      search_type: TYPES[name], only_context: onlyContext,
    };
    if (onlyContext && name !== "hybrid-full") body.retriever_specific_config = { chunks_top_k: k, entities_top_k: 0, facts_top_k: 0 };
    if (onlyContext) body.session_id = `memory-eval-${crypto.randomUUID()}`;
    const t = performance.now();
    const r = name === "merged"
      ? [...await recall({ ...body, search_type: "CHUNKS" }, sets), ...await recall({ ...body, search_type: "CHUNKS_LEXICAL" }, sets)]
      : await recall(body, sets);
    secs += (performance.now() - t) / 1000;
    bytes += Buffer.byteLength(JSON.stringify(r));
    const txt = strings(r).join("\n");
    const ok = q.expect.every((x) => found(x, txt));
    const [h, c] = totals[q.set] ?? [0, 0];
    totals[q.set] = [h + Number(ok), c + 1];
    if (!ok) misses.push(q.id!); // readQuestions reported any missing id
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
