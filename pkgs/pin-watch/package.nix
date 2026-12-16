{
  lib,
  stdenv,
  callPackage,
  runCommandLocal,
  writeShellApplication,
  bun,
  gitMinimal,
}:
let
  app = callPackage ./app.nix { };
  cli = writeShellApplication {
    name = "pin-watch";
    runtimeInputs = [
      bun
      gitMinimal
    ];
    text =
      lib.optionalString stdenv.hostPlatform.isDarwin ''
        export PIN_WATCH_APP="${app}/Applications/Pin Watch.app"
      ''
      + ''exec bun run ${./main.ts} "$@"'';
  };
in
if !stdenv.hostPlatform.isDarwin then
  cli
else
  runCommandLocal "pin-watch" { meta.mainProgram = "pin-watch"; } ''
    mkdir -p "$out/Applications"
    ln -s ${cli}/bin "$out/bin"
    ln -s "${app}/Applications/Pin Watch.app" "$out/Applications/"
  ''
