{ inputs, ... }:
{
  # Swap FFmpeg 9.0.3 into nebula's system in place of 9.0.2, without
  # rebuilding what depends on it. CVE-2026-135736 (heap out-of-bounds write
  # in the deband filter's coupling command) and CVE-2026-135743 (heap
  # out-of-bounds read/write in dynaudnorm), both 9.2, are fixed on the 9.0
  # branch since 2026-11-24 and released in 9.0.3 (2026-11-27). nixpkgs,
  # master included, was still on 9.0.2 on 2026-12-17.
  #
  # Three builds of it are in the system: `ffmpeg` (under qtwebengine,
  # qtmultimedia, mpv, localsearch, alsa-plugins), and `ffmpeg-headless` in 64
  # and 32 bits (under PipeWire, chromaprint and the Battle.net Proton root).
  # nixploit reports only the first, because the headless package name matches
  # no advisory product, but it is the same source. A plain override would
  # recompile everything above them.
  #
  # 9.0.3 is a point release of the same branch: the libraries keep their
  # major.minor versions, and the store names keep their length (9.0.2 →
  # 9.0.3), which the rewrite needs. The 32-bit build skips its test suite,
  # which can't pass in a Nix build on nebula: Nix gives builds a 64 MiB stack
  # limit, glibc sizes thread stacks from it, and one stack per core on 24
  # threads no longer fits a 32-bit address space ("ff_frame_thread_encoder_init
  # failed", exit 245). The same binary passes on 8 cores or with an 8 MiB
  # limit, and the 64-bit builds run the whole suite.
  #
  # replaceDependencies builds only FFmpeg (three times), then copies every
  # dependent path and rewrites its references: about 175 paths and 4.8 GiB
  # of copies, nearly all of it above PipeWire. It also needs
  # import-from-derivation at eval time.
  #
  # ./hermes-agent.nix reads this list to hand Hermes the fixed build too.
  #
  # Once nixpkgs ships 9.0.3 or later the list goes empty (no swap, no
  # import-from-derivation) and a warning on every evaluation says to delete
  # this file. knowledge/decisions/ffmpeg-git-grafts.md
  configurations.nixos.nebula.module =
    { pkgs, lib, ... }:
    let
      fixedVersion = "9.0.3";
      isVulnerable =
        version: lib.versions.majorMinor version == "9.0" && lib.versionOlder version fixedVersion;
      needed = isVulnerable pkgs.ffmpeg.version;
      # 9.0.3 already contains the openapv 1.1 fix nixpkgs patches into every
      # 8.x and 9.x ("remove when >8.1.3 and >9.0.2"), so that patch goes.
      bump =
        ffmpeg:
        (ffmpeg.override {
          version = fixedVersion;
          hash = "sha256-fUMzz2nDZoVQsm7al4Ao7RJVVRXhL/PifyRHvmvwb3A=";
        }).overrideAttrs
          (old: {
            patches = builtins.filter (
              patch: !(lib.isDerivation patch && patch.name == "openapv-1.1-compat.patch")
            ) old.patches;
          });
      noCheck = ffmpeg: ffmpeg.overrideAttrs { doCheck = false; };
      # One pair per output of a build.
      swap =
        fix: ffmpeg:
        let
          fixed = fix (bump ffmpeg);
        in
        map (output: {
          oldDependency = ffmpeg.${output};
          newDependency = fixed.${output};
        }) ffmpeg.outputs;
    in
    {
      # The patched rewriter (flakes/replace-dependencies) while the graft is
      # on: it also rewrites compiler-garbled store paths, can't unsort a NAR,
      # and keeps package identity for nixploit. The check picks the value,
      # never the attribute name: nixpkgs.overlays can't depend on pkgs, and
      # an overlay's names can't depend on prev, or evaluation recurses.
      nixpkgs.overlays = [
        (final: prev: {
          replaceDirectDependencies =
            if isVulnerable prev.ffmpeg.version then
              (inputs.replace-dependencies.overlays.default final prev).replaceDirectDependencies
            else
              prev.replaceDirectDependencies;
        })
      ];
      system.replaceDependencies.replacements = lib.optionals needed (
        lib.concatMap (swap lib.id) [
          pkgs.ffmpeg
          pkgs.ffmpeg-headless
        ]
        ++ swap noCheck pkgs.pkgsi686Linux.ffmpeg-headless
      );
      warnings =
        lib.optional (!needed)
          "nixpkgs now ships ffmpeg ${pkgs.ffmpeg.version}, so the ffmpeg ${fixedVersion} graft is switched off. Delete modules/hosts/nebula/ffmpeg-graft.nix (see knowledge/decisions/ffmpeg-git-grafts.md).";
    };
}
