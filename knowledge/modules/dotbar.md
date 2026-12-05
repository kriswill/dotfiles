---
type: Dual Module
title: dotbar
description: 'Installs dotbar, a braille-dot progress-bar CLI, on every host of both OSes for the Claude Code statuslines; its own module twin since the herdr TUI, its other consumer, was dropped.'
resource: modules/darwin/dotbar.nix
tags: [darwin-module, nixos-module, statusline]
generated: { by: claude-code/fable-5.2, at: 2026-12-05T12:32:00-08:00 }
sources:
  - id: upstream
    resource: https://github.com/tlehman/dotbar
    title: 'tlehman/dotbar'
---

Each twin is one line: `environment.systemPackages = [ pkgs.dotbar ]`. The
package itself is [dotbar](../packages/dotbar.md), the flake input's own
build, put on `pkgs` by an inline overlay.[^upstream]

- **Why a module.** dotbar had been a line in the darwin user-package list
  ([user-packages](user-packages.md)) and in nebula's user file, and the docs
  described it through the herdr TUI's tab-bar usage indicator. When the TUI
  went ([decision](../decisions/drop-herdr-tui.md)), Kris asked for dotbar to
  stand on its own, since the statuslines still use it.
- **What uses it.** `home/claude-me/.claude-me/statusline.sh` (the personal
  profile, and nebula's `home/claude` links to it) and
  `home/claude-work/.claude-work/statusline-command.sh` draw context and
  rate-limit bars with `dotbar --dense`. Both test for it with
  `command -v dotbar` and print plain text without it, so a host missing the
  module degrades rather than breaks.
- **System-wide, not per-user.** It moved from `users.users.k.packages` to
  `environment.systemPackages`, like the other single-tool modules
  ([iv](iv.md)).

Mounted ungated on every host of both classes
(see the [host-mounted modules pattern](../patterns/host-mounted-modules.md));
auto-discovered via the [Dendritic module layout](../patterns/dendritic-modules.md).
A cross-OS twin (see the
[cross-OS module twins pattern](../patterns/cross-os-module-twins.md)).

## Source

- darwin module: [`modules/darwin/dotbar.nix`](../../modules/darwin/dotbar.nix)
- NixOS module: [`modules/nixos/dotbar.nix`](../../modules/nixos/dotbar.nix)

[^upstream]: tlehman/dotbar
