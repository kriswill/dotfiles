# Git + the tools the stow-managed git config invokes by bare name — the NixOS
# twin of modules/darwin/git.nix (plus the diff stack nebula previously
# installed ad hoc in its host configuration.nix). The config itself —
# ~/.config/git/{config,ignore,allowed_signers} — lives in the stow tree
# (home/git); gh's config.yml is a config/ snapshot (gh rewrites it via atomic
# rename, breaking stow links) synced with gh-config. ripgrep + jq (the `loc`
# alias and the podman filter) come from modules/nixos/user-packages.nix.
{
  flake.modules.nixos.git =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # Auto-capture: gh rewrites config.yml via atomic rename; a path unit
      # (inotify; systemd also watches the parent dirs, so the watch survives
      # the inode swap) runs `gh-config capture` after each save. Capture only
      # updates the repo working tree — review + commit stays manual. Debounce
      # is a sleep in the service (path triggers are suppressed while it runs);
      # deliberately NOT TriggerLimit*, which puts the path unit into a failed,
      # no-longer-watching state when exceeded. restartIfChanged = false: don't
      # make a switch wait out the sleep. TimeoutStartSec: a oneshot's default
      # is infinity, so a hung capture (git lock, age prompt) would stay
      # activating forever. Darwin twin: launchd WatchPaths agent in
      # modules/darwin/git.nix.
      systemd.user.paths.gh-config-capture = {
        wantedBy = [ "paths.target" ];
        pathConfig.PathChanged = "%h/.config/gh/config.yml";
      };
      systemd.user.services.gh-config-capture = {
        restartIfChanged = false;
        serviceConfig.Type = "oneshot";
        serviceConfig.TimeoutStartSec = "2min";
        serviceConfig.ExecStart = pkgs.writeShellScript "gh-config-capture" ''
          sleep 5
          exec ${lib.getExe pkgs.gh-config} capture
        '';
      };

      # git itself: programs.git puts its package in the system profile.
      # The package is the git the system will hold, the replacement while
      # a graft swaps it (lib/grafted.nix says why the profile needs that).
      programs.git = {
        enable = true;
        package = import ../../lib/grafted.nix { inherit lib config; } pkgs.git;
      };

      environment.systemPackages = builtins.attrValues {
        inherit (pkgs)
          gh # github CLI + git credential helper
          gh-config # snapshot/restore ~/.config/gh/config.yml <-> config/gh/ (see config/README.md)
          git-lfs # large file storage filters ([filter "lfs"] in shared config)
          delta # diff renderer diffnav shells out to (styled via [delta] in git config)
          diffnav # git diff pager with a file tree (git pager.diff/show); wraps delta
          difftastic # structural diff for `git difftool` ([difftool "difftastic"])
          ;
      };
    };
}
