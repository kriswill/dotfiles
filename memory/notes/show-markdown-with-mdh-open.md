---
id: n-a0f66ff595
kind: preference
date: 2026-12-05
source:
  - Kris, 2026-12-05 ("it worked perfectly. remember that you can show me markdown files this way")
  - flakes/herdr/README.md#The markdown viewer (`herdr-md`)
verified: 2026-12-05 49e58ecc
---

# Show Kris a Markdown file with `mdh open FILE`: a herdr-md viewer pane beside the terminal

When Kris asks to see or open a Markdown file (a note, a decision record, a manual), or a file is better read than quoted, run `mdh open <path>` from the session's own terminal. It prints `{"pane": "…"}` and a rendered viewer opens to the right of the calling pane (`--down` puts it below). First used this way on k for `memory/notes/herdr-tui-dropped.md`. It needs an hc terminal shown in a Herdr window (`HC_TERMINAL_ID` set) and herdr-md, which the Macs have since 2026-12-05 and nebula had before. Check the result yourself rather than asking: `herdr-app status` should show empty `errors`, and `herdr-app shot <file.png>` captures the window. `mdh hl FILE --lines N-M` or `--text …` highlights a passage in the open viewer. Mermaid diagrams need a Chromium-family browser and were not tried on a Mac.
