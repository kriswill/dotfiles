_final: prev: {
  # TEMPORARY — gfxstream does not compile on macOS since nixpkgs' default
  # clang went from 21 to 23 (nixpkgs 08188e7, 2026-12-26). MacNative.m
  # declares a pointer to an IOSurfaceRef, which is a pointer already; that
  # was a warning and is an error now. It takes podman-desktop with it
  # (through krunkit, libkrun-efi and rutabaga_gfx), so every Mac.
  # Same change as the open NixOS/nixpkgs#607718. It switches itself off once
  # nixpkgs' own postPatch touches that file; delete this one then.
  gfxstream =
    if
      prev.stdenv.hostPlatform.isDarwin
      && !prev.lib.hasInfix "MacNative.m" (prev.gfxstream.postPatch or "")
    then
      prev.gfxstream.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace host/gl/glestranslator/EGL/MacNative.m \
            --replace-fail 'IOSurfaceRef* surface = (IOSurfaceRef*)iosurface;' \
                           'IOSurfaceRef surface = (IOSurfaceRef)iosurface;'
        '';
      })
    else
      prev.gfxstream;
}
