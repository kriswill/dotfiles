---
title: Put [skip ci] in the commit title when a path-filtered change needs no host build
id: n-a8638b0e8c
kind: preference
date: 2026-07-11
source:
  - 'Kris, PR #38'
  - knowledge/decisions/ci-github-actions.md
verified: 2026-12-05 34bcaf0d
---

CI builds the k and nebula closures (40 minutes or more uncached) whenever a commit touches flake.nix, flake.lock, modules/, pkgs/, overlays/, lib/, flakes/ or the CI workflow, and pushes them to the paid FlakeHub cache. When such a commit can't change build outputs (docs, comments, knowledge/ only alongside), put `[skip ci]` in its title. The PR then shows no check, which is fine. Don't use it on commits that change outputs: those builds fill the cache the hosts pull from.
