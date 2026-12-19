---
title: 'nebula runs nixpkgs'' Nix, not Determinate Nix: no determinate-nixd, no FlakeHub Cache there'
id: n-fd0bbd655b
kind: decision
date: 2026-12-18
source:
  - Kris, 2026-12-18 ("let's switch back to nix-daemon")
  - knowledge/decisions/nebula-nixpkgs-nix.md
  - modules/nixos/nix-daemon.nix
---

Kris moved nebula off Determinate Nix after asking whether it is open source: determinate-nixd is a closed binary, and Determinate's own library copies (wasmtime, sqlite, krb5) kept showing up in the vulnerability scan with nothing to swap in. nebula now uses `pkgs.nix`; the Macs stay on Determinate. Consequences to act on: `determinate-nixd` doesn't exist on nebula; `lazy-trees` and `eval-cores` are unknown settings there; nebula can't fetch from FlakeHub Cache, so a build CI already did is compiled again locally (NVIDIA driver, Node, Herdr, Hermes). Don't put Lix back: relative-path flake inputs churn the lock. Both Nix implementations read the same flake.lock.
