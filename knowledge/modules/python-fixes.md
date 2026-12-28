---
type: Dual Module
title: Python Fixes
description: 'Fixed releases of Python modules that nixpkgs still ships with known vulnerabilities: one table in lib/python-fixes.nix, swapped into prebuilt programs on NixOS as spot grafts, and offered to our own packages as a Python set to build on. Each fix switches off and names itself for deletion when nixpkgs catches up.'
resource: modules/darwin/python-fixes.nix
tags: [darwin-module, nixos-module, cve, python, replace-dependencies]
generated: { by: okflight/0.6.3, at: 2026-12-18T06:57:38+00:00 }
---

One table of fixes, [`lib/python-fixes.nix`](../../lib/python-fixes.nix),
put on `pkgs.pythonFixes` by the [overlay](../packages/python-fixes.md) and
used two ways. The grafting method and its limits are in
[the ffmpeg and git grafts decision](../decisions/ffmpeg-git-grafts.md).

| Use | What it does | Where |
|---|---|---|
| `pkgs.pythonFixes.packages` | nixpkgs' Python set with the fixes applied; a package we build takes it in place of `python3Packages` | every host: [FreeHand](../packages/freehand.md) |
| `pkgs.pythonFixes.replacements` | the same modules as `system.replaceDependencies` pairs, swapped into prebuilt programs without a rebuild | NixOS: Gajim, virt-manager |
| `pkgs.pythonFixes.modules` | nixpkgs' set with every fixed module as the grafted system holds it, graft-only fixes included; for picking single modules, not for building on | every host: Hermes's environment |
| `pkgs.pythonFixes.warnings` | one line per fix nixpkgs has caught up with, naming the entry to delete | both classes, on every evaluation |

## Fixes in force (2026-12-27)

| Fix | From → to | For |
|---|---|---|
| urllib3 (graft only) | 2.7.0 → 2.8.1 | CVE-2026-97689, -97687, -97688, -141412 to -141415 |
| pydantic, pydantic-core | 2.13.4 → 2.14.4, 2.46.4 → 2.50.5 | CVE-2026-133424, -133426, -133428, -133429 |
| opentelemetry-api | 1.43.0 → 1.46.2 | CVE-2026-114603, -126360 |
| filelock (graft only) | 4.2.4 → 4.7.0 | 31 advisories, CVE-2026-144334 to -144395 |
| multidict (graft only) | 6.7.1 → 6.9.1 | CVE-2026-104874 |
| pyyaml (graft only) | 6.0.4 → 6.0.5 | CVE-2026-142207 |
| markdown (graft only) | 3.11.3 → 3.11.5 | CVE-2019-25781 |
| grpcio (graft only) | 1.85.1 → 1.85.5 | CVE-2026-149818 (critical) |
| truststore, and httpx2 and httpcore2 with it | same versions | nixpkgs lists five test tools as truststore's runtime dependencies |

- **Why not replace the default set.** `pythonPackagesExtensions` would fix
  every consumer, but rebuilds each package that depends on a fixed module:
  34 derivations on nebula for the four leaf fixes, 1,968 with urllib3
  (sphinx and requests sit on it). The graft builds the seven fixed modules.
- **`graftOnly`.** urllib3 is left out of `packages`. With it in the build
  set FreeHand rebuilt 38 derivations where 10 do, and the system held a
  second anyio. A package of ours that uses urllib3 at runtime gets the fix
  from the system graft on NixOS, and has none on a Mac.
- **Reach: nixpkgs' default Python set.** A program that brings its own
  locked modules is touched by neither use. Hermes does (uv2nix): its lock
  had httpx2 and httpcore2 2.15.1 and pydantic 2.14.1 with pydantic-core
  2.50.1 on 2026-12-17.
- **Hermes gets them through its derivation.** `lib/hermes-python-fixes.nix`
  (imported by both class modules) sets
  `services.hermes-agent.newerPythonPackages`, an option of our
  [Hermes Agent](../packages/hermes-agent.md) packaging: a nixpkgs build
  takes a locked module's place only where it is a newer release of the
  same major version. Offered from `modules`: pyyaml, and since
  2026-12-27 urllib3 (Hermes 1.1.1 locks 2.8.0, which lacks the four fixes of
  2.8.1, and accepts any 2.x from 2.8.0). Until Hermes 1.1.1
  (2026-12-24) also httpx2, httpcore2, pydantic, pydantic-core, filelock and
  markdown, which its lock now has fixed. Not multidict (its lock has
  6.9.1). Not opentelemetry-api: Hermes's lock has 1.46.1, which has the fix, and
  its OpenTelemetry SDK requires exactly that version. A text patch to
  `uv.lock` was the other way; the lock is read during evaluation, so a
  patched copy would mean a build at evaluation time. When a Hermes release
  catches up, a warning names the module to take out of the offer.
- **markdown's advisory names the wrong release.** CVE-2019-25781 says
  "3.0 through 3.11.2", and nixpkgs' 3.11.3 reads as fixed. It is not:
  8,000 unmatched `[` take 5.9 s on 3.11.3 (5.4 s on 3.11.2) and 0.01 s on
  3.11.4, which has the fix (#798). Measured 2026-12-18.
- **Graft-only is the default for anything build tools use.** filelock
  (virtualenv, tox), multidict (aiohttp, yarl), pyyaml and markdown are all
  left out of `packages`, so FreeHand's derivation is unchanged by them.
  nebula's system holds no nixpkgs filelock today: that graft is idle and
  the entry is there for Hermes.
- **grpcio follows its release line.** The advisory fixes each line
  separately (1.84.5, 1.85.5, 1.86.1), and 1.86.0, where nixpkgs goes next,
  is affected. The entry's `needed` stays true for 1.86.0 and its override
  then takes 1.86.1; a plain "older than 1.85.5" would have called 1.86.0
  fixed. The 1.86 half is unbuilt. On nebula only opensnitch-ui holds
  grpcio, and it starts the threaded `grpc.server`, not the `grpc.aio`
  server the flaw is in.
- **`alsoOutputs`.** A pair replaces the default output. grpcio's `dev`
  output (one file listing propagated inputs, held by grpcio-tools) stayed
  in the system as a path named `grpcio-1.85.1-dev`, so the entry names it
  and it is grafted too.
- **One build of each module.** A graft takes its module from `packages`
  (or, for a graft-only fix, from a set with that fix alone), so a grafted
  program and FreeHand hold the same store path. No module of nixpkgs' set
  appears twice in the system, and Hermes's environment is filled from the
  same builds.
- **A graft is not a rebuild.** Gajim and virt-manager are not retested
  against the new modules, so keep to releases their dependents accept. A
  graft also needs the fixed store name to be as long as the old one.
- **An entry is grafted whole or not at all.** pydantic needs exactly its
  pydantic-core, httpx2 its httpcore2. If one module of an entry can't be
  grafted (a name of another length after a nixpkgs bump), none of the
  entry is, and a warning says so and says whether `packages` still has the
  fix (not for a graft-only entry).
- **truststore.** Emptying its dependency list takes 24 paths out of
  FreeHand's closure (77 to 53). Grafted programs keep those paths, since
  their own files name them. Still unfixed on nixpkgs' `staging-next`.
  Those tools also brought cacert into the builds of httpx2 and httpcore2,
  and with it a readable `SSL_CERT_FILE`. The entry therefore overrides these
  two as well, only to unset the variable for their tests.
- **Retirement.** A fix applies while any of its modules is older than the
  release that fixed it (`fixedIn`, which can be below the pin:
  opentelemetry-api is fixed in 1.45.2 and pinned at 1.46.2). A
  pre-release of the fixed version counts as older, as Python orders it.
  After that the warning reads "nixpkgs now ships urllib3 2.8.1, so the pin at 2.8.1 is
  off … Delete the `urllib3` entry from `fixes` in lib/python-fixes.nix".
  Remove its row above too. With no fix left the modules are inert; keep
  them for the next one.
- **Tests.** The fixed modules run their suites in the build (httpcore2
  307, httpx2 1,865, pydantic 16,718). httpx2 since 2.18.1 reads
  `SSL_CERT_FILE`, which a Nix build points at a missing file, so its tests
  run with the variable unset. That stood in the httpx2 entry until nixpkgs
  shipped 2.18.1 and the entry retired (2026-12-28); then 104 of httpcore2's
  tests failed and took FreeHand with them. nixpkgs' own build passes, on the
  cacert that truststore's extra dependencies bring.
- **urllib3's suite does not run in the build**: nixpkgs turns it off. With
  `doCheck = true` on k, 2.8.1 passes 2,680 tests and fails 48, all TLS tests
  against the local test server; 46 of them fail on 2.8.0 too. The other two
  are new in 2.8.1 and stop at the same handshake. Upstream tests against its
  own hypercorn fork, nixpkgs has the stock one, which is the likely cause.
- **filelock can't be built on a Mac.** 33 of 4.7.0's tests of stale-lock
  recovery fail on macOS, and 22 of the same tests in 4.3.3. No Mac uses the
  module. On aarch64 Linux all 3,737 tests pass.
- **Checked 2026-12-27** in an aarch64 Linux container on k: urllib3 2.8.1,
  httpx2 and httpcore2 2.18.3, filelock 4.7.0 and markdown 3.11.5 build.
  nebula evaluates with every graft in force; it has not been built.
- **Checked on nebula 2026-12-18** (dry build, grpcio): no path named
  grpcio-1.85.1 left; in opensnitch-ui's environment its generated stubs
  load (they ask for 1.85.1 or newer) and a `Ping` round trip over a unix
  socket works on a threaded server; `opensnitch-ui --help` runs.
- **Checked on nebula 2026-12-18** (dry build): no multidict 6.7.1,
  pyyaml 6.0.4 or markdown 3.11.3 left; aiohttp makes an HTTPS request on
  the grafted multidict in Gajim's environment; yamllint runs on pyyaml
  6.0.5; the test suites pass (filelock 3,500, multidict 2,076, pyyaml
  2,647, markdown 1,230); in Hermes's interpreter each replaced module
  works and `hermes doctor` reads as before.
- **Checked on nebula 2026-12-17** (dry build): no old copy of the six
  modules left, Gajim and virt-manager start, HTTPS requests through
  urllib3, requests and httpx2 work in Gajim's environment, Hermes is not
  rewritten. On k the Mac FreeHand builds and reaches the API through the
  system keychain.
- **Expected noise.** `replaceDependencies` warns that the system "does not
  depend on" the old opentelemetry-api, pydantic and pydantic-core (FreeHand, their
  only holder, is already built on the fixed set) and on the old filelock
  (nothing in the system holds nixpkgs' copy).
- **Macs.** nix-darwin has no `system.replaceDependencies`, so the darwin
  twin only prints the warnings. Only FreeHand holds these modules there.
- **Reviewed 2026-12-17** by an outside model (GPT-6.3-Astra under
  FreeHand). From it: whole-entry grafts, `fixedIn`, the pre-release rule,
  truststore losing only its five test tools, pydantic dropping only the
  one patch its release contains, and the reach statement above.

## Source

- Table: [`lib/python-fixes.nix`](../../lib/python-fixes.nix)
- NixOS module (graft and warnings): [`modules/nixos/python-fixes.nix`](../../modules/nixos/python-fixes.nix)
- darwin module (warnings): [`modules/darwin/python-fixes.nix`](../../modules/darwin/python-fixes.nix)
- FreeHand wiring: [`modules/nixos/freehand.nix`](../../modules/nixos/freehand.nix), [`modules/darwin/freehand.nix`](../../modules/darwin/freehand.nix)
