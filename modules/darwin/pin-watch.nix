# One daily pass over the live checkout, including pins for other hosts.
{
  flake.modules.darwin.pin-watch =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      options.services.pin-watch.enable = lib.mkEnableOption "daily upstream checks for dotfiles pins";

      config = lib.mkIf config.services.pin-watch.enable {
        environment.systemPackages = [ pkgs.pin-watch ];
        launchd.user.agents.pin-watch.serviceConfig = {
          ProgramArguments = [
            (lib.getExe pkgs.pin-watch)
            "--notify"
          ];
          RunAtLoad = true;
          StartCalendarInterval = [
            {
              Hour = 9;
              Minute = 15;
            }
          ];
          ProcessType = "Background";
          StandardErrorPath = "/Users/${config.system.primaryUser}/Library/Logs/pin-watch.log";
        };
      };
    };
}
