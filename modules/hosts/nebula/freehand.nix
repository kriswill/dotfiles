# FreeHand on nebula (./flakes/freehand), with the patch that reports
# interactive turns to the Herdr app: a FreeHand terminal then shows among
# the app's agents with a status. The name and icon come from the stowed
# home/herdr-app/.config/herdr-app/programs.json.
{
  configurations.nixos.nebula.module = {
    programs.freehand = {
      enable = true;
      herdrStatus.enable = true;
    };
  };
}
