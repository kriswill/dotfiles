---
type: Flake-parts Module
title: Packages
description: 'Expose per-system packages for direct builds and runs, separately from the overlays used by hosts.'
resource: modules/packages.nix
tags: [flake-parts]
generated: { by: freehand/0.2.0, at: 2026-12-26T19:11:17-08:00 }
---

A `packages.<system>` output makes a program selectable with `nix build`
or `nix run`. It does not put it on `PATH`. Hosts choose packages through
[overlays](overlays.md) or their own modules.

The [dendritic modules](../patterns/dendritic-modules.md) use `perSystem`
for Apple silicon and x86-64 Linux. ARM Linux exports are explicit; add
them separately when supported. [okf](../packages/okf.md) follows a public
input. [mcp-client](../packages/mcp-client.md) uses a [lazy private
pin](../decisions/private-mcp-client.md) instead.

## Source

- Module: [`modules/packages.nix`](../../modules/packages.nix)
