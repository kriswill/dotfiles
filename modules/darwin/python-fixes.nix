# The retirement warnings of lib/python-fixes.nix on the Macs: when nixpkgs
# ships a fixed version, every evaluation names the entry to delete there.
# No graft here, unlike the nixos twin (../nixos/python-fixes.nix):
# nix-darwin has no system.replaceDependencies, and on the Macs only
# FreeHand holds these modules from nixpkgs' set. It is built on
# pkgs.pythonFixes.packages (./freehand.nix).
{
  flake.modules.darwin.python-fixes =
    { pkgs, ... }:
    {
      inherit (pkgs.pythonFixes) warnings;
    };
}
