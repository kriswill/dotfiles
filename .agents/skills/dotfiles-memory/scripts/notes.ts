#!/usr/bin/env -S bun --use-system-ca
// notes.ts ids | check | stale | sync [--dry-run] [--no-wait] [--dataset ID]
//   ids    add `id: n-<sha256("dotfiles/FILE")[:10]>` to the front matter of notes that lack one, and
//          `"id":"q-<sha256(question)[:8]>"` to questions in memory/questions.jsonl that lack one
//   check  validate every note in memory/notes (format, size, kind, date, unique ids, supersedes)
//          and memory/questions.jsonl (one JSON object per line, unique ids); warns about stale notes
//   stale  list notes citing repo paths that changed (or were removed) after the later of the
//          note's `verified: <date> <commit>` commit and the note file's own last commit
//   sync   make the store match the notes committed at HEAD: forget items whose note changed or
//          went away, then add new and changed notes as parts of ONE remember request.
//          Manages only items whose metadata source is memory/notes/…; leaves anything else alone.
import { readdirSync, readFileSync, writeFileSync, existsSync } from "node:fs";
import { createHash } from "node:crypto";
import {
  NOTES_DIR, RETIRED_DIR, NOTES_NODE_SET, NOTES_STORE, WEIGHT, SOFT_MAX, HARD_MAX,
  parseNote, repoRoot, committedNotes, git as readGit, listItems, forget, api, waitDone, type Note,
  QUESTIONS_FILE, readQuestions, questionId,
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
    const next = t.replace(/^---[ \t]*\n(title:[^\n]*\n)?/, (_all, title = "") => `---\n${title}id: ${id}\n`);
    if (next === t) { console.error(`${f}: no front matter (the file starts with "---")`); process.exitCode = 1; continue; }
    writeFileSync(p, next); added++; console.log(`${id} ${f}`);
  }
  console.log(`${added} ids added`);
  questionIds();
}

// Give each question without an id one from its text, rewriting only those lines.
function questionIds() {
  const p = `${root}/${QUESTIONS_FILE}`;
  const { questions } = readQuestions(p);
  const lines = readFileSync(p, "utf8").split("\n");
  let added = 0;
  for (const { line, ...q } of questions) {
    if (q.id) continue;
    const id = questionId(q);
    const { id: _, ...fields } = q;
    lines[line - 1] = JSON.stringify({ id, ...fields });
    added++; console.log(`${id} ${QUESTIONS_FILE}:${line}`);
  }
  if (added) writeFileSync(p, lines.join("\n"));
  console.log(`${added} question ids added`);
}

function problems(n: Note, retired: Set<string>): string[] {
  const p: string[] = [], size = Buffer.byteLength(n.text);
  if (n.front) p.push(n.front);
  if (!n.title) p.push("no `title:` in the front matter");
  else if (!/^---[ \t]*\ntitle:/.test(n.text)) p.push("`title:` must be the first key of the front matter");
  if (/^---[ \t]*\n[\s\S]*?\n---[ \t]*\n\s*# /.test(n.text)) p.push("a `# heading` opens the body: the title is the front matter's `title:`");
  if (!/^n-[0-9a-f]{10}$/.test(n.id ?? "")) p.push("no `id:` in the front matter (run notes.ts ids)");
  if (!(n.kind && Object.hasOwn(WEIGHT, n.kind))) p.push(`kind must be one of ${Object.keys(WEIGHT).join(", ")}`);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(n.date ?? "")) p.push("date must be YYYY-MM-DD");
  if (!n.source) p.push("no `source:` in the front matter");
  if (size > HARD_MAX) p.push(`${size} bytes, over the ${HARD_MAX} hard limit: split it`);
  for (const s of n.supersedes) if (!retired.has(s)) p.push(`supersedes ${s}, which is not in memory/retired/`);
  for (const re of SECRET) if (re.test(n.text)) p.push(`looks like a secret (${re})`);
  return p;
}

const git = (...a: string[]) => Bun.spawnSync(["git", "-C", root, ...a]).stdout.toString().trim();
const PATH = /(?:^|[\s`('"])((?:knowledge|docs|modules|home|flakes|pkgs|overlays|lib|memory|scripts|config|bin|\.agents|\.claude|\.codex)\/[\w./@+-]*[\w/]|AGENTS\.md|flake\.nix|flake\.lock|\.sops\.yaml)(?:#[\w-]+)?/g;

/** Repo-path-shaped strings a note cites (source line and body). */
export function citedPaths(text: string): string[] {
  return [...new Set([...text.matchAll(PATH)].map((m) => m[1].replace(/[./]+$/, "")))];
}

const existedAt = (rev: string, path: string) =>
  Bun.spawnSync(["git", "-C", root, "cat-file", "-e", `${rev}:${path}`]).exitCode === 0;

/** Stale notes: cited paths with commits after the note's verified commit (or its own last commit). */
function staleNotes(): Array<{ file: string; id?: string; since: string; changed: Array<{ path: string; commits: string[] }> }> {
  const out = [];
  for (const f of files()) {
    const text = readFileSync(`${dir}/${f}`, "utf8");
    const verified = text.match(/^verified:\s*\S+\s+([0-9a-f]{7,40})\b/m)?.[1];
    // From the later of the note's verified commit and its own last commit, so re-verifying a note
    // in the commit that changes its cited file (the edit duty) clears it.
    const own = git("log", "-1", "--format=%H", "--", `${NOTES_DIR}/${f}`);
    if (!own) continue; // not committed yet
    const v = verified && git("cat-file", "-t", verified) === "commit" ? verified : "";
    const later = v && Bun.spawnSync(["git", "-C", root, "merge-base", "--is-ancestor", own, v]).exitCode === 0;
    const base = later ? v : own;
    const changed = citedPaths(text)
      .filter((path) => !path.startsWith(NOTES_DIR))
      // A path missing now that existed at the base was removed or renamed since: the strongest signal.
      // One that never existed (another repo's path, a typo) is ignored.
      .filter((path) => existsSync(`${root}/${path}`) || existedAt(base, path))
      .map((path) => ({
        path: existsSync(`${root}/${path}`) ? path : `${path} (removed or renamed)`,
        commits: git("log", "--format=%h %s", `${base}..HEAD`, "--", path).split("\n").filter(Boolean),
      }))
      .filter((c) => c.commits.length);
    if (changed.length) out.push({ file: f, id: text.match(/^id: (\S+)$/m)?.[1], since: base.slice(0, 8), changed });
  }
  return out;
}

function stale(): boolean {
  const s = staleNotes();
  for (const n of s) {
    console.log(`! ${n.file} (${n.id}) since ${n.since}:`);
    for (const c of n.changed) console.log(`    ${c.path}: ${c.commits.length} commit(s), latest ${c.commits[0]}`);
  }
  console.log(`${s.length} stale note(s): update, supersede or re-verify them (verified: <date> <commit>)`);
  return s.length === 0;
}

function validate(notes: Note[], retired: Note[], warn = false): number {
  const seen = new Map<string, string>();
  const retiredIds = new Set(retired.flatMap((n) => n.id ? [n.id] : []));
  let bad = 0;
  for (const [directory, entries] of [[RETIRED_DIR, retired], [NOTES_DIR, notes]] as const) {
    for (const n of entries) {
      const path = `${directory}/${n.file}`;
      const p = problems(n, retiredIds);
      if (n.id && seen.has(n.id)) p.push(`id ${n.id} also in ${seen.get(n.id)}`);
      if (n.id) seen.set(n.id, path);
      if (n.id && n.supersedes.includes(n.id)) p.push("a note cannot supersede itself");
      if (p.length) { bad++; console.log(`✗ ${path}\n  - ${p.join("\n  - ")}`); }
      else if (warn && Buffer.byteLength(n.text) > SOFT_MAX) {
        console.log(`! ${path}: ${Buffer.byteLength(n.text)} bytes, over ${SOFT_MAX}`);
      }
    }
  }
  return bad;
}

function check(): boolean {
  const notes = files().map((f) => parseNote(f, readFileSync(`${dir}/${f}`, "utf8")));
  const retiredDir = `${root}/${RETIRED_DIR}`;
  const retired = existsSync(retiredDir)
    ? readdirSync(retiredDir).filter((f) => f.endsWith(".md")).map((f) => parseNote(f, readFileSync(`${retiredDir}/${f}`, "utf8")))
    : [];
  const bad = validate(notes, retired, true);
  const st = staleNotes().length;
  console.log(`${notes.length} active notes, ${retired.length} retired, ${bad} with problems, ${st} stale (notes.ts stale)`);
  const { questions, problems: qp } = readQuestions(`${root}/${QUESTIONS_FILE}`);
  if (qp.length) console.log(`✗ ${QUESTIONS_FILE}\n  - ${qp.join("\n  - ")}`);
  console.log(`${questions.length} questions, ${qp.length} problems`);
  return bad === 0 && qp.length === 0;
}

async function sync() {
  const ds = opt("--dataset") ?? NOTES_STORE;
  const dry = flag("--dry-run");
  const revision = readGit(root, "rev-parse", "HEAD").trim();
  const want = committedNotes(root, revision, NOTES_DIR);
  const notes = [...want].map(([f, { sha, text }]) => ({ ...parseNote(f, text), sha }));
  const retired = [...committedNotes(root, revision, RETIRED_DIR)].map(([f, { text }]) => parseNote(f, text));
  if (validate(notes, retired)) { console.error("committed notes fail check"); process.exit(1); }
  if (!notes.length) { console.error(`no notes committed under ${NOTES_DIR}/ at HEAD`); process.exit(1); }

  // A fetch can make a newer blob locally available before its commit reaches HEAD.
  const known = new Set(readGit(root, "rev-list", "--objects", "--no-object-names",
    "--full-history", revision, "--", `${NOTES_DIR}/`).trim().split("\n").filter(Boolean));
  const items = await listItems(ds);
  const mine = items.filter((x) => String(x.externalMetadata?.source ?? "").startsWith(`${NOTES_DIR}/`));
  const filename = (item: (typeof mine)[number]) => String(item.externalMetadata.source).slice(NOTES_DIR.length + 1);
  const foreign = mine.filter((x) => {
    const sha = String(x.externalMetadata.git_blob_sha ?? "");
    return want.get(filename(x))?.sha !== sha && !known.has(sha);
  });
  const protectedFiles = new Set(foreign.map(filename));
  const have = new Map<string, any>();
  const drop: any[] = [];
  for (const x of mine) {
    const f = filename(x);
    if (protectedFiles.has(f)) continue;
    const w = want.get(f);
    if (!w || w.sha !== x.externalMetadata.git_blob_sha || have.has(f)) drop.push(x);
    else have.set(f, x);
  }
  if (foreign.length) {
    console.log(`warning: ${foreign.length} stored item(s) have no matching note blob in HEAD history; left alone (pull and check the preview):`);
    for (const x of foreign) console.log(`  keep   ${x.externalMetadata.source} (${String(x.externalMetadata.git_blob_sha ?? "").slice(0, 8)})`);
  }
  const add = notes.filter((n) => !have.has(n.file) && !protectedFiles.has(n.file));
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
    return drop.every((item) => !now.some((x) => x.id === item.id)) &&
      add.every((n) => now.some((x) => x.externalMetadata.source === `${NOTES_DIR}/${n.file}` && x.externalMetadata.git_blob_sha === n.sha));
  };
  if (!flag("--no-wait")) process.exitCode = (await waitDone(ds, listed)) ? 0 : 1;
}

if (cmd === "ids") ids();
else if (cmd === "check") process.exitCode = check() ? 0 : 1;
else if (cmd === "stale") process.exitCode = stale() ? 0 : 1;
else if (cmd === "sync") await sync();
else { console.error("usage: notes.ts ids | check | stale | sync [--dry-run] [--no-wait] [--dataset ID]"); process.exitCode = 2; }
