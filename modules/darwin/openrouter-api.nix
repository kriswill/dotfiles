# The OpenRouter API key (1Password: "OpenRouter API Key - Work 1 - 250" in
# Private; expires 2027-06-27), for tools that read OPENROUTER_API_KEY. The stowed .zshrc exports it from
# the file decrypted here whenever that file is readable, so on a host
# without this module the export is a no-op. Scripts can read it directly:
#   curl -s -H "Authorization: Bearer $(cat /run/secrets/openrouter-api-key)" \
#     https://openrouter.ai/api/v1/key
#
# sops-nix decrypts modules/hosts/openrouter.yaml with the host key on
# activation, owned by the primary user and mode 0400, under /run, so the
# plaintext never sits on disk.
#
# Host-selective: flip `programs.openrouter-api.enable` in a host's
# default.nix (k and SOC-Kris-Williams), and make that host a recipient of the
# file in .sops.yaml. Even when enabled it stays off until the ciphertext is
# tracked. To rotate the key, rewrite the file from 1Password (the command is
# in knowledge/modules/openrouter-api.md), then run nrs on each host.
{
  flake.modules.darwin.openrouter-api =
    { config, lib, ... }:
    {
      options.programs.openrouter-api.enable = lib.mkEnableOption "the OpenRouter API key as OPENROUTER_API_KEY";

      config =
        lib.mkIf (config.programs.openrouter-api.enable && builtins.pathExists ../hosts/openrouter.yaml)
          {
            sops.secrets.openrouter-api-key = {
              sopsFile = ../hosts/openrouter.yaml;
              owner = config.system.primaryUser;
              mode = "0400";
            };
          };
    };
}
