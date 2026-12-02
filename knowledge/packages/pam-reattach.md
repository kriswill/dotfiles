---
type: Overlay
title: Pam Reattach
description: 'On darwin, build pam_reattach for arm64 AND x86_64, and link it against no libpam.'
resource: overlays/pam-reattach.nix
tags: [overlay]
generated: { by: okflight/0.5.0, at: 2026-12-02T14:55:45-08:00 }
---

On darwin, build pam_reattach for arm64 AND x86_64, and link it against no libpam. sudo_local (modules/darwin/core.nix, modules/darwin/pam-tid-gate.nix) loads this module into every sudo, including the x86_64 sudo that an Intel (Rosetta) process starts: posix_spawn hands a universal binary like /usr/bin/sudo the caller's architecture. nixpkgs builds the module for the host arch only, so that sudo's OpenPAM couldn't load it, and pam_start failed with "sudo: unable to initialize PAM: Undefined error: 0" before any authentication. On work, Lansweeper's x86_64 IT agent hit this on every start, aborted, and launchd restarted it every ~10 s. No libpam: nixpkgs links the module to its own openpam (arm64 only), which also put a second libpam in sudo beside the system one that pam_tid uses. Here the four libpam symbols it calls are left undefined (-U), so dyld binds them to the libpam already in the process: Apple's, in sudo. flakes/pam-tid-gate's module follows the same rule. openpam stays in buildInputs for its headers (and FindPAM). Linux passes through untouched: pam_reattach is darwin-only.

## Source

- Overlay: [`overlays/pam-reattach.nix`](../../overlays/pam-reattach.nix)
