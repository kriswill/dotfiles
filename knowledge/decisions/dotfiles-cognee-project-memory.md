---
type: Decision
title: Project-Scoped Cognee Memory for the Dotfiles Checkout
description: 'Claude Code sessions in this repo use the stock cognee-memory plugin, enabled at project scope, writing into the shared `dotfiles` dataset as their own principal; the key comes from sops on each host, so nothing is configured machine-wide and no plaintext sits on disk.'
tags: [cognee, agent-memory, claude-code, sops]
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

## Decision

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

## Consequences

Memory follows the checkout. A clone on a host that isn't a recipient, or
hasn't run `nrs`, shows a "missing key" status instead of starting a local
Cognee. Session memory now sits beside the curated docs in a dataset that
Hermes and Codex on k also recall from, so they see it too.
This record assumed the principal had no `delete`, so removals went
through cognee-manager. On 2026-12-02 cognee-admin's live ACL listed read,
write, delete and share, which the [notes sync](dotfiles-agent-memory-notes.md)
now relies on. The plugin keeps its buffers and logs under
`~/.cognee-plugin/claude-code/` and tracks the marketplace's `main`, so
updates arrive whenever Claude Code refreshes the marketplace. Mini and the
work laptop now trust mini's Caddy root CA, as k and nebula already did,
because the hooks verify TLS against the system bundle.

[^cognee-memory]: cognee-memory for Claude Code (README).
[^cognee-readme]: flakes/cognee/README.md (API keys, users, dataset permissions).
