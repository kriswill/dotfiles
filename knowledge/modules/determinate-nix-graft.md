---
type: NixOS Module
title: Determinate Nix sqlite and krb5 Graft (nebula)
description: 'Swaps sqlite 3.54.1 and krb5 1.22.3, built from nixpkgs'' sources with Determinate''s own toolchain, into Determinate Nix on nebula in place of the older sqlite 3.53.3 and krb5 1.22.2 it ships with, using system.replaceDependencies; scripts/check-grafted-nix.sh exercises the rewritten nix before a switch, and the graft switches itself off with a warning once Determinate ships the fixed versions.'
resource: modules/hosts/nebula/determinate-nix-graft.nix
tags: [nixos-module, host-specific, cve, nix, replace-dependencies]
generated: { by: claude-code/fable-5.2, at: 2026-12-17T22:20:00-08:00 }
---

A temporary security graft on [nebula](../hosts/nebula.md), merged into the
host per the [host-mounted modules pattern](../patterns/host-mounted-modules.md).
It follows [the ffmpeg and git grafts](../decisions/ffmpeg-git-grafts.md) and
uses the same patched [replace-dependencies](../packages/replace-dependencies.md)
rewriter.

- **Why:** [Determinate Nix](determinate.md) comes prebuilt against its own
  nixpkgs pin, which is deliberately not followed, so its libraries lag
  ours. On 2026-12-17 the [scan](nebula-nixploit.md) listed six high
  findings against its sqlite 3.53.3 and krb5 1.22.2. Nix does not reach
  that code (it opens only databases it wrote, and uses krb5 only as an
  HTTP client); the swap removes the old libraries all the same.
- **The replacements are built with Determinate's toolchain.** Each is
  Determinate's own package with our nixpkgs' `version`, `src` and
  `patches`. Our packages cannot be used directly: they link glibc 2.44,
  Determinate Nix runs on glibc 2.42, and a process loads one glibc. The
  first attempt swapped ours in, and the rewritten nix died at start with
  `version GLIBC_2.44 not found (required by libsqlite3.so)`. The dry build
  passed; only running the binary showed it.
- **Scope:** about 40 paths are copied and rewritten: the Determinate Nix
  packages and the tools that wrap them (nixos-rebuild, nixos-option, comma,
  the GRUB installer). sqlite is built with its test suite off: the suite
  was most of the build (1:49), and 3.54.1 passed it with this toolchain
  on 2026-12-17 (0 errors in 991,841 tests). nixpkgs runs none for krb5.
- **Test before every switch that changes it.** This rewrites the Nix that
  builds the system, and a nix that cannot start leaves no `nrs` to repair
  it with. Run `scripts/check-grafted-nix.sh <system path>` on the path
  `nrb` prints after `>>>`. It runs the rewritten nix as a client of the
  current daemon (eval, an HTTPS fetch, a build), as the engine of a scratch
  store (build, verify, gc), as a daemon on its own socket, and read-only
  against the real store database, comparing its answer with the current
  nix's. It does not test the rewritten daemon on the real store, which
  starts only at the switch. If a switch leaves nix broken, boot the
  previous generation.
- **Retirement is announced.** Each swap turns itself off when
  Determinate's copy reaches the fixed version (sqlite 3.54.0, krb5 1.22.3),
  and every evaluation (`nrb`, `nrs`) then prints a warning with the steps:
  which `libraries` entry to drop while the other swap is still on, or,
  once neither is left, the files to `git rm` and the docs to update. A
  swap is also skipped with a warning when our source is not fixed either
  or its store name has another length. Determinate's wasmtime 48.0.7 (one
  high finding) has no newer copy in nixpkgs to swap in.

## Source

- Module: [`modules/hosts/nebula/determinate-nix-graft.nix`](../../modules/hosts/nebula/determinate-nix-graft.nix)
- Check: [`scripts/check-grafted-nix.sh`](../../scripts/check-grafted-nix.sh)
