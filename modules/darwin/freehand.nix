# FreeHand ships its module with its sub-flake (./flakes/freehand/module.nix,
# one file for NixOS and nix-darwin); import it into the Dendritic module set
# so hosts pick it up like any in-tree modules/darwin/* module. Inert until a
# host sets `programs.freehand.enable = true;`. The module builds FreeHand
# from the host's own pkgs, so no overlay is needed. The nixos twin is
# modules/nixos/freehand.nix.
#
# Repo glue: where herdr-core runs the terminals (programs.herdr-core, which
# the Herdr app turns on), FreeHand is built with the patch that reports its
# turns to it. A host can still set programs.freehand.herdrStatus.enable
# either way. The sub-flake itself knows nothing of Herdr's options.
{ inputs, ... }:
{
  flake.modules.darwin.freehand =
    { lib, config, ... }:
    {
      imports = [ inputs.freehand.darwinModules.freehand ];

      programs.freehand.herdrStatus.enable = lib.mkDefault config.programs.herdr-core.enable;
    };
}
