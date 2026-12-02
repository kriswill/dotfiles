import { afterEach, beforeAll, describe, expect, test } from 'bun:test';
import { randomUUID } from 'node:crypto';
import { mkdirSync, mkdtempSync, rmSync, unlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';

import {
  ITEM_BUDGET,
  SECTION_FORMAT,
  checkDoc,
  folderOf,
  isRunLog,
  parseArgs,
  planSync,
  readKey,
  runSync,
  shouldIncludeDoc,
  splitDoc,
} from './okf-cognee-sync.ts';

const tempDirs: string[] = [];

beforeAll(() => {
  process.env.OKF_SYNC_POLL_MS = '2';
});

afterEach(() => {
  while (tempDirs.length > 0) rmSync(tempDirs.pop()!, { recursive: true, force: true });
});

function git(repo: string, args: string[]): void {
  const proc = Bun.spawnSync(['git', '-C', repo, ...args], { stdout: 'pipe', stderr: 'pipe' });
  if (proc.exitCode !== 0) throw new Error(`git ${args.join(' ')} failed: ${new TextDecoder().decode(proc.stderr)}`);
}

function writeFile(root: string, rel: string, content: string): void {
  const target = join(root, rel);
  mkdirSync(dirname(target), { recursive: true });
  writeFileSync(target, content, 'utf8');
}

function newRepo(): { root: string; repo: string } {
  const root = mkdtempSync(join(tmpdir(), 'okf-cognee-sync-test-'));
  tempDirs.push(root);
  const repo = join(root, 'repo');
  mkdirSync(repo, { recursive: true });
  git(repo, ['init', '-q']);
  git(repo, ['config', 'user.email', 'test@example.com']);
  git(repo, ['config', 'user.name', 'Test']);
  git(repo, ['config', 'commit.gpgsign', 'false']);
  return { root, repo };
}

/** A mock Cognee: paged listing, multipart remember with per-part metadata, JSON forget, status. */
function mockCognee(datasetId: string, items: Map<string, Record<string, unknown>>, lagPolls = 0) {
  // lagPolls > 0: a remember sits queued, invisible, for that many status polls while the status keeps
  // reading COMPLETED, as a busy server does.
  let pending: Array<[string, Record<string, unknown>]> = [];
  let polls = 0;
  const requests: Array<{ method: string; path: string }> = [];
  const offsets: number[] = [];
  const improves: Array<Record<string, unknown>> = [];
  const server = Bun.serve({
    port: 0,
    async fetch(req) {
      const url = new URL(req.url);
      requests.push({ method: req.method, path: url.pathname });
      if (req.method === 'GET' && url.pathname === `/api/v1/datasets/${datasetId}/data`) {
        const limit = Number(url.searchParams.get('limit') ?? '100');
        const offset = Number(url.searchParams.get('offset') ?? '0');
        offsets.push(offset);
        return Response.json([...items.values()].slice(offset, offset + limit));
      }
      if (req.method === 'GET' && url.pathname === '/api/v1/datasets/status') {
        if (pending.length && ++polls >= lagPolls) {
          for (const [id, item] of pending) items.set(id, item);
          pending = [];
        }
        return Response.json({ [datasetId]: 'DATASET_PROCESSING_COMPLETED' });
      }
      if (req.method === 'POST' && url.pathname === '/api/v1/remember') {
        polls = 0;
        const form = await req.formData();
        const metas = JSON.parse(String(form.get('external_metadata'))) as Array<Record<string, unknown>>;
        const parts = form.getAll('data') as File[];
        expect(parts.length).toBe(metas.length);
        expect(form.getAll('node_set')).toEqual(['okf']);
        expect(form.get('self_improvement')).toBe('false');
        for (const [i, meta] of metas.entries()) {
          const id = randomUUID();
          const { node_set, importance_weight, ...rest } = meta;
          const item = { id, name: parts[i].name, text: await parts[i].text(), externalMetadata: { ...rest, node_set: ['okf', ...(node_set as string[])] }, importanceWeight: importance_weight };
          if (lagPolls > 0) pending.push([id, item]);
          else items.set(id, item);
        }
        return Response.json({ status: 'running' });
      }
      if (req.method === 'POST' && url.pathname === '/api/v1/improve') {
        improves.push((await req.json()) as Record<string, unknown>);
        return Response.json({ operation_id: `op-${improves.length}`, status: 'running' });
      }
      if (req.method === 'GET' && url.pathname.startsWith('/api/v1/improve/')) {
        return Response.json({ state: 'finished', result: { stages: [{ stage: 'global_context_index', status: 'completed' }] } });
      }
      if (req.method === 'POST' && url.pathname === '/api/v1/forget') {
        const { datasetId: ds, dataId } = (await req.json()) as { datasetId: string; dataId: string };
        expect(ds).toBe(datasetId);
        items.delete(dataId);
        return Response.json({ status: 'success' });
      }
      return Response.json({ detail: 'not found' }, { status: 404 });
    },
  });
  return { server, requests, offsets, improves };
}

describe('okf-cognee-sync selection and splitting', () => {
  test('selects Markdown docs under the roots, minus generated files', () => {
    expect(shouldIncludeDoc('knowledge/patterns/dendritic-modules.md')).toBe(true);
    expect(shouldIncludeDoc('docs/helium.md')).toBe(true);
    expect(shouldIncludeDoc('docs/svelt/manual.md')).toBe(true);
    expect(shouldIncludeDoc('knowledge/patterns/index.md')).toBe(false);
    expect(shouldIncludeDoc('knowledge/decisions/log.md')).toBe(false);
    expect(shouldIncludeDoc('knowledge/_okflight/scripts/main.md')).toBe(false);
    expect(shouldIncludeDoc('docs/nrs-pipeline.html')).toBe(false);
    expect(folderOf('knowledge/hosts/mini.md')).toBe('hosts');
    expect(folderOf('knowledge/okf-profile.md')).toBe('root');
    expect(folderOf('docs/svelt/manual.md')).toBe('docs');
  });

  test('treats dated boot and measurement runs as run logs, not reference', () => {
    expect(isRunLog('K cold boot: generation 288 (2026-11-13)')).toBe(true);
    expect(isRunLog('K fresh SSH follow-up (2026-11-14)')).toBe(true);
    expect(isRunLog('Baseline (before fixes, 2026-07-16)')).toBe(true);
    expect(isRunLog('External command-readiness measurement')).toBe(true);
    expect(isRunLog('Early-boot fixes (2026-11-13)')).toBe(false);
    expect(isRunLog('Follow-up: keep aws-lc vendored (2026-10-31)')).toBe(false);
    expect(isRunLog('Gotchas')).toBe(false);
  });

  test('splits at ## into titled items under the budget, leading continuations with the first sentence', () => {
    const long = Array.from({ length: 12 }, (_, i) => `Paragraph ${i} explains one more detail of the wiring here. `.repeat(3).trim()).join('\n\n');
    const raw = [
      '---',
      'type: Module',
      'title: Mini Host',
      "description: 'What mini is.'",
      'tags: [host]',
      '---',
      '',
      'Intro text.',
      '',
      '## Wiring',
      '',
      long,
      '',
      '## K cold boot: generation 9 (2026-11-13)',
      '',
      'Timings that belong in a log.',
      '',
    ].join('\n');
    const items = splitDoc('knowledge/hosts/mini.md', raw);
    expect(items[0].text.startsWith('# Mini Host — Overview\nsource: knowledge/hosts/mini.md#overview\n\nWhat mini is.\n\nIntro text.')).toBe(true);
    const wiring = items.filter((s) => s.slug === 'wiring');
    expect(wiring.length).toBeGreaterThan(1);
    expect(wiring[0].text.startsWith('# Mini Host — Wiring (1/')).toBe(true);
    expect(wiring[1].text).toContain('\n\nParagraph 0 explains one more detail of the wiring here. …\n\n');
    for (const s of items) expect(Buffer.byteLength(s.text)).toBeLessThanOrEqual(ITEM_BUDGET + 10);
    expect(items.some((s) => s.text.includes('Timings that belong in a log'))).toBe(false);
    expect(items.map((s) => s.index)).toEqual(items.map((_, i) => i + 1));
    expect(new Set(items.map((s) => s.name)).size).toBe(items.length);
  });

  test('refuses docs that look like they hold a secret, and reads bare or env key files', () => {
    const doc = { path: 'knowledge/hosts/mini.md', blobSha: 'abc', folder: 'hosts' };
    expect(() => checkDoc(doc, '-----BEGIN OPENSSH PRIVATE KEY-----\nabc')).toThrow();
    expect(() => checkDoc(doc, 'token=sk-1234567890abcdefghijklmnop')).toThrow();
    expect(() => checkDoc(doc, 'Plain text.')).not.toThrow();
    const dir = mkdtempSync(join(tmpdir(), 'okf-key-'));
    tempDirs.push(dir);
    writeFileSync(join(dir, 'bare'), 'abc123\n');
    writeFileSync(join(dir, 'env'), 'COGNEE_API_KEY=def456\n');
    expect(readKey(join(dir, 'bare'))).toBe('abc123');
    expect(readKey(join(dir, 'env'))).toBe('def456');
  });
});

describe('okf-cognee-sync end-to-end against mock Cognee', () => {
  test('seeds sections, no-ops, replaces a changed doc, forgets a removed one, reconciles without state', async () => {
    const { root, repo } = newRepo();
    writeFile(repo, 'knowledge/patterns/index.md', '# Patterns\n');
    writeFile(repo, 'knowledge/patterns/log.md', '# Log\n');
    writeFile(repo, 'knowledge/patterns/p1.md', '---\ntype: Pattern\ntitle: P1\n---\nPattern one.\n\n## How\n\nLike this.\n');
    writeFile(repo, 'knowledge/hosts/mini.md', '---\ntype: Host\ntitle: Mini\n---\nMini host.\n');
    writeFile(repo, 'docs/tool.md', '# Tool manual\n\nAbout the tool.\n\n## Use\n\nRun it.\n');
    writeFile(repo, 'docs/tool.html', '<p>render</p>');
    git(repo, ['add', '.']);
    git(repo, ['commit', '-q', '-m', 'init']);
    writeFile(repo, 'knowledge/hosts/dirty.md', 'uncommitted');

    const datasetId = randomUUID();
    const keyFile = join(root, 'key');
    const stateFile = join(root, 'state.json');
    writeFileSync(keyFile, 'test-api-key\n', 'utf8');
    const items = new Map<string, Record<string, unknown>>();
    const { server, requests, improves } = mockCognee(datasetId, items);
    const argv = ['--repo', repo, '--base-url', `http://127.0.0.1:${server.port}`, '--dataset-id', datasetId, '--key-file', keyFile, '--state-file', stateFile];
    const paths = () => new Set([...items.values()].map((d) => (d.externalMetadata as Record<string, unknown>).path));
    try {
      // 1. Seed: p1 (2 sections), mini (1), tool (2); no index/log/html/dirty.
      expect(await runSync(parseArgs(argv))).toBe(0);
      expect(paths()).toEqual(new Set(['knowledge/patterns/p1.md', 'knowledge/hosts/mini.md', 'docs/tool.md']));
      expect(items.size).toBe(5);
      const one = [...items.values()].find((d) => (d.externalMetadata as any).path === 'knowledge/hosts/mini.md')!;
      expect(one.externalMetadata).toMatchObject({ source: 'knowledge/hosts/mini.md#overview', section: 1, sections: 1, format: SECTION_FORMAT, node_set: ['okf', 'hosts'] });
      expect(one.importanceWeight).toBe(0.6);
      expect(String(one.text).startsWith('# Mini — Overview\nsource: knowledge/hosts/mini.md#overview')).toBe(true);
      expect(requests.filter((r) => r.path === '/api/v1/remember')).toHaveLength(1);
      expect(improves).toEqual([{ dataset_id: datasetId, run_in_background: true, review_conflicts: false }]);

      // 2. Unchanged: no HTTP at all.
      requests.length = 0;
      expect(await runSync(parseArgs(argv))).toBe(0);
      expect(requests).toEqual([]);
      expect(improves).toHaveLength(1);

      // 3. Change mini, remove p1: mini's item replaced, p1's two forgotten, tool untouched.
      const toolIds = [...items.values()].filter((d) => (d.externalMetadata as any).path === 'docs/tool.md').map((d) => d.id);
      writeFile(repo, 'knowledge/hosts/mini.md', '---\ntype: Host\ntitle: Mini\n---\nUpdated mini.\n');
      unlinkSync(join(repo, 'knowledge/patterns/p1.md'));
      unlinkSync(join(repo, 'knowledge/hosts/dirty.md'));
      git(repo, ['add', '-A']);
      git(repo, ['commit', '-q', '-m', 'update and delete']);
      requests.length = 0;
      expect(await runSync(parseArgs(argv))).toBe(0);
      expect(paths()).toEqual(new Set(['knowledge/hosts/mini.md', 'docs/tool.md']));
      expect([...items.values()].some((d) => String(d.text).includes('Updated mini.'))).toBe(true);
      expect(requests.filter((r) => r.path === '/api/v1/forget')).toHaveLength(3);
      for (const id of toolIds) expect(items.has(String(id))).toBe(true);

      // 4. Lost state: reconcile finds nothing to write.
      unlinkSync(stateFile);
      requests.length = 0;
      expect(await runSync(parseArgs(argv))).toBe(0);
      expect(requests.some((r) => r.method === 'POST')).toBe(false);
    } finally {
      server.stop(true);
    }
  });

  test('leaves notes and other items alone, replaces legacy whole-doc items, and pages the listing', async () => {
    const { root, repo } = newRepo();
    writeFile(repo, 'knowledge/hosts/mini.md', '---\ntype: Host\ntitle: Mini\n---\nMini host.\n');
    git(repo, ['add', '.']);
    git(repo, ['commit', '-q', '-m', 'init']);

    const datasetId = randomUUID();
    const keyFile = join(root, 'key');
    const stateFile = join(root, 'state.json');
    writeFileSync(keyFile, 'COGNEE_API_KEY=test-api-key\n', 'utf8');
    const items = new Map<string, Record<string, unknown>>();
    const foreign = new Set<string>();
    const add = (item: Record<string, unknown>, isForeign = true) => {
      const id = randomUUID();
      items.set(id, { id, ...item });
      if (isForeign) foreign.add(id);
      return id;
    };
    add({ name: 'hc-send', externalMetadata: { source: 'memory/notes/hc-send.md', node_set: ['dotfiles_notes', 'lesson'] } });
    add({ name: 'text_5d41402abc', externalMetadata: { node_set: ['user_sessions_from_cache'] } });
    add({ name: 'lookalike', externalMetadata: { source: 'knowledgebase/x.md' } });
    for (let i = 0; i < 1000; i++) add({ name: `text_${i}` });
    const legacy = add({ name: 'hosts__mini', externalMetadata: { source: 'knowledge/hosts/mini.md', relpath: 'hosts/mini.md', git_blob_sha: 'old' } }, false);

    const { server, offsets } = mockCognee(datasetId, items);
    const argv = ['--repo', repo, '--base-url', `http://127.0.0.1:${server.port}`, '--dataset-id', datasetId, '--key-file', keyFile, '--state-file', stateFile];
    try {
      expect(await runSync(parseArgs(argv))).toBe(0);
      expect(offsets).toContain(1000);
      expect(items.has(legacy)).toBe(false);
      for (const id of foreign) expect(items.has(id)).toBe(true);
      const ours = [...items.values()].filter((d) => !foreign.has(String(d.id)));
      expect(ours.map((d) => (d.externalMetadata as any).source)).toEqual(['knowledge/hosts/mini.md#overview']);

      offsets.length = 0;
      expect(await runSync(parseArgs(argv))).toBe(0);
      expect(offsets).toEqual([]);
    } finally {
      server.stop(true);
    }
  });
  test('waits for a queued batch to be listed before trusting a COMPLETED status', async () => {
    const { root, repo } = newRepo();
    for (let i = 0; i < 5; i++) writeFile(repo, `knowledge/hosts/h${i}.md`, `---\ntype: Host\ntitle: H${i}\n---\nHost ${i}.\n`);
    git(repo, ['add', '.']);
    git(repo, ['commit', '-q', '-m', 'init']);
    const datasetId = randomUUID();
    const keyFile = join(root, 'key');
    writeFileSync(keyFile, 'k\n', 'utf8');
    const items = new Map<string, Record<string, unknown>>();
    const { server } = mockCognee(datasetId, items, 3);
    const argv = ['--repo', repo, '--base-url', `http://127.0.0.1:${server.port}`, '--dataset-id', datasetId, '--key-file', keyFile, '--state-file', join(root, 'state.json'), '--batch-size', '2'];
    try {
      expect(await runSync(parseArgs(argv))).toBe(0);
      expect(items.size).toBe(5);
    } finally {
      server.stop(true);
    }
  });
  test('leaves docs stored from a blob this checkout lacks (another host is ahead)', () => {
    const docs = [
      { path: 'knowledge/hosts/mini.md', blobSha: 'aaa', folder: 'hosts' },
      { path: 'knowledge/hosts/k.md', blobSha: 'bbb', folder: 'hosts' },
    ];
    const remote = {
      'knowledge/hosts/mini.md': { ids: ['m1'], blobSha: 'newer', current: true },
      'knowledge/hosts/new.md': { ids: ['n1'], blobSha: 'unseen', current: true },
      'knowledge/hosts/k.md': { ids: ['k1'], blobSha: 'older', current: true },
    };
    const known = new Set(['aaa', 'bbb', 'older']);
    const plan = planSync(docs, remote, () => 1, (sha) => known.has(sha));
    expect(plan.ahead.sort()).toEqual(['knowledge/hosts/mini.md', 'knowledge/hosts/new.md']);
    expect(plan.forget).toEqual([{ path: 'knowledge/hosts/k.md', ids: ['k1'] }]);
    expect(plan.upload.map((d) => d.path)).toEqual(['knowledge/hosts/k.md']);
  });
});
