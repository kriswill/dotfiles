---
type: Dual Module
title: UniFi API Key
description: 'The UniFi gateway''s Network Integration API key (X-API-KEY), delivered by sops-nix to /run/secrets/unifi-api-key on every host that works in this repo, for the unifi-network Claude Code plugin and direct API calls.'
resource: modules/darwin/unifi-api.nix
tags: [darwin-module, nixos-module, unifi, secrets]
generated: { by: claude-code/opus-5.5, at: 2026-11-29T19:00:00-08:00 }
sources:
  - id: unifi-network-api
    resource: https://developer.ui.com/network/
    title: UniFi Network API reference
---

Decrypts `modules/hosts/unifi-api.yaml` (recipients k, mini, nebula,
SOC-Kris-Williams) to `/run/secrets/unifi-api-key`, owned by `k`, mode
`0400`, under `/run`. The darwin twin is gated by
`programs.unifi-api.enable` (k, mini, SOC-Kris-Williams); the NixOS twin is
on for [nebula](../hosts/nebula.md). Both stay off until the ciphertext is
tracked. A [cross-OS twin](../patterns/cross-os-module-twins.md).

- **The key's source.** 1Password item "unifi" (Private vault), field
  "API Key". It was encrypted on k on 2026-11-29: `op read` piped straight
  into `sops encrypt` with the four recipients, so only ciphertext left k.
  On mini `op` can't reach a desktop app; it works on k, including through
  `hc exec`.
- **The plugin.** `.claude/settings.json` enables `unifi-network@unifi-plugins`
  (sirkirby/unifi-mcp) at project scope. Its options live in each machine's
  user settings, so each host sets them once:
  `printf '{"host":"192.168.0.1","api_key_file":"/run/secrets/unifi-api-key","verify_ssl":"false"}' | claude plugin configure unifi-network@unifi-plugins --values-stdin`
  (done on mini). Its create/update/delete policies stay at the read-only
  default. The plugin starts with `uvx`, so nebula got `uv`.
- **What the key alone can do.** The plugin's API-key mode covers inventory
  reads; its DNS record tools use the legacy `/static-dns` endpoint, which
  needs a session. The Integration API's `dns/policies`[^unifi-network-api]
  takes the key directly, and is how the [Caddy](caddy.md) names were
  created. Details and payloads: [`docs/unifi-dream-machine.md`](../../docs/unifi-dream-machine.md).

## Source

- darwin module: [`modules/darwin/unifi-api.nix`](../../modules/darwin/unifi-api.nix)
- NixOS module: [`modules/nixos/unifi-api.nix`](../../modules/nixos/unifi-api.nix)
- Options under: `programs.unifi-api` (darwin)

[^unifi-network-api]: UniFi Network API reference
