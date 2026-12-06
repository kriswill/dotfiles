# The dotfiles project's Cognee memory key, for Claude Code sessions in this
# checkout. .claude/settings.json enables the cognee-memory plugin for this
# project only and points its COGNEE_ENV_FILE at the file rendered here: one
# dotenv line holding the API key of dotfiles-claude@mini.home.lan, which
# reads and writes the `dotfiles` dataset on mini's Cognee.
#
# sops-nix decrypts modules/hosts/cognee-dotfiles.yaml with the host key and
# renders the file on activation, owned by k and mode 0400, under /run
# (tmpfs), so the plaintext never sits on disk. The path is the same on both
# OSes, so one committed setting serves every host.
#
# The plugin's hooks run `python3` from PATH, so this installs one. Until
# 2026-12-05 the herdr TUI's module installed it by accident.
#
# On only while the ciphertext is tracked (flakes see nothing else). Without
# it the host still builds; the plugin, pinned to cloud mode, then reports a
# missing key instead of starting a local Cognee.
# Darwin twin: modules/darwin/dotfiles-cognee.nix.
{
  flake.modules.nixos.dotfiles-cognee =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    lib.mkIf (builtins.pathExists ../hosts/cognee-dotfiles.yaml) {
      environment.systemPackages = [ pkgs.python3 ];
      sops.secrets.cognee-dotfiles-api-key.sopsFile = ../hosts/cognee-dotfiles.yaml;
      sops.templates."cognee-dotfiles.env" = {
        owner = "k";
        mode = "0400";
        content = ''
          COGNEE_API_KEY="${config.sops.placeholder.cognee-dotfiles-api-key}"
        '';
      };
    };
}
