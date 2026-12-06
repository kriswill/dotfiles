---
title: Mini's Cognee build can't load HTML or SVG; upload manuals as Markdown or plain text
id: n-6172fe9618
kind: lesson
date: 2026-11-30
source:
  - session 568d94a1, 2026-11-30
  - cognee[postgres-binary]==1.6.11
verified: 2026-12-05 c4e79a4e
---

The installed `cognee[postgres-binary]==1.6.11` lacks several optional document loaders, so HTML and SVG uploads fail. When docs/ manuals were loaded, the .html renders (such as docs/nrs-pipeline.html) were left out and only the Markdown went in. Send Markdown or plain text.
