---
type: Runtime
title: Nix Runtime
description: 'The executable half of Nix — evaluator, immutable /nix/store, and privileged nix-daemon realising derivations; the Macs run Determinate Nix and nebula nixpkgs'' own Nix, both with the ≥2.26 relative-path locking the sub-flakes depend on.'
tags: [nix, runtime, determinate]
generated: { by: okflight/0.4.0, at: 2026-08-02T17:10:00-07:00 }
sources:
  - id: nix-reference-manual-the-nix-store
    resource: https://nix.dev/manual/nix/stable/store/
    title: Nix Reference Manual — the Nix store
  - id: determinate-systems-documentation
    resource: https://docs.determinate.systems/
    title: Determinate Systems documentation
---

Nix is two things wearing one name. The [language](../languages/nix.md) is
the pure, lazy DSL; this is the machinery that executes it: an evaluator
that reduces expressions to derivations, an immutable content-addressed
`/nix/store`, and a privileged `nix-daemon` that client commands talk to
over a socket to realise those derivations — sandboxed builds, binary-cache
substitution, garbage collection. Every `nix`, `darwin-rebuild`,
`nixos-rebuild`, and direnv invocation in this repo is a client of that
daemon.

## How this repo uses it

- **Implementation: Determinate Nix on the Macs, nixpkgs' Nix on nebula.**
  On the Macs it is installer-managed and nix-darwin keeps its hands off
  (`nix.enable = mkForce false` in [core](../modules/core.md));
  `determinate-nixd` owns `/etc/nix/nix.conf` and includes the generated
  settings via `nix.custom.conf` ([determinate](../modules/determinate.md)).
  nebula ran Determinate Nix until 2026-12-18 and now sets
  `nix.package = pkgs.nix`, which outbids snowglobe-factory's Lix
  `setDefault` ([nix-daemon](../modules/nix-daemon.md),
  [nebula Runs nixpkgs' Nix](../decisions/nebula-nixpkgs-nix.md)).
- **Why not Lix:** the `./flakes/*` relative-path sub-flake inputs need
  Nix ≥ 2.26's parent-relative locking, which Lix froze out
  ([Replace Lix With Determinate Nix](../decisions/lix-to-determinate.md)).
  Both implementations in use read the same `flake.lock` and evaluate this
  flake to the same derivations. Lazy trees (Determinate only) stop every
  eval copying the whole repo into the store; nebula copies it.
- **Registry and caches:** nebula pins the flake registry's `nixpkgs` to
  this flake's own input. The Macs substitute from FlakeHub Cache, which CI
  fills, and from each other; nebula from cache.nixos.org and
  hyprland.cachix.org only.
- **One daemon per machine is a contract.** Tools that shell out to `nix`
  must use the host's runtime rather than bundle their own — a
  shell-provided nix would disagree with the daemon about store paths and
  registry pins. Dev environments honour it by omission: nix is deliberately
  absent from project devShells and [devenv](../modules/devenv.md)
  environments (the flake-explorer convention — see
  [the devenv lock decision](../decisions/devenv-lock-derived-from-flake-lock.md)),
  and [direnv](../modules/direnv.md)'s cached shells are snapshots of what
  this daemon last built.
