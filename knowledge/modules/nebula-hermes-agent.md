---
type: NixOS Module
title: Hermes Agent (nebula)
description: 'Enables services.hermes-agent on nebula, running the gateway as k from /var/lib/hermes, with the module''s HERMES_HOME-defaulting CLI (addToSystemPackages) so the CLI and the service share one single-owner HERMES_HOME, plus the module''s Herdr integration; the Anthropic key arrives through the hermes-env sops secret.'
resource: modules/hosts/nebula/hermes-agent.nix
tags: [nixos-module, host-specific, ai-agent, secrets]
generated: { by: hermes-agent/gpt-6-astra, at: 2026-11-01T18:02:53-08:00 }
sources:
  - id: hermes-nix-setup
    resource: https://hermes-agent.nousresearch.com/docs/getting-started/nix-setup
    title: 'Hermes Agent docs: Nix & NixOS Setup'
  - id: hermes-providers
    resource: https://hermes-agent.nousresearch.com/docs/integrations/providers
    title: 'Hermes Agent docs: LLM and Model Providers'
  - id: sops-nix
    resource: https://github.com/Mic92/sops-nix
    title: sops-nix
---

Turns on [hermes-agent](hermes-agent.md) for [nebula](../hosts/nebula.md),
merged into the host per the
[host-mounted modules pattern](../patterns/host-mounted-modules.md). The
reasoning is in
[hermes-agent-system-service](../decisions/hermes-agent-system-service.md);
the workarounds below live in the
[hermes-agent sub-flake](../packages/hermes-agent.md)'s module since
[hermes-agent-vendored-nix](../decisions/hermes-agent-vendored-nix.md), so
this file only sets options.

- **One owner: k.** `user = "k"`. The module never creates the account, and
  its `hermes` group has no members, so the state dir and its `0640` `.env`
  stay off the shared `users` group. Upstream's default `hermes` system user
  can't share a home with k: hermes chmods `HERMES_HOME` to `0700` and forces `0600` plus
  same-uid checks onto `state.db`, `auth.json` and its locks. This was
  reproduced on a two-uid bench (see the decision); the `storage_unavailable`
  k saw had a different cause, the stray `~/.hermes` below. The unit keeps
  `ProtectSystem=strict` with `ReadWritePaths` limited to `/var/lib/hermes`,
  so the gateway reads with k's access but writes only its state.
- **Two tools come from the system, not the release.** `package` overrides
  the package's `git` (nixpkgs' git with its Perl extras) and PM's prebuilt
  ffmpeg 9.0.1 with
  nebula's own git and `ffmpeg-headless`. The git is looked up through
  `system.replaceDependencies.replacements`, so that
  [git-graft](git-graft.md) applies to Hermes directly. A rewrite after the
  build would break the tool digest PM records, which is why it is the
  headless ffmpeg: the full one reaches PipeWire through SDL and was
  rewritten while FFmpeg was grafted
  ([decision](../decisions/ffmpeg-git-grafts.md)). mini keeps the release's
  tools.
- **State is shared.** k's CLI/TUI and the gateway see one set of sessions,
  skills, memory and cron in `/var/lib/hermes/.hermes`. There is no
  `~/.hermes`. The CLI creates sessions through the gateway, which refuses a
  cwd it can't see; as k it sees k's projects.
- **The CLI is wrapped** (`addToSystemPackages = true`). Upstream's option
  relied on `environment.variables` alone, which never reaches shells under
  a running session: they inherit `__NIXOS_SET_ENVIRONMENT_DONE=1`, and so does
  herdr's long-lived server. With `HERMES_HOME` unset, `hermes` silently
  created an unmanaged `~/.hermes` whose local gateway failed every session
  with `storage_unavailable` (`restore_policy: invalid policy`). The sub-flake's
  module now wraps every binary (`hermes`, `hermes-agent`, `hermes-acp`) in
  a `hermes-agent-cli` symlinkJoin with `--set-default HERMES_HOME`. The
  variable is still exported for fresh shells.
- **`HERMES_HOME` is `2750`, not upstream's `2770`.** The CLI refuses a
  group-writable home unless its group is the owner's private group
  (`unsafe_control_permissions … chmod go-w`). The module's tmpfiles rules
  and activation set `2750` on the state directories; the first cut needed
  a host-side `chmod g-w` snippet after upstream's `2770`.
- **Config is declarative.** `settings` renders `config.yaml`, deep-merged on
  each activation: Nix keys win, keys added at runtime survive. `hermes
  setup`, `hermes config set/edit` and `hermes gateway install` are refused
  under the module's managed mode.[^hermes-nix-setup]
- **Model selection is runtime-owned.** This host deliberately declares no
  `settings.model`: `/model … --global` owns the complete model mapping.
  Declaring only provider/default in Nix would retain a runtime-selected
  provider's `base_url` and `api_mode` after the activation deep merge.
  Anthropic remains available through its API key; OpenAI Codex uses a
  separate `hermes auth add openai-codex` login.[^hermes-providers]
  `CODEX_HOME=/home/k/.codex` enables explicit import/recovery, not automatic
  provider registration; independent device-code login avoids shared refresh
  token rotation.
- **Tool dependencies.** `extraPackages` supplies ffmpeg and nixd to both the
  gateway and k's per-user profile (terminal tools run login shells, which
  replace the gateway wrapper's PATH). Nix LSP also has an absolute
  `settings.lsp.servers.nixd.command`, so it does not depend on PATH.
- **Secret.** `sops.secrets.hermes-env` (root, 0400) holds
  `ANTHROPIC_API_KEY=…`, sourced from the 1Password item "Antropic API Key
  (nebula-hermes)" (Private vault, field `password`). sops-nix's build-time
  manifest check fails the whole toplevel build (`the key 'hermes-env'
  cannot be found`) while the key is missing from
  `secrets.yaml`.[^sops-nix] Rotate it in memory, as in
  [rotate-op-sa-token](../playbooks/rotate-op-sa-token.md):

  ```sh
  export SOPS_AGE_KEY=$(op item get "nebula sops-age key" --format json --reveal \
    | jq -r '.fields[] | select(.label=="keys.txt").value' \
    | grep -o 'AGE-SECRET-KEY-[A-Z0-9]*')
  key=$(op read "op://Private/5vc22h6o6tzhj4tc6gto2a647m/password")
  sops set modules/hosts/nebula/secrets.yaml '["hermes-env"]' "\"ANTHROPIC_API_KEY=$key\""
  ```

- **Herdr integration** (`herdr.enable = true`). An interactive `hermes` in
  a Herdr app pane shows as idle, working or blocked from launch to exit.
  (In a herdr TUI pane it also reported its session id, until the TUI was
  dropped on 2026-12-05.) It
  replaced herdr's generated Python plugin, which read the pane from the
  gateway's environment and never fired
  ([decision](../decisions/hermes-herdr-integration-shell-hook.md)). Keep
  `session.terminal_continue` on, since the hook finds the pane through the
  CLI's terminal breadcrumbs. Activation approves the hook in
  `shell-hooks-allowlist.json`. To check it, look for
  `shell hook registered` lines in
  `/var/lib/hermes/.hermes/logs/gateway.log`.
- **No update check** (`settings.updates.check = false`). On every Nix build
  the passive startup check reported a bogus "Update available". A store
  path has no git origin, so `default_channel()` falls back to `main`, not
  `stable`, and compares the pinned tag with main's moving tip. Updates come
  from bumping the [sub-flake](../packages/hermes-agent.md)'s tag.
- **No linger.** `users.users.k.linger` stays unset. The gateway starts at
  boot, before k's user manager exists, so cron runs unscoped workers rather
  than restart-safe `systemd-run --user` scopes until the gateway restarts
  inside a session. Set `linger = true` on k if cron jobs must survive
  gateway restarts.
- **Verify.** `systemctl status hermes-agent`, `journalctl -u hermes-agent -f`,
  `hermes config` (shows the rendered config), `hermes -z hi` (one-shot run).

## Source

- Module: [`modules/hosts/nebula/hermes-agent.nix`](../../modules/hosts/nebula/hermes-agent.nix)

[^hermes-nix-setup]: Hermes Agent docs: Nix & NixOS Setup
[^hermes-providers]: Hermes Agent docs: LLM and Model Providers
[^sops-nix]: sops-nix
