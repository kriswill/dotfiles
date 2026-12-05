---
name: dotfiles-memory
description: Write, check, sync and measure this repo's agent memory — the notes in memory/notes/ that the Cognee store `dotfiles` holds and every prompt here recalls from. Use when a session learns something a later session should act on (a decision or preference of Kris's, a lesson that cost time, a non-obvious how-it-works, a reference), when asked to "remember this", "save what we learned", "write a memory note", "forget/retire a note", "sync memory" or "evaluate memory", and before ending a session that found something durable. In this repo it replaces the cognee-memory plugin's remember tool and skill, and Claude's own auto-memory for repo facts.
---

# Dotfiles memory

Memory here is curated, not captured. The plugin captures nothing
(`COGNEE_CAPTURE=off`); a note exists because a session decided a later one
needs it. Read `memory/README.md` for the policy and note format before
writing your first note in a session.

## Write a note

1. Decide it's worth it: would a later session, on any host or harness, act
   differently for having it? Status, progress, tool output and anything git or
   `knowledge/` already records don't qualify. Work-project knowledge doesn't
   belong in this store.
2. Look for an existing note first:
   `grep -ril '<term>' memory/notes/`. A refined fact is edited in place (id
   kept, `date:` moved, history inline); a reversed one is superseded (new note
   under a new filename with `supersedes:`, old file moved to `memory/retired/`); a related one gets
   `see-also:`. Details: "Keeping notes true" in `memory/README.md`.
3. Create `memory/notes/<kebab-name>.md`: YAML front matter (`---`, then
   `title` naming the symptom or term someone would search for, `kind`,
   `date` and `source`, then `---`), then a body of one finding, with no
   `# heading` of its own. Keep the file under about 1,100 bytes.
   Single-quote a front-matter value that contains `: `, as most titles do
   (the format is in `memory/README.md`). Cite repo files as
   `path#heading`, never `path:line`, and don't restate a doc: point at it.
4. Append a question to `memory/questions.jsonl` that a later session might
   ask, as one JSON line with the note's id in `expect` (`set`: `note`) and no
   `id`: `notes.ts ids` adds one.

```sh
S=.agents/skills/dotfiles-memory/scripts
$S/notes.ts ids        # adds the id to the front matter
$S/notes.ts check      # must pass
```

5. Commit the note with the work it came from (no `[skip ci]` needed:
   `memory/` is outside CI's paths). Pull updates and coordinate a single
   writer across sessions and hosts. Preview with `$S/notes.ts sync --dry-run`.
   Check for `0 other` items and the intended changes before running
   `$S/notes.ts sync`. Sync reads HEAD, so uncommitted notes aren't sent.
   It waits until the store has processed the load; `--no-wait` skips that.

Pushing still needs Kris's go-ahead like any other push.

## Edit duty

When your work changes a file, run `grep -rl '<path>' memory/notes/` and,
in the same commit, update, supersede or re-verify every note that cites it.
Re-verifying adds or updates `verified: <date> <commit>`. `$S/notes.ts stale`
lists notes whose cited files changed since they were last verified, and
`check` counts them.

## Docs stay in the repo

The store holds notes only. `knowledge/` and `docs/` are not in it: read and
search them in the checkout (`rg`, `knowledge/index.md`, the manuals). A
note that rests on a doc names it in `source:` (`source:
knowledge/decisions/x.md`), so recall points the reader at the file instead of
restating it. To search the notes on purpose rather than through per-prompt
recall:

```sh
$S/search.ts hc send to another agent        # notes: vector + keyword, 4 each
$S/search.ts -k 6 --json sops key rotation
```

## Measure

`$S/eval.ts` scores `memory/questions.jsonl` against the store and writes
`memory/results/<date>-<store>.json`. Run it before and after changing notes
in bulk, recall settings (`COGNEE_RECALL_*` in `.claude/settings.json` or
`.codex/config.toml`) or the
server, and commit the result. `--sets note,two` limits it to note
questions; `--dataset ID` scores another store. A run is `NAME[@NODESET]-K`:
`chunks@dotfiles_notes-6` is what per-prompt recall does, and
`merged@dotfiles_notes-4` is what `search.ts` does.

The score covers retrieval. For recall settings or plugin changes, check
the context delivered to a fresh session as well. At the end of a Codex
session, apply the note criteria here as part of wrapping up the work.

## Gotchas

- Sync manages only items whose metadata `source` starts with
  `memory/notes/`.
- Keep the commits used for syncing in Git history. A stored version whose
  blob is outside HEAD's note history is preserved even after a fetch. Pull
  the commits, then preview again when sync reports a `keep` warning.
- A big load blocks the store. Every `remember` ends with an improve whose
  conflict review holds the dataset's lock, and searches wait for a server
  slot, so recall can time out and other writes queue until it drains. For bulk
  loads send `self_improvement=false` and finish with one improve that has
  `review_conflicts: false`, and check the store's
  item count, not only its status, before calling a load done.
- Keyword search (`CHUNKS_LEXICAL`) refuses a node-set filter with a 422, so
  `search.ts` and `eval.ts` over-fetch it and filter by each hit's
  `belongs_to_set`.
- Forgetting needs delete on the store. A 403 from `/api/v1/forget` means the
  session's account lacks it: ask mini's cognee-manager, don't work around it.
- The key comes from `COGNEE_ENV_FILE` (the sops-rendered
  `/run/secrets/rendered/cognee-dotfiles.env`); the scripts never print it.
- Run the scripts directly (`$S/notes.ts`), not as `bun $S/notes.ts`: their
  shebang adds `--use-system-ca`, which makes bun accept mini's Caddy root CA
  from the hosts' client trust. Without it, HTTPS fails with "unable to get
  local issuer certificate".
