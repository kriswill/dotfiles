---
type: Darwin Module
title: Reading Room previews on mini
description: 'Shows finished HTML pages at preview.mini.home.lan to any device on the home LAN, without a sign-in: served by an account of their own behind mini''s shared Caddy, each page sandboxed by the browser.'
resource: modules/hosts/mini/reading-room-preview.nix
tags: [darwin-module, host-specific, https]
generated: { by: claude-code/claude-opus-5-6, at: 2026-12-25T18:20:00-08:00 }
---

[mini](../hosts/mini.md) shows mock-ups at `https://preview.mini.home.lan/NAME/`
through its shared [Caddy](caddy.md). They are not part of the
[Reading Room](mini-reading-room.md): other folders, another program, another
account, another address.

**Nothing private goes here.** There is no sign-in (Kris, 2026-12-25: "preview
should just be open"). Any device on the home LAN and any program on mini can
read a preview. There is no list of previews, but a name can be guessed.
`docs.mini.home.lan` keeps its sign-in.

| Folder under `/var/lib/reading-room-preview` | Owner, mode | Holds |
|---|---|---|
| `inbox/` | `k:staff` 0700 | pages being prepared; never served |
| `state/` | `k:staff` 0700 | the lock and one record for each shown version |
| `site/` | `k:_reading-room-preview` 0750 | the shown pages; only `site/live` is served |
| `app/` | `k:staff` 0700 | one unpacked release per folder, and `live`, a link to the one in use |
| `web/` | `_reading-room-preview:_caddy` 0750 | the web process's socket, log and state |

- **Two processes, on purpose.** The shared Caddy has the address, certificate,
  networks and headers, and passes requests to `reading-room-preview-web`, a
  second Caddy that reads the files as `_reading-room-preview` and listens only
  on `web/pages.sock`. A file server follows links, `k` can put one in the served
  folder, and `_caddy` can read the LAN CA's private key and the Reading Room's
  pages. The web account can read the previews, its own `web/` and otherwise only
  what everyone on mini can, so a link shows nothing that `k` could not read
  already, except `web/`: keep nothing private there. Never let `_caddy` serve
  these files itself.
- **The network is the only gate.** Loopback and `192.168.0.0/24`, by the
  client's address. Everyone else, the work VLAN too, is cut off before any page.
  (To anyone at all, Caddy itself still answers before it looks for a site, as
  it did before: empty to a host name it does not know and to `OPTIONS *`, with
  an error to a malformed or oversized request.) A
  guest network, VPN or proxy that comes in with an address in `192.168.0.0/24`
  counts as home.
- **Pages are treated as strangers.** The `sandbox` policy lets a page's scripts
  run but gives it an origin of its own: no storage, cookies, service worker,
  window, form or request, and no view of another site. Known ways
  out that no header here closes: a script can send its own tab to another
  address, and it can send data unseen through WebRTC or in the host name of a
  `preconnect` or `dns-prefetch` link (seen in Chromium 159). Preview only pages
  whose scripts are trusted.
- **No `Cross-Origin-Opener-Policy`.** The HTML standard refuses to load a
  sandboxed page that also has it.
- **Why a separate address.** A policy mistake here must not reach the finished
  pages, so previews never move to `docs.mini.home.lan`.
- **Expiry.** `reading-room-preview-sweep` runs at load and every five minutes
  as `k`. If it cannot tell which have expired it takes every preview away. If
  the release is missing or broken nothing expires, and the log says so each
  time; without `site/live` it is quiet. After a boot
  an expired preview can show until the first run ends. Its errors are in
  `/Users/k/Library/Logs/reading-room-preview-sweep.log`: launchd opens the file
  as `k`, who cannot create one in `/var/log`.
- **Taking it out.** Without the module the address, both jobs and the policy are
  gone. The folders and the account stay until someone deletes them; the account
  is hidden and cannot log in. Delete them together: a later account with the
  number 461 would own `web/` and read `site/`.

`preview.mini.home.lan` has an A record on the UniFi gateway
(`docs/unifi-dream-machine.md`) pointing at mini's wired address.

## Source

- Module: [`modules/hosts/mini/reading-room-preview.nix`](../../modules/hosts/mini/reading-room-preview.nix)
