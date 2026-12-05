---
title: The dotfiles Cognee store holds notes only; docs stay in the repo and notes cite them
id: n-9ce5550deb
kind: decision
date: 2026-12-02
source: Kris, dotfiles session t81 and mini/t5k, 2026-12-02
supersedes: n-2d8344d0cb
---

Kris, after a 1,893-section docs load blocked the store for over an hour: "we're going to remove the docs and okf from the memory store. lessons and other notes can just reference files in the repo", and "I think we just remove the sync job". So 60eccd45 (`dotfiles`) holds only `memory/notes/`, loaded by sessions with `notes.ts sync` as `dotfiles-claude`. `okf-cognee-sync` is retired. A note that rests on a doc names it in `source:`; read `knowledge/` and `docs/` in the checkout. Per-prompt recall stays CHUNKS k6 on `dotfiles_notes`.
