# Spot grafts for Python modules: the fixed releases in lib/python-fixes.nix
# swapped into every program of the system that holds the old module
# (Gajim, virt-manager), without rebuilding the program. Packages we build
# ourselves take pkgs.pythonFixes.packages directly (./freehand.nix).
#
# The rewrite happens only while a fix is in force. When nixpkgs ships a
# fixed version, that fix switches off and a warning on every evaluation
# (nrb, nrs) names the entry to delete from the lib file. The darwin twin
# (../darwin/python-fixes.nix) prints the same warnings and does not graft.
{ inputs, ... }:
{
  flake.modules.nixos.python-fixes =
    { pkgs, ... }:
    {
      # Hermes has its own locked modules, out of a graft's reach.
      imports = [ ../../lib/hermes-python-fixes.nix ];

      # The patched rewriter while a graft is on. The check reads `prev`,
      # as in ../hosts/nebula/ffmpeg-graft.nix, so it cannot recurse.
      nixpkgs.overlays = [
        (final: prev: {
          replaceDirectDependencies =
            if
              (import ../../lib/python-fixes.nix {
                inherit (prev) lib;
                pkgs = prev;
              }).replacements != [ ]
            then
              (inputs.replace-dependencies.overlays.default final prev).replaceDirectDependencies
            else
              prev.replaceDirectDependencies;
        })
      ];
      system.replaceDependencies.replacements = pkgs.pythonFixes.replacements;
      inherit (pkgs.pythonFixes) warnings;
    };
}
