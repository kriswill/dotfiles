---
title: 'Dotfiles memory: notes in `dotfiles`, docs in a separate reference store, plugin fork everywhere'
id: n-2175bb2075
kind: decision
date: 2026-12-02
source:
  - Kris, dotfiles session t81, 2026-12-02
  - coordinator interview
---

Kris chose: dataset 60eccd45 (`dotfiles`) becomes a notes-only store, recalled on every prompt. The knowledge/ OKF docs and docs/ manuals move to a separate reference store owned by `dotfiles-sync`, searched on demand. Every host switches to the `cognee-memory@cognee-local` fork, the only build with `COGNEE_CAPTURE=off` and the `COGNEE_RECALL_*` settings. The reference store's name is still Kris's to choose.
