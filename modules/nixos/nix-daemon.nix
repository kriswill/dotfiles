# nebula runs nixpkgs' own Nix and its nix-daemon, not Determinate Nix
# (2026-12-18; knowledge/decisions/nebula-nixpkgs-nix.md). The Macs stay on
# Determinate: ../darwin/determinate.nix.
#
# snowglobe-factory defaults nix.package to Lix at priority 1337
# (setDefault), so this plain assignment wins. Lix can't be used: it has no
# Nix >= 2.26 relative-path input locking (lix#641), and the ./flakes/*
# sub-flake inputs then rewrite flake.lock on every rebuild.
#
# pkgs.nix is nixpkgs' default release, from cache.nixos.org and linked
# against the system's own libraries, so the library fixes here reach it
# too. It reads the same flake.lock as the Macs' Determinate Nix and
# evaluates this flake to the same derivations.
#
# What nebula gave up with Determinate: FlakeHub Cache (CI still builds
# nebula, as a check, but nebula can't fetch from there without
# determinate-nixd's login, so what cache.nixos.org and hyprland.cachix.org
# lack is built here), lazy trees and parallel evaluation.
{ inputs, ... }:
{
  flake.modules.nixos.nix-daemon =
    { pkgs, ... }:
    {
      nix.package = pkgs.nix;

      # Keep `nix run nixpkgs#…` on this flake's nixpkgs.
      nix.registry.nixpkgs.flake = inputs.nixpkgs;
    };
}
