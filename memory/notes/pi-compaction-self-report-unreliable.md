---
title: 'verifying pi auto-compaction: trust the session JSONL CompactionEntry, not the agent — summaries inherit the "it never fired" conclusion'
id: n-9446cb9c72
kind: lesson
date: 2026-12-05
source: session on k, 2026-12-05 (auto-compaction test, herdr t11q)
---

Asked a pi sub-agent "report when auto-compaction fires", it answered
"No — never fired" three times while the session JSONL recorded three
`CompactionEntry` records (tokensBefore 189,042 / 193,940 / 191,317, right
at the 262,144 − 73,728 = 188,416 trigger). Cause: each compaction
summarizes iteratively, so summary N+1 carries summary N's conclusion —
the first pass summarized the report that said "no compaction", and every
later pass read that negative conclusion as its own history. The agent
literally cannot see the event that erased its earlier evidence. Ground
truth is `grep '"type": *"compaction"'` on the session file
(`~/.pi/agent/sessions/<dir>/<id>.jsonl`): tokensBefore, firstKeptEntryId
and the summary text are all there. Verify compaction behavior from the
file, not from the model's self-report.