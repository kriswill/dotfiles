---
type: NixOS Module
title: Nix Daemon
description: 'nebula runs nixpkgs'' own Nix and its nix-daemon instead of Determinate Nix: one Nix from cache.nixos.org, linked against the system''s libraries, at the cost of FlakeHub Cache, lazy trees and parallel evaluation.'
resource: modules/nixos/nix-daemon.nix
tags: [nixos-module, nix]
generated: { by: claude-code/fable-5.2, at: 2026-12-18T16:30:00-08:00 }
---

Sets `nix.package = pkgs.nix` (2.35.6 on 2026-12-18) and pins
`nix.registry.nixpkgs` to this flake's nixpkgs. snowglobe-factory defaults
`nix.package` to Lix at priority 1337, so the plain assignment wins. Why,
what was measured and what it cost:
[nebula Runs nixpkgs' Nix](../decisions/nebula-nixpkgs-nix.md). The Macs
stay on Determinate Nix ([determinate](determinate.md)).

- **Lix is not an option.** It lacks Nix ≥ 2.26 relative-path input locking,
  and the `./flakes/*` inputs then rewrite `flake.lock` on every rebuild
  ([Replace Lix With Determinate Nix](../decisions/lix-to-determinate.md)).
- **No FlakeHub Cache on nebula.** Fetching from it needs determinate-nixd's
  login. Substituters are cache.nixos.org and hyprland.cachix.org; the rest
  is built here. CI still builds nebula's system, as a check.
- **Mixed with the Macs.** Both implementations read the same `flake.lock`
  and evaluate this flake to the same derivations (checked 2026-12-18).
- **Settings are plain NixOS again.** `/etc/nix/nix.conf` is the generated
  file; there is no `nix.custom.conf`. Determinate-only settings
  (`lazy-trees`, `eval-cores`) would be unknown here.
- **Left on disk by Determinate Nix**, unused and safe to delete as root:
  `/nix/var/determinate`, `/etc/nix/sentry-endpoint`, and the
  `provenance` column it added to the store database, which nixpkgs' Nix
  ignores.

Mounted ungated on every NixOS host
(see the [host-mounted modules pattern](../patterns/host-mounted-modules.md));
auto-discovered via the [Dendritic module layout](../patterns/dendritic-modules.md).

## Source

- Module: [`modules/nixos/nix-daemon.nix`](../../modules/nixos/nix-daemon.nix)
