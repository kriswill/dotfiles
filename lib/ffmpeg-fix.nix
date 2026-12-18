# FFmpeg 9.0.3 where nixpkgs still ships 9.0.2. CVE-2026-135736 (heap
# out-of-bounds write in the deband filter's coupling command) and
# CVE-2026-135743 (heap out-of-bounds read/write in dynaudnorm) are fixed on
# the 9.0 branch and released in 9.0.3 (2026-11-27).
#
# One definition of the fixed build, used two ways:
#
#   nebula   grafted under everything that holds FFmpeg
#            (modules/hosts/nebula/ffmpeg-graft.nix), since rebuilding the
#            desktop stack above it is what a graft avoids.
#   Macs     handed straight to the three programs that run it
#            (modules/darwin/ffmpeg-fix.nix). They are wrappers, so nothing
#            is rewritten and nothing needs a new signature.
#
# `bump` judges each build by its own version: a variant nixpkgs has already
# moved past 9.0.2 comes back as it is, never downgraded.
{ lib }:
rec {
  fixedVersion = "9.0.3";
  isVulnerable =
    version: lib.versions.majorMinor version == "9.0" && lib.versionOlder version fixedVersion;
  # 9.0.3 already contains the openapv 1.1 fix nixpkgs patches into every
  # 8.x and 9.x ("remove when >8.1.3 and >9.0.2"), so that patch goes.
  bump =
    ffmpeg:
    if !isVulnerable ffmpeg.version then
      ffmpeg
    else
      (ffmpeg.override {
        version = fixedVersion;
        hash = "sha256-fUMzz2nDZoVQsm7al4Ao7RJVVRXhL/PifyRHvmvwb3A=";
      }).overrideAttrs
        (old: {
          patches = builtins.filter (
            patch: !(lib.isDerivation patch && patch.name == "openapv-1.1-compat.patch")
          ) old.patches;
        });
}
