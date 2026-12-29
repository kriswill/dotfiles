---
type: Overlay
title: Gitlint
description: 'TEMPORARY overlay giving gitlint the pname nixpkgs'' new Python metadata check expects, until the pin contains the upstream fix.'
resource: overlays/gitlint.nix
tags: [overlay, temporary]
generated: { by: claude-code/opus-5.6, at: 2026-12-28T14:16:36-08:00 }
sources:
  - id: nixpkgs-607565
    resource: https://github.com/NixOS/nixpkgs/pull/607565
    title: 'NixOS/nixpkgs#607565: gitlint: fix build'
---

The nixpkgs pinned by the 2026-12-28 lock update (`08188e7`) checks that a
Python package's `pname` matches its project name. gitlint is built from
`gitlint-core`, so its build failed at the very end with "No package metadata
was found for gitlint". The overlay makes the same one-word change as the
upstream fix,[^nixpkgs-607565] which was merged hours after our pin.

It applies on both OSes: the neovim modules
([darwin](../../modules/darwin/neovim.nix),
[nixos](../../modules/nixos/neovim.nix)) install gitlint as
[efm-langserver's](../nvim/lsp.md) git commit linter.

It does nothing once nixpkgs names the package `gitlint-core`. **Delete it
then**, with its line in [`modules/overlays.nix`](../../modules/overlays.nix).

## Source

- Overlay: [`overlays/gitlint.nix`](../../overlays/gitlint.nix)

[^nixpkgs-607565]: NixOS/nixpkgs#607565
