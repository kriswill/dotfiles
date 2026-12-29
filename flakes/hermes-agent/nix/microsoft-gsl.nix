# Ours: TEMPORARY. microsoft-gsl does not compile on macOS since nixpkgs'
# default clang went from 21 to 23 (nixpkgs 08188e7, 2026-12-26). Its test
# suite builds with -Weverything -Werror, and clang 23 has new lifetime
# warnings. onnxruntime needs it, for Hermes's local transcription
# (faster-whisper, nix/python.nix), so it stopped mini's whole system.
#
# Same flag as the open NixOS/nixpkgs#607742, without that PR's move to GSL 5.
# The library is headers only: the flag reaches its tests, not its users.
#
# It is here and not in the dotfiles' overlays/ because this flake builds the
# package from its own `pkgs`, which no host overlay reaches. Linux, an older
# clang and a nixpkgs that has the flag itself keep their derivations. Delete
# this file, and its line in ../flake.nix, once nixpkgs has the fix.
{ inputs, ... }:
{
  perSystem =
    { system, ... }:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      inherit (pkgs) lib stdenv;
      flags = old: toString (old.env.NIX_CFLAGS_COMPILE or "");
    in
    lib.optionalAttrs
      (stdenv.hostPlatform.isDarwin && stdenv.cc.isClang && lib.versionAtLeast stdenv.cc.version "23")
      {
        _module.args.pkgs = pkgs.extend (
          _final: prev: {
            microsoft-gsl = prev.microsoft-gsl.overrideAttrs (
              old:
              lib.optionalAttrs (!lib.hasInfix "-Wno-error" (flags old)) {
                env = (old.env or { }) // {
                  NIX_CFLAGS_COMPILE = "${flags old} -Wno-error";
                };
              }
            );
          }
        );
      };
}
