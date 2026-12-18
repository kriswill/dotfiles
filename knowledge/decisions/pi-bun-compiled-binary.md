---
type: Decision
title: Install pi as a Bun-Compiled Executable, Not the npm Bundle on Node
description: 'Hosts install pi as the standalone executable upstream ships in its releases, built with bun build --compile from upstream''s own workspace build (flakes/pi/nix/binary.nix), so no Node is in any system for pi; upstream''s Node packaging stays buildable as pi-node.'
tags: [ai-agent, sub-flake, bun]
status: stable
generated: { by: claude-code/fable-5.2, at: 2026-12-04T16:50:00-08:00 }
sources:
  - id: subflake-readme
    resource: ../../flakes/pi/README.md
    title: 'flakes/pi/README.md (layout, outputs, bumping)'
  - id: upstream-build-binaries
    resource: https://github.com/earendil-works/pi/blob/v1.8.0/scripts/build-binaries.sh
    title: 'Upstream scripts/build-binaries.sh at v1.8.0 (compile flags, entry points, companion files)'
---

**Where:** [pi sub-flake](../packages/pi.md). Follows
[pi-upstream-nix-on-vertex](pi-upstream-nix-on-vertex.md), whose packaging
base (upstream's `nix/package.nix`) still does the build.

## Context

Upstream's `nix/package.nix` installs the npm bundle and wraps Node 22: its
`engines` floor (`>=22.19.0`) and the only version its CI runs. That put a
second Node (about 70 MiB) in every system that installs pi, beside the bun
these machines already have. Kris asked whether a newer Node or bun would do,
chose Node 26, then bun "to reduce the number of runtimes we maintain".

Measured on k with pi 1.8.0 (2026-12-04), `pi --version`, five runs each:

| How pi runs | Startup |
| --- | --- |
| Node 22.23.5, 24.22.3, 26.13.1 on the npm bundle | 0.17 to 0.20 s |
| bun 1.4.4 on the same JavaScript (`dist/bun/cli.js` or the bundle) | 0.5 to 0.6 s |
| bun-compiled executable | 0.2 s |

All of them loaded the native TUI helper, listed models and answered a
prompt. Upstream's documented runtime is Node; it uses bun to compile the
standalone executables of its GitHub releases.[^upstream-build-binaries]
Given the three options (bun running the JavaScript, the compiled executable,
or staying on Node 22), Kris chose the compiled executable.

## Decision

- **`nix/binary.nix`, ours.** It takes upstream's workspace build through
  `passthru.workspacePackages` of `package.nix` and replaces only the install
  phase: `bun build --compile` with upstream's flags and three entry points,
  then the files the executable reads from its own directory (package.json,
  themes, assets, the export template, docs, examples, photon's wasm, the
  native TUI helper for the OS and CPU).[^upstream-build-binaries]
- **One flag of our own since 2026-12-18: `--trim`.** [Bun](../packages/bun.md)
  1.5 made the executable 48 MiB larger, and its experimental `--trim` leaves
  the bun command line out: 82 MiB on k instead of 147 MiB. Kris chose it
  over parity with upstream's flags. It is passed only when bun is 1.5.0 or
  newer, so the sub-flake's standalone build still works on an older nixpkgs
  bun. The cost: the executable can't run as bun under `BUN_BE_BUN=1`.
  Checked on k with the trimmed build: the install check, a prompt that used
  the read, write and bash tools, an image prompt (the resize worker) and a
  turn in the interactive interface.
- **No Node in the result.** `disallowedReferences` names Node, and the
  wrapper appends none to PATH (upstream's did, so pi could find npm).
- **Not stripped or patched.** A compiled executable is bun with the program
  appended: `dontStrip`, `dontPatchELF`, and on Linux `autoPatchelf` runs on
  the native helper's directory only.
- **Upstream's packaging stays as `pi-node`**, the same store path as before
  the change, as the fallback.[^subflake-readme]

## Consequences

k's system lost Node 22 and 105 npm tarballs: 125 store paths and 116 MiB
fewer. The executable is about 100 MiB, most of it its own copy of bun, where
[herdr-md](herdr-md-store-build.md) chose a bundle run by the installed bun
to avoid that copy; here startup time decided it.

`pi install npm:…` needs an npm on the user's PATH, or `npmCommand` in
`settings.json`. A pi bump now also means checking upstream's
`scripts/build-binaries.sh` against `nix/binary.nix`. Running under bun is a
path upstream tests only for its release executables, so a release that
breaks here can go back to `pi-node` in the overlay.

Verified on k (aarch64-darwin): the install check, `pi --list-models`,
prompts with and without tools through Vertex, and the interactive interface
in a pty. The Linux path was built and run for aarch64-linux in a
`nixos/nix` container on k's podman VM: the helper's `libxcb` resolved,
`pi --version` answered and the closure held no Node. x86_64-linux,
nebula's platform, had not been built when this was written.

[^subflake-readme]: flakes/pi/README.md
[^upstream-build-binaries]: Upstream scripts/build-binaries.sh at v1.8.0
