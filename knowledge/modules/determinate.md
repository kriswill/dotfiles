---
type: Dual Module
title: Determinate
description: 'Determinate Nix — Nix plus determinate-nixd, which owns /etc/nix/nix.conf — wired on both OSes through the determinate flake''s modules, so each host''s own Nix settings are declared and land in /etc/nix/nix.custom.conf.'
resource: modules/darwin/determinate.nix
tags: [darwin-module, nixos-module]
generated: { by: claude-code/opus-5.5, at: 2026-11-29T16:30:00-08:00 }
sources:
  - id: determinate-nixd
    resource: https://docs.determinate.systems/determinate-nix/determinate-nixd/
    title: Determinate Nixd (configuration and defaults)
  - id: determinate-flake
    resource: https://github.com/DeterminateSystems/determinate
    title: determinate flake (nixosModules / darwinModules)
---

determinate-nixd owns `/etc/nix/nix.conf` and includes
`/etc/nix/nix.custom.conf`, where the host's own settings go. Both twins
import the `determinate` flake input's module for their class.[^determinate-flake]
They are a cross-OS twin
([pattern](../patterns/cross-os-module-twins.md)), universal within each
class, auto-discovered via the
[Dendritic module layout](../patterns/dendritic-modules.md).

## NixOS (nebula)

Determinate Nix replaces snowglobe-factory's Lix default. snowglobe sets
`nix.package` at priority 1337 (setDefault), so the determinate module's
plain assignment wins, with no fork and no mkForce. The NixOS-generated
`nix.settings` reach `nix.custom.conf`, so snowglobe's settings survive.
Why Lix had to go: [Replace Lix With Determinate Nix](../decisions/lix-to-determinate.md).

On top of that the module adds the install.determinate.systems substituter
and FlakeHub cache key, and pins `nix.registry.nixpkgs.flake` to this
flake's nixpkgs (otherwise determinate pins the registry to FlakeHub's
nixpkgs-weekly). It also sets `narinfo-cache-negative-ttl = 300` (default
3600). Without it, an `nrs` run before CI has pushed nebula's toplevel to
FlakeHub Cache leaves the misses cached, and later runs keep building
locally for up to an hour after the paths arrive. The daemon does the
lookups and `k` is not trusted, so it can't be overridden per command.
Measured 2026-10-24 against a throwaway HTTP cache on localhost. A path
published 2 s after a recorded miss was found at t=303 s with 300. With the
old 3600 it was still missing at t=343 s. No HTTP request was made while the
miss was cached.

## darwin (the Macs)

Since 2026-11-29 the Macs import `darwinModules.default` too. Before that,
`nix.custom.conf` was the installer's untouched stub and no setting of the
Macs' own was declared anywhere. The first settings come from the
[nix-cache](nix-cache.md) module, and the reason the twin exists is
[LAN Nix cache](../decisions/lan-nix-cache.md). Three things the module's
users need to know:

- **The installer stub blocks first activation.** mini and SOC-Kris-Williams
  had the installer's two-comment `nix.custom.conf`, and nix-darwin refuses
  to replace an `/etc` file it doesn't recognise. The module lists the stub's
  sha256 in `knownSha256Hashes`, so activation moves it to
  `nix.custom.conf.before-nix-darwin`.
- **nix-daemon needs a restart for new substituters or keys.** It reads
  them only at startup. determinate-nixd watches `/etc/nix/nix.custom.conf`
  and did restart it on mini's first activation, when that path went from
  the installer's file to a symlink (its log,
  `/var/log/determinate-nix-daemon.log`: "Restarting the Determinate Nix
  daemon because /etc/nix/nix.custom.conf changed"). The next activation
  changed the file's content and nothing restarted: the path is a symlink
  into `/etc/static`, and activation only repoints `/etc/static`. So a
  `postActivation` step keeps the applied file's sha256 in
  `/var/db/nix-darwin-determinate-custom-conf.sha256` and kickstarts
  `systems.determinate.nix-daemon` when it changes, ending any builds in
  flight. Comparing with `/run/current-system`'s copy instead doesn't work:
  the reloaded `org.nixos.activate-system` daemon has already repointed it
  by `postActivation`. `fallback` and `connect-timeout` took effect without
  a restart, because clients send them with each connection.
- **It always writes `/etc/determinate/config.json`.** The Native Linux
  Builder's `cpuCount = 1` and `memoryBytes = 8 GiB` can't be null in the
  module, so the file always appears. Those are determinate-nixd's documented
  defaults (one CPU is faster under macOS's Virtualization
  framework),[^determinate-nixd] so the builder is unchanged. With no settings
  of ours, `nix.custom.conf` holds the module's defaults, `cores = 0` and
  `sandbox = false`, which are what the Macs already used.

[core](core.md)'s `nix.enable = lib.mkForce false` stays. The darwin module
sets the same value.

## Source

- darwin module: [`modules/darwin/determinate.nix`](../../modules/darwin/determinate.nix)
- NixOS module: [`modules/nixos/determinate.nix`](../../modules/nixos/determinate.nix)

[^determinate-nixd]: Determinate Nixd (configuration and defaults)
[^determinate-flake]: determinate flake (nixosModules / darwinModules)
