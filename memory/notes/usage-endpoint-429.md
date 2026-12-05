---
title: Claude's OAuth usage endpoint returns 429 for minutes after a burst of calls
id: n-1ea7427a37
kind: lesson
date: 2026-12-05
source:
  - herdr usage tab indicator work, 2026-08-30
  - knowledge/decisions/drop-herdr-tui.md
verified: 2026-12-05 3112bd22
---

About 25 calls in 10 minutes to the OAuth usage endpoint locked the account out for over 5 minutes, despite `retry-after: 1`. So nothing new should poll it: take usage figures from what already has them, the statusline's JSON or the ai-usage daemon's snapshot. The herdr TUI's tab indicator worked that way (a statusline-spawned watcher published the weekly figures as workspace tokens). Changed 2026-12-05: that indicator, its watcher and the TUI are gone, so `herdr-usage-watcher.ts` and `dotbar-usage` no longer exist.
