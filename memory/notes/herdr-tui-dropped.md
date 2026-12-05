---
title: 'The herdr CLI/TUI is gone: `herdr`, herdr-nav and ~/.config/herdr/config.toml no longer exist'
id: n-7aaab9416e
kind: decision
date: 2026-12-05
source:
  - Kris, 2026-12-05
  - knowledge/decisions/drop-herdr-tui.md
verified: 2026-12-05 3112bd22
---

Kris: "herdr cli is no longer maintained upstream, so we are dropping it." The herdr terminal multiplexer TUI (our kriswill/herdr fork, `programs.herdr-cli`), `herdr-nav` and the `home/herdr` stow package were removed from every host. Don't run or script `herdr …` (`herdr pane`, `herdr agent start`, `herdr server`), and don't re-add the fork input. It had already been replaced: the TUI by herdr-core (`hc`) plus the Herdr app, and its cost tracker (the tab-bar usage bars) by a custom app mod, the `ai-usage` sidebar panel. Use `hc` for terminals and `herdr-app do …` / `herdr-app status` for the window. nvim pane navigation goes through the app's `vim-nav` mod. dotbar has its own module (`modules/{darwin,nixos}/dotbar.nix`): the Claude statuslines still use it. Older lessons about `herdr tab`, `herdr agent` or the tab-bar indicator describe the TUI.
