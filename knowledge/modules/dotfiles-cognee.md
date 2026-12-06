---
type: Dual Module
title: Dotfiles Cognee
description: 'Renders the project''s Cognee API key from sops so Claude Code and Codex sessions in this checkout can recall curated notes from mini''s `dotfiles` store.'
resource: modules/darwin/dotfiles-cognee.nix
tags: [darwin-module, nixos-module, agent-memory, sops]
generated: { by: claude-code/opus-5.5, at: 2026-12-02T16:45:00-08:00 }
sources:
  - id: cognee-memory
    resource: https://github.com/topoteretes/cognee-integrations/blob/main/integrations/claude-code/README.md
    title: cognee-memory for Claude Code (README)
  - id: sops-nix-templates
    resource: https://github.com/Mic92/sops-nix#templates
    title: sops-nix templates
---

Claude Code sessions in this repo load the
`cognee-memory` plugin. [`.claude/settings.json`](../../.claude/settings.json)
declares the `cognee-local` marketplace (Kris's fork,
`kriswill/cognee-integrations`, at a release tag), enables the plugin at
project scope, and sets its environment. Codex sessions opt in through the
launcher below. Both use chunk search over `dotfiles` on
[mini's Cognee](mini-cognee.md).[^cognee-memory] The notes
are written on purpose, committed under `memory/notes/` and loaded by the
`dotfiles-memory` skill. Why it is set up this way: [Project-Scoped Cognee
Memory for the Dotfiles Checkout](../decisions/dotfiles-cognee-project-memory.md)
and [Curate the Dotfiles Agent Memory as Notes in
Git](../decisions/dotfiles-agent-memory-notes.md).

The only secret is the API key of `dotfiles-claude@mini.home.lan`
(`47b94d7b-9e4a-4ccf-84ac-782cc023ebaa`), a passwordless non-admin account
with read, write, delete and share on `dotfiles`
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
- **Python.** The hooks run `python3 …/hook_runner.py` from PATH, so both
  twins install `pkgs.python3` system-wide. macOS's `/usr/bin/python3` is an
  Xcode stub that resolves through `DEVELOPER_DIR`, and inside a Nix dev
  shell that points at the Nix Apple SDK. Every hook then failed with
  "tool 'python3' not found". The herdr TUI's module used to install Python,
  until it was removed on 2026-12-05.
- **TLS.** The hooks are stdlib Python HTTP clients. Without `certifi`
  they verify against the system bundle, so each host needs
  [Cognee's client trust](cognee.md) for `https://cognee.mini.home.lan`.
  mini and SOC import it for this.
- **Dataset by UUID.** `COGNEE_PLUGIN_DATASET` and the read set
  (`COGNEE_PLUGIN_READ_DATASET_IDS`) name the dataset by UUID. A name
  resolves only among datasets the principal owns, and this one belongs to
  `dotfiles-sync`, so a name would create a second dataset.
- **No capture.** `COGNEE_CAPTURE=off` keeps automatic prompt, answer and tool
  captures out of the dataset and skips automatic improve. Captured transcripts and tool output had
  outranked real knowledge in recall, in a store other agents read too.
  Findings worth keeping become notes through [the Git workflow](../../memory/README.md).
  Explicit plugin writes still have access to the shared dataset.
- **Recall.** `COGNEE_RECALL_SEARCH_TYPE=CHUNKS`, `COGNEE_RECALL_TOP_K=6`,
  filtered to node set `dotfiles_notes` (`COGNEE_RECALL_PROJECT_NODE_SET`),
  at most 6,000 characters of injected context
  (`COGNEE_INJECT_MAX_CHARS`), and none for prompts
  under 16 characters (`COGNEE_RECALL_MIN_PROMPT_CHARS`). Measured: the hybrid
  search's entity and fact lanes added bytes and no hits on note stores.
- **Nudge.** A Claude Code project `Stop` hook runs the `dotfiles-memory` skill's
  `nudge.ts`: once a session, when it has committed work and written no note
  since, it asks whether anything learned deserves a note. Silent otherwise.
- **Nothing machine-wide.** `COGNEE_DISABLE_AUTO_MEMORY=false` stops the
  plugin turning off `autoMemoryEnabled` in `~/.claude/settings.json`, and
  `COGNEE_STATUSLINE=false` stops it touching the status line there.
  `COGNEE_ENV_FILE` keeps it away from `~/.cognee/.env`, which the
  Codex plugin would also read. `COGNEE_PREFER_MEMORY=false` leaves this
  repo's `MEMORY.md` in charge.
- **Cloud mode, pinned.** `COGNEE_CLAUDE_BACKEND=cloud` or
  `COGNEE_CODEX_BACKEND=cloud` with
  `COGNEE_MANAGED_ENDPOINT=true` means a missing key or a down server
  shows up in the status row. The plugin never falls back to installing a
  local Cognee or running `claude -p` on the subscription. Code-graph
  indexing is off. `COGNEE_IMPROVE_SUBMIT_TIMEOUT=1200` matches mini.

## Codex

Start a local session with [`scripts/codex-cognee`](../../scripts/codex-cognee.ts),
or pass it `exec` for a one-off prompt. Run plain `codex` for a session with
the plugin disabled. The launcher reads the `COGNEE_*` values from
[`.codex/config.toml`](../../.codex/config.toml), replaces inherited Cognee
values, and starts Codex without the daemon so its hooks inherit the profile.
Codex uses the same TOML table for tool shells. The launcher requires Bun
and keeps the session cwd in this checkout.

The project Codex marketplace pins the private fork over GitHub SSH.
The `cognee@cognee` identity preserves existing hook approvals on nebula.
Keep the upstream marketplace under a different name if both are needed.
The private repository must be readable by the host's Git client. Claude
uses its own HTTPS marketplace and release pin. The fork releases all
integrations together under `v1.8.14+custom.N`. Each harness's pin is updated
when that build has been verified there.

After updating the Codex pin and installed plugin, check the hook approvals
on each host. On nebula, the move from `custom.9` to `custom.10` marked
all nine hooks modified. Get approval for the changed entries before testing.
The 6,000-character cap includes the injected context's wrapper and any
credit instructions, so six ranked chunks may yield fewer injected notes.
Run the retrieval benchmark and confirm an eligible prompt in a fresh
launcher session gets relevant context. At session end, use
[`memory/README.md`](../../memory/README.md) to decide whether to write a note.

## Gotchas

- A new host needs its anchor in the `.sops.yaml` rule, then
  `sops updatekeys modules/hosts/cognee-dotfiles.yaml` from a host that
  can decrypt it (on nebula, root's `/root/.config/sops/age/keys.txt`),
  and `programs.dotfiles-cognee.enable`.
- `notes.ts sync` forgets a changed note's old item, so it relies on the
  account's delete on the store (cognee-admin's ACL listed read, write,
  delete and share on 2026-12-02). Earlier docs here said it had no delete;
  check the live ACL before asking mini's cognee-manager for a grant.
- The store holds notes only. The [OKF mirror](okf-cognee-sync.md) that
  shared it on 2026-12-02 was retired the same day, and the store was
  recreated under the same id. Docs stay in the repo; notes cite them by path.
- Project settings don't isolate the plugin's own state. Its cloud worker,
  spool and logs are per OS user (`~/.cognee-plugin/claude-code/`), so
  another Cognee-enabled Claude project under the same account shares that
  directory, though each launch keeps its own dataset.
- Each plugin reads `COGNEE_ENV_FILE` from the session environment. A key
  rotated by `nrs` takes effect in the next session.
- **First launch on a host skips session-start.** Claude Code installs the
  plugin while the first session in this checkout is starting, and that
  session never runs the plugin's SessionStart hook (seen on k, 2026-11-29,
  plugin 1.8.14: the cache directory and the session share a start time,
  and `hook.log` has no `session_resolved`). The session is not registered
  on mini. Until the first prompt, `hook.log` shows `switch_failed` ("no
  launch record found") from the status row; after it,
  `runtime_state_connection_lookup_failed` (HTTP 404) one to three times a
  turn. Recall worked in that test. Restart the session, or run the hook by hand from
  inside it (`source: resume` keeps the session and connection ids):

  ```sh
  R="$HOME/.claude/plugins/cache/cognee-local/cognee-memory/1.8.14-custom.8"
  printf '{"session_id":"%s","cwd":"%s","hook_event_name":"SessionStart","source":"resume"}' \
    "<session id>" "$PWD" |
    CLAUDE_PLUGIN_ROOT=$R python3 "$R/scripts/hook_runner.py" "$R/scripts/session-start.py"
  ```

  `agent_register_result` with `registered: true` in `hook.log` confirms
  it, and the 404s stop.

## Source

- darwin module: [`modules/darwin/dotfiles-cognee.nix`](../../modules/darwin/dotfiles-cognee.nix)
- NixOS module: [`modules/nixos/dotfiles-cognee.nix`](../../modules/nixos/dotfiles-cognee.nix)
- Project settings: [`.claude/settings.json`](../../.claude/settings.json),
  [`.codex/config.toml`](../../.codex/config.toml)
- Options under: `programs.dotfiles-cognee` (darwin)

[^cognee-memory]: cognee-memory for Claude Code (README).
[^sops-nix-templates]: sops-nix templates.
