# The LAN HTTPS front (flakes/caddy), with this repo's defaults for any Mac
# that enables it: sites are signed by the one LAN CA every Mac trusts (public
# root lib/cognee-root.crt; its private key from sops,
# modules/hosts/caddy-ca.yaml, readable by mini and k), and serve the home
# LAN, the work VLAN and loopback only.
#
# Host-selective: apps turn it on by declaring a site (nix-cache's server,
# mini's Cognee and Hermes). Evaluation fails while the key file is missing,
# rather than letting Caddy mint a root of its own that no client trusts.
{ inputs, ... }:
{
  flake.modules.darwin.caddy =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.caddy;
      haveKey = builtins.pathExists ../hosts/caddy-ca.yaml;
    in
    {
      imports = [ inputs.caddy.darwinModules.caddy ];

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = haveKey;
            message = "services.caddy needs modules/hosts/caddy-ca.yaml, the LAN CA's root key in sops (flakes/caddy/README.md).";
          }
        ];

        sops.secrets.caddy-ca-root-key = lib.mkIf haveKey {
          sopsFile = ../hosts/caddy-ca.yaml;
          owner = "_caddy";
          group = "_caddy";
          mode = "0400";
        };

        services.caddy = {
          ca = {
            rootCertificate = lib.mkDefault "${pkgs.callPackage ../../lib/cognee-root-ca.nix { }}";
            rootKeyFile = lib.mkIf haveKey (lib.mkDefault config.sops.secrets.caddy-ca-root-key.path);
          };
          allowedNetworks = lib.mkDefault [
            "127.0.0.0/8"
            "::1/128"
            "192.168.0.0/24" # home LAN
            "10.4.0.0/24" # work VLAN (SOC-Kris-Williams)
          ];
        };
      };
    };
}
