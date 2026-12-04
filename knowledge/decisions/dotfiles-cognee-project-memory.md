---
type: Decision
title: Project-Scoped Cognee Memory for the Dotfiles Checkout
description: 'Claude Code and Codex use project-scoped Cognee recall against the shared dotfiles dataset with a key rendered from sops on each host.'
tags: [cognee, agent-memory, claude-code, codex, sops]
status: stable
generated: { by: claude-code/opus-5.5, at: 2026-11-29T15:30:00-08:00 }
sources:
  - id: cognee-memory
    resource: https://github.com/topoteretes/cognee-integrations/blob/main/integrations/claude-code/README.md
    title: cognee-memory for Claude Code (README)
  - id: cognee-readme
    resource: ../../flakes/cognee/README.md
    title: flakes/cognee/README.md (API keys, users, dataset permissions)
---

**Where:** [Dotfiles Cognee](../modules/dotfiles-cognee.md),
[OKF Cognee Sync](../modules/okf-cognee-sync.md),
[Cognee on mini](../modules/mini-cognee.md).

**Superseded in part (2026-12-02):** capture, the plugin build and the
dataset's contents changed in [Curate the Dotfiles Agent Memory as Notes in
Git](dotfiles-agent-memory-notes.md). Sessions no longer capture prompts or
answers; they recall notes from `memory/notes/`, through the cognee-local fork.
The project scope, the principal and the sops key below still hold.

## Context

Kris wanted each session in this repo to add what it learned to the repo's
memory, so later sessions start from it. The setup had to stay specific to
this project, not apply machine-wide, and work on every machine that works
in the repo: nebula, k, mini and the work laptop.

Cognee's dashboard offers a Claude Code setup: the `cognee-memory` plugin
from `topoteretes/cognee-integrations`, installed for the user, with a URL
and key in `~/.cognee/.env`.[^cognee-readme] Followed as written, that is
machine-wide three ways. The plugin runs in every project. The env file is
shared with the Codex plugin. In cloud mode, session start also sets
`autoMemoryEnabled: false` in `~/.claude/settings.json`.[^cognee-memory]
It would also leave a plaintext key on nebula's unencrypted disk.

## Original decision

- **Project scope.** `.claude/settings.json` (now tracked) declares the
  marketplace and enables `cognee-memory@cognee` (`claude plugin
  marketplace add --scope project`, `claude plugin install --scope project`).
  Its `env` pins cloud mode and a managed endpoint, restricts recall to the
  one dataset, turns code-graph indexing and periodic improve off, and
  stops the plugin's two edits to `~/.claude/settings.json`
  (`COGNEE_DISABLE_AUTO_MEMORY=false`, `COGNEE_STATUSLINE=false`).
  `COGNEE_PREFER_MEMORY=false` drops the session-start instruction that
  would rank Cognee above this repo's curated `MEMORY.md`. Recall is still
  injected on every prompt.
- **Prompts and answers only.** `COGNEE_CAPTURE_DENY_TOOLS="*"` drops every
  tool trace. In the first recall tests, captured command output (plugin log
  dumps, `ls` listings) ranked above the real content of every answer and
  became graph entities other agents would read. Summaries stored with
  `remember` recalled cleanly.
- **Write into `dotfiles-knowledge`** (renamed `dotfiles` on 2026-12-01; same
  id, items and grants). Kris picked the existing OKF mirror
  over a separate dataset, so sessions recall the curated `knowledge/` docs
  and their own lessons from one place. Cognee 1.6.11 can't transfer
  ownership, so `dotfiles-sync` stays the owner. The new principal gets read
  and write, which is what mini's cognee-manager granted. This changes the
  [read-only mirror](okf-cognee-read-only-mirror.md): `okf-cognee-sync`
  deleted every item that didn't match a committed doc, so it now manages
  only the items it uploaded, and it pages the listing past the API's
  100-item default.
- **One principal, no plugin sub-identity.** `COGNEE_PLUGIN_IDENTITY=false`
  and `COGNEE_SHARED_AGENT_MEMORY=false`. The key belongs to
  `dotfiles-claude@mini.home.lan`, a passwordless non-admin account that
  cognee-manager provisioned after Kris verified the request. The plugin
  then never mints keys of its own, which it would keep in
  `~/.cognee-plugin/`, and never edits tenants or roles. The dataset is
  addressed by UUID, because a name resolves only among datasets the
  principal owns and would create a second one.
- **Key from sops.** `modules/hosts/cognee-dotfiles.yaml` is encrypted to
  each host key. sops-nix renders `/run/secrets/rendered/cognee-dotfiles.env`
  (0400, primary user), and the committed `COGNEE_ENV_FILE` points there.
  cognee-manager encrypted the key on mini and delivered only ciphertext.
  SOC-Kris-Williams was added afterwards with `sops updatekeys` on nebula.

## Current operation

Claude Code enables the fork in [project settings](../../.claude/settings.json).
On 2026-12-03 the Codex setup added the fork to its
[project config](../../.codex/config.toml) with the plugin disabled by
default. [`scripts/codex-cognee`](../../scripts/codex-cognee.ts) enables
it for a local process and passes the same project profile to hooks that
Codex applies to tool shells. This lets ordinary Codex launches run
without the plugin and preserves per-host hook approvals for the installed
build. The [module's Codex section](../modules/dotfiles-cognee.md#codex)
records the marketplace pin and verification procedure.

Both harnesses recall curated notes and have capture off. The store is
updated by the [Git-backed notes sync](dotfiles-agent-memory-notes.md).
On 2026-12-02 cognee-admin's live ACL listed read, write, delete and share
for the session account, which sync relies on to replace notes.
A host without the rendered key shows a "missing key" status. The hooks
verify TLS against the system's trust for mini's Caddy root CA.

[^cognee-memory]: cognee-memory for Claude Code (README).
[^cognee-readme]: flakes/cognee/README.md (API keys, users, dataset permissions).
