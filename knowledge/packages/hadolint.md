---
type: Overlay
title: Hadolint
description: 'TEMPORARY overlay rebuilding hadolint with jailbroken language-docker and spdx after nixpkgs moved haskellPackages to GHC 9.12, whose boot libraries break both packages'' upper bounds.'
resource: overlays/hadolint.nix
tags: [overlay, temporary]
generated: { by: okflight/0.5.0, at: 2026-11-29T20:51:37+00:00 }
---

The nixpkgs pinned by the 2026-11-29 lock update (`f684076`) builds
`haskellPackages` with GHC 9.12. Two of hadolint's dependencies have upper
bounds that exclude the GHC 9.12 boot libraries, so they fail at Cabal
configure, and hydra has no hadolint to fetch:

- language-docker 16.0.0 wants `time <1.14`.
- spdx 1.1.0.1 wants `Cabal-syntax` 3.10, 3.12 or 3.16; the boot set ships 3.14.

The overlay jailbreaks both in a private extension of `haskellPackages` and
rebuilds only `hadolint` from it, so no other Haskell package changes.
hadolint 2.15.1 builds that way and its whole test suite passes. It applies on
both OSes: the neovim modules ([darwin](../../modules/darwin/neovim.nix),
[nixos](../../modules/nixos/neovim.nix)) install hadolint as efm-langserver's
Dockerfile linter.

**Delete this overlay** (and its line in
[`modules/overlays.nix`](../../modules/overlays.nix)) at the first
flake.lock bump where `nix build nixpkgs#hadolint` succeeds without it.

## Source

- Overlay: [`overlays/hadolint.nix`](../../overlays/hadolint.nix)
