# The Cognee project's memory key, for the Claude Code sessions that maintain
# the Cognee forks (kriswill/cognee, kriswill/cognee-integrations). Their
# project settings point the cognee-memory plugin's COGNEE_ENV_FILE at the
# file rendered here: one dotenv line holding the API key of
# cognee@mini.home.lan, which owns the `cognee` dataset on mini's Cognee and
# reads `dotfiles-knowledge`.
#
# sops-nix decrypts modules/hosts/cognee-cognee.yaml with the host key and
# renders the file on activation, owned by the primary user and mode 0400,
# under /run, so the plaintext never sits on disk. The path is the same on
# both OSes. Same mechanism as the dotfiles key (dotfiles-cognee.nix).
#
# Host-selective: flip `programs.cognee-cognee.enable` in a host's
# default.nix, and make that host a recipient of the file in .sops.yaml.
# Even when enabled it stays off until the ciphertext is tracked.
# NixOS twin: modules/nixos/cognee-cognee.nix.
{
  flake.modules.darwin.cognee-cognee =
    { config, lib, ... }:
    {
      options.programs.cognee-cognee.enable = lib.mkEnableOption "the Cognee project's memory key for the fork-maintaining Claude Code sessions";

      config =
        lib.mkIf (config.programs.cognee-cognee.enable && builtins.pathExists ../hosts/cognee-cognee.yaml)
          {
            sops.secrets.cognee-cognee-api-key.sopsFile = ../hosts/cognee-cognee.yaml;
            sops.templates."cognee-cognee.env" = {
              owner = config.system.primaryUser;
              mode = "0400";
              content = ''
                COGNEE_API_KEY="${config.sops.placeholder.cognee-cognee-api-key}"
              '';
            };
          };
    };
}
