---
type: Decision
title: Serve LAN Web Apps Through One Caddy per Mac
description: 'Caddy moved out of the Cognee flake into flakes/caddy, where apps declare sites on their own hostnames on 443; mini and k share the LAN CA''s root key through sops so the Nix caches are served over HTTPS like everything else.'
tags: [https, caddy, darwin]
status: stable
generated: { by: claude-code/opus-5.5, at: 2026-11-29T19:00:00-08:00 }
sources:
  - id: caddy-pki
    resource: https://caddyserver.com/docs/caddyfile/options#pki-options
    title: Caddyfile global options — pki
---

**Where:** [caddy sub-flake](../packages/caddy.md), [caddy module](../modules/caddy.md);
users [Cognee](../modules/mini-cognee.md), [Hermes](../modules/mini-hermes-agent.md),
[Nix cache](../modules/nix-cache.md).

## Context

The only Caddy on mini belonged to the Cognee flake (`_cognee-proxy`,
`mini.home.lan:8443`), and Hermes reached into it with a raw
`services.cognee.https.extraSites` string. The [LAN Nix cache](lan-nix-cache.md)
had just shipped over plain HTTP on port 5050, which Kris didn't want.
A third tenant on Cognee's proxy was the wrong shape.

## Decision

- **A Caddy sub-flake, sites declared by apps.** `services.caddy.sites.<name>`
  takes hostnames, extra addresses, an upstream and route directives. The
  Cognee flake runs no proxy now: it exposes `https.origin` and a read-only
  `https.caddyRoutes` for the host to place. harmonia moved to a Unix
  socket behind the same Caddy.
- **One hostname per app on 443** (Kris's choice over one port per app):
  `cognee.mini.home.lan`, `hermes.mini.home.lan`, `cache.mini.home.lan`,
  `cache.k.home.lan`. The records are on the UniFi gateway, created through
  its API ([unifi-api](../modules/unifi-api.md)); `cache.k.home.lan` is a
  CNAME so it follows k's DHCP address. The old `mini.home.lan:8443`
  (Cognee) and `:9443` (Hermes) were kept as aliases for the rollout and
  removed on 2026-11-29 once their clients used the names.
- **Bind the wildcard, allowlist clients.** macOS lets an unprivileged
  process bind ports below 1024 only on the wildcard address, so `_caddy`
  listens on all interfaces, and each site aborts clients outside loopback,
  the home LAN and the work VLAN. No root daemon needed.
- **One CA, shared with k through sops** (Kris's choice over k getting
  certificates from mini by ACME, or k not serving). The root key, so far
  only in mini's Cognee proxy state, went into `modules/hosts/caddy-ca.yaml`
  for mini and k; both Caddys load the root from files and make their own
  intermediates.[^caddy-pki] Every client already trusts that root, and
  every Mac's Nix trusts it through Determinate's keychain export.

## Consequences

- One place to add a page: declare a site. The Caddyfile is validated at
  build time.
- **The root key now lives on k too, a laptop.** The root is trusted in
  every Mac's System keychain for any hostname (only nebula's Chromium
  policy constrains it to `mini.home.lan`), so a compromised k could mint
  certificates every Mac accepts for any site. It was accepted as the cost
  of k serving its cache over HTTPS without depending on mini.
- **The allowlist is by source address.** On a foreign network that also
  uses `192.168.0.0/24`, k's cache answers its neighbours: TLS and the
  signatures protect integrity, not the store's contents.
- The key is also, for the first time, backed up (encrypted in git), not
  only in `/var/lib/cognee-proxy`, which is left in place.

Landed 2026-11-29; `git log -- flakes/caddy` has the commits.

[^caddy-pki]: Caddyfile global options — pki
