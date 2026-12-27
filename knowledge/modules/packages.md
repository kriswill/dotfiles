---
type: Flake-parts Module
title: Packages
description: 'Expose per-system packages for direct builds and runs, separately from the overlays used by hosts.'
resource: modules/packages.nix
tags: [flake-parts]
generated: { by: freehand/0.2.0, at: 2026-12-26T22:46:19-08:00 }
---

A `packages.<system>` output makes a program selectable with `nix build`
or `nix run`. It does not put it on `PATH`. Hosts choose packages through
[overlays](overlays.md) or their own modules.

The [dendritic modules](../patterns/dendritic-modules.md) use `perSystem`
for Apple silicon and x86-64 Linux. ARM Linux exports are explicit; add
them separately when supported. [okf](../packages/okf.md) follows a public
input. [coord](../packages/coord.md) and [mcp-client](../packages/mcp-client.md)
use [lazy private pins](../decisions/private-mcp-client.md) instead.

## Source

- Module: [`modules/packages.nix`](../../modules/packages.nix)
