---
type: Darwin Module
title: Caddy
description: 'Caddy, the LAN HTTPS front from flakes/caddy, with this repo''s defaults: every site is signed by the one LAN CA all Macs trust, and serves only loopback, the home LAN and the work VLAN.'
resource: modules/darwin/caddy.nix
tags: [darwin-module, https]
generated: { by: claude-code/opus-5.5, at: 2026-11-29T19:00:00-08:00 }
---

Imports the [caddy sub-flake](../packages/caddy.md)'s module and, when a
host enables it, fills in:

- **The CA.** The root certificate is `lib/cognee-root.crt`, the same file
  [Cognee's client trust](cognee.md) installs on every Mac and nebula. Its
  private key is the sops secret `caddy-ca-root-key`
  (`modules/hosts/caddy-ca.yaml`, recipients mini and k), owned by `_caddy`.
  It came from mini's old Cognee proxy state
  (`/var/lib/cognee-proxy/caddy/pki/authorities/local/root.key`). The
  evaluation fails while that file is missing rather than let Caddy mint
  its own root.
- **The allowlist.** `127.0.0.0/8`, `::1/128`, `192.168.0.0/24` (home LAN)
  and `10.4.0.0/24` (the work VLAN, [SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md)).

Host-selective: apps turn it on by declaring a site
([host-mounted modules pattern](../patterns/host-mounted-modules.md)).
[mini](../hosts/mini.md) serves [Cognee](mini-cognee.md)
(`cognee.mini.home.lan`), [Hermes](mini-hermes-agent.md)
(`hermes.mini.home.lan`), its [Nix cache](nix-cache.md)
(`cache.mini.home.lan`) and the [Reading Room](mini-reading-room.md)
(`docs.mini.home.lan`, without the work VLAN); [k](../hosts/k.md) serves its Nix cache
(`cache.k.home.lan`). The names are DNS records on the UniFi gateway, created
through its API ([unifi-api](unifi-api.md)). Why the CA key is shared and the
sites look like this: [LAN HTTPS through Caddy](../decisions/lan-https-caddy.md).

## Source

- Module: [`modules/darwin/caddy.nix`](../../modules/darwin/caddy.nix)
- Options under: `services.caddy` ([`flakes/caddy/README.md`](../../flakes/caddy/README.md))
