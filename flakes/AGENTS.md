# Agent Guidelines — flakes/

Self-contained sub-flakes consumed by the root flake via relative-path inputs
(`inputs.<name>.url = "./flakes/<name>";` + `follows` to dedupe
nixpkgs/flake-parts). This level is for a package that outgrows a plain
`pkgs/` derivation — forked/patched source, standalone-buildable, or destined
for its own repo (extraction = swapping the input URL to
`github:owner/<name>`). Full walkthrough: "Adding a Custom Package as a
Sub-flake" in `modules/AGENTS.md`.

Local conventions:

- Each `flakes/<name>/` uses flake-parts, exposes `packages.<system>.<name>`
  (+ `default`), owns its `flake.lock`, and carries a `README.md` explaining
  what it repackages and how (see `ccglass/`, `apple-container/`). A build
  helper rather than a package exposes what its consumers apply instead, plus
  `checks`: `replace-dependencies/` has `overlays.default` and
  `nixosModules.default`, consumed directly by its host module, and `ftlc/`
  has its stdenv and builders in `legacyPackages` and `overlays.default`
  (functions aren't packages). Auxiliary
  files live beside it (fork patches, apple-container's `darwin-module.nix`,
  nixploit's `nixos-module.nix` and report scripts, fastfetch's `module.nix`:
  one file for both OSes, which wraps the host's own `pkgs.fastfetch` and
  leaves installing to the root's module twins).
- **Vendored upstream packaging:** `hermes-agent/` builds an upstream
  project from a trimmed copy of its own `nix/`, under upstream's file names,
  against the source as a `flake = false` input (a `hermesSrc` path handed to
  every `callPackage` by a scope). Keep each change marked `Ours:` and check
  drv parity against upstream on bumps (its README). It exports a module per
  OS (`nixosModules.default`, `darwinModules.default`); the darwin one runs
  Hermes inside a Seatbelt sandbox (`nix/darwinSandbox.nix`).
- **`git add` everything** — untracked sub-flake files are invisible to nix.
- **Wiring happens in modules/**: re-export the package in
  `modules/packages.nix`; if hosts need it on `pkgs`, add an INLINE overlay
  in `modules/overlays.nix` (which receives `inputs`) — not a file in
  `overlays/` (see `overlays/AGENTS.md`).
- **Simpler package?** A plain derivation in `pkgs/` is the default level
  (see `pkgs/AGENTS.md`).
- **Catalog:** each sub-flake has a doc in `knowledge/packages/` — run
  `okf scaffold` + `okf index` after adding one (knowledge-bundle procedure).
