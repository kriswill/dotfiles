// Shared helpers for the dotfiles-memory scripts: Cognee client, note parsing, git access.
// Run the scripts with `bun --use-system-ca` (the shebang does) so mini's Caddy root CA is trusted.
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";

export const BASE = (process.env.COGNEE_BASE_URL ?? "https://cognee.mini.home.lan").replace(/\/+$/, "");
export const KEY_FILE = process.env.COGNEE_ENV_FILE ?? "/run/secrets/rendered/cognee-dotfiles.env";
export const NOTES_STORE = "60eccd45-bd3c-5328-b532-c8c09bdc236a"; // `dotfiles` on mini
export const NOTES_NODE_SET = "dotfiles_notes";
export const NOTES_DIR = "memory/notes";
export const RETIRED_DIR = "memory/retired";
export const WEIGHT: Record<string, number> = {
  preference: 0.9, decision: 0.9, lesson: 0.8, "how-it-works": 0.7, reference: 0.6, "idea-tried": 0.4,
};
export const SOFT_MAX = 1100;
export const HARD_MAX = 1350;

function key(): string {
  for (const line of readFileSync(KEY_FILE, "utf8").split("\n")) {
    if (line.startsWith("COGNEE_API_KEY=")) return line.slice(15).trim().replace(/^"|"$/g, "");
  }
  throw new Error(`no COGNEE_API_KEY in ${KEY_FILE}`);
}

export async function api(
  method: string,
  path: string,
  opts: { json?: unknown; form?: FormData; timeoutMs?: number } = {},
): Promise<any> {
  const headers: Record<string, string> = { "X-Api-Key": key() };
  let body: BodyInit | undefined;
  if (opts.json !== undefined) { headers["Content-Type"] = "application/json"; body = JSON.stringify(opts.json); }
  if (opts.form) body = opts.form;
  const r = await fetch(BASE + path, { method, headers, body, signal: AbortSignal.timeout(opts.timeoutMs ?? 60_000) });
  const text = await r.text();
  if (!r.ok) throw new Error(`${method} ${path}: HTTP ${r.status} ${text.slice(0, 300)}`);
  return text.trim() ? JSON.parse(text) : null;
}

export async function listItems(ds: string): Promise<any[]> {
  const all: any[] = [];
  for (let offset = 0; ; offset += 1000) {
    let page: any[];
    try { page = await api("GET", `/api/v1/datasets/${ds}/data?limit=1000&offset=${offset}`); }
    catch (e) { if (String(e).includes("HTTP 404")) return all; throw e; }
    all.push(...(page ?? []));
    if (!page || page.length < 1000) return all;
  }
}

export async function forget(ds: string, dataId: string): Promise<void> {
  const r = await api("POST", "/api/v1/forget", { json: { datasetId: ds, dataId }, timeoutMs: 300_000 });
  if (r?.status !== "success") throw new Error(`forget ${dataId}: ${JSON.stringify(r).slice(0, 200)}`);
}

// Wait until the dataset finishes processing: `ready()` holds (the load is listed) and the status reads
// COMPLETED on two polls in a row. The status alone lags: a remember queued behind other work leaves the
// previous run's COMPLETED showing until it starts.
export async function waitDone(ds: string, ready: () => Promise<boolean> = async () => true, maxMin = 30, log = console.log): Promise<boolean> {
  const deadline = Date.now() + maxMin * 60_000;
  let last = "", done = 0;
  await Bun.sleep(20_000);
  while (Date.now() < deadline) {
    let st: string;
    try { st = String((await api("GET", `/api/v1/datasets/status?dataset=${ds}`))?.[ds] ?? ""); }
    catch (e) { st = `poll error ${e}`; }
    if (st !== last) { log(`${new Date().toISOString().slice(11, 19)} ${ds.slice(0, 8)} ${st}`); last = st; }
    if (st.includes("ERRORED")) return false;
    done = st === "DATASET_PROCESSING_COMPLETED" && (await ready().catch(() => false)) ? done + 1 : 0;
    if (done >= 2) return true;
    await Bun.sleep(15_000);
  }
  log("timed out waiting for processing");
  return false;
}

// A note is YAML front matter (title first, then id, kind, date, source, and optionally supersedes,
// see-also, verified), a blank line and the body. `source`, `supersedes` and `see-also` are one value or
// a list. The title leads because the store's embedder ranks a note by how its text opens.
// `front` says what is wrong with the front matter, "" when it parsed.
export type Note = { file: string; title: string; id?: string; kind?: string; date?: string; source?: string; supersedes: string[]; text: string; front: string };

export const FRONT_MATTER = /^---[ \t]*\n([\s\S]*?)\n---[ \t]*\n/;

export function parseNote(file: string, text: string): Note {
  const m = FRONT_MATTER.exec(text);
  let meta: Record<string, unknown> = {}, front = "";
  if (!m) front = "no front matter: the file starts with `---`, the YAML keys, `---`";
  else {
    try {
      const y = Bun.YAML.parse(m[1]);
      if (y && typeof y === "object" && !Array.isArray(y)) meta = y as Record<string, unknown>;
      else front = "front matter is not a YAML mapping";
    } catch (e) { front = `front matter is not valid YAML (${String((e as Error).message ?? e).split("\n")[0]})`; }
  }
  const text1 = (v: unknown) => (v instanceof Date ? v.toISOString().slice(0, 10) : String(v)).trim();
  const list = (k: string): string[] => {
    const v = meta[k];
    return v === undefined || v === null ? [] : (Array.isArray(v) ? v : [v]).map(text1).filter(Boolean);
  };
  const one = (k: string) => list(k).join("; ") || undefined;
  return {
    file, text, front,
    title: one("title") ?? "",
    id: one("id"), kind: one("kind"), date: one("date"), source: one("source"),
    supersedes: list("supersedes").flatMap((s) => s.split(",")).map((s) => s.trim()).filter(Boolean),
  };
}

export const repoRoot = (): string => Bun.spawnSync(["git", "rev-parse", "--show-toplevel"]).stdout.toString().trim();

// The eval question set: JSON Lines, one question per line, merged with git's union driver
// (.gitattributes), so two hosts appending questions never conflict. Union keeps both sides of a
// line both edited, so a duplicate id is a problem here, not a silent overwrite.
export const QUESTIONS_FILE = "memory/questions.jsonl";
export type Question = { id?: string; set: string; src?: string; question: string; expect: string[] };
// New questions get `q-<sha256(question)[:8]>` from notes.ts ids; the sequential ids before that
// (n01–n33, t01–t05) stay, since results files name misses by id.
export const QUESTION_ID = /^([nt]\d{2}|q-[0-9a-f]{8})$/;
export const questionId = (q: Question): string =>
  "q-" + createHash("sha256").update(q.question).digest("hex").slice(0, 8);

/** Parse the question file line by line; problems name the line. */
export function readQuestions(path: string): { questions: Array<Question & { line: number }>; problems: string[] } {
  const questions: Array<Question & { line: number }> = [], problems: string[] = [];
  const seen = new Map<string, number>();
  readFileSync(path, "utf8").split("\n").forEach((raw, i) => {
    const line = i + 1;
    if (!raw.trim()) return;
    let q: Question;
    try { q = JSON.parse(raw); } catch (e) { problems.push(`line ${line}: not JSON (${(e as Error).message})`); return; }
    if (typeof q.question !== "string" || !q.question) problems.push(`line ${line}: no "question"`);
    if (typeof q.set !== "string") problems.push(`line ${line}: no "set"`);
    if (!Array.isArray(q.expect) || !q.expect.length) problems.push(`line ${line}: no "expect"`);
    if (!q.id) problems.push(`line ${line}: no "id" (run notes.ts ids)`);
    else if (!QUESTION_ID.test(q.id)) problems.push(`line ${line}: id ${q.id} is not q-<8 hex> (or a legacy n01/t01)`);
    else if (seen.has(q.id)) problems.push(`line ${line}: id ${q.id} also on line ${seen.get(q.id)}`);
    else seen.set(q.id, line);
    questions.push({ ...q, line });
  });
  return { questions, problems };
}

export function git(root: string, ...args: string[]): string {
  const result = Bun.spawnSync(["git", "-C", root, ...args]);
  if (result.exitCode !== 0) throw new Error(`git ${args.join(" ")}: ${result.stderr.toString().trim()}`);
  return result.stdout.toString();
}

// Committed notes in one snapshot: file name -> { blob sha, text }.
export function committedNotes(root: string, revision: string, directory: string): Map<string, { sha: string; text: string }> {
  const out = new Map<string, { sha: string; text: string }>();
  const ls = git(root, "ls-tree", revision, `${directory}/`);
  for (const line of ls.split("\n")) {
    const m = line.match(/^\d+ blob ([0-9a-f]+)\t(.+\.md)$/);
    if (!m) continue;
    const text = git(root, "cat-file", "blob", m[1]);
    out.set(m[2].slice(directory.length + 1), { sha: m[1], text });
  }
  return out;
}
