---
title: okf-cognee-sync mirrors committed knowledge/ from mini's checkout, never the working tree
id: n-c7a3c06f9b
kind: how-it-works
date: 2026-11-29
source:
  - knowledge/modules/okf-cognee-sync.md
  - modules/hosts/mini/okf-cognee-sync.nix
---

The mirror runs on mini every 30 minutes as `dotfiles-sync` and reads blobs at HEAD of `~/src/github/kriswill/dotfiles` with `git ls-tree` and `git show`. An edit reaches Cognee only after it's committed and mini's checkout has it. Each upload carries `source: knowledge/<path>` and `git_blob_sha` metadata. The sync deletes and re-adds only its own changed items and never touches anything else in the dataset. `okf-cognee-sync --status` exits 1 on drift; `--dry-run` shows the plan.
