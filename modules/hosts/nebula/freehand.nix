# FreeHand on nebula (./flakes/freehand). nebula runs the Herdr app
# (./herdr.nix), so modules/nixos/freehand.nix builds FreeHand with the patch
# that reports interactive turns to it: a FreeHand terminal then shows among
# the app's agents with a status. The name and icon come from the stowed
# home/herdr-app/.config/herdr-app/programs.json.
#
# /etc/freehand/plain is the same package without that patch, for the
# coordinator's launcher. It runs FreeHand workers in a box with a cleared
# environment, where the patched build cannot see that a supervisor already
# reports for it and would report a second time. The link points at the
# package root (bin/, libexec/freehand/freehand, lib/python3.x/site-packages),
# keeps its name across rebuilds and is held by the system closure.
{
  configurations.nixos.nebula.module =
    { config, ... }:
    {
      programs.freehand.enable = true;
      environment.etc."freehand/plain".source = config.programs.freehand.package.override {
        herdrStatus = false;
      };
    };
}
