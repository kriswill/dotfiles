#!/usr/bin/env -S bun --use-system-ca
// notes.ts ids | check | sync [--dry-run] [--no-wait] [--dataset ID]
//   ids    add `id: n-<sha256("dotfiles/FILE")[:10]>` under the title of notes that lack one
//   check  validate every note in memory/notes (format, size, kind, date, unique ids, supersedes)
//   sync   make the store match the notes committed at HEAD: forget items whose note changed or
//          went away, then add new and changed notes as parts of ONE remember request.
//          Manages only items whose metadata source is memory/notes/…; leaves anything else alone.
import { readdirSync, readFileSync, writeFileSync, existsSync } from "node:fs";
import { createHash } from "node:crypto";
import {
  NOTES_DIR, NOTES_NODE_SET, NOTES_STORE, WEIGHT, SOFT_MAX, HARD_MAX,
  parseNote, repoRoot, headNotes, listItems, forget, api, waitDone, type Note,
} from "./lib.ts";

const [cmd, ...rest] = process.argv.slice(2);
const flag = (f: string) => rest.includes(f);
const opt = (f: string) => (rest.includes(f) ? rest[rest.indexOf(f) + 1] : undefined);
const root = repoRoot();
const dir = `${root}/${NOTES_DIR}`;
const files = () => readdirSync(dir).filter((f) => f.endsWith(".md")).sort();
const SECRET = [/-----BEGIN [A-Z ]*PRIVATE KEY-----/, /\bAKIA[0-9A-Z]{16}\b/, /\bgh[pousr]_[A-Za-z0-9]{30,}/, /\bsk-[A-Za-z0-9_-]{20,}/, /COGNEE_API_KEY="?[A-Za-z0-9_-]{16,}/];

function ids() {
  let added = 0;
  for (const f of files()) {
    const p = `${dir}/${f}`, t = readFileSync(p, "utf8");
    if (/^id: n-[0-9a-f]{10}$/m.test(t)) continue;
    const id = "n-" + createHash("sha256").update(`dotfiles/${f}`).digest("hex").slice(0, 10);
    const next = t.replace(/^(# .+\n)\n?/, `$1\nid: ${id}\n`);
    if (next === t) { console.error(`${f}: no "# title" line`); process.exitCode = 1; continue; }
    writeFileSync(p, next); added++; console.log(`${id} ${f}`);
  }
  console.log(`${added} ids added`);
}

function problems(n: Note, retired: Set<string>): string[] {
  const p: string[] = [], size = Buffer.byteLength(n.text);
  if (!n.title) p.push("no `# title` first line");
  if (!/^n-[0-9a-f]{10}$/.test(n.id ?? "")) p.push("no `id:` line (run notes.ts ids)");
  if (!(n.kind && n.kind in WEIGHT)) p.push(`kind must be one of ${Object.keys(WEIGHT).join(", ")}`);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(n.date ?? "")) p.push("date must be YYYY-MM-DD");
  if (!n.source) p.push("no `source:` line");
  if (size > HARD_MAX) p.push(`${size} bytes, over the ${HARD_MAX} hard limit: split it`);
  for (const s of n.supersedes) if (!retired.has(s)) p.push(`supersedes ${s}, which is not in memory/retired/`);
  for (const re of SECRET) if (re.test(n.text)) p.push(`looks like a secret (${re})`);
  return p;
}

function check(): boolean {
  const retiredDir = `${root}/memory/retired`;
  const retired = new Set(existsSync(retiredDir)
    ? readdirSync(retiredDir).filter((f) => f.endsWith(".md")).map((f) => parseNote(f, readFileSync(`${retiredDir}/${f}`, "utf8")).id ?? "")
    : []);
  const seen = new Map<string, string>();
  let bad = 0, warn = 0;
  for (const f of files()) {
    const n = parseNote(f, readFileSync(`${dir}/${f}`, "utf8"));
    const p = problems(n, retired);
    if (n.id && seen.has(n.id)) p.push(`id ${n.id} also in ${seen.get(n.id)}`);
    if (n.id) seen.set(n.id, f);
    if (p.length) { bad++; console.log(`✗ ${f}\n  - ${p.join("\n  - ")}`); }
    else if (Buffer.byteLength(n.text) > SOFT_MAX) { warn++; console.log(`! ${f}: ${Buffer.byteLength(n.text)} bytes, over ${SOFT_MAX}`); }
  }
  console.log(`${files().length} notes, ${bad} with problems, ${warn} over ${SOFT_MAX} bytes`);
  return bad === 0;
}

async function sync() {
  const ds = opt("--dataset") ?? NOTES_STORE;
  const dry = flag("--dry-run");
  const want = headNotes(root);
  const notes = [...want].map(([f, { sha, text }]) => ({ ...parseNote(f, text), sha }));
  const broken = notes.filter((n) => problems(n, new Set(n.supersedes)).length);
  if (broken.length) { console.error(`committed notes fail check: ${broken.map((n) => n.file).join(", ")}`); process.exit(1); }
  if (!notes.length) { console.error(`no notes committed under ${NOTES_DIR}/ at HEAD`); process.exit(1); }

  const items = await listItems(ds);
  const mine = items.filter((x) => String(x.externalMetadata?.source ?? "").startsWith(`${NOTES_DIR}/`));
  const have = new Map<string, any>();
  const drop: any[] = [];
  // A stored note whose blob this checkout has never seen came from a commit it hasn't pulled
  // (another host's unpushed or newer note): leave it, and don't send an older version over it.
  const known = (sha: string) => !!sha && Bun.spawnSync(["git", "-C", root, "cat-file", "-e", sha]).exitCode === 0;
  const foreignCommit: any[] = [];
  for (const x of mine) {
    const f = String(x.externalMetadata.source).slice(NOTES_DIR.length + 1);
    const w = want.get(f);
    const sha = String(x.externalMetadata.git_blob_sha ?? "");
    if ((!w || w.sha !== sha) && !known(sha)) { foreignCommit.push(x); if (w) have.set(f, x); continue; }
    if (!w || w.sha !== sha || have.has(f)) drop.push(x);
    else have.set(f, x);
  }
  if (foreignCommit.length) {
    console.log(`warning: ${foreignCommit.length} stored note(s) come from commits this checkout doesn't have; left alone (pull, then sync again):`);
    for (const x of foreignCommit) console.log(`  keep   ${x.externalMetadata.source} (${String(x.externalMetadata.git_blob_sha).slice(0, 8)})`);
  }
  const add = notes.filter((n) => !have.has(n.file));
  console.log(`store ${ds.slice(0, 8)}: ${items.length} items, ${mine.length} from notes, ${items.length - mine.length} other; ` +
    `HEAD has ${notes.length} notes; forget ${drop.length}, add ${add.length}`);
  for (const x of drop) console.log(`  forget ${x.externalMetadata.source} (${x.id.slice(0, 8)})`);
  for (const n of add) console.log(`  add    ${NOTES_DIR}/${n.file} ${n.id} ${n.kind}`);
  if (dry || (!drop.length && !add.length)) return;

  for (const x of drop) { await forget(ds, x.id); await Bun.sleep(2000); }
  if (add.length) {
    const form = new FormData();
    form.append("datasetId", ds);
    form.append("run_in_background", "true");
    form.append("node_set", NOTES_NODE_SET);
    form.append("external_metadata", JSON.stringify(add.map((n) => ({
      effective_date: n.date, importance_weight: WEIGHT[n.kind!], node_set: [n.kind],
      source: `${NOTES_DIR}/${n.file}`, git_blob_sha: n.sha, note_id: n.id,
    }))));
    for (const n of add) form.append("data", new Blob([n.text], { type: "text/markdown" }), n.file);
    const r = await api("POST", "/api/v1/remember", { form, timeoutMs: 300_000 });
    console.log(`remember: ${JSON.stringify(r).slice(0, 200)}`);
  }
  const listed = async () => {
    const now = (await listItems(ds)).filter((x) => String(x.externalMetadata?.source ?? "").startsWith(`${NOTES_DIR}/`));
    return add.every((n) => now.some((x) => x.externalMetadata.source === `${NOTES_DIR}/${n.file}` && x.externalMetadata.git_blob_sha === n.sha));
  };
  if (!flag("--no-wait")) process.exitCode = (await waitDone(ds, listed)) ? 0 : 1;
}

if (cmd === "ids") ids();
else if (cmd === "check") process.exitCode = check() ? 0 : 1;
else if (cmd === "sync") await sync();
else { console.error("usage: notes.ts ids | check | sync [--dry-run] [--no-wait] [--dataset ID]"); process.exitCode = 2; }
