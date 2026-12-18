---
type: Overlay
title: Bun
description: 'Overlay moving bun, the JavaScript runtime the hosts install and run their own TypeScript tools on, ahead of the locked nixpkgs: 1.4.5 to 1.5.0 since 2026-12-18 (1.4.4 to 1.4.5 before that), with hashes checked against the release assets; a no-op once nixpkgs has that version.'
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
  - id: bun-1-5-post
    resource: https://bun.com/blog/bun-v1.5
    title: 'Bun v1.5 release post, with its "Upgrading to 1.5" list of breaking changes'
  - id: bun-1-5-release
    resource: https://github.com/oven-sh/bun/releases/tag/bun-v1.5.0
    title: 'bun v1.5.0 release assets and SHASUMS256.txt'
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
- **x86_64-linux is the baseline zip.** The 1.5.0 pin first carried the
  hash of `bun-linux-x64.zip`, and nebula's `nrs` failed on a hash mismatch
  (2026-12-18): nixpkgs fetches `bun-linux-x64-baseline.zip`. Evaluating a
  host never downloads the zip, so only a build on that platform, or a
  prefetch of the URL the derivation names, checks its hash.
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
describes the overlay while it was applied for 1.4.5.

**Applied again on 2026-12-18, for bun 1.5.0.** Kris asked for 1.5.0 the day
it came out;[^bun-1-5-post] the locked nixpkgs has 1.4.5 and no bump was open
yet. `version` and `hashes` are set and the line in
[`modules/overlays.nix`](../../modules/overlays.nix) is back. Nothing else in
the overlay changed, so what it reaches and how it retires are as above.

- **Hashes.** Computed here from the three release zips; each equals its
  line in the release's `SHASUMS256.txt`.[^bun-1-5-release] No nixpkgs pull
  request was involved this time.
- **1.5 is a breaking release, and one thing here broke.** A top-level
  `await` that can never settle now prints a warning and exits with code 13
  instead of hanging. Three fixtures in [ai-usage](ai-usage.md)'s tests
  played a stalled client with `await new Promise(() => {})`, and one test
  then read the warning as the client's reply. They now hang on
  `setInterval`, which passes on 1.4.5 and 1.5.0 alike. No other code in the
  repo waits that way.
- **Checked against the rest of the upgrade list.** The repo's four other
  `bun:test` files that can run from the checkout pass on 1.5.0 unchanged
  (awaited `.rejects`, no hoisted mocks, no `vitest` imports). Its three
  `Bun.serve` calls listen on unix sockets and never used development mode.
  Nothing sets `BUN_JSC_useSharedArrayBuffer` or relies on `PASSWORD`.
  The Cognee dashboard's tests run on jest under Node, not on bun.
- **Compiled executables grew, then shrank.** bun itself is 48 MiB larger,
  and so were [pi](pi.md) and ccglass, which the release post says to
  expect. Both are now compiled with its experimental `--trim`, which with
  `bun build --compile` leaves the bun command line out (the new
  `bun compile` would also drop unused APIs; not used here). On k: pi
  147 → 82 MiB, ccglass 134 → 70 MiB, both smaller than on 1.4.5. A trimmed
  executable can't run as bun under `BUN_BE_BUN=1`, so the check this
  entry describes for 1.4.5 no longer applies. The flag is passed only when
  bun is 1.5.0 or newer; the standalone sub-flake builds, on nixpkgs' 1.4.5,
  build without it. Checked with the trimmed builds: real pi turns
  ([decision](../decisions/pi-bun-compiled-binary.md)), and for ccglass a
  Claude Code prompt through the proxy with both requests captured, the
  dashboard's pages, and its MCP server.

## Source

- Overlay: [`overlays/bun.nix`](../../overlays/bun.nix)

[^nixpkgs-pr]: NixOS/nixpkgs#592725
[^bun-release]: bun v1.4.5 release assets
[^bun-1-5-post]: Bun v1.5 release post
[^bun-1-5-release]: bun v1.5.0 release assets
