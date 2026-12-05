# Dotfiles memory

The source of truth for what agent sessions remember about this repo. Each note
is one finding in one small file. `memory/notes/` is loaded into the Cognee
store `dotfiles` (`60eccd45-bd3c-5328-b532-c8c09bdc236a` on mini), and
the [configured Claude Code and Codex sessions](../knowledge/modules/dotfiles-cognee.md)
recall from it. The store holds these notes and
nothing else: committed docs (`knowledge/`, `docs/`) stay in the repo, and a
note points at them through its `source:` line. Nothing is captured from
sessions: a note exists because a session decided it was worth writing.

The practice follows the nebula coordinator's stores and `kriswill/cognee-notes`:
one note per item, measured with a fixed question set before and after every
change.

## When to write a note

Ask: would a later session, on any host or harness, act differently for having
this? Write a note only if yes, at the moment you learn it:

- a decision or preference of Kris's, quoted or paraphrased, and dated;
- a lesson that cost time: a symptom, its cause and what fixed it;
- how something works, where the code or docs don't make it obvious;
- a reference: where something lives, which id or path names it.

Keep out: transcripts, tool output, status and progress, test counts, release
notes (git has them), anything true only today, private values (keys, tokens,
passwords), work-project knowledge (it gets its own store), and anything a
decision record in `knowledge/decisions/` already says. For a decision record, a
note gives the rule and its reason in a few lines with `source:` naming the
record, and only if a session must know it without looking.

## A note

```markdown
---
title: 'Title stating the finding: with the symptom or term a reader would search'
id: n-0123456789
kind: lesson
date: 2026-12-02
source:
  - where it came from (a path, commit, session, or "Kris, 2026-12-02")
  - a second source, when there is one
supersedes: n-…                # optional: one id, or a list
see-also: n-…                  # optional: one id, or a list
verified: 2026-12-03 1a2b3c4   # optional: last re-checked, and the commit
---

The claim first, with the exact error text, flag, path or command a reader
would search for. Then the cause or evidence, and its limit.
```

- **Front matter:** YAML between `---` lines, first in the file, then a blank
  line and the body. `title` is the first key and the body has no `# heading`
  of its own: the store's embedder ranks a note by how its text opens, and
  with the title below the other keys two eval questions fell out of the top
  6. A single source goes on the key's own line
  (`source: Kris, 2026-12-02`); several are a list. Single-quote a value that
  contains `: ` or ` #`, or that starts with a quote, a backtick or a bracket,
  and double any `'` inside it. `notes.ts check` parses the YAML and says
  when it can't. Notes were a title followed by `key: value` lines until
  2026-12-05 ([why they changed](../knowledge/decisions/memory-notes-front-matter.md)).

- **Size:** one finding, under about 1,100 bytes; 1,350 is the hard limit
  (mini's embedder reads 510 tokens). A note that doesn't fit is two notes.
- **Title:** name the thing and the symptom someone would type ("hc send
  submits a person's unsent draft"), not only the mechanism.
- **Kinds and weights:** `preference` 0.9, `decision` 0.9, `lesson` 0.8,
  `how-it-works` 0.7, `reference` 0.6, `idea-tried` 0.4.
- **id:** added to the front matter, under the title, by `notes.ts ids`;
  stable for the file's life.
- **Pointers:** cite `path#heading`, or a path plus a symbol, never
  `path:line`; line numbers go stale before the fact does. Docs aren't in the
  store, so a note that rests on one names it in `source:` instead of
  restating it.

## Keeping notes true

- **Fact refined** (widened, a new number): edit the note in place. The id
  stays, `date:` moves to the day of the change, and the history stays inline
  ("Widened 2026-12-03: …"). Sync forgets the old item and sends the new one.
- **Fact reversed or replaced:** a new note with `supersedes: n-OLD`, and the
  old file moves to `memory/retired/`. Give the successor a new filename
  so `notes.ts ids` assigns a distinct id. Sync forgets the retired one.
- **Both true, one refines the other:** a `see-also: n-…` line.
- **Re-checked, still true:** update its `verified: <date> <commit>` line. The
  `date:` stays the day the fact last changed.
- **Edit duty:** a session that changes a file runs
  `grep -rl '<path>' memory/notes/` and, in the same commit, updates,
  supersedes or re-verifies every note that cites it.
- **Backstop:** `notes.ts stale` lists notes whose cited paths changed after
  the note was last verified (or dated); `notes.ts check` warns about them.

Practice from the nebula coordinator (t290) and mini's Cognee session (t5k).

## Workflow

The scripts live in the `dotfiles-memory` skill and read the key from
`COGNEE_ENV_FILE` (the plugin's sops-rendered env file).

```sh
S=.agents/skills/dotfiles-memory/scripts
$S/notes.ts ids          # give new notes their id line, new questions their "id"
$S/notes.ts check        # format, size, kinds, ids, supersedes, questions; warns on stale
$S/notes.ts stale        # notes whose cited files changed since verified
git add memory && git commit # the store loads committed notes only
$S/notes.ts sync --dry-run # review the plan against the committed notes
$S/notes.ts sync         # forget changed or removed notes, add new ones in one request
$S/eval.ts               # score memory/questions.jsonl; results go to memory/results/
```

Add a question to `memory/questions.jsonl` with each note worth finding again:
one JSON object per line, appended at the end without an `id` (`notes.ts ids`
gives it `q-<hash of the question>`). The file merges with git's union driver,
so questions two hosts append both survive a merge; `notes.ts check` catches a
duplicate id.
Run the eval before and after a change to notes, recall settings or the server,
and commit the result file.

Pull updates before preparing a sync, coordinate one writer at a time across
hosts and sessions, and keep the commits used for syncing in Git history.
Review the preview for the intended additions and removals and `0 other`
items. Resolve unexpected changes or `keep` warnings before running a live
sync. Sync preserves a stored version when its blob is outside the checked-out
note history, even after a fetch.

`eval.ts` tests retrieval. After changing recall settings or upgrading a
plugin, also check that a fresh session receives relevant notes within the
hook's injection budget. At the end of a Codex session, apply the note
criteria above before closing the work. Keep repo facts in this workflow.
