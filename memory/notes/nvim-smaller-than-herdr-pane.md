---
title: 'nvim draws smaller than its Herdr pane: every Herdr window answers in-band resize (mode 2048)'
id: n-83c2666913
kind: lesson
date: 2026-12-18
source:
  - session on nebula, 2026-12-18 (core 0.1.23, app 0.1.21, nvim 0.13.0)
  - knowledge/modules/neovim.md#Sized from the tty, not from in-band resize reports
  - flakes/herdr/README.md#Programs that ask for in-band resize reports
---

A file opened from yazi or lazygit showed nvim in a corner of the pane. It is not yazi: nvim trusts the terminal's in-band size report over the tty, and each Herdr window showing that terminal (nebula, k, mini share spaces) answers with its own pane's size; the last answer wins. Check with `stty size` against nvim's `&lines`/`&columns`. Fix: nvim is built with a switch that keeps mode 2048 off (`lib/neovim-tui-size.nix`). Don't correct `lines`/`columns` from Lua: the size comes out right but the terminal UI keeps its own and scrolls stale cells. Retire the patch when Herdr answers once with the pty's size.
