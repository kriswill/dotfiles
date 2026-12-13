---
type: Dual Module
title: Freehand
description: 'FreeHand ships its module with its sub-flake (./flakes/freehand/module.nix, one file for NixOS and nix-darwin); re-export it into the Dendritic module set so hosts pick it up like any in-tree modules/darwin/* module.'
resource: modules/darwin/freehand.nix
tags: [darwin-module, nixos-module]
generated: { by: okflight/0.5.0, at: 2026-12-13T07:31:53+00:00 }
---

FreeHand ships its module with its sub-flake (./flakes/freehand/module.nix, one file for NixOS and nix-darwin); re-export it into the Dendritic module set so hosts pick it up like any in-tree modules/darwin/* module. Inert until a host sets `programs.freehand.enable = true;`. The module builds FreeHand from the host's own pkgs, so no overlay is needed. The nixos twin is modules/nixos/freehand.nix.

Imported on every host of both classes but disabled by default — hosts opt in with
`programs.freehand.enable = true;`
(see the [host-mounted modules pattern](../patterns/host-mounted-modules.md));
auto-discovered via the [Dendritic module layout](../patterns/dendritic-modules.md).
A cross-OS twin — parallel implementations in each class dir (see the
[cross-OS module twins pattern](../patterns/cross-os-module-twins.md)).

## Source

- darwin module: [`modules/darwin/freehand.nix`](../../modules/darwin/freehand.nix)
- NixOS module: [`modules/nixos/freehand.nix`](../../modules/nixos/freehand.nix)
- Options under: `programs.freehand`
