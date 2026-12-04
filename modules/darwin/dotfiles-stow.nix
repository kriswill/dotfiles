# Deploy the GNU Stow dotfiles tree (../../home, relative to the repo root) into
# the user's home on every `darwin-rebuild switch`.
#
# Operates on the LIVE repo path, never `${./home}` — interpolating a Nix path
# would copy the tree into a read-only /nix/store path, breaking link stability,
# in-place editing, and the adopt workflow. The symlinks must point at the
# stable, writable repo checkout.
#
# The script body (canonicalization, self-heal, conflict-tolerant restow) is
# shared with the NixOS twin via lib/stow-restow-script.nix.
{
  flake.modules.darwin.dotfiles-stow =
    {
      lib,
      pkgs,
      config,
      ...
    }:
    let
      user = "k";
      home = "/Users/k";
      stowScript = import ../../lib/stow-restow-script.nix {
        inherit pkgs home;
        stowDir = "${home}/src/dotfiles/home";
        # home/ is shared with the NixOS hosts; these packages are Linux-only
        # (Wayland desktop, freedesktop conventions) and must not be stowed on
        # macOS. Everything not listed deploys on both OSes — the right default
        # for cross-platform CLI configs. Mirror list:
        # modules/nixos/dotfiles-stow.nix.
        skip = [
          "claude" # targets ~/.claude, which on macs is the account-selector's unowned fallback symlink (-> ~/.claude-me) that stow refuses to traverse; macs get the same skills via the claude-me package
          "desktop-entries" # ~/.local/share/applications launchers
          "dux-shell" # nebula's Wayland shell (~/.config/dms/plugins: the Wallpaper Sets plugin)
          "fuzzel" # Wayland launcher
          "gtk" # GTK settings
          "herdr-app-linux" # nebula's Herdr settings.json (per-OS: zoom differs by display; macs use herdr-app-darwin)
          "hyprland" # Wayland compositor config
          "local-bin" # ~/.local/bin helpers (gajim-op-launch: op-integration wait, Linux desktop)
          "mimeapps" # freedesktop default-apps registry
          "pupgui" # ProtonUp-Qt (gaming, Linux)
          "python-keyring" # op-backed keyring backend (op path + prompt flow are NixOS-specific; macOS has Keychain)
        ]
        # pi coding agent settings: stowed only on a Mac that installs pi
        # (programs.pi.enable, modules/darwin/pi.nix). Not Linux-only, so the
        # skip event on the other Macs still says "linux-only".
        ++ lib.optional (!config.programs.pi.enable) "pi";
        skipReason = "linux-only";
        runAsUser = "/usr/bin/sudo -u ${user} --set-home";
        # Linked as whole directories. Karabiner-Elements writes karabiner.json
        # by atomic rename and only notices changes when ~/.config/karabiner
        # ITSELF is the symlink (its docs: link the directory, not the file).
        # A per-file link was being replaced with a real file, after which
        # every restow conflict-skipped the package. Its automatic_backups/
        # now lands in the repo, so it is gitignored.
        fold = [ "karabiner" ];
      };
    in
    {
      environment.systemPackages = [
        pkgs.stow
        pkgs.dots-adopt
      ];

      # nix-darwin activation runs as root, with postActivation last. Order
      # 1500 puts this after home-manager's user activation (same hook,
      # default order 1000), so on the first switch HM has already removed
      # its now-orphaned ~/.config symlinks before stow restows over them.
      system.activationScripts.postActivation.text = lib.mkOrder 1500 stowScript;
    };
}
