# FreeHand ships its module with its sub-flake (./flakes/freehand/module.nix,
# one file for NixOS and nix-darwin); re-export it into the Dendritic module
# set so hosts pick it up like any in-tree modules/darwin/* module. Inert until
# a host sets `programs.freehand.enable = true;`. The module builds FreeHand
# from the host's own pkgs, so no overlay is needed. The nixos twin is
# modules/nixos/freehand.nix.
{ inputs, ... }:
{
  flake.modules.darwin.freehand = inputs.freehand.darwinModules.freehand;
}
