# The herdr CLI/TUI is gone: `herdr`, herdr-nav and ~/.config/herdr/config.toml no longer exist

id: n-7aaab9416e
kind: decision
date: 2026-12-05
source: Kris, 2026-12-05; knowledge/decisions/drop-herdr-tui.md

Kris: "herdr cli is no longer maintained upstream, so we are dropping it." The herdr terminal multiplexer TUI (our kriswill/herdr fork, `programs.herdr-cli`), `herdr-nav` and the `home/herdr` stow package were removed from every host. Don't run or script `herdr …` (`herdr pane`, `herdr agent start`, `herdr server`), and don't re-add the fork input. What remains is Herdr's desktop app and herdr-core: use `hc` for terminals and `herdr-app do …` / `herdr-app status` for the window. Pane navigation from nvim goes through the app's `vim-nav` mod, and dotbar now has its own module (`modules/{darwin,nixos}/dotbar.nix`) because the Claude statuslines still use it. Older lessons that mention `herdr tab`, `herdr agent` or the tab-bar usage indicator describe the TUI and no longer apply.
