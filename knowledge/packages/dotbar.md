---
type: Nix Package
title: dotbar
description: 'Braille-dot progress bar CLI for statuslines and terminals, consumed straight from the tlehman/dotbar flake.'
tags: [package]
generated: { by: okflight/0.4.0, at: 2026-08-30T20:00:00+00:00 }
sources:
  - id: upstream
    resource: https://github.com/tlehman/dotbar
    title: Upstream
  - id: packaging-pr-pinned-to
    resource: https://github.com/tlehman/dotbar/pull/1
    title: Packaging PR pinned to
---

Braille-dot progress bar CLI for statuslines and terminals, consumed straight
from the tlehman/dotbar flake.

Unlike most catalog packages there is no `pkgs/` file: the flake input's own
`packages.<system>.dotbar` output is re-exported by an inline overlay in
`modules/overlays.nix` (the ccglass pattern — the overlay closes over
`inputs`), then installed on every host by its own module twins,
`modules/darwin/dotbar.nix` and `modules/nixos/dotbar.nix`
([dotbar module](../modules/dotbar.md)). Until 2026-12-05 it was a line in
the user-package lists. The input is pinned to the
head of the upstream nix-flake PR (tlehman/dotbar#1) until flake packaging
merges — bump to a tag (or drop the rev) once it does; the note lives beside
the input in `flake.nix`.

Consumed by the Claude Code statuslines
(`home/claude-me/.claude-me/statusline.sh` and
`home/claude-work/.claude-work/statusline-command.sh`: dense context and
rate-limit bars, with a plain-text fallback when it is missing). The herdr
TUI's tab-bar usage indicator was its other consumer until the TUI was
dropped ([decision](../decisions/drop-herdr-tui.md)).

## Source

- Input pin + comment: [`flake.nix`](../../flake.nix)
- Overlay: [`modules/overlays.nix`](../../modules/overlays.nix)
- Version at last update: `0.1.0`
