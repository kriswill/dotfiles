---
type: Overlay
title: Dux Shell
description: 'Patch Dux Shell so the dock shows a different icon for each edition of a Wine game (World of Warcraft''s _retail_ and _forever_ share one exe name).'
resource: overlays/dux-shell.nix
tags: [overlay]
generated: { by: claude-code/opus-5.6, at: 2026-12-28T22:28:09.986Z }
---

Wine names a window after its exe, and World of Warcraft's editions are all
`Wow.exe` (`_retail_`, `_forever_`), so they shared the app id `wow.exe` and
one dock icon. The patched dock button reads the window's pid from Hyprland and
the edition directory from `/proc/PID/cmdline`, and looks for a desktop entry
whose StartupWMClass is `wow-<edition>.exe` before the plain app id's.
[Battle.net](battlenet.md) ships the entries. Hyprland only, and only the dock:
the bar's running-apps widget and the window switcher still go by app id.

- **Cut against 2.2.0.** Re-cut or drop it on a version bump. It is applied by
  hand in `postPatch`, because the package builds from `core/` and the QML lives
  beside it in `../quickshell`, read-only until made writable.
- **Only [nebula](../hosts/nebula.md) builds dux-shell.** The manual is
  [docs/dux-shell.md](../../docs/dux-shell.md).
- **A second patch is gone (2026-12-28).** It put a tray icon's own menu at the
  cursor on a bottom or right bar. 2.2.0 computes that point itself, and adds
  the monitor's offset, which ours did not.

## Source

- Overlay: [`overlays/dux-shell.nix`](../../overlays/dux-shell.nix)
