---
title: 'lazygit''s commit graph shows boxes in herdr: herdr answers XTVERSION as ghostty'
id: n-a50c0f2af0
kind: lesson
date: 2026-12-02
source:
  - session on nebula, 2026-12-02
  - home/lazygit/.config/lazygit/herdr.yml
  - flakes/herdr/README.md#Apps that detect Ghostty
verified: 2026-12-05 49e58ecc
---

herdr's terminals run on libghostty-vt, so they answer XTVERSION (`CSI > q`) with `ghostty 1.3.2-dev` and set `TERM_PROGRAM=ghostty`, but herdr's renderer lacks Ghostty's built-in sprite glyphs. lazygit 0.66's `gui.commitGraphStyle: auto` sees "ghostty" and draws the graph with kitty's branch drawing symbols (Private Use Area U+F5D0 to U+F60D), which herdr shows as boxes; real Ghostty draws them. Fix: in herdr terminals (`HC_TERMINAL_ID` set; real Ghostty sets `TERM_PROGRAM=ghostty` too, so that can't tell them apart) zsh puts `~/.config/lazygit/herdr.yml` (`commitGraphStyle: classic`) in `LG_CONFIG_FILE`. Any other tool that turns on a Ghostty-only glyph feature from XTVERSION or `TERM_PROGRAM` will break the same way in herdr.
