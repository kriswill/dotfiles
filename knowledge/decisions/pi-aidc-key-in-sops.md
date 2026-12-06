---
type: Decision
title: Stow pi's models.json and Read the aidc Key from sops
description: 'pi''s custom aidc provider (Qwen 4 35B behind an OpenAI-compatible endpoint) is defined in a stowed home/pi/.pi/agent/models.json whose apiKey is "!cat /run/secrets/pi-aidc-api-key", with the key encrypted in modules/hosts/pi-aidc.yaml for the hosts that install pi, replacing a per-machine untracked models.json that held the key in plain text.'
tags: [ai-agent, secrets, sops]
status: stable
generated: { by: claude-code/opus-5.5, at: 2026-12-06T14:31:32-08:00 }
sources:
  - id: pi-models
    resource: https://github.com/earendil-works/pi/blob/v1.8.0/packages/coding-agent/docs/models.md
    title: 'pi docs: Models (apiKey takes a literal, $NAME, or a !command run at request time)'
---

**Where:** [pi (darwin)](../modules/pi.md),
[pi (nebula)](../modules/nebula-pi.md), [sops](../modules/sops.md). The
same pattern as [pi-vertex-service-account](pi-vertex-service-account.md).

## Context

The `aidc` provider (renamed from `basalt` on 2026-12-06) lived in
`~/.pi/agent/models.json` on k only: untracked, with the API key written
literally in the file. Kris wanted the `q4`/`q4h` aliases, already in the
shared `aliases.zsh`, to work on nebula as well, without the key appearing in
plain text on GitHub. Before the change, `git log --all --reflog -S<key>`
found no commit adding or removing it, and no `models.json` had ever been
tracked.

## Decision

- **The file is stowed.** `home/pi/.pi/agent/models.json` is the old local
  file with one change: `"apiKey": "!cat /run/secrets/pi-aidc-api-key"`. pi
  runs a `!command` on each request and doesn't cache the
  output,[^pi-models] so the key never sits in the file or in pi's memory
  between requests.
- **The key is in sops.** `modules/hosts/pi-aidc.yaml` holds one value,
  `pi-aidc-api-key`, encrypted to k, mini and nebula, the hosts that install
  pi and stow `home/pi` (the same recipients as `pi-vertex.json`). The
  darwin pi module and nebula's pi module each declare
  `sops.secrets.pi-aidc-api-key` for the primary user, mode 0400. The
  secret's name fixes its path, `/run/secrets/<name>` on both OSes, and the
  tracked file hard-codes that path.
- **A command, not `$NAME`.** An environment variable would need the key
  exported into every shell, or a second wrapper around pi. `!cat` reads the
  file only when aidc is called.

## Consequences

A host that stows `home/pi` while it still has a plain-file `models.json`
conflict-skips the whole package at restow until that file is removed.
k had one; remove it once on any host that has one before running `nrs`.

To rotate the key, run `sops modules/hosts/pi-aidc.yaml`, then `nrs` on
each host. pi picks up the new key on its next request.

[^pi-models]: pi docs: Models
