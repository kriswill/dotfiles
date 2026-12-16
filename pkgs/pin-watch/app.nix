# Keep the bundle independent of the CLI so a change to the checker doesn't
# recompile Swift or change Notification Center's sender.
{
  lib,
  stdenv,
  apple-sdk_27,
  swift,
  resvg,
  icnsify,
  rcodesign,
}:
stdenv.mkDerivation {
  name = "pin-watch-app";
  dontUnpack = true;
  nativeBuildInputs = [
    swift
    resvg
    icnsify
    rcodesign
  ];
  buildInputs = [ apple-sdk_27 ];
  infoPlist = lib.generators.toPlist { escape = true; } {
    CFBundleName = "Pin Watch";
    CFBundleExecutable = "PinWatch";
    CFBundleIdentifier = "org.nixos.pin-watch.viewer";
    CFBundleIconFile = "PinWatch.icns";
    CFBundlePackageType = "APPL";
    CFBundleShortVersionString = "1.0";
    CFBundleVersion = "1";
    LSMinimumSystemVersion = "14.0";
  };
  passAsFile = [ "infoPlist" ];
  buildPhase = ''
    swiftc -parse-as-library -O -target ${stdenv.hostPlatform.uname.processor}-apple-macosx14.0 \
      -module-cache-path "$TMPDIR/modules" -o PinWatch ${./PinWatch.swift}
    resvg ${./icon.svg} icon.png
    icnsify icon.png -o PinWatch.icns
  '';
  installPhase = ''
    app="$out/Applications/Pin Watch.app/Contents"
    mkdir -p "$app/MacOS" "$app/Resources"
    cp "$infoPlistPath" "$app/Info.plist"
    cp PinWatch "$app/MacOS/"
    cp PinWatch.icns "$app/Resources/"
  '';
  postFixup = ''rcodesign sign "$out/Applications/Pin Watch.app"'';
  meta.platforms = lib.platforms.darwin;
}
