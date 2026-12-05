---
title: 'Show Kris a Markdown file with `mdh open FILE`: a herdr-md viewer pane beside the terminal'
id: n-a0f66ff595
kind: preference
date: 2026-12-05
source:
  - Kris, 2026-12-05 ("it worked perfectly. remember that you can show me markdown files this way")
  - flakes/herdr/README.md#The markdown viewer (`herdr-md`)
verified: 2026-12-05 49e58ecc
---

When Kris asks to see or open a Markdown file (a note, a decision record, a manual), or a file is better read than quoted, run `mdh open <path>` from the session's own terminal. It prints `{"pane": "…"}` and a rendered viewer opens to the right of the calling pane (`--down` puts it below). It needs an hc terminal shown in a Herdr window (`HC_TERMINAL_ID` set) and herdr-md (every host has it). Check the result yourself rather than asking: `herdr-app status` should show empty `errors`, and `herdr-app shot <file.png>` captures the window. The pane can be driven too (Kris: "you should have access to the herdr-md pane"): `mdh hl FILE --lines N-M --note TEXT [--color C] [--add]` or `--text …` highlights a passage and writes an annotation under it, `mdh focus FILE N` scrolls to one, `mdh sel` reads what Kris selected and pinned (`V`, `p`). Mermaid needs a Chromium-family browser; untried on a Mac.
