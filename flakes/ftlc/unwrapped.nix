# Upstream's release binary: one static executable with its C and C++ libraries
# inside. The hashes are release 0.6.2's checksums.txt, as published.
{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  # pin-watch: ftlc release rysana-os/ftlc * quiet
  version = "0.6.2";
  assets = {
    x86_64-linux = {
      name = "ftlc-x64-linux";
      sha256 = "67616cd9ab90d3e6ac9d6ac946d29fc38cf2ae6886465ee05f58a2b10b506d68";
    };
    aarch64-linux = {
      name = "ftlc-a64-linux";
      sha256 = "6d856ee44332223061b4c559b2f54d5510e0407d660e20d5649019a7e4adeed6";
    };
    aarch64-darwin = {
      name = "ftlc-a64-macos";
      sha256 = "3f081ea65947327bc62a0c39e0326e93cad166b48c94a3a820c9c88a1a7d5bd2";
    };
  };
  inherit (stdenvNoCC.hostPlatform) system;
  asset = assets.${system} or (throw "ftlc: upstream has no release binary for ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "ftlc";
  inherit version;

  src = fetchurl {
    url = "https://github.com/rysana-os/ftlc/releases/download/${version}/${asset.name}";
    inherit (asset) sha256;
  };

  dontUnpack = true;
  # Signed on macOS, and static on Linux: there is nothing to fix up.
  dontFixup = true;

  # ftlc++ is only a name: cc-wrapper tells the C++ driver from the C one by it.
  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/ftlc"
    ln -s ftlc "$out/bin/ftlc++"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/ftlc" --version | grep -F "ftlc ${version} "
    runHook postInstallCheck
  '';

  passthru = {
    # What cc-wrapper and packages ask a compiler. FTLC takes GCC's options and
    # defines __GNUC__ as 16.
    isGNU = true;
    langC = true;
    langCC = true;
    # Hardening FTLC has no code for. It warns about most of these on every
    # compile and rejects -fstrict-flex-arrays. (-fPIC only defines macros; -pie
    # is what makes a position-independent program.)
    hardeningUnsupportedFlagsByTargetPlatform =
      targetPlatform:
      [
        "fortify"
        "fortify3"
        "glibcxxassertions"
        "libcxxhardeningextensive"
        "libcxxhardeningfast"
        "pacret"
        "pic"
        "shadowstack"
        "strictflexarrays1"
        "strictflexarrays3"
        "trivialautovarinit"
        "zerocallusedregs"
      ]
      ++ lib.optional (!targetPlatform.isx86_64) "stackprotector";
  };

  meta = {
    description = "Fast C23 and C++23 compiler with its own runtime and library";
    homepage = "https://rysana.com/ftlc";
    downloadPage = "https://github.com/rysana-os/ftlc/releases";
    changelog = "https://github.com/rysana-os/ftlc/releases/tag/${version}";
    license = with lib.licenses; [
      mit
      asl20
      llvm-exception
    ];
    mainProgram = "ftlc";
    platforms = lib.attrNames assets;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
