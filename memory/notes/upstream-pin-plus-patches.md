---
title: Third-party Rust tools pin upstream with its own lock and carry local changes as overlay patches
id: n-415ce01791
kind: decision
date: 2026-09-10
source:
  - Kris, 2026-09-10
  - overlays/herdr/
---

For herdr and devenv the flake pins the upstream source with upstream's own lock (no `inputs.nixpkgs.follows`) and applies local changes as patch files in the overlay, not a fork branch as the input. Fork branches carried stale lock pins (rust-overlay) that resurfaced on every relock, and following our nixpkgs rebuilt the tool from source on every weekly bump instead of substituting from upstream caches. Export patches with `git format-patch --no-signature <upstream>..HEAD` and drop them as they land upstream.
