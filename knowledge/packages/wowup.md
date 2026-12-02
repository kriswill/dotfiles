---
type: Nix Package
title: Wowup
description: 'WowUp-CF (the CurseForge fork of WowUp), packaged from the upstream AppImage (github.com/WowUp/WowUp.CF releases).'
resource: pkgs/wowup.nix
tags: [package]
generated: { by: okflight/0.4.0, at: 2026-07-03T20:00:48+00:00 }
---

WowUp-CF (the CurseForge fork of WowUp), packaged from the upstream AppImage (github.com/WowUp/WowUp.CF releases). WowUp has no CLI flag or env var for the WoW install path — it only stores game locations in ~/.config/WowUpCf/, set through the GUI. So this wrapper can't *set* the path; instead, when `wowPath` is given it surfaces that WoW install at a clean, stable location (~/Games/World of Warcraft) and exports WOWUP_WOW_PATH, so you point WowUp at the tidy path once (Options -> "Add WoW") instead of digging into the Proton prefix. `--no-sandbox` is required for the bundled Electron/Chromium to launch on NixOS. Bump version/hash together; get the hash with: nix store prefetch-file --hash-type sha256 \ <https://github.com/WowUp/WowUp.CF/releases/download/v<version>>/WowUp-CF-<version>.AppImage.

Added per the [add-package playbook](../playbooks/add-package.md).

## Source

- Package: [`pkgs/wowup.nix`](../../pkgs/wowup.nix)
- Version at last scaffold: `2.25.4`
- Overlay: [`overlays/wowup.nix`](../../overlays/wowup.nix) — exposes/replaces `pkgs.wowup`

## Notes

- **Dock icon (2026-12-01).** The AppImage's desktop entry says
  `StartupWMClass=WowUp-CF`, but the Electron window runs on native Wayland
  with the app id `wowupcf`, so a dock matched no entry and showed no icon.
  The package rewrites the entry to `StartupWMClass=wowupcf`.
- **Blurry icon (2026-12-01).** The AppImage ships a 16x16 image as its
  `hicolor/128x128` icon, so a dock asking for 64–128 px scaled it up 4–8x.
  The package renders 64, 128 and 256 from the 512 with ImageMagick; the
  shipped 32, 48 and 512 are true to size.
