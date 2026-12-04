# pi, the coding agent (./flakes/pi), set up for Gemini 4 Neon on Vertex AI.
# The darwin side of modules/hosts/nebula/pi.nix, host-selective: a Mac gets
# it by setting programs.pi.enable.
#
# The package is lib/pi-vertex.nix: pkgs.pi wrapped with the GCP project and
# multi-region agy already runs Neon on, as defaults an exported
# GOOGLE_CLOUD_* still overrides.
#
# Credentials are Application Default Credentials, made once per machine with
#   , gcloud auth application-default login
# (a refresh token in ~/.config/gcloud/application_default_credentials.json,
# which renews itself). gcloud isn't installed; comma
# (modules/darwin/user-packages.nix) fetches it for the one login.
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
        environment.systemPackages = [
          (import ../../lib/pi-vertex.nix { inherit pkgs; })
        ];
      };
    };
}
