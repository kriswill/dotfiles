---
type: Nix Package
title: Wowup
description: CurseForge edition of the World of Warcraft addon manager, wrapped for nebula’s Proton game directory.
resource: pkgs/wowup.nix
tags: [package]
generated: { by: openai/codex, at: 2026-12-17T09:23:53-08:00 }
sources:
  - id: upstream
    resource: https://github.com/WowUp/WowUp.CF/releases/tag/v2.26.0
    title: WowUp-CF 2.26.0 release
---

The [package](../../pkgs/wowup.nix) wraps the upstream AppImage.[^upstream]
On [nebula](../hosts/nebula.md) it links the [Battle.net](../modules/nebula-battlenet.md)
install to `~/Games/World of Warcraft`. Choose that directory once in
**Options → Add WoW**: WowUp stores the location in `~/.config/WowUpCf/`
and does not read the wrapper’s `WOWUP_WOW_PATH` as a setting.

## Notes

- **Dock icon (2026-12-01).** The AppImage's desktop entry says
  `StartupWMClass=WowUp-CF`, but the Electron window runs on native Wayland
  with the app id `wowupcf`, so a dock matched no entry and showed no icon.
  The package rewrites the entry to `StartupWMClass=wowupcf`.
- **Icons (2026-12-17).** 2.26.0 ships 16, 32, 48, 64, 128 and 256 px icons,
  each true to size, and no 512, so the package copies them as they are.
  Through 2.25 the `hicolor/128x128` icon was a 16x16 image and the package
  rendered 64, 128 and 256 from the 512 with ImageMagick; that step failed
  the 2.26.0 build and is gone.

[^upstream]: WowUp-CF 2.26.0 release
