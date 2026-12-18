---
type: Decision
title: Pin Cachix Inside the devenv Input
description: 'Keep the fork’s old Cachix lock from reappearing on input refreshes while sharing the host’s nixpkgs.'
tags: [nix, devenv, cachix]
status: stable
generated: { by: openai/codex, at: 2026-12-17T09:59:04-08:00 }
sources:
  - id: cachix-746
    resource: https://github.com/cachix/cachix/pull/746
    title: Cachix support for crypton 1.1
---

## Context

Commit `4e45d5c2` updated `devenv/cachix` in the root lockfile only.
Refreshing [devenv](../modules/devenv.md) restored the fork’s Cachix 1.12.1.
It imports `Data.ByteArray` from `memory`, but crypton 1.1 uses `ram`, so
GHC cannot find `ByteArrayAccess (Digest SHA256)` in `Cachix/API/Signing.hs`.[^cachix-746]

## Decision

Override `devenv.inputs.cachix` in [flake.nix](../../flake.nix) with v1.15.0.
Repeat the fork’s four `follows` links: replacing the URL alone imports
Cachix’s own devenv and a second package set. Remove the override once the
fork locks a compatible Cachix (1.13 or newer) and the host build passes.

[^cachix-746]: Upstream support for the move from `memory` to `ram`.
