---
type: NixOS Module
title: Coord Machine Watcher
description: 'nebula''s machine watcher for the coordinator launcher: unit and reasons in modules/nixos/coord-machine-watcher.nix.'
resource: modules/hosts/nebula/coord-machine-watcher.nix
tags: [nixos-module, host-specific]
generated: { by: okflight/0.5.0, at: 2026-12-12T23:25:31+00:00 }
---

nebula's machine watcher for the coordinator launcher: unit and reasons in modules/nixos/coord-machine-watcher.nix. The launcher's releases are in k's home (the same tree wowdps-journal-backup.nix serves). Off until the coordinator names the first release that has `coord machine watch` (in security review on 2026-12-12); then set enable = true.

Host-specific file for [nebula](../hosts/nebula.md) — merged straight into
that host's configuration per the
[host-mounted modules pattern](../patterns/host-mounted-modules.md).

## Source

- Module: [`modules/hosts/nebula/coord-machine-watcher.nix`](../../modules/hosts/nebula/coord-machine-watcher.nix)
