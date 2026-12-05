---
title: Shells under agent-remote (ssh port 2122) run in launchd's System context and can't reach secd
id: n-43f0552d2a
kind: how-it-works
date: 2026-12-04
source:
  - knowledge/modules/agent-remote.md#macOS daemon
  - checks on k, 2026-12-04
see-also: n-d84eb3f223
---

The nixpkgs sshd behind `org.nixos.agent-remote` has no PAM, so a login there never joins Kris's per-user launchd domain: `launchctl managername` prints `System` (a local terminal says `Aqua`) and `/usr/bin/id -A` shows `auid=-1`. Anything that needs the per-user `com.apple.secd` fails. A herdr holder started through a port-2122 connection (another machine's hc) passes this to every terminal it hosts, even ones Kris views locally, although herdr moves the holder into the GUI audit session. To check a holder, run `launchctl print pid/<holder>`: its resource coalition reads `org.nixos.agent-remote`. Do keychain work in a terminal from a locally started holder.
