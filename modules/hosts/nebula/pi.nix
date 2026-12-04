# pi, the coding agent (./flakes/pi), set up for Gemini 4 Neon on Vertex AI.
#
# It uses the GCP project and multi-region that agy already runs Neon on
# (~/.gemini/antigravity-cli/settings.json: gcp.project, gcp.location "us";
# @google/genai sends "us" to aiplatform.us.rep.googleapis.com). The wrapper
# only sets defaults, so an exported GOOGLE_CLOUD_* still wins.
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
        (pkgs.symlinkJoin {
          name = "pi-${pkgs.pi.version}";
          paths = [ pkgs.pi ];
          nativeBuildInputs = [ pkgs.makeWrapper ];
          postBuild = ''
            wrapProgram $out/bin/pi \
              --set-default GOOGLE_CLOUD_PROJECT singular-array-330521 \
              --set-default GOOGLE_CLOUD_LOCATION us
          '';
          inherit (pkgs.pi) meta;
        })
      ];
    };
}
