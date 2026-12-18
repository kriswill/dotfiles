---
type: Overlay
title: Python Fixes
description: 'pkgs.pythonFixes: fixed releases of Python modules nixpkgs still ships with known vulnerabilities, as a package set to build on (`packages`) and as spot grafts (`replacements`).'
resource: overlays/python-fixes.nix
tags: [overlay]
generated: { by: okflight/0.6.3, at: 2026-12-18T06:57:38+00:00 }
---

Adds one lazy attribute, `pkgs.pythonFixes`, on every host: the result of
[`lib/python-fixes.nix`](../../lib/python-fixes.nix) for that host's package
set (`packages`, `replacements`, `warnings`, `active`). Nothing is built
until a module or package asks for it. What the fixes are, who uses them and
how one is retired: [Python Fixes](../modules/python-fixes.md).

## Source

- Overlay: [`overlays/python-fixes.nix`](../../overlays/python-fixes.nix)
