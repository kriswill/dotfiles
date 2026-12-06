# pi, the coding agent (./flakes/pi), set up for Gemini 4 Neon on Vertex AI.
# The darwin side of modules/hosts/nebula/pi.nix, host-selective: a Mac gets
# it by setting programs.pi.enable.
#
# The package is lib/pi-vertex.nix: pkgs.pi wrapped with the GCP project and
# multi-region agy already runs Neon on, and with the key of the pi-vertex
# service account, all as defaults an exported variable still overrides.
#
# Credentials need no login. The key (Vertex AI User on that project, nothing
# else) is in modules/hosts/pi-vertex.json, encrypted to the hosts that
# install pi; sops-nix renders it for the primary user and the wrapper names
# it in GOOGLE_APPLICATION_CREDENTIALS. A Mac enabling this must be a
# recipient of that file (.sops.yaml), or pi lists no Vertex model.
#
# The default provider, model and thinking level live in the stowed
# home/pi/.pi/agent/settings.json. modules/darwin/dotfiles-stow.nix skips that
# package on a Mac where this option is off.
{
  flake.modules.darwin.pi =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    {
      options.programs.pi.enable = lib.mkEnableOption "the pi coding agent on Vertex AI";
      config = lib.mkIf config.programs.pi.enable {
        sops.secrets.pi-vertex-credentials = {
          sopsFile = ../hosts/pi-vertex.json;
          format = "json";
          owner = config.system.primaryUser;
          mode = "0400";
        };
        # The aidc provider's key. The stowed home/pi/.pi/agent/models.json
        # reads it with `"apiKey": "!cat /run/secrets/pi-aidc-api-key"`, so
        # the name (and with it the path) must match that file.
        sops.secrets.pi-aidc-api-key = {
          sopsFile = ../hosts/pi-aidc.yaml;
          owner = config.system.primaryUser;
          mode = "0400";
        };
        environment.systemPackages = [
          (import ../../lib/pi-vertex.nix {
            inherit pkgs;
            credentialsFile = config.sops.secrets.pi-vertex-credentials.path;
          })
        ];
      };
    };
}
