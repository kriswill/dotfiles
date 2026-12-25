---
type: Darwin Module
title: Reading Room on mini
description: 'Serves the Reading Room, a private library of finished pages, as static files at docs.mini.home.lan on mini''s shared Caddy, for the home LAN only and behind one reader sign-in.'
resource: modules/hosts/mini/reading-room.nix
tags: [darwin-module, host-specific, https]
generated: { by: claude-code/claude-opus-5-6, at: 2026-12-24T22:22:15-08:00 }
---

[mini](../hosts/mini.md) serves the Reading Room's live edition through its
shared [Caddy](caddy.md). Nothing runs behind the site: publishing is a
command-line tool that k runs, and Caddy only reads what it wrote.

| Folder under `/var/lib/reading-room` | Owner, mode | Holds |
|---|---|---|
| `library/` | `k:staff` 0700 | drafts, approvals and receipts; never served |
| `site/` | `k:_caddy` 0750 | finished editions, and `current`, the only folder Caddy serves |
| `app/` | `k:staff` 0700 | one unpacked release per folder, and `live`, a link to the one in use |

Activation makes the folders and never touches what is in them. Their parent
belongs to root, so k cannot swap one for a link that activation would follow.

## The reader sign-in

`modules/hosts/mini/reading-room.yaml` holds `reading-room-reader`, a bcrypt
hash for Caddy's `basic_auth`; the user name is `reader`. The site is declared
only while that file is tracked, so it is never served without a sign-in.

- **A bad hash stops every site on mini.** Caddy 2.11.9 refuses to start when
  the hash is missing, empty or no hash at all (tried on 2026-12-24), although
  the build-time check passes. With a damaged bcrypt hash it starts and refuses
  every password. A running Caddy keeps the old hash, so a bad new one shows
  only at the next start or reboot.
- **Check the value before encrypting it.** It is 60 characters and matches
  `^\$2[aby]\$[0-9]{2}\$[./A-Za-z0-9]{53}$`.
- **Deliver the secret before the site.** Activation restarts Caddy before
  sops-nix writes a new secret, so adding both in one switch stops every site
  until Caddy's next retry. The first commit here delivers the secret, a
  throwaway Caddy on loopback proves it as `_caddy`, and the next one adds the
  site.
- **A new password needs a restart:** Caddy reads the hash when it starts.
  After the switch, `sudo launchctl kickstart -k system/org.nixos.caddy`.

`docs.mini.home.lan` needs an A record on the UniFi gateway
(`docs/unifi-dream-machine.md`) pointing at mini's wired address. The site
leaves out the work VLAN that the other sites on mini allow.

## Source

- Module: [`modules/hosts/mini/reading-room.nix`](../../modules/hosts/mini/reading-room.nix)
