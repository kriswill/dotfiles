---
type: Darwin Module
title: Reading Room previews on mini
description: 'Shows finished HTML pages privately at preview.mini.home.lan on mini''s shared Caddy, each page sandboxed by the browser, for the home LAN only and behind the Reading Room''s reader sign-in.'
resource: modules/hosts/mini/reading-room-preview.nix
tags: [darwin-module, host-specific, https]
generated: { by: claude-code/claude-opus-5-6, at: 2026-12-25T00:25:00-08:00 }
---

[mini](../hosts/mini.md) shows mock-ups at `https://preview.mini.home.lan/NAME/`
through its shared [Caddy](caddy.md). They are not part of the
[Reading Room](mini-reading-room.md): other folders, another program, another
address. Only the reader sign-in is shared, so there is no second password.

| Folder under `/var/lib/reading-room-preview` | Owner, mode | Holds |
|---|---|---|
| `inbox/` | `k:staff` 0700 | pages being prepared; never served |
| `state/` | `k:staff` 0700 | the lock and one record for each shown version |
| `site/` | `k:_caddy` 0750 | the shown pages; Caddy serves `site/live` |
| `app/` | `k:staff` 0700 | one unpacked release per folder, and `live`, a link to the one in use |

- **Pages are treated as strangers.** The `sandbox` policy lets a page's scripts
  run but gives it an origin of its own: no storage, cookies, service worker,
  window, form or request, and no view of the sign-in or of another site. Two
  ways out remain that no header closes: a page can send its own tab to another
  address, and it can send data through WebRTC. Preview only pages whose scripts
  are trusted.
- **No `Cross-Origin-Opener-Policy`.** The HTML standard refuses to load a
  sandboxed page that also has it.
- **Why a separate address.** A policy mistake here must not reach the finished
  pages, so previews never move to `docs.mini.home.lan`.
- **Expiry.** `reading-room-preview-sweep` runs at load and every five minutes
  as `k`, and does nothing until a release is in place. If it cannot tell
  which have expired it takes every preview away. Its errors are in
  `/Users/k/Library/Logs/reading-room-preview-sweep.log`: launchd opens the file
  as `k`, who cannot create one in `/var/log`.
- **Taking it out.** Without the module the address, the job and the policy are
  gone; the folders stay until someone deletes them.

`preview.mini.home.lan` has an A record on the UniFi gateway
(`docs/unifi-dream-machine.md`) pointing at mini's wired address.

## Source

- Module: [`modules/hosts/mini/reading-room-preview.nix`](../../modules/hosts/mini/reading-room-preview.nix)
