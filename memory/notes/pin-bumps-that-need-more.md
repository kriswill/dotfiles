---
title: 'Bumping a pin that pin-watch lists: P4V, discord-phoenix, python-fixes, Herdr and nixploit need more than a new version'
id: n-3db3b5e8d2
kind: how-it-works
date: 2026-12-29
source:
  - pkgs/pin-watch/main.ts
  - knowledge/packages/pin-watch.md#Add a rule
supersedes: n-bb87865d0b
see-also: n-2b2c79d612
---

Since 2026-12-29 `pin-watch` lists every pinned version, so for "upgrade everything" start from it. A new pin needs its own `# pin-watch:` line. Some bumps take more than the version and hash:

- `p4v-line` (`modules/hosts/k/default.nix`): the release line is in the URL too. `p4v` is the checksum of the pinned release.
- `discord-phoenix` (`modules/overlays.nix`): version, URL and hash all come from the manifest in the comment.
- `lib/python-fixes.nix`: change `pinned` too, and `fixedIn` if the new release fixes a CVE. Keep the major version and the length of the store name. If nixpkgs already has the fix, delete the entry instead.
- `herdr-core`, `herdr-app`: `bun flakes/herdr/update.ts` writes `sources.json`.
- `nixploit`: two locks, see the linked note.
