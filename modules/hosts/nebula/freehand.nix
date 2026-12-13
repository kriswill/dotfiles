# FreeHand on nebula (./flakes/freehand). nebula runs the Herdr app
# (./herdr.nix), so modules/nixos/freehand.nix builds FreeHand with the patch
# that reports interactive turns to it: a FreeHand terminal then shows among
# the app's agents with a status. The name and icon come from the stowed
# home/herdr-app/.config/herdr-app/programs.json.
{
  configurations.nixos.nebula.module = {
    programs.freehand.enable = true;
  };
}
