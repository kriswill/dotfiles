# FFmpeg 9.0.3 for the programs that run FFmpeg on a Mac, while nixpkgs
# ships 9.0.2 (the fixed build and its CVEs: lib/ffmpeg-fix.nix). Three
# programs hold `ffmpeg-headless` here, each as a tool on a wrapper's PATH:
#
#   yazi          video thumbnails
#   herdr-md      video in the markdown viewer
#   Hermes        ffprobe, to measure a recording before transcription
#                 (enabled on mini)
#
# Each is given the fixed build as its `ffmpeg-headless`, which rebuilds
# that one package (for yazi, its wrapper) and nothing above it. A graft, as on nebula, was built and tested on k
# (2026-12-17) and dropped: nix-darwin has no system.replaceDependencies,
# rewritten Mach-O files need new signatures, and there is no stack above
# FFmpeg on a Mac worth sparing a rebuild. knowledge/decisions/ffmpeg-git-grafts.md
#
# Not covered: the `ffmpeg` Hermes itself runs is PM's prebuilt 9.0.1, pinned
# by the Hermes release (mini). git keeps its Perl extras on the Macs.
#
# Once nixpkgs ships 9.0.3 or later, `bump` returns nixpkgs' build, nothing
# here changes a package, and a warning says to delete this file.
{
  flake.modules.darwin.ffmpeg-fix =
    {
      lib,
      options,
      pkgs,
      ...
    }:
    let
      fix = import ../../lib/ffmpeg-fix.nix { inherit lib; };
      ffmpeg-headless = fix.bump pkgs.ffmpeg-headless;
    in
    {
      nixpkgs.overlays = [
        (_final: prev: {
          yazi = prev.yazi.override { ffmpeg-headless = fix.bump prev.ffmpeg-headless; };
        })
      ];
      programs.herdr-md.package = lib.mkDefault (
        options.programs.herdr-md.package.default.override { inherit ffmpeg-headless; }
      );
      services.hermes-agent.package = lib.mkDefault (
        options.services.hermes-agent.package.default.override { inherit ffmpeg-headless; }
      );
      warnings =
        lib.optional (!fix.isVulnerable pkgs.ffmpeg-headless.version)
          "nixpkgs now ships ffmpeg-headless ${pkgs.ffmpeg-headless.version}, so the ffmpeg ${fix.fixedVersion} fix on the Macs is off. Delete modules/darwin/ffmpeg-fix.nix (see knowledge/decisions/ffmpeg-git-grafts.md).";
    };
}
