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

## The unpatched copy

`/etc/freehand/plain` links to the same package built without the Herdr
status patch, at its root (`bin/`, `libexec/freehand/freehand`,
`lib/python3.x/site-packages`). The coordinator's launcher reads it for the
FreeHand workers it runs in a box with a cleared environment: there the
patched build cannot see the launch mark, and would report its status as
well as the launcher's supervisor. The link keeps its name across rebuilds
and the system closure holds the package. It is not on PATH.

## Source

- Module: [`modules/hosts/nebula/freehand.nix`](../../modules/hosts/nebula/freehand.nix)
