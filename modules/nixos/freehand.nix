# FreeHand ships its module with its sub-flake (./flakes/freehand/module.nix,
# one file for NixOS and nix-darwin); import it into the Dendritic module set
# so hosts pick it up like any in-tree modules/nixos/* module. Inert until a
# host sets `programs.freehand.enable = true;`. The module builds FreeHand
# from the host's own pkgs, so no overlay is needed. The darwin twin is
# modules/darwin/freehand.nix.
#
# Repo glue: where herdr-core runs the terminals (programs.herdr-core, which
# the Herdr app turns on), FreeHand is built with the patch that reports its
# turns to it. A host can still set programs.freehand.herdrStatus.enable
# either way. The sub-flake itself knows nothing of Herdr's options.
#
# It is also built on pkgs.pythonFixes.packages, the default Python set with
# this repo's fixed modules (lib/python-fixes.nix), in place of the plain
# `python3Packages` the sub-flake's module would use. A host can still set
# programs.freehand.package.
{ inputs, ... }:
{
  flake.modules.nixos.freehand =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    {
      imports = [ inputs.freehand.nixosModules.freehand ];

      programs.freehand.herdrStatus.enable = lib.mkDefault config.programs.herdr-core.enable;
      programs.freehand.package = lib.mkDefault (
        pkgs.callPackage "${inputs.freehand}/package.nix" { python3Packages = pkgs.pythonFixes.packages; }
      );
    };
}
