# The UniFi gateway's API key (UDM Pro Max at 192.168.0.1, Network
# Integration API, header X-API-KEY), for Claude Code sessions in this
# checkout: the unifi-network plugin's api_key_file and ad-hoc API calls.
#
# sops-nix decrypts modules/hosts/unifi-api.yaml with the host key on
# activation, owned by k and mode 0400, under /run (tmpfs), so the plaintext
# never sits on disk. The path, /run/secrets/unifi-api-key, is the same on
# both OSes. On only while the ciphertext is tracked (flakes see nothing
# else). Darwin twin: modules/darwin/unifi-api.nix.
{
  flake.modules.nixos.unifi-api =
    { lib, ... }:
    lib.mkIf (builtins.pathExists ../hosts/unifi-api.yaml) {
      sops.secrets.unifi-api-key = {
        sopsFile = ../hosts/unifi-api.yaml;
        owner = "k";
        mode = "0400";
      };
    };
}
