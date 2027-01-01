# nixpkgs' stdenv with ftlc as its compiler: ftlcStdenv.mkDerivation is used
# like gccStdenv.mkDerivation.
{
  lib,
  stdenv,
  overrideCC,
  stdenvAdapters,
  makeSetupHook,
  ftlc,
}:
let
  relocateObjectsHook = makeSetupHook {
    name = "ftlc-relocate-objects-hook";
  } ./relocate-objects-hook.sh;
in
lib.pipe (overrideCC stdenv ftlc) [
  # FTLC writes no shared libraries, so ask build systems for static ones.
  stdenvAdapters.makeStaticLibraries

  # Neither tool has anything to do: FTLC's objects hold no machine code, and
  # its programs are static, with symbols only when -g asks for them.
  (stdenvAdapters.addAttrsToDerivation {
    dontStrip = true;
    dontPatchELF = true;
  })

  (
    self:
    self.override (old: {
      # On macOS this is the SDK with its libiconv and friends: dylibs FTLC
      # can't link, whose headers would tell configure scripts otherwise.
      extraBuildInputs = [ ];
      extraNativeBuildInputs = (old.extraNativeBuildInputs or [ ]) ++ [ relocateObjectsHook ];
    })
  )
]
