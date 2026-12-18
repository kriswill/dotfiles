---
type: Dual Module
title: Neovim
description: Installs Neovim plus every LSP/linter/formatter binary on the global PATH; the Lua config itself is stow-deployed and documented in the nvim knowledge area.
resource: modules/darwin/neovim.nix
tags: [darwin-module, nixos-module]
generated: { by: okflight/0.4.0, at: 2026-07-03T12:00:00-07:00 }
---

Provisions the editor: Neovim and ~45 supporting binaries (language servers,
linters, formatters — gopls, vtsls, lua-language-server, efm-langserver,
shellcheck, stylua, …) go on the global PATH as plain system packages.

The configuration itself is a Lua tree deployed via the
[stow tree pattern](../patterns/stow-tree.md) from `home/nvim/` and
documented as its own knowledge area: **[nvim](../nvim/index.md)** —
[architecture](../nvim/architecture.md) (native vim.pack + lazy dispatcher),
[LSP & formatting](../nvim/lsp.md), [keymaps](../nvim/keymaps.md),
[options](../nvim/options.md), and a [per-plugin
catalog](../nvim/plugins/index.md).

## Sized from the tty, not from in-band resize reports

Both twins install neovim through
[`lib/neovim-tui-size.nix`](../../lib/neovim-tui-size.nix): nixpkgs'
`neovim-unwrapped` with one patch, wrapped as before plus
`NVIM_TUI_NO_RESIZE_EVENTS=1`.

- **The symptom (2026-12-18).** A file opened in nvim from yazi or lazygit
  drew in a corner of the pane. nvim started directly did too; yazi and
  lazygit fill the pane because they read the tty.
- **The cause is Herdr.** nvim asks the terminal to report its size in-band
  (mode 2048) and trusts the answer over the tty. Every Herdr window that
  shows a terminal answers, with its own pane's size, and nvim keeps the
  last answer. The same space was open on nebula, k and mini: a 56x145
  terminal answered 56x145, 56x61 and 53x90. A terminal no window shows
  sends no report. Details and how to check:
  [flakes/herdr/README.md](../../flakes/herdr/README.md).
- **Why a patch.** nvim has no setting for mode 2048 (`g:termfeatures`
  covers OSC 52 only). Setting `lines` and `columns` from the config was
  tried: the size came out right and the drawing wrong, because the
  terminal UI keeps its own size and scrolls stale cells. A binary patch is
  not practical either: the change is in compiled code with no string to
  swap, so it would be a different byte hunt for each platform and release.
- **What the patch does.** With the variable set, nvim never turns mode
  2048 on and follows SIGWINCH and the tty, as it did before 0.11. That is
  right in every terminal, so the wrapper sets it everywhere.
  `NVIM_TUI_NO_RESIZE_EVENTS= nvim` runs with the mode on again.
- **Cost.** neovim-unwrapped is compiled instead of substituted from
  cache.nixos.org. CI builds nebula's and k's and pushes them to the
  FlakeHub cache; mini and the work laptop share k's.
- **Checked on nebula 2026-12-18:** direct and from yazi nvim opens at the
  pty's 56x145 and draws cleanly after scrolling; it follows the tty to
  40x120 and back; with the variable emptied the same build opens at 53x90.
- **Retire it** when Herdr answers mode 2048 once, with the pty's size:
  delete the lib file, the patch and the two uses.

## Twin differences

Darwin has no `programs.neovim` module, so it installs a customized
wrapper (`viAlias`, `vimAlias`, `withPython3 = false`, `withRuby =
false`) and sets `EDITOR` at `mkOverride 900` (to beat nix-darwin's
`mkDefault "nano"`), plus `VISUAL` and `MANPAGER = "nvim +Man!"`. NixOS uses
snowglobe-factory's minimal `programs.neovim` (enable/viAlias/vimAlias —
snowglobe disables nixpkgs' own module) with `EDITOR = mkDefault "nvim"`, and
pins `programs.vim.enable = false`: since snowglobe-factory dd10b7e0
(2026-10) neovim is no longer force-enabled and real vim is installed by
default, whose `vim` binary would collide with the `vimAlias` symlink.
Known tool-list drift: nixos adds `gcc` (treesitter's `cc`; darwin relies on
Xcode clang), overrides `vtsls` to build against `nodejs-slim_24` (avoiding a
second node in the closure), and omits `nodejs` — delegated to
[node-runtime](node-runtime.md); nixos also does not set `VISUAL`/`MANPAGER`
(unflagged asymmetry). See the
[cross-OS module twins pattern](../patterns/cross-os-module-twins.md).

Mounted ungated on every host (see the
[host-mounted modules pattern](../patterns/host-mounted-modules.md)),
auto-discovered via the
[Dendritic module layout](../patterns/dendritic-modules.md).

## Source

- darwin module: [`modules/darwin/neovim.nix`](../../modules/darwin/neovim.nix)
- NixOS module: [`modules/nixos/neovim.nix`](../../modules/nixos/neovim.nix)
- Patched package: [`lib/neovim-tui-size.nix`](../../lib/neovim-tui-size.nix), [`lib/neovim-no-resize-events.patch`](../../lib/neovim-no-resize-events.patch)
- Stow package: [`home/nvim/`](../../home/nvim/) — see the [stow tree pattern](../patterns/stow-tree.md)
- Manual: [`docs/neovim-testing.md`](../../docs/neovim-testing.md)
