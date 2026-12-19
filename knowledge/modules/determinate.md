---
type: Darwin Module
title: Determinate
description: 'Determinate Nix — Nix plus determinate-nixd, which owns /etc/nix/nix.conf — wired on the Macs through the determinate flake''s nix-darwin module, so each Mac''s own Nix settings are declared and land in /etc/nix/nix.custom.conf. nebula left it on 2026-12-18.'
resource: modules/darwin/determinate.nix
tags: [darwin-module]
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
`/etc/nix/nix.custom.conf`, where the host's own settings go. The module
imports the `determinate` flake input's nix-darwin module,[^determinate-flake]
is universal within the class and is auto-discovered via the
[Dendritic module layout](../patterns/dendritic-modules.md). It had a NixOS
twin until 2026-12-18, when nebula moved to nixpkgs' own Nix
([nix-daemon](nix-daemon.md),
[decision](../decisions/nebula-nixpkgs-nix.md)).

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

[^determinate-nixd]: Determinate Nixd (configuration and defaults)
[^determinate-flake]: determinate flake (nixosModules / darwinModules)
