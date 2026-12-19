---
type: NixOS Module
title: Quiet Grafts
description: 'Wraps pkgs.replaceDependencies with verbose = false, so the grafts stop printing one "does not depend on …, so it will not be replaced" evaluation warning per unused path on every nrb and nrs.'
resource: modules/nixos/quiet-grafts.nix
tags: [nixos-module, replace-dependencies]
generated: { by: claude-code/fable-5.2, at: 2026-12-18T17:20:00-08:00 }
---

Mounted ungated on every NixOS host
(see the [host-mounted modules pattern](../patterns/host-mounted-modules.md));
auto-discovered via the [Dendritic module layout](../patterns/dendritic-modules.md).

- **What it silences:** nixpkgs' `replaceDependencies` warns once for every
  listed path the system does not hold. The grafts list more than the system
  holds on purpose: [ffmpeg-graft](ffmpeg-graft.md) and
  [git-graft](git-graft.md) list every output of a package (FFmpeg's
  `-dev`, `-doc` and `-man` are never installed), and
  [python-fixes](python-fixes.md) lists the whole shared table, some of
  which is only in Hermes's or FreeHand's environment. On 2026-12-18 that
  was 17 lines on every `nrb` and `nrs`.
- **How:** an overlay wraps `pkgs.replaceDependencies` to pass
  `verbose = false`, the function's own switch. The wrapper keeps
  `.override`, which NixOS calls to hand in the rewriter
  ([replace-dependencies](../packages/replace-dependencies.md)).
- **What is not lost:** a path that isn't in the system is skipped either
  way, and its replacement is never built. Each graft module still
  announces its own retirement through `warnings`. The one other message
  the switch hides is "attempting to replace dependency … with itself".
- **Checked 2026-12-18:** the system builds to the same store path with
  and without the wrapper, and the build prints no evaluation warnings.

## Source

- Module: [`modules/nixos/quiet-grafts.nix`](../../modules/nixos/quiet-grafts.nix)
