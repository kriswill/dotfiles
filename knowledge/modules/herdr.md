---
type: Dual Module
title: Herdr
description: 'Re-export of the herdr umbrella sub-flake''s NixOS and nix-darwin modules, which mount programs.herdr-core (hc), programs.herdr-app (Herdr''s desktop app), programs.herdr-md and services.herdr-update-check; every Mac enables all four in the darwin class module and nebula in its host file. The herdr TUI and its fork were dropped on 2026-12-05.'
resource: modules/darwin/herdr.nix
tags: [darwin-module, nixos-module, herdr]
generated: { by: codex/gpt-6, at: 2026-11-13T12:11:00-08:00 }
sources:
  - id: herdr-project-site
    resource: https://herdr.dev
    title: herdr project site
  - id: herdr-repository
    resource: https://github.com/herdrdev/herdr
    title: herdr repository
  - id: subflake-readme
    resource: ../../flakes/herdr/README.md
    title: 'flakes/herdr/README.md (modules, config files and stow)'
  - id: core-systemd-rs
    resource: https://github.com/herdrdev/herdr-core/blob/v0.1.16/crates/herdr-core/src/platform/systemd.rs
    title: 'herdr-core src/platform/systemd.rs (transient user units, linger())'
  - id: nixos-users-groups
    resource: https://github.com/NixOS/nixpkgs/blob/master/nixos/modules/config/users-groups.nix
    title: 'NixOS users-groups.nix (users.users.<name>.linger, linger-users service)'
  - id: app-persist-rs
    resource: https://github.com/herdrdev/herdr-app/blob/v0.1.11/src/persist.rs
    title: 'herdr-app src/persist.rs (write_atomic follows symlinks)'
---

[Herdr](https://herdr.dev) runs coding agents side by side in persistent
terminals that survive detach and can be reached from other
machines.[^herdr-project-site] Here that means the desktop app and
herdr-core (`hc`), both repackaged from upstream's release
builds.[^herdr-repository] Each class module imports the
[herdr sub-flake](../packages/herdr.md)'s module for its OS
(`nixosModules.herdr` / `darwinModules.herdr`).

**The TUI is gone.** Until 2026-12-05 both modules also set
`programs.herdr-cli.enable`, which built `herdr`, the terminal multiplexer
TUI, from our kriswill/herdr fork, with herdr-nav. Upstream stopped
maintaining the TUI and Kris dropped it
([decision](../decisions/drop-herdr-tui.md)). In-pane images, which the TUI
drew natively, go through a kitten shim in the app's panes
([decision](../decisions/fastfetch-kitten-shim.md)).

Options, all defined in the sub-flake's `modules/common.nix` plus per-OS
layers:[^subflake-readme]

- `programs.herdr-core` (`hc`, upstream's release build):
  - `enable`, `package`.
  - `users`: they get the config links, the update check's unit, and on
    NixOS linger.
  - `settings` (TOML or `null`): `config.toml` as a store link.
  - `linger` (NixOS, default `true`) declares `users.users.<u>.linger`. hc
    runs `loginctl enable-linger` itself on first use,[^core-systemd-rs] so
    `false` means only "undeclared". Declaring linger off would have NixOS's
    `linger-users` service fight hc.[^nixos-users-groups]
- `programs.herdr-app`:
  - `enable` installs `finalPackage`: on Linux `package` wrapped for
    `telemetry` (default off) and `settings`; on darwin the bare signed
    bundle, which nix-darwin copies into `/Applications/Nix Apps`, with
    `telemetry`, the core pin and `settings` merged into each core user's
    `settings.json` at activation instead
    ([decision](../decisions/herdr-app-darwin-bundle.md)).
  - `settings` (merged into `settings.json` at launch on Linux, at activation
    on darwin; declared keys win) and `keys` (`keys.json`, as a link).
  - It also sets herdr-core and `hardware.graphics` on (`mkDefault`), and
    warns if the core is older than the app's `coreMin`.
  - With the core enabled, the wrapper pins Herdr's hc lookup to
    `programs.herdr-core.package`'s bin (`HERDR_CORE_DIRS`). Up to core
    0.1.22, Herdr led every pane's PATH with the folder it found hc in, and
    the system profile there shadowed `/run/wrappers/bin`'s setuid `sudo`
    ([decision](../decisions/herdr-app-pin-core-dir.md)). Since 0.1.23, an
    auto-started core puts the login PATH first. On darwin the pin
    is settings.json's `core = /etc/herdr-core/hc`, an `environment.etc` link
    to the same package.
- `programs.herdr-md`:
  - `enable`, `package`: the herdr-md markdown viewer mod and `mdh`.
  - The mod is linked into each core user's
    `~/.config/herdr-app/mods/herdr-md`, a real folder holding one link per
    file, because Herdr and the mod both write into it
    ([decision](../decisions/herdr-md-store-build.md)).
- `services.herdr-update-check`:
  - `enable`, `package`.
  - The schedule is a NixOS `calendar` (systemd user timer, `Type=exec`,
    `restartIfChanged = false`, `ConditionUser` for hc's users) or a darwin
    `startCalendarInterval` (launchd agent).
  - It checks only the enabled programs, against their configured packages'
    versions.

**File options default to null, which leaves the file alone.** Herdr's saves
write through symlinks,[^app-persist-rs] so stow can own the files and
version the app's edits. nebula does exactly that
([decision](../decisions/herdr-app-config-via-stow.md)). Given content, a
file becomes a store link: `systemd-tmpfiles` `L+` on NixOS, `ln -sfn` from
the activation script on darwin.

Stowed **mods** have two limits. `image()` and `svg()` won't load a file
whose path resolves outside `~/.config/herdr-app`, which every stow link
does. And an edit in the repo doesn't hot-reload the mod until you
`touch -h` its link. The `ai-usage` sidebar panel works around the first
([decision](../decisions/ai-usage-collector-daemon.md)); its data comes from
the [ai-usage](ai-usage.md) daemon. That panel is the custom mod that
replaced the TUI's cost tracker, the tab-bar usage bars.

Darwin began as a plain nixpkgs entry in [user-packages](user-packages.md).
It became a twin when the flake pin extended to darwin, and the twins now
share one option set from the sub-flake, per the
[cross-OS module twins pattern](../patterns/cross-os-module-twins.md).
Since 2026-11-01 the darwin twin also carries the macs' enables
(`programs.herdr-app`, `programs.herdr-core.users = [ "k" ]`,
`services.herdr-update-check`, and since 2026-12-05 `programs.herdr-md`):
one user and one setup on every mac, where nebula keeps its own in
[nebula-herdr](nebula-herdr.md).
On [nebula](../hosts/nebula.md), [nebula-herdr](nebula-herdr.md) turns on the
app, the core and the update check.

Mounted ungated on every host
([host-mounted modules pattern](../patterns/host-mounted-modules.md));
auto-discovered via the [Dendritic module layout](../patterns/dendritic-modules.md).

Shared shell helpers and the session coordinator use hc for terminal
operations, with tmux retained as a fallback
([decision](../decisions/hc-terminal-coordination.md)).

## Source

- Darwin module: [`modules/darwin/herdr.nix`](../../modules/darwin/herdr.nix) →
  [`flakes/herdr/modules/darwin.nix`](../../flakes/herdr/modules/darwin.nix)
- NixOS module: [`modules/nixos/herdr.nix`](../../modules/nixos/herdr.nix) →
  [`flakes/herdr/modules/nixos.nix`](../../flakes/herdr/modules/nixos.nix)
- Shared options: [`flakes/herdr/modules/common.nix`](../../flakes/herdr/modules/common.nix)

[^herdr-project-site]: herdr project site
[^herdr-repository]: herdrdev/herdr repository
[^subflake-readme]: `flakes/herdr/README.md`: modules, config files and stow
[^core-systemd-rs]: herdr-core `src/platform/systemd.rs`: `spawn()` and `linger()`
[^nixos-users-groups]: NixOS `users-groups.nix`: the `linger` option and `systemd.services.linger-users`
[^app-persist-rs]: herdr-app `src/persist.rs`: `resolve_target`, `write_atomic` and their symlink tests
