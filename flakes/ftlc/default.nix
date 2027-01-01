# The FTLC counterparts of nixpkgs' gcc attributes:
#
#   gcc-unwrapped  ftlc-unwrapped    upstream's release binary
#   gcc            ftlc              the same in nixpkgs' cc-wrapper
#   gccStdenv      ftlcStdenv        ftlcStdenv.mkDerivation { … }
#   runCommandCC   runCommandFtlc
#   writeCBin      writeFtlcCBin, writeFtlcCxxBin
{ pkgs }:
let
  # writeCBin with the language as an argument.
  writeBin =
    lang: pname: code:
    runCommandFtlc pname
      {
        inherit pname code;
        preferLocalBuild = true;
        allowSubstitutes = false;
        __structuredAttrs = true;
        meta.mainProgram = pname;
      }
      ''
        mkdir -p "$out/bin"
        printf '%s' "$code" > code
        $CC -x ${lang} code -o "$out/bin/$pname"
      '';

  ftlc-unwrapped = pkgs.callPackage ./unwrapped.nix { };
  ftlc = pkgs.callPackage ./wrapper.nix { inherit ftlc-unwrapped; };
  ftlcStdenv = pkgs.callPackage ./stdenv.nix { inherit ftlc; };

  runCommandFtlc =
    name: env:
    pkgs.runCommandWith {
      inherit name;
      stdenv = ftlcStdenv;
      derivationArgs = env;
    };
in
{
  inherit
    ftlc-unwrapped
    ftlc
    ftlcStdenv
    runCommandFtlc
    ;
  writeFtlcCBin = writeBin "c";
  writeFtlcCxxBin = writeBin "c++";
}
