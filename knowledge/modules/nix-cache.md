---
type: Darwin Module
title: Nix Cache
description: 'harmonia — a Rust HTTP binary cache serving a local /nix/store — run here so the Macs substitute from each other over the home LAN, with mini pre-building every Mac''s system.'
resource: modules/darwin/nix-cache.nix
tags: [darwin-module, nix, cache]
generated: { by: claude-code/opus-5.5, at: 2026-11-29T16:30:00-08:00 }
sources:
  - id: harmonia
    resource: https://github.com/nix-community/harmonia
    title: harmonia (nix-community)
  - id: nix-conf
    resource: https://nix.dev/manual/nix/latest/command-ref/conf-file.html
    title: Nix manual — nix.conf settings (substituters, connect-timeout, narinfo-cache-negative-ttl)
  - id: http-binary-cache-store
    resource: https://nix.dev/manual/nix/latest/store/types/http-binary-cache-store.html
    title: Nix manual — HTTP binary cache store (the priority setting)
  - id: nix-darwin-manual
    resource: https://nix-darwin.github.io/nix-darwin/manual/
    title: nix-darwin manual (launchd.daemons, users.knownUsers options)
---

[harmonia](https://github.com/nix-community/harmonia) serves a machine's
`/nix/store` as an HTTP binary cache and signs each path as it serves it.[^harmonia]
Here it lets each Mac substitute from the others before the public caches.
The registry, [`lib/nix-cache-peers.nix`](../../lib/nix-cache-peers.nix),
lists the Macs that serve: [mini](../hosts/mini.md) (priority 10) and
[k](../hosts/k.md) (priority 20), on port 5050. Why it exists, and why the
topology is what it is: [LAN Nix cache](../decisions/lan-nix-cache.md).

Imported on every darwin host and off by default
([host-mounted modules pattern](../patterns/host-mounted-modules.md)). The
three options stack:

- `services.nix-cache.enable` (mini, k, [SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md))
  adds every other registry server to `extra-substituters` with
  `?priority=`,[^http-binary-cache-store] and trusts its key. It also sets
  `fallback = true`, `connect-timeout = 2` and
  `narinfo-cache-negative-ttl = 300`.[^nix-conf] The settings land in
  `nix.custom.conf` through [determinate](determinate.md), which restarts
  nix-daemon when that file changes, since the daemon reads substituters
  and keys only at startup.
- `services.nix-cache.server = "<name>"` (mini, k) runs `harmonia-cache` as
  `_nix-cache` (uid/gid 460). Its signing key comes from sops
  (`modules/hosts/<host>/nix-cache.yaml`, readable only by that host). harmonia
  reads `/nix/var/nix/db/db.sqlite` directly, and the database is
  world-readable, so the daemon needs no root. Logs go to
  `/var/log/nix-cache/harmonia.log`.
- `services.nix-cache.prebuild.enable` (mini) checks `main` on GitHub every
  30 minutes. When it has moved, it builds every
  `darwinConfigurations.<host>` toplevel, keeping each result as a GC root
  under `~/.local/state/nix-cache-prebuild/`. The log is
  `~/Library/Logs/nix-cache-prebuild.log`. A commit that fails is still
  recorded, so it isn't rebuilt every interval. The next push retries, or
  delete the `rev` file and kick
  `system/org.nixos.nix-cache-prebuild`.

## Gotchas

- **Port 5050, not harmonia's 5000.** macOS's AirPlay Receiver
  (ControlCenter) listens on 5000.
- **A sleeping server needs `fallback = true`.** The UniFi gateway keeps
  answering for a sleeping Mac's `<host>.home.lan`, so connects hang until
  `connect-timeout`, and Nix tries each download 5 times. By default it
  does that for every missing path. Measured 2026-11-29 on mini, with a
  peer whose cache info was cached and whose connects were blackholed:
  substituting 3 packages took 87.6 s (180 failed requests) at a 2 s
  timeout. Nix only disables a failing HTTP cache, for 60 s, when `fallback`
  is on. With it, the same run took 13.1 s at 2 s and 27.8 s at 5 s: one
  retry cycle, then the cache is skipped. So a sleeping peer costs about
  11 s once per minute of substitution; commands whose paths are all local
  query nothing. An awake Mac that isn't serving refuses at once (about
  1 s). Off the home network the names don't resolve, which costs nothing.
- **k's application firewall is on.** Activation registers the current
  `harmonia-cache` store path with `socketfilterfw`, the same way
  [agent-remote](agent-remote.md) registers its sshd. Without that rule,
  connections to port 5050 would hang.
- **No `RunAtLoad` on the pre-build job.** launchd loads it during
  activation, and an activation that changes `nix.custom.conf` also
  restarts nix-daemon, which would cut that build short.
- **harmonia's first start can beat sops.** On mini's first activation it
  exited once ("Couldn't read secret key"), and launchd's retry 10 s later
  came up clean.
- **Paths are signed on the fly.** A path k fetched from cache.nixos.org
  carries both cache.nixos.org's signature and k's. Clients need one trusted
  signature.
- **A Nix client run from a terminal app can't reach another Mac's cache.**
  From a shell in Herdr on mini, nixpkgs' curl and `nix … --store
  http://k.home.lan:5050` failed at once ("Could not connect … after 0 ms"),
  by name or IP, while `/usr/bin/curl` reached it and mini's own address
  worked: macOS's Local Network privacy, which blocks non-Apple binaries
  from LAN hosts unless the responsible app has permission. nix-daemon,
  which does the substituting, and the pre-build job are launchd daemons and
  unaffected (2026-11-29: mini's pre-build copied k's system paths from k's
  cache). Commands run through ssh (`hc exec`) are unaffected too.

## Checking it

```sh
/usr/bin/curl http://k.home.lan:5050/nix-cache-info   # StoreDir, Priority: 20
# Signatures: run on the client through ssh, or grant the terminal app
# Local Network access (System Settings > Privacy & Security).
ssh work nix store verify --store http://mini.home.lan:5050 \
  --trusted-public-keys mini.home.lan-1:pDg5kuCJhhj8dsl7BhJV6b1DfJEvIRav1O9YoIYXSOQ= \
  --sigs-needed 1 /nix/store/<a path mini has>
# What the daemon substitutes from a peer:
nix build --dry-run -v /nix/store/<a path only the peer has> 2>&1 | grep 'home.lan'
```

## Source

- Module: [`modules/darwin/nix-cache.nix`](../../modules/darwin/nix-cache.nix)
- Registry: [`lib/nix-cache-peers.nix`](../../lib/nix-cache-peers.nix)
- Options under: `services.nix-cache`; launchd daemons
  `org.nixos.nix-cache` and `org.nixos.nix-cache-prebuild`.[^nix-darwin-manual]

[^harmonia]: harmonia (nix-community)
[^nix-conf]: Nix manual — nix.conf settings
[^http-binary-cache-store]: Nix manual — HTTP binary cache store
[^nix-darwin-manual]: nix-darwin manual
