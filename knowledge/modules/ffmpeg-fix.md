---
type: Darwin Module
title: FFmpeg Fix (Macs)
description: 'Gives the three programs that run FFmpeg on a Mac (yazi, herdr-md, Hermes''s ffprobe) FFmpeg 9.0.3 while nixpkgs ships 9.0.2, by overriding their ffmpeg-headless. The Macs'' counterpart of nebula''s graft, without a rewrite.'
resource: modules/darwin/ffmpeg-fix.nix
tags: [darwin-module, cve]
generated: { by: claude-code/fable-5.2, at: 2026-12-17T23:55:00-08:00 }
---

A temporary security fix on every Mac, mounted ungated per the
[host-mounted modules pattern](../patterns/host-mounted-modules.md) and
auto-discovered via the [Dendritic module layout](../patterns/dendritic-modules.md).
Why the Macs don't graft:
[the ffmpeg and git grafts decision](../decisions/ffmpeg-git-grafts.md).

- **What it fixes:** CVE-2026-135736 and CVE-2026-135743, fixed in FFmpeg
  9.0.3. The fixed build is `bump` in `lib/ffmpeg-fix.nix`. nebula's
  [ffmpeg-graft](ffmpeg-graft.md) used it until 2026-12-18 and now takes
  the same file's `next` (9.1); the Macs stay on 9.0.3.
- **Who gets it:** the three programs that hold `ffmpeg-headless` on a
  Mac. yazi (video thumbnails) through an overlay on its wrapper; herdr-md
  (video in the viewer) and Hermes (ffprobe, on mini) through their package
  options, overriding the option's own default.
- **Cost:** FFmpeg once, then those three packages. On k the build with a
  warm store took 21 seconds. An overlay on `ffmpeg-headless` itself would
  rebuild 15 derivations, kitty and matplotlib among them, for build-time
  uses.
- **Not covered:** the `ffmpeg` Hermes runs on mini is PM's prebuilt 9.0.1,
  pinned by the Hermes release. A program added later that takes
  `ffmpeg-headless` from nixpkgs is not covered either until it is listed
  here: nothing rewrites the system.
- **Checked on k 2026-12-17** (built there, not activated): the closure
  holds FFmpeg 9.0.3 alone, under yazi and herdr-md; `ffmpeg -version`
  answers 9.0.3 and its signature verifies; mini and SOC-Kris-Williams
  evaluate.
- **Retirement:** once `pkgs.ffmpeg-headless` is 9.0.3 or later, `bump`
  returns nixpkgs' build, no package changes, and a warning says to delete
  the file.

## Source

- Module: [`modules/darwin/ffmpeg-fix.nix`](../../modules/darwin/ffmpeg-fix.nix)
