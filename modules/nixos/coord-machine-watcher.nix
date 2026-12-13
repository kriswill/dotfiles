# The coordinator launcher's machine watcher (`coord machine watch`) as a
# systemd user service. Sandboxed workers cannot see what else runs on the
# machine (a game, on nebula), so the watcher runs outside any sandbox, reads
# /proc, and publishes which cores and how many jobs a build may use; workers
# start builds through the launcher's `corerun`, which reads that state.
#
# The watcher writes one file, $XDG_RUNTIME_DIR/coord-machine/state. It creates
# that directory itself (0700) and requires it to hold nothing else: create
# nothing there (no RuntimeDirectory=, no tmpfiles rule).
#
# Seeing other processes is its whole job, so the unit carries no hardening
# that hides them (ProtectProc=, PrivatePIDs=, a private /proc).
#
# Exit codes: 75 = another watcher holds the directory (retried with a growing
# delay), 69 = not offered on this system (not retried). Stops on SIGTERM.
#
# The launcher's releases live in the user's home and move under a `current`
# link, outside Nix: after a release, whoever released restarts the unit
# (`systemctl --user restart coord-machine-watcher`). A switch restarts it only
# when this unit's text changes.
#
# The machine rules themselves (reserved process and cores) are in the
# launcher's host file, not here.
{
  flake.modules.nixos.coord-machine-watcher =
    { config, lib, ... }:
    let
      cfg = config.services.coord-machine-watcher;
    in
    {
      options.services.coord-machine-watcher = {
        enable = lib.mkEnableOption "the coordinator launcher's machine watcher (user service)";
        user = lib.mkOption {
          type = lib.types.str;
          description = "The one user whose session runs the watcher (ConditionUser=).";
        };
        command = lib.mkOption {
          type = lib.types.str;
          example = "%h/.local/share/wowdps-suite/journal-releases/current/coord";
          description = "Path of the launcher's `coord` binary (systemd specifiers allowed); run as `<command> machine watch`.";
        };
        root = lib.mkOption {
          type = lib.types.str;
          example = "%h/.config/coordinator/coord";
          description = "COORD_ROOT for the watcher.";
        };
        hostFile = lib.mkOption {
          type = lib.types.str;
          example = "%h/.local/share/wowdps-suite/journal-releases/current/host-coord.conf";
          description = "COORD_HOST_FILE: the host file holding this machine's rules.";
        };
      };

      config = lib.mkIf cfg.enable {
        systemd.user.services.coord-machine-watcher = {
          description = "Coordinator machine watcher (cores and job count builds may use)";
          wantedBy = [ "default.target" ];
          unitConfig = {
            ConditionUser = cfg.user;
            # Never give up: Restart= below paces the retries.
            StartLimitIntervalSec = 0;
          };
          environment = {
            COORD_ROOT = cfg.root;
            COORD_HOST_FILE = cfg.hostFile;
          };
          serviceConfig = {
            Type = "exec";
            ExecStart = "${cfg.command} machine watch";
            Restart = "always";
            # 5 s, growing to 1 min over repeated failures (exit 75 while
            # another watcher holds the directory); back to 5 s once it stays up.
            RestartSec = 5;
            RestartSteps = 5;
            RestartMaxDelaySec = 60;
            RestartPreventExitStatus = 69;
            NoNewPrivileges = true;
            UMask = "0077";
          };
        };
      };
    };
}
