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
| `pkgs.pythonFixes.warnings` | one line per fix nixpkgs has caught up with, naming the entry to delete | both classes, on every evaluation |

## Fixes in force (2026-12-17)

| Fix | From → to | For |
|---|---|---|
| urllib3 (graft only) | 2.7.0 → 2.8.0 | CVE-2026-97689, -97687, -97688 |
| httpx2, httpcore2 | 2.13.1 → 2.18.1 | CVE-2026-142230, -142020, -140868, -132651 |
| pydantic, pydantic-core | 2.13.4 → 2.14.4, 2.46.4 → 2.50.5 | CVE-2026-133424, -133426, -133428, -133429 |
| opentelemetry-api | 1.43.0 → 1.46.2 | CVE-2026-114603, -126360 |
| truststore | same version | nixpkgs lists five test tools as its runtime dependencies |

- **Why not replace the default set.** `pythonPackagesExtensions` would fix
  every consumer, but rebuilds each package that depends on a fixed module:
  34 derivations on nebula for the four leaf fixes, 1,968 with urllib3
  (sphinx and requests sit on it). The graft builds the seven fixed modules.
- **`graftOnly`.** urllib3 is left out of `packages`. With it in the build
  set FreeHand rebuilt 38 derivations where 10 do, and the system held a
  second anyio. A package of ours that uses urllib3 at runtime gets the fix
  from the system graft on NixOS, and has none on a Mac.
- **Reach: nixpkgs' default Python set, nothing else.** A program that
  brings its own locked modules is not touched. Hermes does (uv2nix): on
  2026-12-17 its environment held httpx2 and httpcore2 2.15.1, pydantic
  2.14.1 with pydantic-core 2.50.1 and opentelemetry-api 1.45.2, all below
  the pins here. They move with a Hermes release, not with this table.
- **One build of each module.** A graft takes its module from `packages`
  (or, for a graft-only fix, from a set with that fix alone), so a grafted
  program and FreeHand hold the same store path. No module of nixpkgs' set
  appears twice in the system; Hermes's own copies sit beside them.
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
- **Retirement.** A fix applies while any of its modules is older than the
  release that fixed it (`fixedIn`, which can be below the pin:
  opentelemetry-api is fixed in 1.45.2 and pinned at 1.46.2). A
  pre-release of the fixed version counts as older, as Python orders it.
  After that the warning reads "nixpkgs now ships urllib3 2.8.0, so the pin at 2.8.0 is
  off … Delete the `urllib3` entry from `fixes` in lib/python-fixes.nix".
  Remove its row above too. With no fix left the modules are inert; keep
  them for the next one.
- **Tests.** The fixed modules run their suites in the build (httpcore2
  307, httpx2 1,865, pydantic 16,718, urllib3's own). httpx2 2.18.1 reads
  `SSL_CERT_FILE`, which a Nix build points at a missing file, so its tests
  run with the variable unset.
- **Checked on nebula 2026-12-17** (dry build): no old copy of the six
  modules left, Gajim and virt-manager start, HTTPS requests through
  urllib3, requests and httpx2 work in Gajim's environment, Hermes is not
  rewritten. On k the Mac FreeHand builds and reaches the API through the
  system keychain.
- **Expected noise.** `replaceDependencies` warns that the system "does not
  depend on" the old opentelemetry-api and pydantic-core: FreeHand, their
  only holder, is already built on the fixed set.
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
