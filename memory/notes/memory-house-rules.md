# Memory house rules: write a note on purpose, never rely on capture or plugin remember

id: n-8e3b344e1a
kind: preference
date: 2026-12-02
source: Kris, 2026-12-02; memory/README.md

What a later session should know goes in `memory/notes/` as one finding per note: under about 1,100 bytes, a title naming the symptom or term someone would search, and `kind`, `date` and `source` lines. Commit it and load it with the dotfiles-memory skill (`notes.ts sync`). Write one only if a later session would act differently for it. Capture is off. Don't use the cognee plugin's remember, or a harness's private memory, for repo facts. Keep out transcripts, tool output, status, release notes, secrets and work-project facts. A changed claim is a new note with `supersedes:`, and the old file moves to `memory/retired/`. Docs aren't in the store: cite them by path in `source:` and read them in the repo.
