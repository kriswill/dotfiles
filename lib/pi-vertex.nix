# pi (./flakes/pi) wrapped with Vertex AI defaults, shared by
# modules/hosts/nebula/pi.nix and modules/darwin/pi.nix (lib/ sits outside
# modules/ so import-tree doesn't treat this as a flake-parts module).
#
# The project and multi-region are the ones agy already runs Gemini 4 Neon on
# (~/.gemini/antigravity-cli/settings.json: gcp.project, gcp.location "us";
# @google/genai sends "us" to aiplatform.us.rep.googleapis.com). The wrapper
# only sets defaults, so an exported GOOGLE_CLOUD_* still wins, and nothing
# else on the system sees them.
{ pkgs }:
pkgs.symlinkJoin {
  name = "pi-${pkgs.pi.version}";
  paths = [ pkgs.pi ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  postBuild = ''
    wrapProgram $out/bin/pi \
      --set-default GOOGLE_CLOUD_PROJECT singular-array-330521 \
      --set-default GOOGLE_CLOUD_LOCATION us
  '';
  inherit (pkgs.pi) meta;
}
