---
name: dotfiles-memory
description: Write, check, sync and measure this repo's agent memory — the notes in memory/notes/ that the Cognee store `dotfiles` holds and every prompt here recalls from. Use when a session learns something a later session should act on (a decision or preference of Kris's, a lesson that cost time, a non-obvious how-it-works, a reference), when asked to "remember this", "save what we learned", "write a memory note", "forget/retire a note", "sync memory" or "evaluate memory", and before ending a session that found something durable. In this repo it replaces the cognee-memory plugin's remember tool and skill, and Claude's own auto-memory for repo facts.
---

# Dotfiles memory

Memory here is curated, not captured. The plugin captures nothing
(`COGNEE_CAPTURE=off`); a note exists because a session decided a later one
needs it. Read `memory/README.md` for the policy and note format before
writing your first note in a session.

## Write a note

1. Decide it's worth it: would a later session, on any host or harness, act
   differently for having it? Status, progress, tool output and anything git or
   `knowledge/` already records don't qualify. Work-project knowledge doesn't
   belong in this store.
2. Look for an existing note first:
   `grep -ril '<term>' memory/notes/`. Fix that note in place if it's the same
   claim; supersede it if the claim changed (new note with `supersedes:`, old
   file moved to `memory/retired/`).
3. Create `memory/notes/<kebab-name>.md`: a title naming the symptom or term
   someone would search for, then `kind`, `date` and `source` lines, then a
   body of one finding under about 1,100 bytes.
4. Add a question to `memory/questions.json` that a later session might ask,
   with the note's id in `expect` (`set`: `note`).

```sh
S=.agents/skills/dotfiles-memory/scripts
$S/notes.ts ids        # assigns the id line
$S/notes.ts check      # must pass
```

5. Commit the note with the work it came from (no `[skip ci]` needed:
   `memory/` is outside CI's paths), then load it:
   `$S/notes.ts sync`. Sync reads HEAD, so uncommitted notes aren't sent.
   It waits until the store has processed the load; `--no-wait` skips that.

Pushing still needs Kris's go-ahead like any other push.

## Measure

`$S/eval.ts` scores `memory/questions.json` against the notes store and
writes `memory/results/<date>-<store>.json`. Run it before and after changing
notes in bulk, recall settings (`.claude/settings.json` `COGNEE_RECALL_*`) or
the server, and commit the result. `--sets note,two` limits it to note
questions; `--dataset ID` scores another store. A run is `NAME[@NODESET]-K`
(`chunks@dotfiles_notes-6` is what the plugin's per-prompt recall does).

## Gotchas

- Sync manages only items whose metadata `source` starts with
  `memory/notes/`; it never touches anything else in the store.
- Forgetting needs delete on the store. A 403 from `/api/v1/forget` means the
  session's account lacks it: ask mini's cognee-manager, don't work around it.
- The key comes from `COGNEE_ENV_FILE` (the sops-rendered
  `/run/secrets/rendered/cognee-dotfiles.env`); the scripts never print it.
- Run the scripts directly (`$S/notes.ts`), not as `bun $S/notes.ts`: their
  shebang adds `--use-system-ca`, which makes bun accept mini's Caddy root CA
  from the hosts' client trust. Without it, HTTPS fails with "unable to get
  local issuer certificate".
