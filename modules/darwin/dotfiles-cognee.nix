# The dotfiles project's Cognee memory key, for Claude Code sessions in this
# checkout. .claude/settings.json enables the cognee-memory plugin for this
# project only and points its COGNEE_ENV_FILE at the file rendered here: one
# dotenv line holding the API key of dotfiles-claude@mini.home.lan, which
# reads and writes the `dotfiles` dataset on mini's Cognee.
#
# sops-nix decrypts modules/hosts/cognee-dotfiles.yaml with the host key and
# renders the file on activation, owned by the primary user and mode 0400,
# under /run, so the plaintext never sits on disk. The path is the same on
# both OSes, so one committed setting serves every host.
#
# The plugin's hooks run `python3` from PATH. macOS's /usr/bin/python3 is an
# Xcode stub that fails inside a Nix dev shell ("tool 'python3' not found":
# DEVELOPER_DIR points at the Nix Apple SDK), so this installs a real one.
# Until 2026-12-05 the herdr TUI's module installed it by accident.
#
# Host-selective: flip `programs.dotfiles-cognee.enable` in a host's
# default.nix, and make that host a recipient of the file in .sops.yaml.
# Even when enabled it stays off until the ciphertext is tracked.
# NixOS twin: modules/nixos/dotfiles-cognee.nix.
{
  flake.modules.darwin.dotfiles-cognee =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      options.programs.dotfiles-cognee.enable = lib.mkEnableOption "the dotfiles project's Cognee memory key for Claude Code";

      config =
        lib.mkIf
          (config.programs.dotfiles-cognee.enable && builtins.pathExists ../hosts/cognee-dotfiles.yaml)
          {
            environment.systemPackages = [ pkgs.python3 ];
            sops.secrets.cognee-dotfiles-api-key.sopsFile = ../hosts/cognee-dotfiles.yaml;
            sops.templates."cognee-dotfiles.env" = {
              owner = config.system.primaryUser;
              mode = "0400";
              content = ''
                COGNEE_API_KEY="${config.sops.placeholder.cognee-dotfiles-api-key}"
              '';
            };
          };
    };
}
