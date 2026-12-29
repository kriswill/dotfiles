---
type: Decision
title: Graft FFmpeg 9.0.3 and a Perl-Free git, and Give Hermes the System's Builds
description: 'nebula swaps FFmpeg 9.0.3 (CVE-2026-135736 and CVE-2026-135743) and a git built without Perl (which drops CGI, IO-Socket-SSL and Mozilla-CA) into its built system with system.replaceDependencies, and its Hermes package takes the system''s git and ffmpeg in place of the release''s stale git and prebuilt ffmpeg 9.0.1; both grafts switch off with a warning once nixpkgs ships the fixes.'
tags: [nixploit, cve, ffmpeg, git, hermes-agent, replace-dependencies]
status: stable
generated: { by: claude-code/fable-5.2, at: 2026-12-17T21:30:00-08:00 }
sources:
  - id: ffmpeg-903
    resource: https://github.com/FFmpeg/FFmpeg/tree/n9.0.3
    title: 'FFmpeg n9.0.3 (tagged 2026-11-27)'
  - id: ffmpeg-deband
    resource: https://github.com/FFmpeg/FFmpeg/commit/ce132eb0331f564634204ba2bbd6fffa2a6e67ad
    title: 'FFmpeg release/9.0: avfilter/vf_deband: reject the coupling command for subsampled formats'
  - id: ffmpeg-dynaudnorm
    resource: https://github.com/FFmpeg/FFmpeg/commit/58a0ba5be9863ac9c35b4d1dcde040e7ba4039bd
    title: 'FFmpeg release/9.0: the last of four af_dynaudnorm fixes (09c7df29, e0e0fbd0, f49b4466, 58a0ba5b)'
  - id: nixpkgs-ffmpeg
    resource: https://github.com/NixOS/nixpkgs/blob/master/pkgs/development/libraries/ffmpeg/default.nix
    title: 'nixpkgs ffmpeg versions (9.0.2 on master, 2026-12-17)'
  - id: nixpkgs-git
    resource: https://github.com/NixOS/nixpkgs/blob/master/pkgs/by-name/gi/git/package.nix
    title: 'nixpkgs git package (perlSupport, gitwebPerlLibs, smtpPerlLibs)'
  - id: hermes-pm-lock
    resource: https://github.com/NousResearch/hermes-agent/blob/v1.0.6/pm/lock.json
    title: 'Hermes Agent v1.0.6 pm/lock.json (ffmpeg 9.0.1, a BtbN autobuild)'
---

**Where:** [git-graft](../modules/git-graft.md) and
[Hermes Agent (nebula)](../modules/nebula-hermes-agent.md) on
[nebula](../hosts/nebula.md); found by
[nebula-nixploit](../modules/nebula-nixploit.md). The second graft after
[brotli](brotli-graft.md), on the same
[replace-dependencies](../packages/replace-dependencies.md) rewriter.

**FFmpeg's half is retired** (2026-12-28): nixpkgs ships 9.1, so nebula's
graft (`ffmpeg-graft`), the Macs' override (`ffmpeg-fix`) and
`lib/ffmpeg-fix.nix` are deleted. The git graft stays. Nothing else below is
rewritten; the files are in Git history before that date.

## Context

The scan of generation 304 (2026-12-17) reported 27 critical findings: 17
CVEs in nine packages. Tracing each one up the system's reference graph
showed three causes behind most of them.

- **Hermes's pinned tools.** [hermes-agent](../packages/hermes-agent.md)
  builds against the nixpkgs its release tag locks (2026-10-20 for v1.0.6,
  already the latest release). Its git came from there with curl 8.22.0
  (six criticals) and brotli 1.2.0 (CVE-2026-111497, exploited), which the
  rest of the system left behind in November. Its ffmpeg is the prebuilt
  9.0.1 binary PM's lock pins, and upstream's main pins the same
  build.[^hermes-pm-lock] That one binary carried 212 of the report's 1,048
  findings.
- **FFmpeg 9.0.2.** CVE-2026-135736 (heap write in the deband filter's
  coupling command) and CVE-2026-135743 (heap read/write in dynaudnorm) are
  fixed on the 9.0 branch and released in 9.0.3.[^ffmpeg-deband][^ffmpeg-dynaudnorm][^ffmpeg-903]
  nixpkgs master was still on 9.0.2.[^nixpkgs-ffmpeg] Three builds are in
  the system: `ffmpeg`, and `ffmpeg-headless` in 64 and 32 bits under
  PipeWire. nixploit reports only the first; the headless name matches no
  advisory product.
- **git's Perl extras.** nixpkgs' git wires CGI into gitweb and
  IO-Socket-SSL (with Mozilla-CA) into `git send-email`.[^nixpkgs-git] CGI
  4.59 has four criticals fixed in 5.00, Mozilla-CA 20230821 one fixed in
  20261020, and IO-Socket-SSL 2.083 one with no fixed release. Every closure
  that holds git held all three.

## Decision

**FFmpeg: graft 9.0.3.** `system.replaceDependencies` swaps all outputs of
the three builds. 9.0.3 is the same branch, so the libraries keep their
major.minor versions and the store names keep their length. It is nixpkgs'
own derivation with `version` and `hash` overridden, minus the openapv 1.1
patch, which 9.0.3 already contains.

The 32-bit build skips its test suite, which can't pass in a Nix build on
nebula. Nix gives builds a 64 MiB stack limit, glibc sizes thread stacks
from it, and FFmpeg starts one thread per core: on 24 threads the stacks no
longer fit a 32-bit address space, and the first test command exits 245
with `ff_frame_thread_encoder_init failed`. The binary from that build
passes with an 8 MiB limit or on 8 cores, 9.0.2 fails the same way, and the
64-bit builds run the whole suite.

**git: graft a build without Perl.** `git.override { perlSupport = false; }`
keeps the name `git-2.56.1`, so it swaps under every dependent. It drops
gitweb, `git send-email`, `git instaweb`, the cvs and arch importers,
git-credential-netrc and git-jump, none used here.

**Hermes: the system's git and ffmpeg.** nebula overrides the package's
`git` and `pmPackages.ffmpeg`. A `graft` helper maps a package to its
replacement in `system.replaceDependencies.replacements`, or to itself, so
Hermes gets the fixed builds directly while the grafts are on and the plain
system ones after. The package has to come out of the system's rewrite
untouched: PM records a digest of each tool's tree at build time, and a
rewritten copy doesn't match it. So the ffmpeg is `ffmpeg-headless`. The
first attempt used the fixed `ffmpeg`, which reaches PipeWire through SDL;
PipeWire links the swapped ffmpeg-headless, so the fixed `ffmpeg` was
rewritten too, and Hermes with it. The headless build references nothing a
graft replaces. In the dry-built system the Hermes path equals the
evaluated package and PM's `digest_matches` passes for all five tools. PM's receipt still carries the lock's ffmpeg version and archive
hash, because that identity is what PM compares before it accepts a tool as
installed; the digest it records is of the shipped build. PM checks only
that `bin/ffmpeg` exists.

Both grafts turn themselves off: the replacement list goes empty and a NixOS
warning names the file to delete. FFmpeg's when nixpkgs' `ffmpeg` is 9.0.3
or later; git's when CGI is 5.00 or later, Mozilla-CA 20261020 or later, and
IO-Socket-SSL past 2.099.

Rejected:

- **Re-pinning PM's lock to a newer prebuilt BtbN archive.** It would be a
  fetch, not a compile, but it saves nothing: the system graft compiles
  9.0.3 anyway and Hermes reuses that build. The lock is also read twice,
  by Nix at evaluation and by the Python package at run time, so both would
  need the same edit.
- **A prebuilt FFmpeg for the system libraries.** qtwebengine, mpv and
  PipeWire link nixpkgs' build: its store layout, its dependency paths and
  its patch exporting `av_stream_get_first_dts` for Chromium. BtbN's
  archives are self-contained 64-bit builds without that patch, and there
  is no 32-bit one.
- **An overlay on `ffmpeg` or `git`.** qtwebengine alone is hours of
  compile, and `git` is a build input across nixpkgs.
- **Newer Perl modules.** CGI and Mozilla-CA have fixed releases whose
  names keep their length, but IO-Socket-SSL has none, so send-email had to
  go either way.

### Python modules (2026-12-17)

The same method for Python: [Python Fixes](../modules/python-fixes.md) keeps
one table of fixed module releases and grafts them into prebuilt programs.
Two things differ from the other grafts. The fixed modules are also offered
as a Python set for packages we build (FreeHand), which works on the Macs
too. And a fix can be marked graft-only: urllib3 in the build set rebuilt
38 derivations for FreeHand where 10 do. Replacing the default set with
`pythonPackagesExtensions` was rejected on the same grounds as an overlay on
git: 1,968 derivations on nebula.

### The Macs (2026-12-17)

A graft for nix-darwin was built and then dropped. nix-darwin has no
`system.replaceDependencies`; a module that declares `system.build` a second
time with an `apply` wraps `toplevel` without a fork, and on k the grafted
system built, named itself consistently and passed `codesign -v` on all 25
Mach-O files once the rewriter signed changed files again. An outside review
(GPT-6.3-Astra under FreeHand) found the trick sound and the rollout not
worth it:

- **`nix flake check` on nebula would need a Mac.** Determinate Nix reads
  `darwinConfigurations.<host>.system.system` to learn the platform, and on
  a grafted system that attribute comes from a build.
- **A new ad-hoc signature per Mach-O file is not a signed app.** Bundles
  seal their resources; entitlements and the developer identity are lost.
  Nothing rewritten on k was a bundle, but the mechanism would not notice
  one.
- **There is nothing to spare on a Mac.** The graft rewrote 23 paths on k,
  two of them compiled programs (git-crypt, tig). No desktop stack sits on
  FFmpeg there.

So the Macs get FFmpeg 9.0.3 directly: `ffmpeg-fix`
hands it to the three wrappers that run it (yazi, herdr-md, Hermes's
ffprobe on mini). git stays as nixpkgs ships it: without a graft the
Perl-free build is an overlay that rebuilds 33 derivations, for findings in
gitweb and send-email.

The review also changed nebula: the profile takes the replacement git
directly (dangling links, see [git-graft](../modules/git-graft.md)), each
FFmpeg build is judged by its own version, the IO-Socket-SSL condition no
longer passes for a fix, and the flake check became the real pre-graft
system (the rewrite made a no-op) so that it evaluates on a Mac.

## Consequences

The swap compiles FFmpeg three times and git once, then copies: 38 paths
(0.6 GiB) above `ffmpeg` and git, and 147 (4.2 GiB) above `ffmpeg-headless`,
nearly all of it PipeWire's dependents. Evaluation builds the base system
first (import-from-derivation), as with brotli.

mini's Hermes keeps the release's git, and since 2026-12-17 takes its
ffprobe from the fixed FFmpeg (`ffmpeg-fix`). It still runs the
prebuilt macOS ffmpeg 9.0.1.

nixploit matches FFmpeg by version range, and both advisories say "before
9.1". The rescan after the switch (2026-12-17) still listed both against
9.0.3, so [nebula-nixploit](../modules/nebula-nixploit.md) ignores them for
that version, citing the fix commits. That scan went from 27 critical
findings to 6, and to none once these rules and the cyrus-sasl one apply.

On 2026-12-18 Kris asked whether FFmpeg 9.1 could be forced, FFmpeg 9.0.3
being the scan's largest source of high findings (42). nixpkgs was still
on 9.0.2, with 9.1 only in staging-next. The graft now swaps in 9.1
(upstream kept every soname, and 9.1 exports every symbol 9.0.3 does);
the Macs stay on 9.0.3. Of the 76 distinct FFmpeg CVEs the scan reported,
44 are recorded as fixed before 9.1 and 32 as "through 9.1", with no fixed
release. The two 9.0.3 ignore rules went with the move. 9.1 is a minor
release under programs compiled against 9.0, which the first graft avoided
on purpose; it rests on upstream keeping the sonames and on the symbol
check, and ends when a flake update brings nixpkgs' own 9.1. The scan after
the switch: 487 findings to 399, high 138 to 116, FFmpeg's own 152 to 64
(high 42 to 20).

Later on 2026-12-17 Kris asked for the hermes-agent sub-flake to follow the
root nixpkgs as well, to clear the libraries the rescan still reported
under Hermes's Python environment (sqlite 3.53.3, a second openssl). That
had first been set aside because it also changes the package on mini, where
no build can be checked from nebula, and gives up the derivation upstream
tested. It needed one change: the sub-flake's patchelf patch now applies
only to patchelf 0.19.x ([hermes-agent](../packages/hermes-agent.md)).
The git and ffmpeg overrides stay, because the git graft and PM's prebuilt
ffmpeg are separate from the nixpkgs pin.

A third graft followed, also on 2026-12-17, and was retired on 2026-12-18
when nebula left Determinate Nix
([nebula Runs nixpkgs' Nix](nebula-nixpkgs-nix.md)): it swapped a fixed
sqlite and krb5 into Determinate Nix. Its lesson applies to any graft into
a package from another nixpkgs: the replacement has to be built with that
package's toolchain. Our own sqlite needs glibc 2.44, Determinate Nix ran
on 2.42, and the rewritten nix would not start. The dry build did not show
it; running the binary did.

Not grafted: busybox 1.37.0 and cyrus-sasl 2.1.28. The busybox critical is
a tftpd path traversal, open through 1.38.0, but the only busybox here is
Nix's sandbox shell, built with `ash` alone, so that finding and six others
are ignored in [nebula-nixploit](../modules/nebula-nixploit.md) as not
compiled in. cyrus-sasl's critical is an SRP bypass with no fixed release;
nixpkgs doesn't build the SRP plugin, so it is ignored the same way. (It is
linked by openldap, spice, spice-gtk and gtk-vnc, and nothing on nebula was
configured to use SASL when checked on 2026-12-17.)

[^ffmpeg-903]: FFmpeg n9.0.3 (tagged 2026-11-27)
[^ffmpeg-deband]: FFmpeg release/9.0: avfilter/vf_deband: reject the coupling command for subsampled formats
[^ffmpeg-dynaudnorm]: FFmpeg release/9.0: the last of four af_dynaudnorm fixes (09c7df29, e0e0fbd0, f49b4466, 58a0ba5b)
[^nixpkgs-ffmpeg]: nixpkgs ffmpeg versions (9.0.2 on master, 2026-12-17)
[^nixpkgs-git]: nixpkgs git package (perlSupport, gitwebPerlLibs, smtpPerlLibs)
[^hermes-pm-lock]: Hermes Agent v1.0.6 pm/lock.json (ffmpeg 9.0.1, a BtbN autobuild)
