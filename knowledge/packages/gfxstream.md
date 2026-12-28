---
type: Overlay
title: Gfxstream
description: 'TEMPORARY macOS-only overlay fixing one wrong pointer type in gfxstream, which clang 23 rejects, so that Podman Desktop builds on the Macs.'
resource: overlays/gfxstream.nix
tags: [overlay, temporary, darwin]
generated: { by: claude-code/opus-5.6, at: 2026-12-28T15:15:20-08:00 }
sources:
  - id: nixpkgs-607718
    resource: https://github.com/NixOS/nixpkgs/pull/607718
    title: 'NixOS/nixpkgs#607718: gfxstream: fix build on Darwin'
---

The nixpkgs pinned by the 2026-12-28 lock update (`08188e7`) moved its default
clang from 21 to 23. `MacNative.m` declares a pointer to an `IOSurfaceRef`,
which is a pointer already; clang 21 warned, clang 23 stops. The overlay makes
the same one-line change as the open upstream fix.[^nixpkgs-607718]

gfxstream is under [Podman Desktop](../modules/podman-desktop.md) on the Macs,
through krunkit, libkrun-efi and rutabaga_gfx. On Linux the overlay passes the
package through unchanged.

It does nothing once nixpkgs' own `postPatch` touches `MacNative.m`. **Delete
it then**, with its line in [`modules/overlays.nix`](../../modules/overlays.nix).

## Source

- Overlay: [`overlays/gfxstream.nix`](../../overlays/gfxstream.nix)

[^nixpkgs-607718]: NixOS/nixpkgs#607718
