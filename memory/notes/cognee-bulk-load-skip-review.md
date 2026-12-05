---
title: 'A Cognee bulk load can skip conflict review: send self_improvement=false, then one improve'
id: n-afc08cd962
kind: how-it-works
date: 2026-12-02
source:
  - 'fork v1.6.11+custom.2: get_remember_router.py:570, remember.py, loop_agnostic_lock.py, get_improve_router.py:39'
  - mini's cognee.log 2026-12-02
---

The multipart `POST /api/v1/remember` turns `self_improvement` on only when the form field is missing. Send `-F self_improvement=false` with each batch and no improve runs, so the batch holds the dataset lock only for add and cognify. After the last batch, send one `POST /api/v1/improve` with `review_conflicts: false`; it still builds the global context index that dataset routing reads. A background remember answers 200 as soon as its uploads are in memory. Its add then waits in-process for the dataset lock, first come first served, with no timeout. An improve holds that lock for its whole run, so each queued remember's own improve and conflict review runs in turn after the current one.
