---
type: Sub-flake
title: pi
description: 'Sub-flake that builds pi, Earendil''s terminal coding agent (earendil-works/pi), from a copy of upstream''s own nix/package.nix against the source at a pinned release tag (v1.8.0), with a patches hook for local changes, and installs it as a bun-compiled executable with no Node; follows the root nixpkgs and reaches hosts as pkgs.pi, installed on nebula, k and mini.'
resource: flakes/pi/
tags: [sub-flake, package, ai-agent]
generated: { by: claude-code/opus-5-5, at: 2026-12-04T01:10:00+00:00 }
sources:
  - id: subflake-readme
    resource: ../../flakes/pi/README.md
    title: 'flakes/pi/README.md (layout, changes against upstream, customizing, bumping)'
  - id: upstream-nix-v1-8-0
    resource: https://github.com/earendil-works/pi/tree/v1.8.0/nix
    title: 'Upstream nix/ at the pinned tag (the file the copy started from)'
  - id: nixpkgs-pi-coding-agent
    resource: https://github.com/NixOS/nixpkgs/blob/master/pkgs/by-name/pi/pi-coding-agent/package.nix
    title: 'nixpkgs pi-coding-agent (the buildNpmPackage alternative)'
  - id: pi-site
    resource: https://pi.dev/
    title: 'pi.dev'
---

The source is upstream's;[^pi-site] the packaging is upstream's
`nix/package.nix`, copied and run through nixfmt so that
`nixfmt - < <pi-src>/nix/package.nix | diff - nix/package.nix` shows only our
changes, each marked `Ours:`.[^upstream-nix-v1-8-0] Why this base rather than
nixpkgs' `pi-coding-agent`:
[pi-upstream-nix-on-vertex](../decisions/pi-upstream-nix-on-vertex.md).

- **Source input.** `pi-src` is `github:earendil-works/pi/v1.8.0`,
  `flake = false`. The package's version, both npm locks and the model-catalog
  pin are read from it, so a bump is a tag change plus a re-lock, with no deps
  hash: upstream's `importNpmLock` reads `package-lock.json` and the
  coding agent's `install-lock` directly.[^subflake-readme]
- **Two-stage build (upstream's), kept as `pi-node`.** A workspace
  derivation compiles the TypeScript monorepo with the catalog hydrated from
  `pi.dev` by content hash, then packs each internal package; the final
  derivation installs the `install-lock` tree with those tarballs
  substituted, autopatchelfs the native TUI helpers (libxcb) and wraps Node
  22 with `fd`, `ripgrep`, `wl-clipboard` and `xclip` on PATH. Its install
  check loads the native modules, so a missing library fails the build.
- **What hosts install: a bun-compiled executable.** `nix/binary.nix`
  reuses that workspace build and replaces its install phase with
  `bun build --compile`, as upstream's release script does, then puts the
  files the executable reads beside it and wraps it with the same PATH
  tools. Node builds it and is kept out of the result
  ([decision](../decisions/pi-bun-compiled-binary.md)).
- **Ours:** a `patches` argument applied to the workspace build (metadata
  still reads the unpatched source, so patches mustn't touch a
  `package.json` or a lock); the catalog pin read from the source input; and
  `PI_SKIP_VERSION_CHECK=1` as a wrapper default, as nixpkgs
  does,[^nixpkgs-pi-coding-agent] since a store path can't take `pi update`.
  Model-catalog refreshes still run.
- **Wiring.** The root input follows `nixpkgs` and `flake-parts`; the
  sub-flake's own lock is pinned to the root's revisions, so the standalone
  and root builds are the same store path. `modules/packages.nix` re-exports
  it (including `aarch64-linux`), and an inline overlay in
  `modules/overlays.nix` provides `pkgs.pi`, per the
  [sub-flake extraction pattern](../patterns/subflake-extraction.md). nixpkgs'
  own `pkgs.pi-coding-agent` is untouched. [nebula](../hosts/nebula.md)
  installs it through [pi (nebula)](../modules/nebula-pi.md), and a Mac that
  sets `programs.pi.enable` through [pi](../modules/pi.md)
  ([k](../hosts/k.md) and [mini](../hosts/mini.md)).
- **Closure.** About 200 MiB on darwin: the executable is about 100 MiB
  (its own copy of bun), the rest `fd`, `ripgrep` and their libraries.
  `pi-node` was about 500 MiB with Node 22 and the npm tarballs that
  `node_modules/.package-lock.json` names.

## Source

- Flake: [`flakes/pi/`](../../flakes/pi/)
- README: [`flakes/pi/README.md`](../../flakes/pi/README.md)

[^subflake-readme]: flakes/pi/README.md (layout, changes against upstream, customizing, bumping)
[^upstream-nix-v1-8-0]: Upstream nix/ at the pinned tag
[^nixpkgs-pi-coding-agent]: nixpkgs pi-coding-agent
[^pi-site]: pi.dev
