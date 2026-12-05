---
title: 'A big Cognee load blocks the store: writes queue behind conflict review, recall times out'
id: n-061f96fed4
kind: lesson
date: 2026-12-02
source:
  - 1,893-section docs load into 60eccd45, 2026-12-02
  - mini's cognee.log
---

Every `POST /api/v1/remember` ends with an improve whose conflict review (`review_conflicts`, `write_conflicts`) holds the dataset's lock. Sending 1,893 sections as 13 requests queued 13 reviews. Later remembers, including other sessions' notes, waited behind them, and recalls timed out at 120 s while extraction ran. The dataset status kept reading `DATASET_PROCESSING_COMPLETED` while queued requests waited, so check that the store lists the expected items before calling a load done. For bulk loads send each remember with `self_improvement=false` (the route honours an explicit false), then one `POST /api/v1/improve` with `review_conflicts: false`.
