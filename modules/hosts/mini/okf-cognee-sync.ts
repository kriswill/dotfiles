#!/usr/bin/env bun
/**
 * Deterministic one-way sync of the repo's committed docs (`knowledge/` OKF
 * bundle and `docs/` manuals) into Cognee's `dotfiles` dataset, as section
 * items.
 *
 * Each doc is split at its `##` headings, and an oversize section is packed
 * by paragraph, into items of about 1 KB. Each item starts with
 * `# <doc title> — <heading>` and `source: <path>#<slug>`, so a hit names
 * its doc; a continuation item also repeats the section's first sentence.
 * Sections that are dated run logs (see isRunLog) stay out. Measured on 2026-12-02 (knowledge/decisions/dotfiles-agent-memory-notes.md):
 * sections find the same answers as whole docs at ~30% fewer bytes a lookup.
 *
 * The dataset also holds the curated agent notes (`memory/notes/`, node set
 * `dotfiles_notes`), which the notes sync manages. This sync manages only
 * items whose metadata `source` starts with `knowledge/` or `docs/`: a
 * changed doc has all its items forgotten and re-added, a removed doc's
 * items are forgotten, and anything else in the dataset is never touched.
 * Items carry node sets `okf` and the doc's folder.
 *
 * Reads committed blobs at a ref (`git ls-tree` / `git show`), never the
 * working tree. Uploads go as parts of one POST /api/v1/remember per batch,
 * waiting for the dataset to finish processing before the next batch. Each remember is sent with
 * `self_improvement=false`, and one improve with `review_conflicts: false` runs after the last: a
 * remember's own improve reviews every entity it touched for conflicts while holding the dataset's
 * lock, which for 1,500 doc sections blocked every write to the store for over an hour (2026-12-02).
 */

import { createHash } from 'node:crypto';
import { chmodSync, existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join, resolve } from 'node:path';

export const DEFAULT_BASE_URL = 'http://127.0.0.1:8000';
export const DEFAULT_REPO = join(homedir(), 'src', 'github', 'kriswill', 'dotfiles');
export const DEFAULT_KEY_FILE = join(homedir(), '.config', 'cognee', 'keys', 'dotfiles-sync');
export const DEFAULT_DATASET_ID_FILE = join(homedir(), '.config', 'cognee', 'dotfiles-knowledge.id');
export const DEFAULT_STATE_FILE = join(homedir(), '.local', 'state', 'okf-cognee-sync', 'state.json');
export const DEFAULT_ROOTS = ['knowledge', 'docs'] as const;

/** Bumped when the item text or metadata changes, so every doc is re-sent once. */
export const SECTION_FORMAT = 1;
export const ITEM_BUDGET = 1400;
/** Lead of a continuation item: the section's first sentence, capped. */
const LEAD_MAX = 220;
export const MAX_DOC_BYTES = 256 * 1024;
const REFERENCE_WEIGHT = 0.6;
const LIST_PAGE_SIZE = 1000;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const SECRET_PATTERNS = [
  /-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----/,
  /\b(?:sk-[A-Za-z0-9_-]{20,}|ghp_[A-Za-z0-9]{20,}|gho_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,})\b/,
];

export interface GitDoc {
  path: string; // repo-relative, e.g. "knowledge/hosts/mini.md" or "docs/helium.md"
  blobSha: string;
  folder: string; // e.g. "hosts", "decisions", "docs"
}

export interface Section {
  name: string; // upload file name, unique per dataset
  slug: string;
  index: number; // 1-based
  text: string;
}

export interface SyncState {
  datasetId?: string;
  commit?: string;
  roots?: string[];
  format?: number;
  manifestDigest?: string;
  complete?: boolean;
}

export interface SyncOptions {
  repo: string;
  ref: string;
  baseUrl: string;
  datasetId: string;
  datasetIdFile: string;
  keyFile: string;
  stateFile: string;
  roots: string[];
  batchSize: number;
  dryRun: boolean;
  status: boolean;
  reconcile: boolean;
  allowMissingConfig: boolean;
}

export function shouldIncludeDoc(path: string): boolean {
  if (!path.endsWith('.md')) return false;
  const parts = path.split('/');
  if (parts.some((p) => p.startsWith('_') || p.startsWith('.'))) return false;
  const base = parts[parts.length - 1];
  return base !== 'index.md' && base !== 'log.md';
}

export function folderOf(path: string): string {
  const parts = path.split('/');
  if (parts[0] === 'docs') return 'docs';
  return parts.length > 2 ? parts[1] : 'root';
}

function runGit(repo: string, args: string[]): Uint8Array {
  const proc = Bun.spawnSync(['git', '-C', repo, ...args], { stdout: 'pipe', stderr: 'pipe' });
  if (proc.exitCode !== 0) {
    const err = new TextDecoder().decode(proc.stderr).trim();
    throw new Error(`git ${args.join(' ')} failed (${proc.exitCode}): ${err}`);
  }
  return proc.stdout;
}

export function listGitDocs(repo: string, roots: readonly string[], ref = 'HEAD'): { commit: string; docs: GitDoc[] } {
  const commit = new TextDecoder().decode(runGit(repo, ['rev-parse', ref])).trim();
  const raw = new TextDecoder().decode(runGit(repo, ['ls-tree', '-r', '-z', ref, '--', ...roots]));
  const docs: GitDoc[] = [];
  for (const entry of raw.split('\0')) {
    const tab = entry.indexOf('\t');
    if (tab === -1) continue;
    const meta = entry.slice(0, tab).split(/\s+/);
    const path = entry.slice(tab + 1);
    if (meta[1] === 'blob' && shouldIncludeDoc(path)) docs.push({ path, blobSha: meta[2], folder: folderOf(path) });
  }
  docs.sort((a, b) => a.path.localeCompare(b.path));
  return { commit, docs };
}

export function readGitBlob(repo: string, doc: GitDoc, ref = 'HEAD'): string {
  return new TextDecoder().decode(runGit(repo, ['show', `${ref}:${doc.path}`]));
}

const bytes = (s: string) => Buffer.byteLength(s);
const slugify = (h: string) => h.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'section';

/** Pack paragraphs into pieces under the budget; a paragraph over it is split at sentence ends. */
export function pack(body: string, budget: number): string[] {
  const blocks: string[] = [];
  for (const b of body.split(/\n{2,}/)) {
    if (bytes(b) <= budget) {
      blocks.push(b);
      continue;
    }
    let cur = '';
    for (const s of b.split(/(?<=[.;:])\s+(?=[A-Z`*(\-])/)) {
      if (cur && bytes(cur) + bytes(s) + 1 > budget) {
        blocks.push(cur);
        cur = '';
      }
      cur = cur ? `${cur} ${s}` : s;
    }
    if (cur) blocks.push(cur);
  }
  const out: string[] = [];
  let cur = '';
  for (const b of blocks) {
    if (cur && bytes(cur) + bytes(b) + 2 > budget) {
      out.push(cur);
      cur = '';
    }
    cur = cur ? `${cur}\n\n${b}` : b;
  }
  if (cur.trim()) out.push(cur);
  return out;
}

/**
 * A dated run log rather than reference: a heading naming a build generation,
 * a measurement, or a date with a cold boot, reboot, SSH, checkpoint or
 * baseline (the boot investigations in docs/shell-startup-performance.md).
 */
export function isRunLog(heading: string): boolean {
  return (
    /\bgeneration \d+\b/i.test(heading) ||
    /\bmeasurement\b/i.test(heading) ||
    (/\b20\d\d-\d\d-\d\d\b/.test(heading) && /\b(cold boot|reboot|ssh|checkpoint|baseline)\b/i.test(heading))
  );
}

/** The first sentence of the section's first prose paragraph, for continuation items; '' if none fits. */
export function leadSentence(text: string): string {
  const para = text.split(/\n{2,}/).find((p) => /^[A-Za-z(*_]/.test(p) && !/^[-*] /.test(p));
  if (!para) return '';
  const first = para.replace(/\s*\n\s*/g, ' ').match(/^.*?[.!?](?=\s|$)/)?.[0] ?? '';
  return first && bytes(first) <= LEAD_MAX ? `${first} …\n\n` : '';
}

/** Split a doc into titled section items (frontmatter description leads the first one). */
export function splitDoc(path: string, raw: string): Section[] {
  const fm = raw.match(/^---\n([\s\S]*?)\n---\n/);
  const body = fm ? raw.slice(fm[0].length) : raw;
  const title = fm?.[1].match(/^title:\s*'?(.*?)'?$/m)?.[1] ?? body.match(/^# (.+)$/m)?.[1] ?? path;
  const desc =
    fm?.[1]
      .match(/^description:\s*'?([\s\S]*?)'?\n[a-z_]+:/m)?.[1]
      ?.replace(/''/g, "'")
      .replace(/\s*\n\s*/g, ' ') ?? '';
  const flat = path.replace(/\.md$/, '').replaceAll('/', '__');
  const out: Section[] = [];
  const parts = body.replace(/^# .+\n/, '').split(/^(?=## )/m);
  for (const [i, part] of parts.entries()) {
    const head = part.startsWith('## ') ? part.match(/^## (.+)$/m)![1] : 'Overview';
    if (isRunLog(head)) continue;
    let text = part.replace(/^## .+\n/, '').trim();
    if (i === 0 && desc) text = `${desc}\n\n${text}`.trim();
    if (!text) continue;
    const slug = slugify(head);
    const header = (suffix: string) => `# ${title} — ${head}${suffix}\nsource: ${path}#${slug}\n\n`;
    const lead = leadSentence(text);
    let pieces = pack(text, ITEM_BUDGET - bytes(header(' (99/99)')));
    if (pieces.length > 1 && lead) {
      pieces = pack(text, ITEM_BUDGET - bytes(header(' (99/99)')) - bytes(lead)).map((p, j) => (j === 0 ? p : lead + p));
    }
    for (const [j, p] of pieces.entries()) {
      const index = out.length + 1;
      out.push({
        name: `${flat}--${String(index).padStart(3, '0')}.md`,
        slug,
        index,
        text: `${header(pieces.length > 1 ? ` (${j + 1}/${pieces.length})` : '')}${p}\n`,
      });
    }
  }
  return out;
}

export function checkDoc(doc: GitDoc, raw: string): void {
  if (bytes(raw) > MAX_DOC_BYTES) throw new Error(`${doc.path} exceeds ${MAX_DOC_BYTES} bytes`);
  for (const pattern of SECRET_PATTERNS) {
    if (pattern.test(raw)) throw new Error(`Refused to upload ${doc.path}: matched a secret/key pattern`);
  }
}

export function manifestDigest(docs: readonly GitDoc[], roots: readonly string[]): string {
  const h = createHash('sha256');
  h.update(`format=${SECTION_FORMAT};roots=${[...roots].sort().join(',')}`);
  for (const doc of docs) h.update(`\n${doc.path}:${doc.blobSha}`);
  return h.digest('hex');
}

export interface RemoteDoc {
  ids: string[];
  blobSha: string; // '' when the items disagree or predate section metadata
  current: boolean; // every item is a section of SECTION_FORMAT with one blob sha
}

/** Group the items this sync owns (source under knowledge/ or docs/) by doc path. */
export function indexServerData(items: unknown[], roots: readonly string[]): Record<string, RemoteDoc> {
  const byPath: Record<string, { ids: string[]; shas: Set<string>; current: boolean }> = {};
  for (const raw of items) {
    if (!raw || typeof raw !== 'object') continue;
    const item = raw as Record<string, any>;
    const meta = (item.externalMetadata ?? item.external_metadata ?? {}) as Record<string, unknown>;
    const source = String(meta.source ?? '');
    const path = String(meta.path ?? source.split('#')[0]);
    if (!roots.some((r) => path.startsWith(`${r}/`))) continue;
    const g = (byPath[path] ??= { ids: [], shas: new Set(), current: true });
    g.ids.push(String(item.id));
    g.shas.add(String(meta.git_blob_sha ?? ''));
    if (meta.format !== SECTION_FORMAT) g.current = false;
  }
  const out: Record<string, RemoteDoc> = {};
  for (const [path, g] of Object.entries(byPath)) {
    const sha = g.shas.size === 1 ? [...g.shas][0] : '';
    out[path] = { ids: g.ids, blobSha: sha, current: g.current && sha !== '' };
  }
  return out;
}

/**
 * Plan a run. `isKnown(sha)` says whether this checkout has a blob: a doc stored in the current
 * format from a blob it has never seen came from a commit it hasn't pulled (another host ran the
 * sync from a newer checkout), so it is left alone rather than forgotten or replaced by an older
 * version; such docs are returned as `ahead`.
 */
export function planSync(
  docs: readonly GitDoc[],
  remote: Record<string, RemoteDoc>,
  sectionCount: (doc: GitDoc) => number,
  isKnown: (sha: string) => boolean = () => true,
): { upload: GitDoc[]; forget: Array<{ path: string; ids: string[] }>; unchanged: number; ahead: string[] } {
  const desired = new Map(docs.map((d) => [d.path, d]));
  const upload: GitDoc[] = [];
  const forget: Array<{ path: string; ids: string[] }> = [];
  const ahead: string[] = [];
  let unchanged = 0;
  for (const [path, r] of Object.entries(remote).sort()) {
    const doc = desired.get(path);
    if (r.current && r.blobSha !== doc?.blobSha && !isKnown(r.blobSha)) {
      ahead.push(path);
      continue;
    }
    if (!doc) forget.push({ path, ids: r.ids });
    else if (!r.current || r.blobSha !== doc.blobSha || r.ids.length !== sectionCount(doc)) forget.push({ path, ids: r.ids });
  }
  const stale = new Set(forget.map((f) => f.path));
  const skip = new Set(ahead);
  for (const doc of docs) {
    if (skip.has(doc.path)) continue;
    if (!remote[doc.path] || stale.has(doc.path)) upload.push(doc);
    else unchanged += 1;
  }
  return { upload, forget, unchanged, ahead };
}

async function readErrorDetail(resp: Response): Promise<string> {
  const raw = (await resp.text()).trim();
  if (!raw) return '';
  try {
    const parsed = JSON.parse(raw) as Record<string, unknown>;
    for (const key of ['detail', 'message', 'error']) {
      if (typeof parsed[key] === 'string' && (parsed[key] as string).trim()) return (parsed[key] as string).trim().slice(0, 300);
    }
  } catch {
    // plain text body
  }
  return raw.replace(/\s+/g, ' ').slice(0, 300);
}

export class CogneeClient {
  readonly baseUrl: string;
  readonly apiKey: string;
  readonly pollMs: number;

  constructor(baseUrl: string, apiKey: string, pollMs = Number(process.env.OKF_SYNC_POLL_MS ?? 10_000)) {
    this.baseUrl = baseUrl.replace(/\/+$/, '');
    this.apiKey = apiKey;
    this.pollMs = pollMs;
  }

  private async requestJson(
    method: string,
    path: string,
    init: { body?: BodyInit; headers?: Record<string, string>; timeoutMs?: number } = {},
  ): Promise<any> {
    const resp = await fetch(`${this.baseUrl}${path}`, {
      method,
      headers: { 'X-Api-Key': this.apiKey, ...(init.headers ?? {}) },
      body: init.body,
      signal: AbortSignal.timeout(init.timeoutMs ?? 30_000),
    });
    if (!resp.ok) {
      const detail = await readErrorDetail(resp);
      throw new Error(`${method} ${path} returned HTTP ${resp.status}${detail ? `: ${detail}` : ''}`);
    }
    const text = (await resp.text()).trim();
    return text ? JSON.parse(text) : null;
  }

  async listDatasetData(datasetId: string): Promise<unknown[]> {
    const all: unknown[] = [];
    for (let offset = 0; ; offset += LIST_PAGE_SIZE) {
      let res: unknown;
      try {
        res = await this.requestJson('GET', `/api/v1/datasets/${encodeURIComponent(datasetId)}/data?limit=${LIST_PAGE_SIZE}&offset=${offset}`);
      } catch (err) {
        if (err instanceof Error && err.message.includes('HTTP 404')) return all;
        throw err;
      }
      const page = Array.isArray(res) ? res : [];
      all.push(...page);
      if (page.length < LIST_PAGE_SIZE) return all;
    }
  }

  async forget(datasetId: string, dataId: string): Promise<void> {
    const r = await this.requestJson('POST', '/api/v1/forget', {
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ datasetId, dataId }),
      timeoutMs: 300_000,
    });
    if (r?.status !== 'success') throw new Error(`forget ${dataId}: ${JSON.stringify(r).slice(0, 200)}`);
  }

  /** One remember request carrying every item as its own part. */
  async remember(
    datasetId: string,
    items: Array<{ doc: GitDoc; section: Section; total: number; title: string; commit: string }>,
  ): Promise<unknown> {
    const form = new FormData();
    form.append('datasetId', datasetId);
    form.append('run_in_background', 'true');
    form.append('self_improvement', 'false');
    form.append('node_set', 'okf');
    form.append(
      'external_metadata',
      JSON.stringify(
        items.map(({ doc, section, total, commit }) => ({
          source: `${doc.path}#${section.slug}`,
          path: doc.path,
          section: section.index,
          sections: total,
          format: SECTION_FORMAT,
          git_blob_sha: doc.blobSha,
          git_commit: commit,
          importance_weight: REFERENCE_WEIGHT,
          node_set: [doc.folder],
        })),
      ),
    );
    for (const { section } of items) {
      form.append('data', new Blob([section.text], { type: 'text/markdown; charset=utf-8' }), section.name);
    }
    return this.requestJson('POST', '/api/v1/remember', { body: form, timeoutMs: 300_000 });
  }

  /** One improve for the whole load, without conflict review (docs aren't dated claims). Returns its ticket. */
  async improve(datasetId: string): Promise<string> {
    const r = await this.requestJson('POST', '/api/v1/improve', {
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ dataset_id: datasetId, run_in_background: true, review_conflicts: false }),
      timeoutMs: 300_000,
    });
    if (!r?.operation_id) throw new Error(`improve gave no ticket: ${JSON.stringify(r).slice(0, 200)}`);
    return String(r.operation_id);
  }

  /** Poll an improve ticket until it is finished; 'errored' when a stage failed. */
  async waitImprove(ticket: string, timeoutMs = 3_600_000): Promise<'completed' | 'errored' | 'running'> {
    const deadline = Date.now() + timeoutMs;
    while (Date.now() < deadline) {
      await Bun.sleep(this.pollMs);
      let s: any = null;
      try {
        s = await this.requestJson('GET', `/api/v1/improve/${encodeURIComponent(ticket)}`, { timeoutMs: 20_000 });
      } catch {
        continue;
      }
      if (s?.state !== 'finished') continue;
      const stages = [...(s.result?.stages ?? [])];
      return s.result?.error || stages.some((x: any) => x?.status === 'errored') ? 'errored' : 'completed';
    }
    return 'running';
  }

  /**
   * Wait until a batch is in and processed: the dataset lists at least `owned` items of ours,
   * and the status reads COMPLETED on two polls in a row after that. The status alone can't be
   * trusted: a remember waiting in the server's queue leaves the previous run's COMPLETED
   * showing (seen 2026-12-02, when two batches were reported done before they were ingested).
   */
  async waitProcessed(
    datasetId: string,
    roots: readonly string[],
    owned: number,
    timeoutMs = 3_600_000,
  ): Promise<'completed' | 'errored' | 'running'> {
    const deadline = Date.now() + timeoutMs;
    let done = 0;
    while (Date.now() < deadline) {
      await Bun.sleep(this.pollMs);
      let status = '';
      let have = 0;
      try {
        const parsed = await this.requestJson('GET', `/api/v1/datasets/status?dataset=${encodeURIComponent(datasetId)}`, { timeoutMs: 15_000 });
        status = String(parsed?.[datasetId] ?? '').toUpperCase();
        have = Object.values(indexServerData(await this.listDatasetData(datasetId), roots)).reduce((n, r) => n + r.ids.length, 0);
      } catch {
        // retry until the deadline
      }
      if (status.includes('ERRORED') || status.includes('FAILED')) return 'errored';
      done = have >= owned && status.endsWith('COMPLETED') ? done + 1 : 0;
      if (done >= 2) return 'completed';
    }
    return 'running';
  }
}

function loadState(path: string): SyncState {
  if (!existsSync(path)) return {};
  try {
    const parsed = JSON.parse(readFileSync(path, 'utf8'));
    return parsed && typeof parsed === 'object' ? (parsed as SyncState) : {};
  } catch {
    return {};
  }
}

function saveState(path: string, state: SyncState): void {
  mkdirSync(dirname(path), { recursive: true });
  const tmp = `${path}.tmp`;
  writeFileSync(tmp, `${JSON.stringify(state, null, 2)}\n`, 'utf8');
  chmodSync(tmp, 0o600);
  renameSync(tmp, path);
}

function expandHome(p: string): string {
  return p.startsWith('~/') ? join(homedir(), p.slice(2)) : p;
}

/** A bare key file (mini's dotfiles-sync key) or an env file with a COGNEE_API_KEY= line. */
export function readKey(path: string): string {
  const text = readFileSync(path, 'utf8');
  const line = text.split('\n').find((l) => l.startsWith('COGNEE_API_KEY='));
  return (line ? line.slice('COGNEE_API_KEY='.length) : text).trim().replace(/^"|"$/g, '');
}

export function parseArgs(argv: string[]): SyncOptions {
  const opts: SyncOptions = {
    repo: process.env.OKF_SYNC_REPO ?? DEFAULT_REPO,
    ref: 'HEAD',
    baseUrl: process.env.COGNEE_BASE_URL ?? DEFAULT_BASE_URL,
    datasetId: process.env.COGNEE_DATASET_ID ?? '',
    datasetIdFile: process.env.COGNEE_DATASET_ID_FILE ?? DEFAULT_DATASET_ID_FILE,
    keyFile: process.env.COGNEE_API_KEY_FILE ?? DEFAULT_KEY_FILE,
    stateFile: process.env.OKF_SYNC_STATE_FILE ?? DEFAULT_STATE_FILE,
    roots: [...DEFAULT_ROOTS],
    batchSize: 1000,
    dryRun: false,
    status: false,
    reconcile: false,
    allowMissingConfig: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    const next = () => {
      if (i + 1 >= argv.length) throw new Error(`Missing value for ${arg}`);
      i += 1;
      return argv[i];
    };
    switch (arg) {
      case '--repo': opts.repo = next(); break;
      case '--ref': opts.ref = next(); break;
      case '--base-url': opts.baseUrl = next(); break;
      case '--dataset-id': opts.datasetId = next(); break;
      case '--dataset-id-file': opts.datasetIdFile = next(); break;
      case '--key-file': opts.keyFile = next(); break;
      case '--state-file': opts.stateFile = next(); break;
      case '--root': opts.roots = next().split(',').map((r) => r.trim().replace(/\/+$/, '')).filter(Boolean); break;
      case '--batch-size': opts.batchSize = Number.parseInt(next(), 10); break;
      case '--dry-run': opts.dryRun = true; break;
      case '--status': opts.status = true; break;
      case '--reconcile': opts.reconcile = true; break;
      case '--allow-missing-config': opts.allowMissingConfig = true; break;
      case '-h':
      case '--help':
        console.log(
          'Usage: okf-cognee-sync [--repo DIR] [--ref REF] [--base-url URL] [--dataset-id UUID] [--dataset-id-file PATH] [--key-file PATH] [--state-file PATH] [--root knowledge,docs] [--batch-size N] [--dry-run] [--status] [--reconcile] [--allow-missing-config]',
        );
        process.exit(0);
      default:
        throw new Error(`Unknown argument: ${arg}`);
    }
  }
  return opts;
}

export async function runSync(opts: SyncOptions): Promise<number> {
  const repo = resolve(expandHome(opts.repo));
  const keyPath = expandHome(opts.keyFile);
  const statePath = expandHome(opts.stateFile);
  const idFile = expandHome(opts.datasetIdFile);

  let datasetId = opts.datasetId.trim();
  if (!datasetId && idFile && existsSync(idFile)) datasetId = readFileSync(idFile, 'utf8').trim();
  if (!datasetId) {
    if (opts.allowMissingConfig) {
      console.error('okf-cognee-sync: dataset_id not configured; skipping.');
      return 0;
    }
    console.error('okf-cognee-sync: --dataset-id (or COGNEE_DATASET_ID) is required.');
    return 2;
  }
  if (!UUID_RE.test(datasetId)) throw new Error(`Invalid dataset UUID: ${JSON.stringify(datasetId)}`);
  if (!existsSync(keyPath)) {
    if (opts.allowMissingConfig) {
      console.error(`okf-cognee-sync: key file ${keyPath} absent; skipping.`);
      return 0;
    }
    console.error(`okf-cognee-sync: key file not found: ${keyPath}`);
    return 2;
  }
  const apiKey = readKey(keyPath);
  if (!apiKey) {
    console.error(`okf-cognee-sync: key file is empty: ${keyPath}`);
    return 2;
  }

  const { commit, docs } = listGitDocs(repo, opts.roots, opts.ref);
  const digest = manifestDigest(docs, opts.roots);
  const state = loadState(statePath);
  if (!opts.dryRun && !opts.status && !opts.reconcile && state.datasetId === datasetId && state.manifestDigest === digest && state.complete === true) {
    console.log(`okf-cognee-sync: up to date (${docs.length} docs @ ${commit.slice(0, 8)})`);
    return 0;
  }

  // Split every doc once; the plan compares section counts as well as blob shas.
  const split = new Map<string, { title: string; sections: Section[] }>();
  for (const doc of docs) {
    const raw = readGitBlob(repo, doc, opts.ref);
    checkDoc(doc, raw);
    const sections = splitDoc(doc.path, raw);
    split.set(doc.path, { title: sections[0]?.text.match(/^# (.+?) — /)?.[1] ?? doc.path, sections });
  }

  const client = new CogneeClient(opts.baseUrl, apiKey);
  const listed = await client.listDatasetData(datasetId);
  const remote = indexServerData(listed, opts.roots);
  const isKnown = (sha: string) => !!sha && Bun.spawnSync(['git', '-C', repo, 'cat-file', '-e', sha]).exitCode === 0;
  const { upload, forget, unchanged, ahead } = planSync(docs, remote, (d) => split.get(d.path)!.sections.length, isKnown);
  if (ahead.length) console.log(`okf-cognee-sync: ${ahead.length} doc(s) in the store come from commits this checkout doesn't have; left alone: ${ahead.join(', ')}`);
  const ownItems = Object.values(remote).reduce((n, r) => n + r.ids.length, 0);
  const uploadItems = upload.reduce((n, d) => n + split.get(d.path)!.sections.length, 0);
  const forgetItems = forget.reduce((n, f) => n + f.ids.length, 0);
  const summary = `commit=${commit.slice(0, 8)} docs=${docs.length} items_owned=${ownItems} foreign=${listed.length - ownItems} upload_docs=${upload.length} (${uploadItems} items) forget_docs=${forget.length} (${forgetItems} items) unchanged=${unchanged}`;

  if (opts.status || opts.dryRun) {
    console.log(`okf-cognee-sync: ${summary}`);
    if (opts.dryRun) {
      for (const f of forget) console.log(`  - forget ${f.path} (${f.ids.length} items)`);
      for (const d of upload) console.log(`  + upload ${d.path} (${split.get(d.path)!.sections.length} items)`);
    }
    return opts.status && (upload.length || forget.length) ? 1 : 0;
  }

  for (const f of forget) {
    console.log(`okf-cognee-sync: forgetting ${f.path} (${f.ids.length} items)`);
    for (const id of f.ids) {
      await client.forget(datasetId, id);
      await Bun.sleep(Math.min(1000, client.pollMs / 10));
    }
  }

  const queue = upload.flatMap((doc) => {
    const { title, sections } = split.get(doc.path)!;
    return sections.map((section) => ({ doc, section, total: sections.length, title, commit }));
  });
  const batchSize = Math.max(1, opts.batchSize);
  for (let i = 0; i < queue.length; i += batchSize) {
    const batch = queue.slice(i, i + batchSize);
    console.log(`okf-cognee-sync: remembering items ${i + 1}-${i + batch.length} of ${queue.length}`);
    await client.remember(datasetId, batch);
    const outcome = await client.waitProcessed(datasetId, opts.roots, ownItems - forgetItems + i + batch.length);
    console.log(`okf-cognee-sync: processing ${outcome}`);
    if (outcome !== 'completed') {
      saveState(statePath, { datasetId, commit, roots: opts.roots, format: SECTION_FORMAT, manifestDigest: '', complete: false });
      return 1;
    }
  }

  if (queue.length || forgetItems) {
    const ticket = await client.improve(datasetId);
    console.log(`okf-cognee-sync: improve (no conflict review) ${ticket}`);
    const improved = await client.waitImprove(ticket);
    console.log(`okf-cognee-sync: improve ${improved}`);
    if (improved !== 'completed') {
      saveState(statePath, { datasetId, commit, roots: opts.roots, format: SECTION_FORMAT, manifestDigest: '', complete: false });
      return 1;
    }
  }

  const after = indexServerData(await client.listDatasetData(datasetId), opts.roots);
  const check = planSync(docs, after, (d) => split.get(d.path)!.sections.length, isKnown);
  const complete = check.upload.length === 0 && check.forget.length === 0;
  saveState(statePath, { datasetId, commit, roots: opts.roots, format: SECTION_FORMAT, manifestDigest: complete ? digest : '', complete });
  console.log(`okf-cognee-sync: done (uploaded ${uploadItems} items from ${upload.length} docs, forgot ${forgetItems} items, complete=${complete})`);
  return complete ? 0 : 1;
}

if (import.meta.main) {
  try {
    process.exit(await runSync(parseArgs(process.argv.slice(2))));
  } catch (err) {
    console.error(`okf-cognee-sync: error: ${err instanceof Error ? err.message : String(err)}`);
    process.exit(1);
  }
}
