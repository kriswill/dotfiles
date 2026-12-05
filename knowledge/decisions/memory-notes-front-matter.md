---
type: Decision
title: Write Memory Notes with YAML Front Matter
description: 'The notes in memory/notes/ carry id, kind, date and source in YAML front matter above the title instead of key lines below it, so the herdr-md viewer and other tools read them as metadata; Cognee stores the file as written and takes nothing from the front matter.'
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
  session is shown, and a note begins at its `id:` line, not its title.

## Decision

Front matter first, then a blank line, the `# title` and the
body.[^memory-readme] The keys are the old ones, with `see also` spelled
`see-also`. `source`, `supersedes` and `see-also` hold one value or a list;
a source that was `a; b` is now two list items. Values are plain YAML, quoted
only where YAML needs it, so the stored text gains little noise.

The title stays a heading below the front matter and does not become a
`title:` key: it is what a reader and the viewer's outline look for, and it
keeps the body a normal Markdown document.

`parseNote` in the skill's `lib.ts` reads the YAML with bun's parser, and
`notes.ts check` reports a file without front matter or with YAML it can't
read. `notes.ts ids` adds the id as the first key. The old layout is no longer
accepted; all 48 notes and the 3 retired ones were rewritten by script, each
checked to carry the same fields, title and body as before.

## Consequences

Every note's text changed, so the next `notes.ts sync` forgets and re-adds the
whole store. Scores before the change are recorded;[^before] run `eval.ts`
again after the sync and compare.

A note is about 15 bytes longer (the two fences, the list markers), against
the same 1,350-byte limit.

Rewriting every note also made each one's last commit the conversion, which
is where `notes.ts stale` starts counting. The three notes stale at the time
(all citing `flakes/herdr/README.md`) were re-verified in the same change
rather than silently cleared.

[^memory-readme]: memory/README.md ("A note": the format)
[^before]: Question-set scores before the conversion
