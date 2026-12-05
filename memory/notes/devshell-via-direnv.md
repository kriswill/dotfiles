---
title: Run dev-shell tools (okf, statix, deadnix) with direnv exec, not nix develop
id: n-904e7f1a45
kind: preference
date: 2026-07-03
source:
  - Kris
  - .envrc (use flake)
  - modules/dev.nix
verified: 2026-12-05 34bcaf0d
---

Kris's workflow is direnv (`.envrc` with `use flake`), not `nix develop`. Run repo tooling as `direnv exec . okf validate`. direnv adds stdlib functions such as `PATH_add` that plain `nix develop` lacks, and nix-direnv caches the shell, watching only .envrc, flake.nix and flake.lock. After editing `modules/dev.nix`, run `direnv reload` before testing. Write shellHooks in plain POSIX so both entry paths work.
