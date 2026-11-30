---
type: Decision
title: Share the Macs' Nix Stores Over the LAN
description: 'mini and k serve their Nix stores to the other Macs with harmonia, and mini pre-builds every Mac''s system, so a nixpkgs bump is built once at home and copied over the LAN instead of rebuilt on each Mac.'
tags: [nix, cache, darwin]
status: stable
generated: { by: claude-code/opus-5.5, at: 2026-11-29T16:30:00-08:00 }
sources:
  - id: harmonia
    resource: https://github.com/nix-community/harmonia
    title: harmonia (nix-community)
  - id: nix-conf
    resource: https://nix.dev/manual/nix/latest/command-ref/conf-file.html
    title: Nix manual — nix.conf settings
  - id: determinate-nixd
    resource: https://docs.determinate.systems/determinate-nix/determinate-nixd/
    title: Determinate Nixd (configuration and defaults)
---

**Where:** [nix-cache](../modules/nix-cache.md), [determinate](../modules/determinate.md);
hosts [mini](../hosts/mini.md), [k](../hosts/k.md),
[SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md).

## Context

The 2026-11-29 nixpkgs bump left mini building about 800 derivations for
25 minutes, with the devenv chain (static `nix-store`, cachix, devenv)
running mostly on one core. No public cache has those paths: devenv comes
from our fork and follows our nixpkgs, and devenv.cachix.org only caches
upstream commits. Each Mac paid the same bill separately. Two smaller facts
shaped the fix. No Mac's Nix settings were declared anywhere, because
determinate-nixd owns `nix.conf` and `nix.custom.conf` was the installer's
stub. And nix-darwin has no module for running a cache server.

## Decision

- **Server: harmonia, one per serving Mac.** It signs paths as it serves
  them, so the whole existing store is servable at once, with no
  `nix store sign`.[^harmonia] It reads the store database directly
  (world-readable), so it runs as an unprivileged `_nix-cache` user, with
  only the signing key secret, per host, in sops. Tested before adoption on
  mini: a wrong key fails verification, and NARs are zstd-compressed. It
  first listened on plain HTTP, port 5050; the same day it moved to a Unix
  socket behind each Mac's Caddy, served at `https://cache.<host>.home.lan`
  ([LAN HTTPS through Caddy](lan-https-caddy.md)).
- **Topology: a registry, not a hub.** [`lib/nix-cache-peers.nix`](../../lib/nix-cache-peers.nix)
  lists the Macs that serve. Every Mac pulls from all of them but itself.
  mini (always on, priority 10) and k (priority 20) serve.
  SOC-Kris-Williams only pulls. It's MDM-managed with its firewall on, and
  as a server it would offer its store to whatever office network it's on.
  Serving from k means whichever Mac builds first after a bump, the others
  copy from it.
- **mini pre-builds every Mac's system** from `main` on GitHub when it
  moves, so k and SOC-Kris-Williams find their closures there, not just the
  paths mini's own system shares with them.
- **The Macs adopt Determinate's nix-darwin module.** It's what makes
  `nix.custom.conf` declarable, the twin of nebula's.
- **`fallback = true` and a 2 s `connect-timeout`.** The UniFi gateway
  keeps a sleeping Mac's name resolvable, so its connects hang, and Nix
  tries each download 5 times for every missing path. That measured 87.6 s
  for 3 packages at a 2 s timeout. Nix only disables a failing HTTP cache
  (for 60 s) when `fallback` is on; with it, the same run took 13.1 s. A
  sleeping peer then costs about 11 s once per minute of substitution.
  `fallback` also builds from source when a substitute fails, rather than
  failing the build.
- `narinfo-cache-negative-ttl = 300`, as on nebula, so a path a peer is
  still building is found minutes after it lands, not an hour later.[^nix-conf]

## Consequences

- A bump is built once, wherever it's built first, and copied over the LAN.
  On mini, harmonia moved a 12 GB closure to a local store in under three
  minutes.
- **Trust widens to k.** A compromised k could get binaries into mini's
  system, and mini is the always-on box with the Cognee and Hermes secrets.
  Before this, k could SSH into mini but couldn't put paths into its store.
- **Anyone on an allowed network who knows a store path's hash can fetch
  it.** Caddy serves loopback, the home LAN and the work VLAN; mini's
  firewall is off. Secrets go through sops, so they aren't in the store.
- **Nothing coordinates two Macs building the same thing.** The cache helps
  whoever comes second. Making mini a remote builder would coordinate them;
  that wasn't adopted.
- **Adopting the Determinate module writes `/etc/determinate/config.json`**
  with the Native Linux Builder's documented defaults, so nothing about the
  builder changes.[^determinate-nixd] An activation that changes
  `nix.custom.conf` restarts nix-daemon (a hash stamp in `/var/db`, because
  determinate-nixd's own watcher misses changes made through `/etc/static`),
  which ends builds in flight. That includes the first activation on each
  Mac.

Landed 2026-11-29; `git log -- modules/darwin/nix-cache.nix` has the commits.

[^harmonia]: harmonia (nix-community)
[^nix-conf]: Nix manual — nix.conf settings
[^determinate-nixd]: Determinate Nixd (configuration and defaults)
