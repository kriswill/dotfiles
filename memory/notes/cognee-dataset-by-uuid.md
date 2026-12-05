---
title: The dotfiles Cognee store is addressed by UUID 60eccd45; a name creates a second dataset
id: n-5f043544ec
kind: how-it-works
date: 2026-12-03
source:
  - GET /api/v1/datasets as dotfiles-claude, 2026-12-02
  - .claude/settings.json
  - cognee get_unique_dataset_id.py (fork v1.6.11+custom.2)
  - recreate on mini, 2026-12-03
verified: 2026-12-03 06a89801
---

Dataset 60eccd45-bd3c-5328-b532-c8c09bdc236a is named `dotfiles` (formerly dotfiles-knowledge) and owned by `dotfiles-sync@mini.home.lan`. A dataset name resolves only among datasets the principal owns, so a session naming `dotfiles` would create a second, empty one under its own account. Pin it by id in `COGNEE_PLUGIN_DATASET` and `COGNEE_PLUGIN_READ_DATASET_IDS`. A dataset id is uuid5 of the name it was created under, plus owner and tenant, and a rename keeps the id. Corrected 2026-12-03: recreating the renamed store as `dotfiles` gave a new id (03fe9f40); creating it as `dotfiles-knowledge` under `dotfiles-sync` gave 60eccd45 back, then a rename to `dotfiles`.
