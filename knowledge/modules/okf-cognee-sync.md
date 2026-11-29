---
type: Darwin Module
title: OKF Cognee Sync
description: 'One-way mirror of committed knowledge/ OKF docs into Cognee''s shared `dotfiles-knowledge` dataset on mini, run every 30 minutes by a user LaunchAgent under k; it manages only the items it uploaded.'
resource: modules/hosts/mini/okf-cognee-sync.nix
tags: [darwin-module, host-specific, cognee, okf]
generated: { by: okflight/0.5.0, at: 2026-11-27T17:35:33-08:00 }
---

Mirrors this bundle into [Cognee on mini](mini-cognee.md) so fleet agents
can search it semantically. The mirror only goes one way: git stays the
source of truth, and fleet agents get read-only grants on the dataset. The
[decision record](../decisions/okf-cognee-read-only-mirror.md) explains why,
and lists the ACLs and recall checks verified on 2026-11-27. Since
2026-11-29 one other principal writes here too: Claude Code sessions in
this checkout ([Dotfiles Cognee](dotfiles-cognee.md)).

The module installs the `okf-cognee-sync` CLI (`okf-cognee-sync.ts` on bun)
in `k`'s packages and runs it from `launchd.user.agents.okf-cognee-sync`
every 1800 s (`Background`, `LowPriorityIO`, not at load) with
`--allow-missing-config`. That flag makes a run exit 0 without calling the
API when the key or dataset id is missing, so a fresh mini doesn't log a
failure every half hour.

## What a run does

- Reads committed blobs from the checkout at
  `~/src/github/kriswill/dotfiles` (`git ls-tree` / `git show` on `HEAD`).
  It never sees the working tree, so unstaged edits sync only after a commit.
- Skips `index.md`, `log.md`, `_okflight/`, non-Markdown files and
  `viz.html`. Each upload starts with `Source: knowledge/<relpath>`, and a doc
  is refused if it matches a secret pattern or is over 128 KiB.
- Hashes the selected paths and their blob SHAs. If that digest matches the
  state file and the last run finished, it exits without any HTTP calls.
- Otherwise it lists the dataset (paged, 1000 at a time) and compares by
  `git_blob_sha` metadata. It deletes changed and removed docs, uploads new
  and changed ones in folder-grouped batches, then calls `/api/v1/cognify`
  once.
- It manages only its own items: those carrying the
  `source: knowledge/<relpath>` metadata it uploads with, or whose id its
  state file recorded. Anything else in the dataset (the Claude Code
  sessions' memory) is never deleted and doesn't count against completeness;
  the run summary reports it as `foreign=`.

The default `--include` is the 21-doc pilot (`patterns`, `playbooks`,
`hosts`, `okf-profile.md`). Cognee runs with `DATABASE_MAX_LRU_CACHE_SIZE=2`
on a 16 GB machine, so widen the set in steps (`--include …` or `--all`)
and watch `/capacity`.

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
`--dataset-id[-file]`, `--state-file`, `--batch-size`, `--limit`) override
the defaults; `--help` prints them all. The API base URL defaults to
`http://127.0.0.1:8000`, Cognee's local listener, so no TLS is involved.

Hermes caveat: in `cognee-integration-hermes-agent` 1.4.3, unscoped recall
doesn't search this dataset. Hermes has to recall it by UUID (see the
decision record).

## Source

- Module: [`modules/hosts/mini/okf-cognee-sync.nix`](../../modules/hosts/mini/okf-cognee-sync.nix)
- CLI: [`okf-cognee-sync.ts`](../../modules/hosts/mini/okf-cognee-sync.ts) + [tests](../../modules/hosts/mini/okf-cognee-sync.test.ts)
