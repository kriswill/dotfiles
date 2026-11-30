---
type: Dual Module
title: Dotfiles Cognee
description: 'Cognee''s cognee-memory plugin gives Claude Code sessions in this checkout knowledge-graph memory in mini''s `dotfiles-knowledge` dataset; this module renders the project''s API key from sops on every host that works in the repo.'
resource: modules/darwin/dotfiles-cognee.nix
tags: [darwin-module, nixos-module, agent-memory, sops]
generated: { by: claude-code/opus-5.5, at: 2026-11-29T15:30:00-08:00 }
sources:
  - id: cognee-memory
    resource: https://github.com/topoteretes/cognee-integrations/blob/main/integrations/claude-code/README.md
    title: cognee-memory for Claude Code (README)
  - id: sops-nix-templates
    resource: https://github.com/Mic92/sops-nix#templates
    title: sops-nix templates
---

Claude Code sessions in this repo, and only this repo, load the
`cognee-memory` plugin. [`.claude/settings.json`](../../.claude/settings.json)
declares the `cognee` marketplace (`topoteretes/cognee-integrations`),
enables the plugin at project scope, and sets its environment. The plugin
captures prompts, answers and tool traces into Cognee sessions and recalls
from the graph on every prompt. At session end it runs `improve`, which
folds the session into `dotfiles-knowledge` on
[mini's Cognee](mini-cognee.md).[^cognee-memory] That is the dataset the
[OKF mirror](okf-cognee-sync.md) fills from `knowledge/`, so sessions recall
the curated docs and their own lessons together. Why it is set up this
way: [Project-Scoped Cognee Memory for the Dotfiles
Checkout](../decisions/dotfiles-cognee-project-memory.md).

The only secret is the API key of `dotfiles-claude@mini.home.lan`
(`47b94d7b-9e4a-4ccf-84ac-782cc023ebaa`), a passwordless non-admin account
with read and write on `dotfiles-knowledge`
(`60eccd45-bd3c-5328-b532-c8c09bdc236a`) and nothing else. It lives in
`modules/hosts/cognee-dotfiles.yaml`, encrypted to the nebula, k, mini and
`soc` host recipients in `.sops.yaml`. This module turns it into
`/run/secrets/rendered/cognee-dotfiles.env`, one `COGNEE_API_KEY=` line
owned by the primary user, mode 0400, through a sops-nix template.[^sops-nix-templates]
The path is the same on NixOS and nix-darwin, so the committed
`COGNEE_ENV_FILE` works on every host. Everything else (URL, dataset,
modes) is plain text in the project settings.

## Wiring

- **Gating.** The darwin module is host-selective
  (`programs.dotfiles-cognee.enable` on [k](../hosts/k.md),
  [mini](../hosts/mini.md) and [SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md));
  the NixOS twin is ungated on [nebula](../hosts/nebula.md). Both stay off
  until the ciphertext is tracked (`builtins.pathExists`), like the
  [git signing key](../decisions/git-signing-key-in-sops.md). Deleting the
  file withdraws the key from every host.
- **TLS.** The hooks are stdlib Python HTTP clients. Without `certifi`
  they verify against the system bundle, so each host needs
  [Cognee's client trust](cognee.md) for `https://cognee.mini.home.lan`.
  mini and SOC import it for this.
- **Dataset by UUID.** `COGNEE_PLUGIN_DATASET` and the read set
  (`COGNEE_PLUGIN_READ_DATASET_IDS`) name the dataset by UUID. A name
  resolves only among datasets the principal owns, and this one belongs to
  `dotfiles-sync`, so a name would create a second dataset.
- **No tool output.** `COGNEE_CAPTURE_DENY_TOOLS="*"` keeps every tool call
  (commands, file reads, edits) out of capture. Session memory holds only
  your prompts and Claude's answers. With tool capture on, raw log dumps
  and directory listings outranked real knowledge in recall, in a dataset
  other agents read too. Store findings worth keeping with the plugin's
  `remember` tool.
- **Nothing machine-wide.** `COGNEE_DISABLE_AUTO_MEMORY=false` stops the
  plugin turning off `autoMemoryEnabled` in `~/.claude/settings.json`, and
  `COGNEE_STATUSLINE=false` stops it touching the status line there.
  `COGNEE_ENV_FILE` keeps it away from `~/.cognee/.env`, which the
  Codex plugin would also read. `COGNEE_PREFER_MEMORY=false` leaves this
  repo's `MEMORY.md` in charge.
- **Cloud mode, pinned.** `COGNEE_CLAUDE_BACKEND=cloud` with
  `COGNEE_MANAGED_ENDPOINT=true` means a missing key or a down server
  shows up in the status row. The plugin never falls back to installing a
  local Cognee or running `claude -p` on the subscription. Code-graph
  indexing is off. `COGNEE_AUTO_IMPROVE_EVERY=0` leaves `improve` to session
  end, which keeps mini's load down.

## Gotchas

- A new host needs its anchor in the `.sops.yaml` rule, then
  `sops updatekeys modules/hosts/cognee-dotfiles.yaml` from a host that
  can decrypt it (on nebula, root's `/root/.config/sops/age/keys.txt`),
  and `programs.dotfiles-cognee.enable`.
- The principal has no `delete`, so the plugin's forget skill can't remove
  memory. Ask mini's cognee-manager for that. The [Cognee Project Memory
  Key](cognee-cognee.md) avoids this: its account created and owns its
  dataset.
- `okf-cognee-sync` used to delete every item in the dataset it hadn't
  uploaded. It now manages only its own (`source: knowledge/…` metadata).
  Keep it that way, or the sync erases session memory.
- Project settings don't isolate the plugin's own state. Its cloud worker,
  spool and logs are per OS user (`~/.cognee-plugin/claude-code/`), so
  another Cognee-enabled Claude project under the same account shares that
  directory, though each launch keeps its own dataset.
- The plugin reads `COGNEE_ENV_FILE` from Claude Code's environment, which
  takes the project settings' `env` at launch. A key rotated by `nrs`
  takes effect in the next session.
- **First launch on a host skips session-start.** Claude Code installs the
  plugin while the first session in this checkout is starting, and that
  session never runs the plugin's SessionStart hook (seen on k, 2026-11-29,
  plugin 1.8.14: the cache directory and the session share a start time,
  and `hook.log` has no `session_resolved`). The session is not registered
  on mini. Until the first prompt, `hook.log` shows `switch_failed` ("no
  launch record found") from the status row; after it,
  `runtime_state_connection_lookup_failed` (HTTP 404) one to three times a
  turn. Recall and capture work anyway, and a clean exit still queues the
  final `improve`. The gap is an unclean exit: the cloud worker's fallback
  needs `sessions/<id>/worker.json` and the record's `host_pid`, which only
  session-start writes. Restart the session, or run the hook by hand from
  inside it (`source: resume` keeps the session and connection ids):

  ```sh
  R=$(echo ~/.claude*/plugins/cache/cognee/cognee-memory/*/ | awk '{print $NF}')
  printf '{"session_id":"%s","cwd":"%s","hook_event_name":"SessionStart","source":"resume"}' \
    "<session id>" "$PWD" |
    CLAUDE_PLUGIN_ROOT=$R python3 "$R/scripts/hook_runner.py" "$R/scripts/session-start.py"
  ```

  `agent_register_result` with `registered: true` in `hook.log` confirms
  it, and the 404s stop.
- Wrap anything that must not be captured in `<private>…</private>`.
  `.env`, credential and key files are never captured, and common secret
  patterns are redacted.[^cognee-memory]

## Source

- darwin module: [`modules/darwin/dotfiles-cognee.nix`](../../modules/darwin/dotfiles-cognee.nix)
- NixOS module: [`modules/nixos/dotfiles-cognee.nix`](../../modules/nixos/dotfiles-cognee.nix)
- Project settings: [`.claude/settings.json`](../../.claude/settings.json)
- Options under: `programs.dotfiles-cognee` (darwin)

[^cognee-memory]: cognee-memory for Claude Code (README).
[^sops-nix-templates]: sops-nix templates.
