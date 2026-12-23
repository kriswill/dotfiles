---
title: Re-adding identical content to Cognee updates in place only from the same account, else duplicates
id: n-3014bb45c7
kind: how-it-works
date: 2026-12-02
source:
  - fork v1.6.11+custom.2 cognee/modules/ingestion/identify_many.py
  - fork v1.6.18+custom.1 cognee/tasks/ingestion/ingest_data.py
---

Ingestion finds an existing item by content hash within (dataset, uploading account, tenant), filtering on `Data.owner_id == user.id`. The same bytes from the same account keep the data id: `external_metadata` and `node_set` are patched, and cognify skips the item as already processed. Since 1.6.18 the item's stored `importance_weight` is set again too (to 0.5 when the request names none), but its chunks keep the weight they were built with; forget and re-add to change ranking. The same bytes from another account become a second item. In the `dotfiles` store every session writes as `dotfiles-claude`, so re-sending an unchanged note is harmless. A writer under another account (a script with its own key) would add a second copy instead.
