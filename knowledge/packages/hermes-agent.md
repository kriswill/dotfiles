---
type: Sub-flake
title: hermes-agent
description: 'Sub-flake that builds Nous Research''s Hermes Agent (the hermes CLI and its messaging/cron gateway) from a trimmed, path-rewritten copy of upstream''s nix/ against the v1.1.1 source for Linux and aarch64-darwin, plus single-owner services.hermes-agent modules for NixOS (wrapped CLI, 2750 state, Herdr integration option) and nix-darwin (launchd agent inside a Seatbelt sandbox); enabled on nebula and mini.'
resource: flakes/hermes-agent/
tags: [sub-flake, package, ai-agent]
generated: { by: openai/codex, at: 2026-12-17T09:21:51-08:00 }
sources:
  - id: subflake-readme
    resource: ../../flakes/hermes-agent/README.md
    title: 'flakes/hermes-agent/README.md (layout, outputs, module changes, bumping the tag)'
  - id: upstream-nix-v1-1-1
    resource: https://github.com/NousResearch/hermes-agent/tree/v1.1.1/nix
    title: 'Upstream nix/ at the pinned tag (the files the copy started from)'
  - id: patchelf-674
    resource: https://github.com/NixOS/patchelf/issues/674
    title: 'NixOS/patchelf#674: setting interpreter before rpath results in broken binary'
---

The source is upstream's. The packaging and the module are ours, copied from
upstream's `nix/` at the tag and kept under upstream's file names, so that
`nixfmt < <upstream>/nix/<file> | diff - nix/<file>` shows only our changes.
Each changed file explains itself in a comment marked
`Ours:`.[^subflake-readme] Why vendor rather than consume upstream's flake:
[hermes-agent-vendored-nix](../decisions/hermes-agent-vendored-nix.md).

- **The source is a `flake = false` input**, `hermes-agent-src`, at
  `v1.1.1`. `nix/packages.nix` turns it into `hermesSrc`, a path value at its
  root, and a `lib.makeScope` hands it to every `callPackage`. Upstream's
  `../x` becomes `hermesSrc + "/x"`. It has to be a path: `lib.fileset`
  rejects strings, and copying a path is what reproduces upstream's filtered
  store paths. The original import was drv-identical to upstream with
  `version = "0.0.0"`; runtime repairs for dependency receipts and writable
  skill copies now intentionally diverge. Review those local patches on bumps.
- **Outputs.** `packages.<system>.hermes-agent` (and `default`) is upstream's
  `full` package with `version` set to the tag. Upstream leaves it at
  `0.0.0`, so `hermes --version` printed `v0.0.0`. `nixosModules.default` and
  `darwinModules.default` are the modules; the darwin one confines Hermes
  with Seatbelt
  ([decision](../decisions/hermes-agent-macos-seatbelt-sandbox.md)). The root re-exports the package in `modules/packages.nix` and
  the module as [hermes-agent](../modules/hermes-agent.md).
- **Dropped:** the desktop app (Electron), the dev shell, home-manager, the
  checks suite, the overlay, the sandbox, `node-gyp`, the per-tool `pm-*`
  packages, `pnpm-deps`, and `update-pnpm-lockfile`. Container mode is gone
  from the module.
- **pnpm workspaces (v0.23.4+).** Upstream switched the JS frontends (`tui`,
  `web`, `webapp`) from npm to pnpm 12 with a fixed-output `fetchPnpmDeps`
  store. Linux reads upstream's `nix/pnpm-deps-hash` verbatim (preserving
  `x86_64-linux` drv parity with upstream CI); `aarch64-darwin` pins its own
  deterministic hash in `nix/lib.nix`.
- **A locked module can be replaced by a newer nixpkgs build.**
  `newerPythonPackages` (package argument and module option, ours) maps a
  module's name in `uv.lock` to a nixpkgs build, used only where it is a
  newer release of the same major version than the lock has. The dotfiles
  hand Hermes two fixed modules this way, pyyaml and urllib3; the lock of 1.1.1 caught up
  on the other six ([Python Fixes](../modules/python-fixes.md)). Patching `uv.lock` was
  the alternative: the lock is read during evaluation, so that needs a
  build at evaluation time.
- **Extras are sealed into the venv (v1.0.0+).** `extraPythonPackages` (mini's
  Cognee plugin) join the uv2nix venv as prebuilt members named
  `nixpkgs-extra-<pname>`, and the wrappers no longer append them to
  `PYTHONPATH`. The install stamp's `pythonPath` names the venv's
  site-packages, which PM admits plugins against. A package's
  `passthru.hermesVenv` is the venv that holds the extras only after the
  module's override, so test against the system's package, not the bare
  `services.hermes-agent.package` default.
- **Left core in v1.0.0.** DingTalk (with Feishu/Lark, Weixin, QQ Bot, WeCom,
  Yuanbao) became plugins, so the `dingtalk` group and its alibabacloud
  build overrides are gone; Linux adds `matrix-e2ee`. The bundled
  `optional-mcps` catalog is no longer shipped.
- **The root follows nixpkgs (since 2026-12-17).** The sub-flake's own
  inputs (nixpkgs, pyproject-nix, uv2nix, pyproject-build-systems) stay
  locked to the revs in the tag's `flake.lock`, which is what a standalone
  build uses. The root overrides nixpkgs with its own, so the hosts no
  longer carry the tag's glibc, Python, sqlite and openssl beside theirs
  (117 fewer paths and 391 MiB less on nebula). Up to v0.22.5 a follow was
  impossible: the package autopatchelfs a prebuilt node, and patchelf 0.19.2
  corrupted it.[^patchelf-674] `nix/pm-packages.nix` patches patchelf for
  that, and ours does so only for 0.19.x before 0.19.3: nixpkgs went back to
  0.15.2 and then on to 0.19.3 (2026-12-28), and the patch neither applies to
  those nor is needed. Built and
  exercised on nebula; on macOS only evaluated.
- **TEMPORARY: microsoft-gsl on macOS (2026-12-28).** clang 23, nixpkgs'
  default since 2026-12-26, has new warnings that GSL's test suite treats as
  errors. That stopped onnxruntime, and with it mini's whole system. CI built
  only k and nebula then, so it passed. `nix/microsoft-gsl.nix` adds
  `-Wno-error`, as the open NixOS/nixpkgs#607742 does. It changes the
  sub-flake's own `pkgs`, because Hermes is built from those and an overlay
  in `overlays/` never reaches it. Delete it once nixpkgs has the fix.
- **PM dependency receipts.** The package ships PM-pinned ffmpeg/ripgrep/pnpm
  and registers them with node/npm in an immutable tool store, bound through
  the install stamp's `runtimeDir`. Receipts contain pinned archive identities and
  realized-tree digests after Nix fixups, not fabricated attestations for
  differently built nixpkgs tools. A fresh-home `hermes pm doctor` passes;
  corrupt digests/archive identities or missing trees still fail. The package's
  ffmpeg is 9.0.1; [nebula](../modules/nebula-hermes-agent.md)'s terminal profile
  independently supplies nixpkgs ffmpeg.
- **Writable skills.** The local `writable-skill-copies.patch` fixes initial
  seed, replacement, explicit restore and optional restore from Nix-store
  sources. Copied directories gain owner read/write/search and regular files
  gain owner read/write, retaining executable bits. Symlinks are not followed
  for copying or permission repair. Existing user edits remain protected by
  upstream's hash-based ownership checks. Older profile copies need a one-time
  owner-permission repair; do not chmod the store or symlink targets.
- **Herdr migration.** With the declarative shell hooks present, config merge
  drops only `herdr-agent-state` from `plugins.enabled`, leaving other entries
  and settings untouched.
- **TUI terminal breadcrumbs.** A local TypeScript patch follows committed
  session state (including compaction) and maintains the same tty-keyed
  continuation files as the classic CLI, parsing local `config.yaml` via root's
  `js-yaml` dependency under pnpm's strict `node_modules`. Without it, Herdr's
  gateway hooks could not find a TUI session's live pane and left the spinner
  idle. The [integration decision](../decisions/hermes-herdr-integration-shell-hook.md)
  records routing and remote-launch restrictions; regression tests run during
  the Nix TUI build.
- **Bumping** means reading upstream's `nix/` diff between tags, porting it
  into the copies, re-locking those inputs to the new tag's lock, refreshing
  the `aarch64-darwin` `pnpmDeps` hash when `pnpm-lock.yaml` changes, and
  re-checking parity.[^upstream-nix-v1-1-1]

Enabled on [nebula](../hosts/nebula.md) by
[nebula-hermes-agent](../modules/nebula-hermes-agent.md) and on
[mini](../hosts/mini.md) by
[mini-hermes-agent](../modules/mini-hermes-agent.md). Consumed by the
root flake as a relative-path input. See the
[sub-flake extraction pattern](../patterns/subflake-extraction.md).

## Source

- Flake: [`flakes/hermes-agent/`](../../flakes/hermes-agent/)
- README: [`flakes/hermes-agent/README.md`](../../flakes/hermes-agent/README.md)

[^subflake-readme]: flakes/hermes-agent/README.md
[^upstream-nix-v1-1-1]: Upstream nix/ at the pinned tag
[^patchelf-674]: NixOS/patchelf#674
