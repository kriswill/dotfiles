{ inputs, ... }:
{
  # Swap FFmpeg 9.1 into nebula's system in place of 9.0.2, without
  # rebuilding what depends on it. The fixed build is `next` in
  # lib/ffmpeg-fix.nix, which says why 9.1 can stand in for 9.0 and why it is
  # named 9.1.0. The Macs stay on 9.0.3 (modules/darwin/ffmpeg-fix.nix).
  #
  # History: the graft began on 2026-12-17 with 9.0.3, for CVE-2026-135736
  # (heap out-of-bounds write in the deband filter's coupling command) and
  # CVE-2026-135743 (heap out-of-bounds read/write in dynaudnorm), both 9.2.
  # It moved to 9.1 on 2026-12-18: 44 more advisories are recorded as fixed
  # "before 9.1", nixpkgs was still on 9.0.2, and 9.1 was only in
  # staging-next.
  #
  # Three builds of it are in the system: `ffmpeg` (under qtwebengine,
  # qtmultimedia, mpv, localsearch, alsa-plugins), and `ffmpeg-headless` in 64
  # and 32 bits (under PipeWire, chromaprint and the Battle.net Proton root).
  # nixploit reports only the first, because the headless package name matches
  # no advisory product, but it is the same source. A plain override would
  # recompile everything above them.
  #
  # The 32-bit build skips its test suite, which can't pass in a Nix build on
  # nebula: Nix gives builds a 64 MiB stack limit, glibc sizes thread stacks
  # from it, and one stack per core on 24 threads no longer fits a 32-bit
  # address space ("ff_frame_thread_encoder_init failed", exit 245). The same
  # binary passes on 8 cores or with an 8 MiB limit, and the 64-bit builds
  # run the whole suite.
  #
  # replaceDependencies builds only FFmpeg (three times), then copies every
  # dependent path and rewrites its references: about 175 paths and 4.8 GiB
  # of copies, nearly all of it above PipeWire. It also needs
  # import-from-derivation at eval time.
  #
  # ./hermes-agent.nix reads this list to hand Hermes the fixed build too.
  #
  # Each build is judged by its own version: one that nixpkgs has moved past
  # the 9.0 line is left alone. Once all three are there the list goes
  # empty (no swap, no import-from-derivation) and a warning on every
  # evaluation says what to delete. knowledge/decisions/ffmpeg-git-grafts.md
  configurations.nixos.nebula.module =
    { pkgs, lib, ... }:
    let
      inherit ((import ../../../lib/ffmpeg-fix.nix { inherit lib; }).next) fixedVersion isVulnerable bump;
      noCheck = ffmpeg: ffmpeg.overrideAttrs { doCheck = false; };
      # One pair per output of a build, and none for a build that is not
      # vulnerable.
      swap =
        fix: ffmpeg:
        let
          fixed = fix (bump ffmpeg);
        in
        lib.optionals (isVulnerable ffmpeg.version) (
          map (output: {
            oldDependency = ffmpeg.${output};
            newDependency = fixed.${output};
          }) ffmpeg.outputs
        );
      replacements =
        lib.concatMap (swap lib.id) [
          pkgs.ffmpeg
          pkgs.ffmpeg-headless
        ]
        ++ swap noCheck pkgs.pkgsi686Linux.ffmpeg-headless;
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
            if isVulnerable prev.ffmpeg.version || isVulnerable prev.ffmpeg-headless.version then
              (inputs.replace-dependencies.overlays.default final prev).replaceDirectDependencies
            else
              prev.replaceDirectDependencies;
        })
      ];
      system.replaceDependencies = { inherit replacements; };
      warnings =
        lib.optional (replacements == [ ])
          "nixpkgs now ships ffmpeg ${pkgs.ffmpeg.version}, so the ffmpeg ${fixedVersion} graft is switched off. Delete modules/hosts/nebula/ffmpeg-graft.nix, and lib/ffmpeg-fix.nix once modules/darwin/ffmpeg-fix.nix is gone too (see knowledge/decisions/ffmpeg-git-grafts.md).";
    };
}
