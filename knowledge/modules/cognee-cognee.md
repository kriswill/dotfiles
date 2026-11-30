---
type: Dual Module
title: Cognee Project Memory Key
description: 'sops-nix renders the API key of `cognee@mini.home.lan`, the account that owns the `cognee` dataset on mini''s Cognee, for the Claude Code sessions that maintain the Cognee forks; same mechanism as the dotfiles key, on mini, k and nebula.'
resource: modules/darwin/cognee-cognee.nix
tags: [darwin-module, nixos-module, agent-memory, sops]
generated: { by: claude-code/opus-5.5, at: 2026-11-30T15:10:00-08:00 }
sources:
  - id: cognee-memory
    resource: https://github.com/topoteretes/cognee-integrations/blob/main/integrations/claude-code/README.md
    title: cognee-memory for Claude Code (README)
  - id: sops-nix-templates
    resource: https://github.com/Mic92/sops-nix#templates
    title: sops-nix templates
  - id: cognee-readme
    resource: ../../flakes/cognee/README.md
    title: flakes/cognee/README.md (API keys, users, dataset permissions)
---

The memory key for the sessions that maintain the Cognee forks:
`kriswill/cognee`, the server [Cognee on mini](mini-cognee.md) runs, and
`kriswill/cognee-integrations`, the patched cognee-memory plugin. Their
project settings point the plugin's `COGNEE_ENV_FILE` at
`/run/secrets/rendered/cognee-cognee.env`, one `COGNEE_API_KEY=` line owned
by the primary user, mode 0400.[^cognee-memory] It is delivered the way
[Dotfiles Cognee](dotfiles-cognee.md) delivers the dotfiles key: sops-nix
decrypts `modules/hosts/cognee-cognee.yaml` with the host key through a
template, so the plaintext stays under `/run`.[^sops-nix-templates]

| | |
| --- | --- |
| Account | `cognee@mini.home.lan` (`5988afb9-e790-49ef-b590-4847d3a90814`): an agent account with no password, not a superuser |
| Owns | `cognee` (`d96681f6-3117-5f4c-b498-7e34e84de51a`): read, write, delete and share |
| Reads | `dotfiles-knowledge` (`60eccd45-bd3c-5328-b532-c8c09bdc236a`), where the fork work before this key was captured |
| Recipients | nebula, k, mini (`.sops.yaml`) |

## Wiring

- **Gating.** The darwin module is host-selective
  (`programs.cognee-cognee.enable` on [mini](../hosts/mini.md) and
  [k](../hosts/k.md)); the NixOS twin is ungated on
  [nebula](../hosts/nebula.md). Both stay off until the ciphertext is
  tracked (`builtins.pathExists`). Enabling it on a host that is not a
  recipient fails that host's activation, because sops-nix cannot decrypt
  the file.
- **The account owns its dataset.** The dataset was created with the
  account's own key (`POST /api/v1/datasets`), so its owner holds all four
  permissions, `delete` included, and the forget skill works. Cognee 1.6.11
  cannot transfer ownership. `dotfiles-knowledge` belongs to `dotfiles-sync`
  for that reason, and the dotfiles key cannot delete from it.
- **Provisioned by hand.** The admin routes accept only a superuser's
  dashboard session cookie, never an API key.[^cognee-readme] On
  2026-11-30, mini's cognee-manager could not start a browser to sign in, so
  Kris ran a one-off script from a terminal on mini instead. It signed in at
  `POST /api/v1/auth/login`, created the account and its key through
  `/api/v1/admin/users`, and piped the key straight into `sops encrypt`.
  Then it created the dataset with the new key and granted read on
  `dotfiles-knowledge`. Commit `f5dd94c0`.

## Gotchas

- **The email is permanent.** Manage Users can't change an account's
  email, so a rename means a new account and key. Names follow
  `<project>@mini.home.lan`. `.lan` passes Cognee's email check, which
  rejects reserved domains such as `.local` and `.test`, and the
  dashboard shows the part before the `@`.
- **One uploader per key.** Upstream cognee-memory 1.8.14 delivers only the
  key of the session that started its uploader. This key shares `HOME` with
  the dotfiles key on every recipient, so its sessions need the patched
  `cognee-memory@cognee-local` plugin, as [Cognee Agents](cognee-agents.md)
  explains.
- **Address the dataset by UUID.** A name resolves only among datasets the
  principal owns. `cognee` is owned, so its name works for this key, but
  `dotfiles-knowledge` must go by UUID in `COGNEE_PLUGIN_READ_DATASET_IDS`.

## Source

- darwin module: [`modules/darwin/cognee-cognee.nix`](../../modules/darwin/cognee-cognee.nix)
- NixOS module: [`modules/nixos/cognee-cognee.nix`](../../modules/nixos/cognee-cognee.nix)
- Options under: `programs.cognee-cognee` (darwin)

[^cognee-memory]: cognee-memory for Claude Code (README).
[^sops-nix-templates]: sops-nix templates.
[^cognee-readme]: flakes/cognee/README.md (API keys, users, dataset permissions).
