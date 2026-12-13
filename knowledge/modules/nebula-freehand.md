---
type: NixOS Module
title: Freehand
description: 'FreeHand on nebula (./flakes/freehand), with the patch that reports interactive turns to the Herdr app: a FreeHand terminal then shows among the app''s agents with a status.'
resource: modules/hosts/nebula/freehand.nix
tags: [nixos-module, host-specific]
generated: { by: okflight/0.5.0, at: 2026-12-13T07:31:53+00:00 }
---

FreeHand on nebula (./flakes/freehand), with the patch that reports interactive turns to the Herdr app: a FreeHand terminal then shows among the app's agents with a status. The name and icon come from the stowed home/herdr-app/.config/herdr-app/programs.json.

Host-specific file for [nebula](../hosts/nebula.md) — merged straight into
that host's configuration per the
[host-mounted modules pattern](../patterns/host-mounted-modules.md).

## Source

- Module: [`modules/hosts/nebula/freehand.nix`](../../modules/hosts/nebula/freehand.nix)
