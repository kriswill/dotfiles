---
type: NixOS Module
title: FFmpeg Graft (nebula)
description: 'Swaps FFmpeg 9.1 into nebula''s built system in place of nixpkgs'' 9.0.2 (ffmpeg, and ffmpeg-headless in 64 and 32 bits) with system.replaceDependencies, clearing the advisories fixed "before 9.1" without recompiling qtwebengine or PipeWire''s dependents; switches itself off with a warning once nixpkgs leaves the 9.0 line.'
resource: modules/hosts/nebula/ffmpeg-graft.nix
tags: [nixos-module, host-specific, cve, replace-dependencies]
generated: { by: claude-code/fable-5.2, at: 2026-12-17T21:35:00-08:00 }
---

A temporary security graft on [nebula](../hosts/nebula.md), merged into the
host per the [host-mounted modules pattern](../patterns/host-mounted-modules.md).
Why a graft, and what was rejected:
[the ffmpeg and git grafts decision](../decisions/ffmpeg-git-grafts.md).

- **What it swaps:** every output of `pkgs.ffmpeg`, `pkgs.ffmpeg-headless`
  and `pkgs.pkgsi686Linux.ffmpeg-headless`. The headless builds sit under
  PipeWire and are not in [nixploit](nebula-nixploit.md)'s report, because
  their package name matches no advisory product.
- **The fixed build:** `next.bump` in `lib/ffmpeg-fix.nix`: nixpkgs' own
  9.0 derivation with `version` and `hash` set to 9.1, minus
  `openapv-1.1-compat.patch`, which 9.1 already contains. The Chromium
  `av_stream_get_first_dts` patch still applies, which qtwebengine needs.
  The Macs' [ffmpeg-fix](ffmpeg-fix.md) keeps the file's 9.0.3 `bump`.
- **9.1 under programs built for 9.0:** upstream kept every soname
  (`libavcodec.so.63` …), and 9.1 exports every symbol 9.0.3 does. Checked
  on the built system (2026-12-18): 22 ELF files in 8 packages import 1,027
  FFmpeg symbols and all resolve, in 64 and 32 bits.
- **Named 9.1.0:** upstream's version is "9.1", two characters shorter
  than "9.0.2", and the rewriter needs store names of equal length.
  nixploit rates 9.1.0 exactly as it rates 9.1.
- **Differences from nixpkgs' own 9.1 (staging-next):** this build keeps
  GnuTLS as its TLS library and has no curl protocol, because it uses the
  9.0 recipe. 9.1 removed the OpenGL output device and its configure
  rejects `--disable-opengl`, so `withOpengl` is off and the flag is
  filtered out.
- **32-bit skips its tests:** `pkgsi686Linux.ffmpeg-headless` is built with
  `doCheck = false`. Its suite can't pass in a Nix build on a 24-thread
  host: one 64 MiB thread stack per core doesn't fit a 32-bit address
  space.
- **The rewriter:** an overlay selects the patched
  [replace-dependencies](../packages/replace-dependencies.md) one while the
  graft is on.
- **Who else reads the list:** [Hermes Agent (nebula)](nebula-hermes-agent.md)
  looks its ffmpeg up in `system.replaceDependencies.replacements`, so it
  gets the fixed build directly.
- **Retirement:** each of the three builds is judged by its own version
  and swapped only while it is a 9.0 release, so a build nixpkgs has moved
  to 9.1 or later is left alone. When none is left the list
  goes empty and a warning says to delete the file. Its
  twin, [git-graft](git-graft.md), retires on its own condition.

## Source

- Module: [`modules/hosts/nebula/ffmpeg-graft.nix`](../../modules/hosts/nebula/ffmpeg-graft.nix)
