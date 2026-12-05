---
title: 'A recalled note missing its kind line, date line or closing --- is not damaged: the recall hook drops repeated lines'
id: n-f049c0c424
kind: how-it-works
date: 2026-12-05
source:
  - knowledge/decisions/memory-notes-front-matter.md
  - cognee-memory plugin 1.8.14, scripts/session-context-lookup.py (_line_entries) and _injection_ledger.py (render)
---

The Cognee plugin's recall hook splits recalled notes into one entry per non-blank line and drops any entry whose text is already in the session's context, within one recall and across prompts. So a second note of the same kind arrives without its `kind: lesson` line, a shared `date:` goes the same way, and of all the `---` fences only the first in a session is shown. The file and the stored chunk are whole; read `memory/notes/<file>` or run `search.ts` for the full text. Cognee itself does nothing with front matter: the text loader stores the file as one chunk as written, and the date, weight, kind and id it ranks on come from `notes.ts sync`'s `external_metadata`.
