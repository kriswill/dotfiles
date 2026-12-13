# FreeHand ships its module with its sub-flake (./flakes/freehand/module.nix,
# one file for NixOS and nix-darwin); re-export it into the Dendritic module
# set so hosts pick it up like any in-tree modules/nixos/* module. Inert until
# a host sets `programs.freehand.enable = true;`. The module builds FreeHand
# from the host's own pkgs, so no overlay is needed. The darwin twin is
# modules/darwin/freehand.nix.
{ inputs, ... }:
{
  flake.modules.nixos.freehand = inputs.freehand.nixosModules.freehand;
}
