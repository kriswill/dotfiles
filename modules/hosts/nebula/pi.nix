# pi, the coding agent (./flakes/pi), set up for Gemini 4 Neon on Vertex AI.
#
# The package is lib/pi-vertex.nix: pkgs.pi wrapped with the GCP project and
# multi-region agy already runs Neon on, and with the key of the pi-vertex
# service account. The Macs that enable programs.pi (modules/darwin/pi.nix)
# install the same wrapper.
#
# Credentials need no login. The key (Vertex AI User on that project, nothing
# else) is in modules/hosts/pi-vertex.json, encrypted to the hosts that
# install pi; sops-nix renders it for k and the wrapper names it in
# GOOGLE_APPLICATION_CREDENTIALS, which Google's client reads before the
# gcloud login this host used at first (~/.config/gcloud). pi can't reuse
# agy's own Google login.
#
# The default provider, model and thinking level live in the stowed
# home/pi/.pi/agent/settings.json, which pi rewrites in place when /model or
# /settings change them.
{
  configurations.nixos.nebula.module =
    { pkgs, config, ... }:
    {
      sops.secrets.pi-vertex-credentials = {
        sopsFile = ../pi-vertex.json;
        format = "json";
        owner = "k";
        mode = "0400";
      };
      # The aidc provider's key. The stowed home/pi/.pi/agent/models.json
      # reads it with `"apiKey": "!cat /run/secrets/pi-aidc-api-key"`, so the
      # name (and with it the path) must match that file.
      sops.secrets.pi-aidc-api-key = {
        sopsFile = ../pi-aidc.yaml;
        owner = "k";
        mode = "0400";
      };
      environment.systemPackages = [
        (import ../../../lib/pi-vertex.nix {
          inherit pkgs;
          credentialsFile = config.sops.secrets.pi-vertex-credentials.path;
        })
      ];
    };
}
