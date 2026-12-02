---
type: Darwin Module
title: Core
description: 'The always-on darwin system baseline shared by every host — stateVersion, primary user, baseline packages, touch-ID sudo, fonts, shell enables, nix/nixpkgs settings.'
resource: modules/darwin/core.nix
tags: [darwin-module]
generated: { by: codex/gpt-6, at: 2026-11-13T23:52:00-08:00 }
sources:
  - id: darwin-options
    resource: https://nix-darwin.github.io/nix-darwin/manual/
    title: nix-darwin configuration options
---

The always-on darwin system baseline shared by every host: stateVersion,
primary user, baseline packages (iproute2mac, pstree, glow), touch-ID sudo (pam-reattach, built universal and linked to no libpam by
[`overlays/pam-reattach.nix`](../../overlays/pam-reattach.nix): [decision](../decisions/universal-sudo-pam-modules.md)), fonts, fish/zsh
enables, `nix.enable = false` (Determinate owns nix), and
`allowUnfree = false` with a per-package `allowUnfreePredicate` list
([unfree-default-deny](../decisions/unfree-default-deny.md); first entry `p4v`,
see [p4v-nix-apps-dont-strip](../decisions/p4v-nix-apps-dont-strip.md)).
The rebuild helpers live in [nrs](nrs.md).

Every Mac authorizes the existing personal SSH key and the machine keys for
[k](ssh-client.md), [mini](mini-ssh-client.md), and
[nebula](nebula-ssh-client.md), plus the
[iPad's Herdr mobile key](../../modules/hosts/ipad/ssh-client.pub), as user `k`.
`users.users.k.openssh.authorizedKeys.keyFiles` consumes the common
[list](../../lib/ssh-machines.nix).[^darwin-options]
This includes the offline [work Mac](../hosts/SOC-Kris-Williams.md) on its
next rebuild; adding trust never replaces the personal key.

Mounted ungated on every darwin host (see the [host-mounted modules pattern](../patterns/host-mounted-modules.md)), auto-discovered
via the [Dendritic module layout](../patterns/dendritic-modules.md).

## Source

- Module: [`modules/darwin/core.nix`](../../modules/darwin/core.nix)

[^darwin-options]: `users.users.<name>.openssh.authorizedKeys` accepts literal keys and public-key files.
