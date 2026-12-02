---
type: Decision
title: Build sudo_local's PAM Modules Universal, Linked to No libpam
description: 'An Intel (Rosetta) process starts the x86_64 slice of /usr/bin/sudo, whose OpenPAM failed pam_start because sudo_local''s Nix-built pam_reattach and pam_tid_gate were arm64-only, so both are now built for arm64 and x86_64, and pam_reattach leaves its four libpam symbols to bind to the libpam already in sudo instead of linking nixpkgs'' arm64-only openpam.'
tags: [darwin, security, pam, sudo, rosetta]
status: stable
generated: { by: claude-code/opus-5.5, at: 2026-12-02T14:55:00-08:00 }
sources:
  - id: pam-reattach-upstream
    resource: https://github.com/fabianishere/pam_reattach
    title: pam_reattach upstream (CMake build, PAM module + CLI)
  - id: overlay
    resource: ../../overlays/pam-reattach.nix
    title: The pam-reattach overlay (header explains the build changes)
---

**Where:** [`overlays/pam-reattach.nix`](../../overlays/pam-reattach.nix)
(every Mac, through [core](../modules/core.md)'s `sudo_local`) and
[pam-tid-gate](../packages/pam-tid-gate.md)'s `package.nix` (gate hosts).
Related: [Gate sudo's Touch ID](sudo-touchid-gate.md).

## Context

On SOC-Kris-Williams (2026-12-02) about 1.7 of the ~2.5 cores busy at idle
went to one loop. Lansweeper's IT agent, an `osx-x64` .NET binary under
Rosetta, runs `sudo security …` at startup. `posix_spawn` gives a universal
binary the caller's architecture, so that `sudo` ran as x86_64. Its OpenPAM
could not load `sudo_local`'s Nix-built modules, which were arm64-only, so
`pam_start` failed with `sudo: unable to initialize PAM: Undefined error: 0`
before any authentication. The agent aborted and launchd's `KeepAlive`
restarted it every ~10 s: 19,758 runs this boot. Its sibling
`Lansweeper.Discovery.Update` had 123,201. Each crash of a Rosetta process then
cost ReportCrash days of CPU to symbolicate, so it ran at ~0.93 cores and
took 10.4 days to write one report. `/usr/bin/arch -x86_64 /usr/bin/sudo -n
true` reproduces the failure without root.

nixpkgs builds `pam_reattach` with `CMAKE_OSX_ARCHITECTURES` set to the host
arch, and links it to nixpkgs' own `openpam` `libpam.2.dylib`, also
arm64-only. That second libpam sat in every `sudo` beside Apple's, the one
`pam_tid` gets its handle from. The gate's README already ruled that out for
its own module.

## Decision

- **pam_reattach:** the overlay sets `CMAKE_OSX_ARCHITECTURES=arm64;x86_64`
  and patches the CMake target to link no libpam. `-Wl,-U` marks its four
  libpam imports (`_pam_get_user`, `_pam_strerror`, `_openpam_get_option`,
  `__openpam_log`) for lookup at load time, so dyld binds them to the libpam
  already in the process: Apple's, in `sudo`. `openpam` stays in
  `buildInputs` for its headers and CMake's `FindPAM`.[^overlay][^pam-reattach-upstream]
- **pam_tid_gate:** compiled with `-arch arm64 -arch x86_64`. It already
  called no libpam. The CLI stays native.
- Both install checks assert both slices (`lipo -verify_arch`), the PAM entry
  points in each slice, and no libpam in `otool -L`.

Nixpkgs' clang wrapper builds both slices in one derivation. The SDK
(`apple-sdk`) ships no libpam stub or `security/` headers, so linking Apple's
libpam directly wasn't an option.

## Consequences

- Checked before switching, with a dual-arch harness that `dlopen`s each
  module (`RTLD_NOW`, as OpenPAM does) into a process whose only libpam is
  Apple's. Run as arm64 and as x86_64, the new `pam_reattach`'s
  `pam_sm_authenticate` succeeds on a `pam_start` handle and the gate's
  `explain` answers. The old modules fail `dlopen` as x86_64.
- After the switch (generation 120): both `arch -x86_64` and `arch -arm64e`
  `sudo -n true` reach "a password is required". The IT agent stayed up,
  started downloading its `osx-arm64` build ("RID migration"), and dropped to
  single-digit CPU. Load average fell from 18 to 4 within minutes.
- Its startup certificate script briefly sets the
  `com.apple.trust-settings.admin` right to `allow`. Now that its `sudo`
  works, that script can run. A 12 s poll after the switch showed the right
  unchanged (`entitled` + `authenticate-admin`, `modified` still 2023). Check
  it again if Lansweeper starts crash-looping.
- `ld` warns that the arm64-only `libclang_rt.osx.a` is ignored for the
  x86_64 slice. Harmless while neither module needs a compiler-rt builtin. A
  builtin (`__builtin_available`, for one) would fail the x86_64 link, not
  slip through.
- k and mini get the same `pam_reattach` store path through core's
  `sudo_local` on their next `nrs`.

[^overlay]: The pam-reattach overlay; its header documents the build changes.
[^pam-reattach-upstream]: pam_reattach upstream: CMake build of the PAM module and CLI.
