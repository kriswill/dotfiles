---
title: 'Upgrading all pins or FODs: pin-watch says 0 updates while P4V, Discord, python-fixes, Bun or Herdr are behind'
id: n-bb87865d0b
kind: how-it-works
date: 2026-12-28
source:
  - 49059f58, session on k, 2026-12-27
  - knowledge/packages/pin-watch.md#Add a rule
see-also: n-2b2c79d612
---

`pin-watch` checks only pins with a `# pin-watch:` line. When asked to upgrade everything, check these by hand too:

- P4V (`modules/hosts/k/default.nix`): its rule sees a reissued DMG of the pinned release only. A new line has its own URL: try the next `https://cdist2.perforce.com/perforce/rYY.N/bin.macosx12u/SHA256SUMS`.
- discord-phoenix (`modules/overlays.nix`): the manifest `curl` is in the comment above it.
- `lib/python-fixes.nix`: upstream tags. Keep the major version and the length of the store name. If nixpkgs already has the fix, delete the entry (a warning on every rebuild names it).
- `overlays/bun.nix`: upstream tags.
- Herdr: `bun flakes/herdr/update.ts --check`.

On 2026-12-27 pin-watch listed 5 updates and 6 more were behind, urllib3 with four CVE fixes among them.
