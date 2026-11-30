# The UniFi gateway's API key (UDM Pro Max at 192.168.0.1, Network
# Integration API, header X-API-KEY), for Claude Code sessions in this
# checkout. .claude/settings.json enables the unifi-network plugin for this
# project; each host points the plugin's api_key_file option at the file
# decrypted here (`claude plugin configure unifi-network@unifi-plugins`).
# Scripts can read it the same way:
#   curl -sk -H "X-API-KEY: $(cat /run/secrets/unifi-api-key)" \
#     https://192.168.0.1/proxy/network/integration/v1/sites
#
# sops-nix decrypts modules/hosts/unifi-api.yaml with the host key on
# activation, owned by the primary user and mode 0400, under /run, so the
# plaintext never sits on disk. The path is the same on both OSes.
#
# Host-selective: flip `programs.unifi-api.enable` in a host's default.nix,
# and make that host a recipient of the file in .sops.yaml. Even when
# enabled it stays off until the ciphertext is tracked.
# NixOS twin: modules/nixos/unifi-api.nix. Background and API notes:
# docs/unifi-dream-machine.md.
{
  flake.modules.darwin.unifi-api =
    { config, lib, ... }:
    {
      options.programs.unifi-api.enable = lib.mkEnableOption "the UniFi gateway API key for Claude Code sessions";

      config =
        lib.mkIf (config.programs.unifi-api.enable && builtins.pathExists ../hosts/unifi-api.yaml)
          {
            sops.secrets.unifi-api-key = {
              sopsFile = ../hosts/unifi-api.yaml;
              owner = config.system.primaryUser;
              mode = "0400";
            };
          };
    };
}
