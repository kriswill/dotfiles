---
type: Decision
title: Write Memory Notes with YAML Front Matter
description: 'The notes in memory/notes/ carry title, id, kind, date and source in YAML front matter instead of a heading with key lines below it, so the herdr-md viewer and other tools read them as metadata; Cognee stores the file as written and takes nothing from the front matter, but its embedder needs the title to come first.'
tags: [cognee, agent-memory]
status: stable
generated: { by: claude-code/fable-5.2, at: 2026-12-05T16:10:00-08:00 }
sources:
  - id: memory-readme
    resource: ../../memory/README.md
    title: 'memory/README.md ("A note": the format)'
  - id: before
    resource: ../../memory/results/2026-12-05-60eccd45-before-frontmatter.json
    title: Question-set scores before the conversion
  - id: after
    resource: ../../memory/results/2026-12-05-60eccd45-after-frontmatter.json
    title: Question-set scores with the title below the front matter
  - id: title-first
    resource: ../../memory/results/2026-12-05-60eccd45-title-first.json
    title: Question-set scores with the title as the first key
---

**Where:** [dotfiles agent memory](dotfiles-agent-memory-notes.md),
[dotfiles-cognee](../modules/dotfiles-cognee.md), the
[herdr-md front-matter view](herdr-md-view-registry.md).

## Context

A note was a `# title`, then `id:`, `kind:`, `date:` and `source:` lines, then
the body. That is our own layout: a Markdown viewer draws the key lines as one
run-on paragraph, and nothing but `notes.ts` knows they are metadata. Once
the herdr-md viewer drew front matter as a panel, Kris tried one note in that
form, liked it, and on 2026-12-05 said "convert the memory notes to
frontmatter", after asking how Cognee treats it.

What Cognee does with front matter, checked in the 1.6.11 source and against
a stored note on mini:

- **Nothing on the server.** The text loader reads a `.md` upload as written
  and the note is stored as one chunk, verbatim. Only the Obsidian connector
  parses front matter (for `title` and `tags`), and the notes don't go
  through it.
- **Its metadata is ours.** The date, weight, kind and note id Cognee ranks
  and filters on are the `external_metadata` that `notes.ts sync` sends with
  each file, read by our own parser.
- **The recall hook mangles the fences.** The plugin splits recalled notes
  into one entry per line and drops a line already in the session's context.
  It already dropped a repeated `kind: lesson`; now only the first `---` of a
  session is shown.
- **The embedder cares how a note opens.** This was measured, not foreseen;
  see the decision.

## Decision

Front matter first, with `title` as its first key, then a blank line and the
body.[^memory-readme] The other keys are the old ones, with `see also`
spelled `see-also`. `source`, `supersedes` and `see-also` hold one value or a list;
a source that was `a; b` is now two list items. Values are plain YAML, quoted
only where YAML needs it, so the stored text gains little noise.

The first conversion kept the title as a `# heading` below the front matter,
the form Kris had tried in the viewer. Synced that way, vector recall went
from 42/42 to 41/43 note questions in the top 6:[^before][^after] two
expected notes slid from ranks 3 and 4 to rank 7. Embedding all the notes
locally with mini's model (`BAAI/bge-small-en-v1.5`) in several layouts
reproduced the store's result exactly and showed the cause:

| Layout | Top 6 | Mean rank |
|---|---|---|
| title, key lines, body (until 2026-12-05) | 42/42 | 1.36 |
| front matter, then `# title` | 41/43 | 1.56 |
| `title:` as the first front-matter key | 43/43 | 1.44 |

The model weighs how a text opens, and five lines of ids, dates and sources
are a worse opening than the title. So the title is the first key, the body
has no heading of its own, and `notes.ts check` enforces both. Kris chose
this over accepting the loss or uploading a title-first copy that would no
longer match the files. The herdr-md front-matter view draws a leading
`title:` as the document's heading, so a note still reads as it did. Synced
that way the store scored 43/43, as the local run had predicted.[^title-first]

`parseNote` in the skill's `lib.ts` reads the YAML with bun's parser, and
`notes.ts check` reports a file without front matter or with YAML it can't
read. `notes.ts ids` adds the id under the title. The old layout is no longer
accepted; all 48 notes and the 3 retired ones were rewritten by script, each
checked to carry the same fields, title and body as before.

## Consequences

Every note's text changed, twice, so the store was forgotten and re-added
whole each time. Run `eval.ts` before and after any change to how notes are
laid out: the first layout looked harmless and was not.

A note is about 20 bytes longer (the two fences, the list markers, the
title's quotes), against the same 1,350-byte limit.

Rewriting every note also made each one's last commit the conversion, which
is where `notes.ts stale` starts counting. The three notes stale at the time
(all citing `flakes/herdr/README.md`) were re-verified in the same change
rather than silently cleared.

[^memory-readme]: memory/README.md ("A note": the format)
[^before]: Question-set scores before the conversion
[^after]: Question-set scores with the title below the front matter
[^title-first]: Question-set scores with the title as the first key
