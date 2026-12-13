# nebula's machine watcher for the coordinator launcher: unit and reasons in
# modules/nixos/coord-machine-watcher.nix. The launcher's releases are in k's
# home (the same tree wowdps-journal-backup.nix serves).
#
# On since release R-d897751 (2026-12-12), the first with `coord machine watch`.
{
  configurations.nixos.nebula.module = {
    services.coord-machine-watcher = {
      enable = true;
      user = "k";
      command = "%h/.local/share/wowdps-suite/journal-releases/current/coord";
      root = "%h/.config/coordinator/coord";
      hostFile = "%h/.local/share/wowdps-suite/journal-releases/current/host-coord.conf";
    };
  };
}
