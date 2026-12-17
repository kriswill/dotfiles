---
type: Nix Package
title: Kitten
description: Standalone kitty helper used for fastfetch graphics on macOS and NixOS.
resource: pkgs/kitten.nix
tags: [package]
generated: { by: openai/codex, at: 2026-12-17T09:23:53-08:00 }
sources:
  - id: upstream
    resource: https://github.com/kovidgoyal/kitty/releases/tag/v0.51.1
    title: kitty 0.51.1 binaries
---

The [package](../../pkgs/kitten.nix) pins separate Apple Silicon and Linux x86-64 release binaries.[^upstream] Refresh both hashes on a bump.

## Notes

- On nebula, [fastfetch](../modules/fastfetch.md) needs `kitten` for its `kitty-icat` logo even without the full kitty terminal.
- fastfetch doesn't call it directly: its wrapper puts a shim named `kitten` first on
  fastfetch's PATH, which adds two arguments in Herdr panes and otherwise `exec`s the
  next `kitten` on PATH, this one on nebula
  ([decision](../decisions/fastfetch-kitten-shim.md)).

[^upstream]: kitty 0.51.1 binaries
