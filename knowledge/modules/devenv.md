---
type: Dual Module
title: Devenv
description: 'devenv.sh''s Nix developer-environment CLI on both OSes; cd auto-activation comes from devenv 2.1''s native zsh hook in the stowed integrations.zsh, not direnv.'
resource: modules/darwin/devenv.nix
tags: [darwin-module, nixos-module]
generated: { by: openai/codex, at: 2026-12-17T09:59:04-08:00 }
sources:
  - id: devenv-sh-getting-started
    resource: https://devenv.sh/getting-started/
    title: devenv.sh getting started
  - id: devenv-2-1-announcement-native-zsh-fish-nushell
    resource: https://devenv.sh/blog/2026/05/07/devenv-21-nix-with-zsh-fish-and-nushell-via-libghostty/
    title: devenv 2.1 announcement — native zsh/fish/nushell shells + `devenv hook`
  - id: nixpkgs-devenv-package
    resource: https://mynixos.com/nixpkgs/package/devenv
    title: nixpkgs `devenv` package
---

The module itself only installs `pkgs.devenv` — all integration lives in the
stow tree: `home/zsh/.config/zsh/integrations.zsh` runs a guarded
`eval "$(devenv hook zsh)"` right after the [direnv](direnv.md) hook (same
`command -v` guard idiom). The hook registers a `precmd` function; entering a
project trusted via `devenv allow` **spawns a nested `devenv shell`** (the
libghostty-backed VT introduced in devenv 2.1) rather than diff-exporting env
into the outer shell, and cd-ing outside `DEVENV_ROOT` exits that subshell,
handing the target directory back to the parent via
`.devenv/exit-dir`. No `.envrc` is involved (since 2.2, `devenv init` no
longer generates one by default — `--include-envrc` restores it; verified
against 2.2.0); the environment re-evaluates in the background on file
changes and applies at the next prompt.

Deliberately NOT wired through direnv — see the
[decision record](../decisions/devenv-native-hook-over-direnv.md): devenv's
direnvrc redefines nix-direnv helper functions with different bodies, so it
cannot share `~/.config/direnv/lib` with `nix-direnv.sh`. The two hooks
coexist: direnv keeps owning `use flake` projects, devenv only claims
directories explicitly allowed.

Gotcha: activation is prompt-driven (precmd), so non-interactive shells never
auto-activate — agents and scripts use `devenv shell -- <cmd>` explicitly.

## Package source

The [overlay](../../modules/overlays.nix) installs the `kriswill/devenv`
fork. The [Cachix override](../decisions/devenv-cachix.md) keeps its CLI
compatible with the host’s Haskell dependencies across flake updates.

On macOS the overlay adds a flag to the zig 0.16 that builds devenv's
libghostty-vt (TEMPORARY, 2026-12-28): clang 23, nixpkgs' default since
2026-12-26, rejects zig's generated C. nixpkgs merged the same flag two days
after our pin (NixOS/nixpkgs#608337), and the overlay skips its own once the pin
has it. devenv imports nixpkgs itself, so our other overlays do not reach its
packages. This one goes in through the `rust-overlay` input, whose overlay
devenv applies.

## Per-project use

First consumer: [kriswill/flake-explorer](https://github.com/kriswill/flake-explorer)
(its PRs #129/#131), which sets the pairing convention for projects that
already have a flake: `devenv.nix` twins the flake's `devShells.default`,
and `devenv.lock` is *derived* — a bun sync script pins `devenv.yaml`'s
shared inputs to the revs `flake.lock` locks, CI gates lock parity plus a
`devenv test` enterTest contract, and a weekly workflow bumps both locks in
one PR opened with a repo-scoped GitHub App token. Full rationale:
[decision record](../decisions/devenv-lock-derived-from-flake-lock.md).

## Twin differences

None — both classes are the same one-line package install; see the
[cross-OS module twins pattern](../patterns/cross-os-module-twins.md).

Mounted ungated on every host of both classes
(see the [host-mounted modules pattern](../patterns/host-mounted-modules.md));
auto-discovered via the [Dendritic module layout](../patterns/dendritic-modules.md).

## Source

- darwin module: [`modules/darwin/devenv.nix`](../../modules/darwin/devenv.nix)
- NixOS module: [`modules/nixos/devenv.nix`](../../modules/nixos/devenv.nix)
- Shell hook: [`home/zsh/.config/zsh/integrations.zsh`](../../home/zsh/.config/zsh/integrations.zsh) — see the [stow tree pattern](../patterns/stow-tree.md)
