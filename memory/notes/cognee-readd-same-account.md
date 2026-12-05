---
title: Re-adding identical content to Cognee updates in place only from the same account, else duplicates
id: n-3014bb45c7
kind: how-it-works
date: 2026-12-02
source: fork v1.6.11+custom.2 cognee/modules/ingestion/identify_many.py
---

Ingestion finds an existing item by content hash within (dataset, uploading account, tenant), filtering on `Data.owner_id == user.id`. The same bytes from the same account keep the data id: `external_metadata` and `node_set` are patched, and cognify skips the item as already processed, so `importance_weight` keeps its built value. The same bytes from another account become a second item. In the `dotfiles` store every session writes as `dotfiles-claude`, so re-sending an unchanged note is harmless. A writer under another account (a script with its own key) would add a second copy instead.
