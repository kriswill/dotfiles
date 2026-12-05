---
title: Tool manuals live in docs/ and get a dated learning the moment a gotcha is found
id: n-a0fb778fdf
kind: how-it-works
date: 2026-07-03
source:
  - AGENTS.md (Manuals)
  - knowledge/manuals.md
---

`docs/<tool>.md` holds one manual per tool (hyprland, noctalia, helium, tmux, nrs-pipeline …), leading with the verified version and a dated "Learned behaviours & workarounds" section. A tool that needs several docs gets `docs/<tool>/` with a `manual.md` hub, topic files and an append-only `learnings.md` (newest first), as `docs/svelt/` does. Consult the manual before working on its tool; correct stale claims in place rather than appending contradictions. `knowledge/manuals.md` links the bundle to this layer.
