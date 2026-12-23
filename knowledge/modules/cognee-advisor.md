---
type: Flake-parts Module
title: Cognee Advisor
description: 'sops-nix renders the Cognee API key of `advisor@mini.home.lan` as an env file on nebula, k and mini only.'
resource: modules/cognee-advisor.nix
tags: [flake-parts, agent-memory, sops]
generated: { by: claude-code/claude-opus-5-6, at: 2026-12-23T23:30:00+00:00 }
---

The API key of `advisor@mini.home.lan`
(`8697e444-7744-42f7-b27c-e2d74b2c39bc`), an account on
[mini's Cognee](mini-cognee.md) with no password that is not a superuser. Kris
issued the key and keeps its grants; this module only delivers it.
`cognee-admin account advisor@mini.home.lan`, on mini, shows them.

sops-nix decrypts `modules/hosts/cognee-advisor.yaml` with the host key and
renders `/run/secrets/rendered/cognee-advisor.env`, one `COGNEE_API_KEY=` line
owned by k, mode 0400, for the cognee-memory plugin's `COGNEE_ENV_FILE`, as
[Cognee Project Memory Key](cognee-cognee.md) does.

Only [nebula](../hosts/nebula.md), [k](../hosts/k.md) and
[mini](../hosts/mini.md) are recipients, and only they declare it. A change of
hosts goes in both `.sops.yaml` (then `sops updatekeys`) and the module.

On nebula, sandboxed workers can read new files under `/run/secrets` unless the
coordinator denies them ([Cognee Agents](cognee-agents.md)).

The key is also in 1Password, item `ofaauaw4wuabnulte7xq5jgqve`, field
`credential`. After rotating it there, encrypt the file again from it. Do that on
k: `op` reaches the 1Password app there and not on mini, so on 2026-12-23 the
key was read, checked against `/api/v1/auth/me` and encrypted on k, and only the
ciphertext came back.

## Source

- Module: [`modules/cognee-advisor.nix`](../../modules/cognee-advisor.nix)
