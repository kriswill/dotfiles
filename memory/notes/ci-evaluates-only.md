---
title: 'A green CI check does not mean a host builds: dotfiles CI only evaluates, so build lock updates on k before merging'
id: n-0a3f12d338
kind: decision
date: 2026-12-28
source:
  - Kris, 2026-12-28
  - .github/workflows/ci.yml
  - knowledge/decisions/ci-github-actions.md
supersedes: n-a8638b0e8c
---

Kris: GitHub "has issues with properly issuing macs to build with", so "just use CI to do the evaluations, but not build the machines". Since 2026-12-28 `ci.yml` evaluates all four hosts on Linux and builds nothing, and nothing from this repo fills the FlakeHub cache.

So before merging the weekly flake.lock PR, or pushing a change to packages, build the Macs on k:

`nix build --no-link --keep-going .#darwinConfigurations.{k,mini,SOC-Kris-Williams}.system`

mini has packages k lacks (onnxruntime for Hermes): clang 23 broke it on 2026-12-28 while CI, which built only k and nebula, was green. nebula builds its own with `nrb`.

`[skip ci]` in a commit title still works for a change that can't alter a host, but it saves minutes now, not an hour, so it is optional.
