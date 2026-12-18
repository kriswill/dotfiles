---
type: Overlay
title: Bun
description: 'Switched off 2026-12-13 (nixpkgs caught up), kept for reuse: overlay moving bun, the JavaScript runtime the hosts install and run their own TypeScript tools on, from the locked nixpkgs'' 1.4.4 to 1.4.5 with the hashes of the open nixpkgs bump; a no-op once nixpkgs has that version.'
resource: overlays/bun.nix
tags: [overlay, temporary, bun]
generated: { by: claude-code/fable-5.2, at: 2026-12-05T11:12:00-08:00 }
sources:
  - id: nixpkgs-pr
    resource: https://github.com/NixOS/nixpkgs/pull/592725
    title: 'NixOS/nixpkgs#592725: bun 1.4.4 -> 1.4.5 (open on 2026-12-05)'
  - id: bun-release
    resource: https://github.com/oven-sh/bun/releases/tag/bun-v1.4.5
    title: 'bun v1.4.5 release assets'
---

Kris asked for bun 1.4.5 on 2026-12-05, before the nixpkgs bump had
merged.[^nixpkgs-pr] nixpkgs' bun is the upstream release binary repackaged,
so the overlay only overrides `version` and `src`: the URL is the old one
with the version replaced (which keeps each platform's asset name, such as
`linux-x64-baseline`), and the hashes are the pull request's.

- **Hashes checked, not trusted.** All three (`aarch64-darwin`,
  `aarch64-linux`, `x86_64-linux`) were compared with
  `nix store prefetch-file` against the official release
  assets,[^bun-release] and the darwin build ran (`bun --version`, a script,
  an ad-hoc signature).
- **What it reaches.** Everything the hosts build from their own `pkgs`: the
  `bun` on PATH ([user-packages](../modules/user-packages.md) on the Macs,
  `modules/nixos/node-runtime.nix` on nebula), [ai-usage](ai-usage.md),
  `system-update-report` and mini's Cognee capacity page. herdr-md and
  hermes-agent's CLI and Herdr hook are in this group too: their modules
  build them from the host's `pkgs`, not the sub-flake's.
- **pi and ccglass are handed it.** The sub-flakes build with nixpkgs' own
  package set, which this overlay can't reach. Kris asked for
  [pi](pi.md) and ccglass to follow anyway, so their entries in
  [`modules/overlays.nix`](../../modules/overlays.nix) call
  `.override { inherit (final) bun; }`: the hosts' copies are compiled with
  1.4.5, while each sub-flake's standalone build (and the root's
  `packages.<system>.pi` re-export) still uses nixpkgs' bun. Upstream pi
  pins 1.4.4 for its own releases. Checked on k: both executables report
  bun 1.4.5 under `BUN_BE_BUN=1`, and pi's install check, a tool-using
  prompt and the interactive interface pass.
- **One bun per host at run time.** Read from each host's derivation graph
  on 2026-12-05: k, mini and nebula build everything that runs on bun
  against 1.4.5 and nothing against 1.4.4. The only other bun was 1.4.2, from
  the hermes-agent flake's own nixpkgs pin (gone on 2026-12-17, when the
  root made that flake follow its nixpkgs; nebula's Hermes now builds
  against 1.4.5), used by `hermes-tui` for one
  test while it builds (mini and nebula). It is left alone: it never
  reaches a system, and changing it would break that package's parity with
  upstream's build.
- **Self-retiring, and it says so.** It applies only while `prev.bun` is
  older than 1.4.5. After a lock update that brings 1.4.5 or newer it
  changes nothing, and every evaluation that uses bun prints
  `evaluation warning: overlays/bun.nix is no longer needed: nixpkgs has bun
  <version> …`, which shows in `nrb` and `nrs` output (Kris asked for the
  warning). Checked by applying the overlay to a package set whose bun was
  faked to 1.4.5 and to 1.5.0.

**Switched off on 2026-12-13.** The locked nixpkgs reached bun 1.4.5 and the
warning fired, so the overlay's line in
[`modules/overlays.nix`](../../modules/overlays.nix) is commented out. Kris
chose to keep the file rather than delete it, so bun can be moved ahead of
nixpkgs again: set `version` and `hashes` in the file, check each hash
against the release asset, uncomment the line. The two `.override` calls
stay; without the overlay they pass nixpkgs' own bun. Everything above
describes the overlay while it was applied.

## Source

- Overlay: [`overlays/bun.nix`](../../overlays/bun.nix)

[^nixpkgs-pr]: NixOS/nixpkgs#592725
[^bun-release]: bun v1.4.5 release assets
