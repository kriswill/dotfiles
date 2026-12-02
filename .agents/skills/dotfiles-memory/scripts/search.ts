#!/usr/bin/env -S bun --use-system-ca
// search.ts [--docs | --notes | --all] [-k N] [--json] QUERY...
// On-demand lookup in the `dotfiles` store. Runs CHUNKS (vector) and CHUNKS_LEXICAL (BM25),
// each top N (default 4), restricted to the docs (node set `okf`, default), the notes
// (`dotfiles_notes`) or everything, and prints the merged hits without duplicates, best
// vector hits first. Measured 2026-12-02: vector 4 + lexical 4 found 20/20 doc answers at
// about 4.8 KB of text, the same size as vector 6 (19/20).
import { api, NOTES_STORE, NOTES_NODE_SET } from "./lib.ts";

const args = process.argv.slice(2);
const take = (f: string) => { const i = args.indexOf(f); return i >= 0 ? (args.splice(i, 1), true) : false; };
const kIdx = args.indexOf("-k");
const k = kIdx >= 0 ? Number(args.splice(kIdx, 2)[1]) : 4;
const json = take("--json");
const nodes = take("--all") ? [] : take("--notes") ? [NOTES_NODE_SET] : (take("--docs"), ["okf"]);
const query = args.join(" ").trim();
if (!query) {
  console.error("usage: search.ts [--docs | --notes | --all] [-k N] [--json] QUERY...");
  process.exit(2);
}

// CHUNKS filters by node set on the server; CHUNKS_LEXICAL refuses node_name (422), so it
// over-fetches and keeps the first k hits whose chunk belongs to a wanted set.
const inSets = (h: any) => !nodes.length || (h.raw?.belongs_to_set ?? []).some((s: string) => nodes.includes(s));
async function lookup(searchType: string): Promise<any[]> {
  const lexical = searchType === "CHUNKS_LEXICAL";
  const body: Record<string, unknown> = {
    query, dataset_ids: [NOTES_STORE], top_k: lexical && nodes.length ? k * 5 : k, search_type: searchType,
    only_context: false, record_context_usage: false, scope: ["graph"],
  };
  if (nodes.length && !lexical) { body.node_name = nodes; body.node_name_filter_operator = "OR"; }
  const r = await api("POST", "/api/v1/recall", { json: body, timeoutMs: 60_000 });
  return (Array.isArray(r) ? r : []).filter(inSets).slice(0, k);
}

const [vector, lexical] = await Promise.all([lookup("CHUNKS"), lookup("CHUNKS_LEXICAL")]);
const seen = new Set<string>();
const hits: { by: string; score: number; source: string; text: string }[] = [];
for (const [by, list] of [["vector", vector], ["lexical", lexical]] as const) {
  for (const h of list) {
    const id = h.metadata?.chunk_id ?? h.raw?.id ?? h.text;
    if (seen.has(id)) continue;
    seen.add(id);
    let source = h.metadata?.document_name ?? "";
    try { source = JSON.parse(h.raw?.external_metadata ?? "{}").source ?? source; } catch {}
    hits.push({ by, score: Number(h.score ?? 0), source, text: String(h.text ?? "").trim() });
  }
}

if (json) console.log(JSON.stringify(hits, null, 1));
else for (const h of hits) console.log(`── ${h.source} (${h.by} ${h.score.toFixed(3)})\n${h.text}\n`);
if (!hits.length) console.error("no hits");
