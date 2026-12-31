---
type: Darwin Module
title: OpenRouter API Key
description: 'The OpenRouter API key (P4 Cloud), delivered by sops-nix to /run/secrets/openrouter-api-key on k and SOC-Kris-Williams and exported as OPENROUTER_API_KEY by the stowed .zshrc.'
resource: modules/darwin/openrouter-api.nix
tags: [darwin-module, secrets, ai-agent]
generated: { by: claude-code/opus-5.5, at: 2026-12-14T11:08:55-08:00 }
sources:
  - id: openrouter-key-endpoint
    resource: https://openrouter.ai/docs/api-reference/api-keys/get-current-key
    title: 'OpenRouter API: get current API key'
---

Decrypts `modules/hosts/openrouter.yaml` (recipients k and
SOC-Kris-Williams) to `/run/secrets/openrouter-api-key`, owned by `k`, mode
`0400`, under `/run`. Gated by `programs.openrouter-api.enable`, which only
k and SOC-Kris-Williams set; it stays off until the ciphertext is tracked.
The same shape as [UniFi API Key](unifi-api.md), without a NixOS twin.

- **The key's source.** 1Password item "OpenRouter API Key - Work 1 - 250"
  (Private vault, id `6omuyoflkxjy5wufimevachrmy`), field `credential`: $250
  a month, **expires 2027-06-27**. It was encrypted on k on 2026-12-29 with the
  command below, run from the repo root, so only ciphertext was written. It
  replaces the key of 2026-12-14, which OpenRouter no longer knows
  ("User not found"). Rotate it the same way (`op` needs
  the desktop app, so run it on k or work), then `nrs` on each host:

  ```bash
  op read "op://Private/6omuyoflkxjy5wufimevachrmy/credential" \
    | jq -Rce 'select(startswith("sk-or-")) | {"openrouter-api-key": .}' \
    | sops --encrypt --filename-override modules/hosts/openrouter.yaml \
        --input-type json --output-type yaml /dev/stdin > /tmp/openrouter.yaml \
    && mv /tmp/openrouter.yaml modules/hosts/openrouter.yaml
  ```
- **The consumer.** `home/zsh/.config/zsh/.zshrc` exports
  `OPENROUTER_API_KEY` from that file when it is readable, so every
  interactive shell on the two hosts has it, and on any other host the
  export does nothing. A shell opened before the host's `nrs` needs
  `exec zsh`. GUI apps don't read `.zshrc`.
- **Claude Code.** The [claude wrapper](claude-account-selector.md)'s `work`
  profile (`claude work`, `claude or`, `claude-or`) reads the file at launch and
  runs through OpenRouter in `~/.claude-work`. SOC-Kris-Williams has no
  wrapper, so there the stowed `claude-or` launches directly.
- **FreeHand can hold a second copy.** `freehand login` saves a key in
  `~/.freehand/auth.json`, outside this repo, and uses it when
  `OPENROUTER_API_KEY` is unset. After a rotation, save the new one there too,
  on each Mac that has it.
- **[ai-usage](../packages/ai-usage.md)** reads the file itself
  (`"apiKey": {"file": "/run/secrets/openrouter-api-key"}` in its config),
  since its launchd agent never sees `.zshrc`. Its daemon polls
  `GET /api/v1/key` for the herdr-app panel's OpenRouter card: spend this
  month against the member budget, and today.
- **Checking the key** without printing it: `GET /api/v1/key` with the
  bearer token returns the key's label, limit and usage.[^openrouter-key-endpoint]

## Source

- Module: [`modules/darwin/openrouter-api.nix`](../../modules/darwin/openrouter-api.nix)
- Options under: `programs.openrouter-api`

[^openrouter-key-endpoint]: OpenRouter API: get current API key
