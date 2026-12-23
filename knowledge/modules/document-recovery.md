---
type: Flake-parts Module
title: Document Recovery
description: 'Owner-only recovery identity for personal hosts, with matching SOPS recipients.'
resource: modules/document-recovery.nix
tags: [flake-parts]
generated: { by: freehand/0.1.6, at: 2026-12-23T07:51:32+00:00 }
---

Owner-only recovery identity for personal hosts, with matching SOPS recipients.

The [SOPS rule](../../.sops.yaml) encrypts one shared file to [nebula](../hosts/nebula.md),
[k](../hosts/k.md) and [mini](../hosts/mini.md). Only these three hosts declare
`/run/secrets/document-recovery` (owner `k`, mode `0400`). New hosts do not
inherit access. A change of membership requires updating both the rule and
the host declarations, then rewrapping the encrypted file with `sops updatekeys`.
Removing a recipient does not revoke a copy already recovered.

After `nrs`, verify the public recipient with `age-keygen -y /run/secrets/document-recovery`
against an independently saved public reference. Keep a separate offline recovery
copy: reinstalling all recipient hosts with new identities would otherwise lose access.

## Source

- Module: [`modules/document-recovery.nix`](../../modules/document-recovery.nix)
