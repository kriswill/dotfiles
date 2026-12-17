{
  lib,
  stdenv,
  fetchurl,
}:

stdenv.mkDerivation rec {
  pname = "kitten";
  # pin-watch: kitten release kovidgoyal/kitty v*
  version = "0.51.1";

  src =
    fetchurl
      {
        aarch64-darwin = {
          url = "https://github.com/kovidgoyal/kitty/releases/download/v${version}/kitten-darwin-arm64";
          hash = "sha256-I6sFDdAUPaCUwB8fy7d3zkcLU86WwF43mMlKkPyp1Ec=";
        };
        x86_64-linux = {
          url = "https://github.com/kovidgoyal/kitty/releases/download/v${version}/kitten-linux-amd64";
          hash = "sha256-CGp2dGTBy7vpPtD81lYEfZdx+2t50wzQD1qB+NJSXR0=";
        };
      }
      .${stdenv.hostPlatform.system};

  dontUnpack = true;
  dontBuild = true;
  dontConfigure = true;

  installPhase = ''
    runHook preInstall
    install -D $src $out/bin/kitten
    runHook postInstall
  '';

  meta = with lib; {
    description = "Kitten - A collection of small, useful programs for the kitty terminal";
    homepage = "https://github.com/kovidgoyal/kitty";
    license = licenses.gpl3Only;
    platforms = [
      "aarch64-darwin"
      "x86_64-linux"
    ];
    maintainers = [ ];
    mainProgram = "kitten";
  };
}
