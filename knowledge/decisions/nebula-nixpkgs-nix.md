---
type: Decision
title: nebula Runs nixpkgs' Nix
description: 'nebula left Determinate Nix for nixpkgs'' own Nix and nix-daemon on 2026-12-18: determinate-nixd is closed source and Determinate Nix brought its own, older library copies (wasmtime 48.0.7 with 31 findings and no fix to swap in). nebula gave up FlakeHub Cache, lazy trees and parallel evaluation. The Macs stay on Determinate.'
tags: [nix, nixploit, cve, cache]
status: stable
generated: { by: claude-code/fable-5.2, at: 2026-12-18T16:30:00-08:00 }
---

**Status:** active. **Where:** [nix-daemon](../modules/nix-daemon.md). It
replaces [Replace Lix With Determinate Nix](lix-to-determinate.md) on nebula
only.

## Context

Determinate Nix comes prebuilt against its own nixpkgs pin, so its libraries
lag ours. Two of them (sqlite, krb5) were being swapped in with a graft that
had to be built with Determinate's toolchain. On 2026-12-18 three more
advisories landed on its wasmtime 48.0.7, bringing it to 31 findings; the
fixed releases are 48.0.12, 50.0.5 and 51.0.2, nixpkgs has 51.0.1, and 3.25.0
was the newest Determinate release. Nothing could be swapped in. Asked
whether Determinate Nix is open source: the Nix is
(`DeterminateSystems/nix-src`, LGPL-2.1), `determinate-nixd` is a
prebuilt binary with no public source, running as root.

## Decision

Kris: "let's switch back to nix-daemon." nebula sets
`nix.package = pkgs.nix`, nixpkgs' default release (2.35.6, the release
Determinate 3.25.0 is based on). Not Lix, snowglobe-factory's default: the
relative-path lock problem is still open there. The Macs keep Determinate
Nix: it is installer-managed there, and their LAN cache relies on its
keychain CA export and `determinateNix.customSettings`
([LAN Nix cache](lan-nix-cache.md)). The `determinate` flake input stays
for them.

## Checked before the switch (2026-12-18)

- nixpkgs' Nix (2.36.1 as a client, 2.35.6 in the built system) evaluates
  nebula to the same derivation as Determinate Nix and would write a
  byte-identical `flake.lock`.
- The store database: Determinate added a `provenance` column to
  `ValidPaths` and left the schema at version 10. On a copy, nixpkgs' Nix
  read existing paths and registered a new one.
- The built system has no Determinate package and no wasmtime, 69 fewer
  paths, and the ffmpeg, git and Python grafts unchanged.

## Consequences

- **No FlakeHub Cache on nebula.** Of the 2,955 paths in the last
  Determinate system, 2,421 had come from it; 244 of those (4.1 GiB) are not
  on cache.nixos.org and are now built here when they change: the NVIDIA
  driver, Node, the Hyprland stack where hyprland.cachix.org misses, Herdr,
  Hermes and the other custom builds. CI still builds nebula's system and
  pushes it, which nebula can no longer fetch; it is a build check only.
  Not looked into: a FlakeHub token in a netrc for plain Nix, or another
  cache for CI to push to.
- **Slower evaluation.** No lazy trees or parallel evaluation: nebula's
  system evaluated in 12 s against 6.6 s.
- **Gone with it:** the sqlite and krb5 graft
  (`determinate-nix-graft`), its check script, and the comma overlay that
  pointed comma at Determinate's nix.
- **52 fewer scan findings** after the switch and a reboot (562 to 510;
  high 157 to 153): the 31 on wasmtime, the rest Determinate's second
  copies of libraries (glibc, curl and nghttp2 among them). nixpkgs' Nix
  links our own sqlite, krb5, aws-c-mqtt and libgit2, which stay flagged in
  those copies.
- **The switch itself** went through `nrs` without a step by hand:
  activation replaced determinate-nixd's `/etc/nix/nix.conf` with the
  generated symlink and the daemon came up as 2.35.6.
- **narHash mismatch in direnv** (found 2026-12-27). The first load after a
  new commit stopped with `mismatch in field 'narHash'`. For a clean checkout
  this Nix hashes the files on disk, and Herdr's `settings.json` differs there
  from the commit: the `normalize-herdr-settings` git filter
  ([Herdr](../modules/herdr.md)) hides that from `git status`. The dev shell
  itself builds; the `nix flake archive` that nix-direnv runs next fails. So
  `.envrc` hashes the commit first, unless the Nix is Determinate: on k,
  Determinate 3.24.0 doesn't fail, with lazy trees on or off. Which Nix change
  makes the difference wasn't looked into. A `nix flake archive` by hand right
  after a commit can still fail; the second try works.
- **Going back:** restore `modules/nixos/determinate.nix` from the commit
  before this one. Both implementations use the same store and lock file.
