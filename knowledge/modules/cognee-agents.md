---
type: NixOS Module
title: Cognee Agents
description: 'Cognee memory keys for the coordinating agents and their workers on nebula: three sops-rendered env files, one per principal, read by the cognee-memory Claude Code plugin in each project.'
resource: modules/hosts/nebula/cognee-agents.nix
tags: [nixos-module, host-specific, agent-memory, sops]
generated: { by: claude-code/opus-5.5, at: 2026-11-29T22:15:00-08:00 }
---

Host-specific file for [nebula](../hosts/nebula.md). It delivers three
[Cognee](mini-cognee.md) API keys the same way
[Dotfiles Cognee](dotfiles-cognee.md) delivers the dotfiles key. sops-nix
decrypts `modules/hosts/nebula/cognee-<name>.yaml` (nebula's recipient only)
and renders `/run/secrets/rendered/cognee-<name>.env`, one
`COGNEE_API_KEY=` line, owned by k, mode 0400. Each project's
`.claude/settings.json` (kept in the coordinator's repos, not here) names
one of them in `COGNEE_ENV_FILE`.

| File | Principal | Writes | Reads | Used by |
| --- | --- | --- | --- | --- |
| `cognee-coordinators.env` | `coordinator@mini.home.lan` (was `coordinators-claude@`) | its own store `coordinator` (`3f60346f…`, which it owns), with delete and share; `coord`, which it owns; `a2a`, `wowdps`, `herdr` | project knowledge datasets | every coordinating session (coordinator, a2a and suite homes); the coordinator project's workers until they switch to `cognee-worker-coord.env` |
| `cognee-worker-coord.env` | `coord-worker@mini.home.lan` | coord workers' memory `coord` (`a3296505…`) | — | workers of the coordinator project |
| `cognee-worker-wowdps.env` | `wowdps-worker@mini.home.lan` | wowdps workers' memory `58542404…` | suite, wowdps, replay and editors knowledge | workers of every wowdps project |
| `cognee-worker-a2a.env` | `a2a-worker@wowdps.example.org` (existing principal, extra key) | a2a workers' memory `7e7e45c7…` | a2a knowledge, `herdr` `9d990922…` | workers of the a2a projects |

mini's cognee-manager provisioned the keys on 2026-11-29 (Kris's layout)
and keeps the grants; this file only delivers the keys. As provisioned, none
of the three had delete or share, or write on a knowledge dataset. On
2026-11-30 Kris moved to one dataset per product group and deleted several
datasets. The coordinator group's single store became `fed0cb1b…` (it was
the old coordinator-worker store, and replaces `8d6efec5…`), and he granted
the coordinators' key read, write, delete and share on it. The worker rows
show the layout as provisioned. Ask cognee-manager for the current grants
and dataset IDs before relying on them. The four older per-project wowdps
worker keys and the a2a worker's first key still work until the launcher
switches over.

## Raw keys for the launcher and recall

The coordinator's launcher (`~/.config/cognee/keys/NAME`, used to publish
worker reports) and its `recall` command (`~/.config/recall/*.key`) read
bare keys from plain files. Since 2026-11-30 those keys come from
`cognee-keys/NAME.yaml` in this directory. Each file holds one key, issued
on mini by the [operator socket](../decisions/cognee-operator-socket.md)
(`cognee-admin issue-key … --recipients nebula`), and renders as a regular
file owned by k, mode 0400. The recall readers' keys render at
`/run/secrets/cognee-key-NAME`, where sandboxed workers can read them. The
worker keys (`*-worker`, which the launcher publishes reports with) render in
`/run/secrets/cognee-keys/`, a directory sops-nix makes for secret names with
a slash. The launcher accepts a worker key only as a regular file, not a
symlink, in a directory its workers' sandboxes deny, and the coordinator
denies that directory whole. Every other new key under `/run/secrets` is
readable by sandboxed workers unless the coordinator denies it, so tell the
coordinator its path before the rebuild. No plaintext key stays on nebula's
unencrypted disk. They replace the
`example.org` accounts, which Kris moved to `@mini.home.lan` and merged per
product group:

| Under `/run/secrets/` | Account | Grants | Replaces |
| --- | --- | --- | --- |
| `cognee-keys/a2a-worker` | `a2a-worker@` | a2a rw | `a2a-worker@wowdps.example.org` (its plugin key, `cognee-worker-a2a.env`, too) |
| `cognee-keys/wowdps-worker` | `wowdps-worker@` (existing) | wowdps rw | `wowdps-worker-{suite,wowdps,replay,editors}` |
| `cognee-key-wowdps-reader` | `wowdps-reader@` | wowdps read, herdr read | `wowdps-reader-{suite,wowdps,replay,editors}` |
| `cognee-key-a2a-reader` | `a2a-reader@` | a2a read | `a2a-reader@wowdps.example.org` |

On 2026-12-01 (Kris's layout) names follow roles and projects, never a
harness. `coordinator` is the coordinating sessions' own memory, with no
workers; `coord`, `a2a` and `wowdps` are project stores written by their
own workers; `herdr` is common, and the coordinating account reads and
writes every store. Three accounts were renamed in place in PostgreSQL
(Cognee has no route that renames an account; a key and a grant are bound
to the account's id, not its email, so both carry over):
`coordinators-claude` to `coordinator`, `coordinator-worker` to
`coord-worker`, `coordinator-reader` to `coord-reader`. `coord`
(`a3296505…`) is owned by `coordinator` and extracts with its ontology
`coordinator-tooling`. New grants: `coordinator` read and write on `a2a`,
`wowdps` and `herdr`; `a2a-reader` read on `herdr`. New keys, beside the old
paths until the coordinator has switched and probed:

| Under `/run/secrets/` | Account | Replaces |
| --- | --- | --- |
| `cognee-keys/coord-worker` | `coord-worker@` | `cognee-keys/coordinator-worker` |
| `cognee-key-coord-reader` | `coord-reader@` | `cognee-key-coordinator-reader` |
| `rendered/cognee-worker-coord.env` | `coord-worker@` (its plugin key) | coord workers' use of `cognee-coordinators.env` |

The coordinator then moved `coordinator` to the coordinating account:
it deleted `fed0cb1b…`, whose notes all live in `coord`, and created an
empty `coordinator` (`3f60346f…`) with its own key, so the account owns it
(an owner cannot change in place, and the id follows the owner). sim kept
read; Kris adds his own in the UI. `a2a` moves the same way at its audit.

The coordinator switched and probed the same day, and on its word:
`coord-worker` and `coord-reader` lost their grants on `coordinator` (the coordinating
account, sim and Kris only, before it was recreated), `a2a-worker` lost its read on
`herdr` (A2A lookups use `a2a-reader`), and the old paths
`cognee-keys/coordinator-worker` and `cognee-key-coordinator-reader` are gone,
with their keys revoked (deleted in PostgreSQL; the operator socket has no
revoke). `cognee-coordinators.env` stays: the coordinating sessions use it.

Earlier on 2026-12-01, every client was switched and tested, and Cognee's per-key
last-use times showed no use of an old key after the switch. Kris then
deleted the 13 old accounts in Manage Users, `wowdps-coordinator`
(no client) among them. `wowdps-memory-owner` (owner of `a2a`,
`coordinator` and `wowdps`) and `wowdps-loader` (owner of
`coordinator-project`) stay, with their keys revoked. Cognee 1.6.11 can't
change an owner, and it opens a dataset's storage under its owner's id, so
deleting an owner would leave its datasets unopenable.

Since 2026-12-01 the coordinator denies the reader keys per group in its
worker sandboxes: a worker reads only its own product's store plus `herdr`,
and `a2a` only A2A workers and coordinating sessions. Kris also decided
that workers store no raw session capture and coordinators only what they
choose to keep. From cognee-memory `1.8.14+custom.7`, `COGNEE_CAPTURE=off`
does that: no capture, no automatic improve and no dataset created, while
recall and the explicit skills keep working. The launcher sets it for each
worker run, and a coordinating session in its project's
`.claude/settings.json` `env`.

## Gotchas

- **One uploader per key.** Upstream cognee-memory 1.8.14 runs a single
  cloud worker per `HOME` that delivers only the key of the session that
  started it. Items queued under other keys stay in the spool until they
  expire after 7 days. These three keys share `HOME=/home/k` with the
  dotfiles key, so they need the coordinator's patched plugin
  (`cognee-local` marketplace, one uploader per key) or a separate `HOME`
  per key.
- **Separate files on purpose**, so a launcher can expose one key to its
  workers and hide the others. `/run/secrets/rendered` is `0751 root:keys`:
  k can open its own files there but can't list the directory.
- Each key stays off until its ciphertext is git-tracked
  (`builtins.pathExists`). To add one: name it in the file, widen the
  `.sops.yaml` rule, and ask cognee-manager for the principal and the
  ciphertext.

## Source

- Module: [`modules/hosts/nebula/cognee-agents.nix`](../../modules/hosts/nebula/cognee-agents.nix)
