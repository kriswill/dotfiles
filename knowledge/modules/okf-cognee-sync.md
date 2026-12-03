---
type: Darwin Module
title: OKF Cognee Sync
description: 'Deprecated 2026-12-02: the one-way mirror of the committed knowledge/ OKF docs and docs/ manuals into Cognee''s `dotfiles` dataset on mini, run every 30 minutes by a user LaunchAgent under k. Removed with its module; the store now holds agent notes only, and notes cite docs by path.'
tags: [darwin-module, host-specific, cognee, okf]
status: deprecated
generated: { by: claude-code/opus-5.5, at: 2026-12-02T16:45:00-08:00 }
---

**Deprecated (2026-12-02).** Kris removed the docs and OKF bundle from the memory store and retired this job: the agent notes are the store's only content, and a note that rests on a doc names it by path ([Curate the Dotfiles Agent Memory as Notes in Git](../decisions/dotfiles-agent-memory-notes.md)). A 1,893-section load held the dataset's lock for over an hour, the mirror lagged until mini was pulled, and `nrs` reloaded the agent while a session had it paused. The module and its code were removed in the same change; the links below point at their last version. What follows describes the job as it ran.

Mirrors this bundle and the `docs/` manuals into [Cognee on mini](mini-cognee.md)
so agents can look them up semantically. The mirror only goes one way: git stays the
source of truth, and fleet agents get read-only grants on the dataset. The
[decision record](../decisions/okf-cognee-read-only-mirror.md) explains why,
and lists the ACLs and recall checks verified on 2026-11-27. The same
dataset holds the agent notes from `memory/notes/` (node set
`dotfiles_notes`), which sessions in this checkout load
([Curate the Dotfiles Agent Memory as Notes in
Git](../decisions/dotfiles-agent-memory-notes.md)); per-prompt recall reads
only those, and doc lookups filter to `okf`.

The module installs the `okf-cognee-sync` CLI (`okf-cognee-sync.ts` on bun)
in `k`'s packages and runs it from `launchd.user.agents.okf-cognee-sync`
every 1800 s (`Background`, `LowPriorityIO`, not at load) with
`--allow-missing-config`. That flag makes a run exit 0 without calling the
API when the key or dataset id is missing, so a fresh mini doesn't log a
failure every half hour.

## What a run does

- Reads committed blobs from the checkout at
  `~/src/github/kriswill/dotfiles` (`git ls-tree` / `git show` on `HEAD`)
  under `knowledge/` and `docs/` (`--root`). It never sees the working
  tree, so edits sync only after a commit.
- Skips `index.md`, `log.md`, `_`- and `.`-prefixed paths and anything
  not Markdown (the `.html` renders). A doc is refused if it matches a secret
  pattern or is over 256 KiB.
- Splits each doc at its `##` headings. A section over about 1,400 bytes is
  packed by paragraph, and its continuations repeat its first sentence. Each
  item starts `# <doc title> — <heading> (i/n)` and `source: <path>#<slug>`,
  and the frontmatter description leads the first item. Dated run logs
  (a heading naming a build generation or a measurement, or a date with a cold
  boot, reboot, SSH, checkpoint or baseline) stay out.
- Hashes the doc paths and blob SHAs (with the section format). If that
  matches the state file and the last run finished, it exits without HTTP.
- Otherwise it lists the dataset (paged) and groups its own items by doc
  `path`. A doc whose blob SHA, item count or format changed has every item
  forgotten (`POST /api/v1/forget`, one at a time) and its sections sent
  again; a removed doc's items are forgotten. New sections go as parts of one
  `POST /api/v1/remember` per 1,000 items, with per-part metadata (`source`,
  `path`, `section`, `sections`, `format`, `git_blob_sha`,
  `importance_weight` 0.6, node sets `okf` + folder) and `self_improvement=false`.
  It waits until each batch is listed and processed before the next, then runs
  one `POST /api/v1/improve` with `review_conflicts: false` and polls its ticket.
  A remember's own improve reviews every entity it touched for conflicts while
  holding the dataset lock; for 1,500 sections on 2026-12-02 that blocked every
  write to the store for over an hour, and doc sections aren't dated claims.
- A doc stored in the current format from a blob this checkout has never seen
  came from a commit it hasn't pulled (a run on another host, from a newer
  checkout). It is left alone, not forgotten or replaced by an older version,
  and the run names it. So a lagging mini checkout can't undo a load made from k.
- Its own items are those whose `source` starts with `knowledge/` or
  `docs/`. Anything else (the notes) is never touched and is counted as
  `foreign` in the summary.

Measured on 2026-12-02 against whole docs on the same 20 docs and questions:
sections found the same answers at about 30% fewer bytes a lookup, each hit
naming its doc. The best doc lookup was plain chunk search 4 plus lexical 4,
merged (20/20 at 4.8 KB of text); `search.ts` in the
[`dotfiles-memory`](../../.agents/skills/dotfiles-memory/SKILL.md) skill
does that.

## Operating it

| Need | Command or path |
| --- | --- |
| Drift check (exit 1 if anything would change) | `okf-cognee-sync --status` |
| Preview the plan, per doc | `okf-cognee-sync --dry-run` |
| Re-compare with the server despite an unchanged digest | `okf-cognee-sync --reconcile` |
| Writer API key (`dotfiles-sync@mini.home.lan`, 0600) | `~/.config/cognee/keys/dotfiles-sync` |
| Dataset UUID | `~/.config/cognee/dotfiles-knowledge.id` |
| Last-run state | `~/.local/state/okf-cognee-sync/state.json` |
| LaunchAgent logs | `~/Library/Logs/okf-cognee-sync{,.err}.log` |

Other flags (`--repo`, `--ref`, `--base-url`, `--key-file`,
`--dataset-id[-file]`, `--state-file`, `--root`, `--batch-size`) override
the defaults; `--help` prints them all. A key file may be the bare key or
an env file with a `COGNEE_API_KEY=` line, so a session can run it with
the sops-rendered dotfiles key. The API base URL defaults to
`http://127.0.0.1:8000`, Cognee's local listener, so no TLS is involved.

Hermes caveat: in `cognee-integration-hermes-agent` 1.4.3, unscoped recall
doesn't search this dataset. Hermes has to recall it by UUID (see the
decision record).

## Source

- Module: [`modules/hosts/mini/okf-cognee-sync.nix`](https://github.com/kriswill/dotfiles/blob/6197d1eb/modules/hosts/mini/okf-cognee-sync.nix)
- CLI: [`okf-cognee-sync.ts`](https://github.com/kriswill/dotfiles/blob/6197d1eb/modules/hosts/mini/okf-cognee-sync.ts) + [tests](https://github.com/kriswill/dotfiles/blob/6197d1eb/modules/hosts/mini/okf-cognee-sync.test.ts)
