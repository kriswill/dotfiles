---
title: 'Dotfiles memory is one Cognee store: notes as dotfiles_notes, docs as okf sections'
id: n-2d8344d0cb
kind: decision
date: 2026-12-02
source: Kris, dotfiles session t81, after the coordinator's scratch-store test
supersedes: n-2175bb2075
---

Kris chose one store, 60eccd45 `dotfiles`. It holds the notes from `memory/notes/` (node set `dotfiles_notes`) and every `knowledge/` doc plus the `docs/` manuals as titled sections of about 1 KB (node set `okf`), mirrored by `okf-cognee-sync`. Per-prompt recall filters to `dotfiles_notes` (`COGNEE_RECALL_PROJECT_NODE_SET`); in the test that recalled notes 15/15, as well as a notes-only store. Docs are searched on demand with the dotfiles-memory skill's `search.ts`. Every host runs the `cognee-memory@cognee-local` fork with capture off.
