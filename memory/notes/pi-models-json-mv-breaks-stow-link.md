---
title: 'stow "pi conflicted, skipped ... models.json ... neither a link nor a directory": an agent replaced the link with mv'
id: n-b13365552b
kind: lesson
date: 2026-12-09
source:
  - session on nebula, 2026-12-09 (commit 5d365af1)
  - knowledge/decisions/pi-aidc-key-in-sops.md
---

`~/.pi/agent/models.json` is a stow link into `home/pi/`. Adding a model with
`jq … > models.json.new && mv models.json.new models.json` replaces the link
with a plain file, and the next `nrs` skips the whole `pi` package. The nebula
coordinator did this on 2026-12-07 (shockem) and 2026-12-08 (cyber-frost),
leaving `models.json.bak-<date>` beside it. Fix: diff the live file against
the repo copy, and when live is the repo copy plus the new model run
`stow -d home -t ~ --no-folding --adopt pi`, then commit. To add a model,
edit `home/pi/.pi/agent/models.json` in the repo, or write through the link
(`cat new > file`), never `mv` onto it.
