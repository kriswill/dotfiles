---
type: Decision
title: Curate the Dotfiles Agent Memory as Notes in Git, Not Captured Sessions
description: 'The Cognee store `dotfiles` holds distilled notes from `memory/notes/`, written on purpose and loaded from git by the `dotfiles-memory` skill, beside every committed doc as titled sections; the session plugin, now the cognee-local fork on every host, captures nothing and recalls only the notes on each prompt, while docs are searched on demand, because captured transcripts and whole manuals had drowned recall.'
tags: [cognee, agent-memory, claude-code]
status: stable
generated: { by: claude-code/opus-5.5, at: 2026-12-02T11:48:26-08:00 }
sources:
  - id: memory-readme
    resource: ../../memory/README.md
    title: memory/README.md (memory policy and note format)
  - id: skill
    resource: ../../.agents/skills/dotfiles-memory/SKILL.md
    title: dotfiles-memory skill
  - id: baseline
    resource: ../../memory/results/2026-12-02-60eccd45-before.json
    title: Question-set scores of the store before the rebuild
---

**Where:** [Dotfiles Cognee](../modules/dotfiles-cognee.md),
[OKF Cognee Sync](../modules/okf-cognee-sync.md),
[Cognee on mini](../modules/mini-cognee.md). Supersedes the capture and
dataset parts of [Project-Scoped Cognee Memory for the Dotfiles
Checkout](dotfiles-cognee-project-memory.md).

## Context

Four days after [project-scoped memory](dotfiles-cognee-project-memory.md)
went live, `60eccd45` (renamed `dotfiles` from `dotfiles-knowledge`) held 91
items, 1.02 MB:

- 26 captured session transcripts (469 KB);
- 28 whole `docs/` manuals (450 KB);
- 22 OKF docs from the mirror;
- 8 session summaries and 6 one-line learnings.

Recall injected other sessions' background-task notifications, build logs and
"Document chunk mentions X" entity lines on almost every prompt. Denying tool
capture hadn't helped, because every prompt, notifications included, was still
captured. A fixed question set of 42 questions, about half from real prompts
on k, nebula and mini, scored 8 of 20 doc questions and 0 of 7 two-item ones
on this store with the upstream plugin's default recall, at about 23 KB per
lookup.[^baseline]

The nebula coordinator runs measured stores of distilled notes. It found that
whole documents and captured text crowd notes out of recall. It also found that
the hybrid search's entity and fact lanes add bytes but no hits, and that plain
chunk search with 6 results matches 8 results.

## Decision

- **Notes, not capture.** A note is one finding in one file under
  `memory/notes/`, under about 1,100 bytes, with `id`, `kind` (sets
  `importance_weight`), `date` and `source` lines.[^memory-readme] A
  session writes one when a later session would act differently for having
  it, commits it, and runs `notes.ts sync`. The sync forgets an item whose
  note changed or went away, then adds new and changed notes as parts of one
  `remember` request, tagged `dotfiles_notes` plus the kind.[^skill] Git is
  the source of truth; the store is rebuilt from it at any time.
- **Capture off.** `COGNEE_CAPTURE=off` stores no prompts, answers or traces
  and starts no improve; recall and the explicit skills still work.
- **The fork everywhere.** `.claude/settings.json` enables
  `cognee-memory@cognee-local` from `kriswill/cognee-integrations` at the
  `cognee-memory-v1.8.14+custom.8` tag, in place of upstream. Only the fork has
  `COGNEE_CAPTURE` and the `COGNEE_RECALL_*` settings.
- **Recall.** Plain chunk search (`COGNEE_RECALL_SEARCH_TYPE=CHUNKS`), 6
  results, filtered to `dotfiles_notes` (`COGNEE_RECALL_PROJECT_NODE_SET`),
  at most 6,000 characters injected.
- **Measured.** `memory/questions.json` is the fixed question set. `eval.ts`
  scores it and commits the results under `memory/results/`.
- **The session account replaces notes itself.** `dotfiles-claude` already
  had read, write, delete and share on the store (the earlier record said no
  delete), so the sync forgets a changed note's old item without the
  cognee-manager.

- **One store, docs as sections.** Every `knowledge/` doc and `docs/`
  manual sits in the same store as titled sections of about 1 KB (node sets
  `okf` + folder), mirrored from git by [OKF Cognee
  Sync](../modules/okf-cognee-sync.md); dated run logs stay out. The nebula
  coordinator tested this on scratch stores with the 42 questions. Filtered to
  `dotfiles_notes`, a store of 425 sections plus the notes recalled notes
  15/15, the same as a notes-only store; unfiltered, the sections crowded out
  one or two. Sections found the same doc answers as whole docs (19/20, vector
  6) at about 30% fewer bytes, and adding the notes to the sections cost
  $0.08: later loads don't reprocess the docs. So nothing new was created,
  named or re-pinned.
- **Docs on demand.** `search.ts` merges vector and keyword search over the
  `okf` sections (4 each), which found 20/20 doc answers at about 4.8 KB.
  Capping hits per doc lost answers that sit in sibling sections.
- **House rules, reinforced.** `AGENTS.md` points every harness at
  `memory/`; a `preference` note states the rules so recall brings them up;
  a project `Stop` hook (`nudge.ts`) asks once a session whether its
  committed work taught something worth a note.

## Consequences

Recall holds only what someone decided was worth keeping. Nothing reaches
the store without a commit, and the question set shows whether a change
helped. The cost is discipline: a lesson nobody writes down is lost. Notes
also replace Claude's per-host auto-memory for repo facts, so other
harnesses and hosts see them too. Sessions on a host see the fork after
`git pull` and `/reload-plugins` (or a restart). A stale upstream uploader
(`_cloud_worker.py`) must be stopped after the switch.

[^memory-readme]: memory/README.md (memory policy and note format)
[^skill]: dotfiles-memory skill
[^baseline]: Question-set scores of the store before the rebuild
