# FFmpeg 9.0.3 where nixpkgs still ships 9.0.2. CVE-2026-135736 (heap
# out-of-bounds write in the deband filter's coupling command) and
# CVE-2026-135743 (heap out-of-bounds read/write in dynaudnorm) are fixed on
# the 9.0 branch and released in 9.0.3 (2026-11-27).
#
# One definition of the fixed build, used two ways:
#
#   nebula   grafted under everything that holds FFmpeg
#            (modules/hosts/nebula/ffmpeg-graft.nix), since rebuilding the
#            desktop stack above it is what a graft avoids. Since 2026-12-18
#            the graft takes `next` below (9.1), not this 9.0.3.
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

  # nebula's graft goes one release line further, to 9.1, which fixes 44
  # advisories recorded as "before 9.1" that no 9.0.x has (2026-12-18).
  # nixpkgs staging-next has 9.1; this is for the weeks until it arrives.
  #
  # 9.1 can stand in for 9.0.x under programs built against 9.0: every
  # library keeps its soname (libavcodec.so.63 …) and none of the 1,120
  # symbols 9.0.3 exports is gone (compared with staging-next's build).
  #
  # Upstream's version is "9.1". The package is named 9.1.0 because the
  # graft needs a store name as long as ffmpeg-9.0.2's.
  #
  # Built with this nixpkgs' 9.0 recipe, so GnuTLS stays the TLS library
  # (staging-next's recipe moves to OpenSSL and adds curl). 9.1 removed the
  # OpenGL output device and configure rejects its option, so that is off
  # and the flag is dropped.
  next = rec {
    fixedVersion = "9.1.0";
    isVulnerable = version: lib.versions.majorMinor version == "9.0";
    bump =
      ffmpeg:
      if !isVulnerable ffmpeg.version then
        ffmpeg
      else
        (ffmpeg.override {
          version = "9.1";
          hash = "sha256-XK9nk9wqoINbMqjTE6dWm4E5b3wmke4vsqeHshgu6UQ=";
          withOpengl = false;
        }).overrideAttrs
          (old: {
            version = fixedVersion;
            # The source is 9.1's, set through `override` above; only the
            # name changes here. Without this nixpkgs warns on every eval.
            __intentionallyOverridingVersion = true;
            configureFlags = builtins.filter (flag: !lib.hasSuffix "able-opengl" flag) old.configureFlags;
            # In 9.1 already.
            patches = builtins.filter (
              patch: !(lib.isDerivation patch && patch.name == "openapv-1.1-compat.patch")
            ) old.patches;
          });
  };
}
