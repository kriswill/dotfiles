# pi (./flakes/pi) wrapped with Vertex AI defaults, shared by
# modules/hosts/nebula/pi.nix and modules/darwin/pi.nix (lib/ sits outside
# modules/ so import-tree doesn't treat this as a flake-parts module).
#
# The project and multi-region are the ones agy already runs Gemini 4 Neon on
# (~/.gemini/antigravity-cli/settings.json: gcp.project, gcp.location "us";
# @google/genai sends "us" to aiplatform.us.rep.googleapis.com).
#
# credentialsFile is the key of the pi-vertex service account (Vertex AI User
# on that project and nothing else), which each caller renders from
# modules/hosts/pi-vertex.json with sops-nix. pi takes a service-account key
# through GOOGLE_APPLICATION_CREDENTIALS, which Google's client reads before
# a gcloud login in ~/.config/gcloud, so no machine needs
# `gcloud auth application-default login`.
#
# The wrapper only sets defaults, so an exported GOOGLE_CLOUD_* or
# GOOGLE_APPLICATION_CREDENTIALS still wins, and nothing else on the system
# sees them.
{
  pkgs,
  credentialsFile ? null,
}:
pkgs.symlinkJoin {
  name = "pi-${pkgs.pi.version}";
  paths = [ pkgs.pi ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  postBuild = ''
    wrapProgram $out/bin/pi \
      --set-default GOOGLE_CLOUD_PROJECT singular-array-330521 \
      --set-default GOOGLE_CLOUD_LOCATION us${
        pkgs.lib.optionalString (credentialsFile != null) ''
          \
                --set-default GOOGLE_APPLICATION_CREDENTIALS ${pkgs.lib.escapeShellArg credentialsFile}''
      }
  '';
  inherit (pkgs.pi) meta;
}
