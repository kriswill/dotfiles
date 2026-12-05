---
title: Improve failed with "buffer pool is full" until mini's graph buffer pool went to 1 GiB
id: n-8b4329b1bf
kind: lesson
date: 2026-11-30
source: sessions 568d94a1 and c89b9e39, 2026-11-30
---

Loading 24 docs manuals into the dotfiles store left it `DATASET_PROCESSING_ERRORED`: improve's persistence stage ran out of the graph database's buffer pool, with `KUZU_BUFFER_POOL_SIZE` at 256 MiB. Raising it to 1 GiB let the failing stage complete and the dataset reach `DATASET_PROCESSING_COMPLETED`. A whole-dataset improve's memory grows with the store, which is another reason to keep stores small.
