---
id: n-8e3b344e1a
kind: preference
date: 2026-12-05
source:
  - Kris, 2026-12-02
  - memory/README.md
verified: 2026-12-05 49e58ecc
---

# Memory house rules: write a note on purpose, never rely on capture or plugin remember

Write one finding per file in `memory/notes/` if a later session would act differently for it. Start it with YAML front matter (`kind`, `date`, `source`), then a searchable `# title`. Keep it under about 1,100 bytes. Commit it, preview with `notes.ts sync --dry-run`, then sync. Keep repo facts out of the plugin's remember and the harness's private memory. Capture is off. Keep out transcripts, output, status, release notes, secrets and work-project facts. Cite docs by path in `source:` and read them in the repo.

Clarified 2026-12-03: refine a fact in place and keep its id. Replace a reversed claim with a new filename and `supersedes:`, and move the old file to `memory/retired/`.

Changed 2026-12-05: notes moved to front matter; before, the title came first with `key: value` lines under it.
