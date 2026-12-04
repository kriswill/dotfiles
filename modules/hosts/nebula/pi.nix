# pi, the coding agent (./flakes/pi), set up for Gemini 4 Neon on Vertex AI.
#
# The package is lib/pi-vertex.nix: pkgs.pi wrapped with the GCP project and
# multi-region agy already runs Neon on. The Macs that enable programs.pi
# (modules/darwin/pi.nix) install the same wrapper.
#
# Credentials are Application Default Credentials, made once with
#   , gcloud auth application-default login
# (a refresh token in ~/.config/gcloud/application_default_credentials.json,
# which renews itself). gcloud isn't installed: its closure is about 1 GiB of
# Python for a one-off login, so comma fetches it on demand. pi can't reuse
# agy's own Google login.
#
# The default provider, model and thinking level live in the stowed
# home/pi/.pi/agent/settings.json, which pi rewrites in place when /model or
# /settings change them.
{
  configurations.nixos.nebula.module =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        (import ../../../lib/pi-vertex.nix { inherit pkgs; })
      ];
    };
}
