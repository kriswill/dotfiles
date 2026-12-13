---
type: NixOS Module
title: Coord Machine Watcher
description: 'The coordinator launcher''s machine watcher (`coord machine watch`) as a systemd user service.'
resource: modules/nixos/coord-machine-watcher.nix
tags: [nixos-module]
generated: { by: okflight/0.5.0, at: 2026-12-12T23:25:31+00:00 }
---

The coordinator launcher's machine watcher (`coord machine watch`) as a systemd user service. Sandboxed workers cannot see what else runs on the machine (a game, on nebula), so the watcher runs outside any sandbox, reads /proc, and publishes which cores and how many jobs a build may use; workers start builds through the launcher's `corerun`, which reads that state. The watcher writes one file, $XDG_RUNTIME_DIR/coord-machine/state. It creates that directory itself (0700) and requires it to hold nothing else: create nothing there (no RuntimeDirectory=, no tmpfiles rule). Seeing other processes is its whole job, so the unit carries no hardening that hides them (ProtectProc=, PrivatePIDs=, a private /proc). Exit codes: 75 = another watcher holds the directory (retried with a growing delay), 69 = not offered on this system (not retried). Stops on SIGTERM. The launcher's releases live in the user's home and move under a `current` link, outside Nix: after a release, whoever released restarts the unit (`systemctl --user restart coord-machine-watcher`). A switch restarts it only when this unit's text changes. The machine rules themselves (reserved process and cores) are in the launcher's host file, not here.

Imported on every NixOS host but disabled by default — hosts opt in with
`services.coord-machine-watcher.enable = true;`
(see the [host-mounted modules pattern](../patterns/host-mounted-modules.md));
auto-discovered via the [Dendritic module layout](../patterns/dendritic-modules.md).

## Source

- Module: [`modules/nixos/coord-machine-watcher.nix`](../../modules/nixos/coord-machine-watcher.nix)
- Options under: `services.coord-machine-watcher`
