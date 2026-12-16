{
  lib,
  buildGo127Module,
  fetchFromGitHub,
  stdenv,
  llvm,
  pkg-config,
  resvg,
  vips,
  makeWrapper,
  zlib,
  bzip2,
  xz,
  zstd,
  fontconfig,
  freetype,
}:
# iv >= 0.15 needs go 1.27; nixpkgs' default buildGoModule is still 1.26
buildGo127Module rec {
  pname = "iv";
  # pin-watch: iv tags kenshaw/iv v*
  version = "0.17.3";

  src = fetchFromGitHub {
    owner = "kenshaw";
    repo = "iv";
    rev = "v${version}";
    hash = "sha256-QnWb2VFIZCKMZjf74kWbWIV22qr76ivgTSZkWknppJk=";
  };

  # xo/magic and xo/blitz carry prebuilt static archives (libmagic/, libblitz/)
  # inside their modules; `go mod vendor` drops non-Go dirs, so keep the module cache.
  proxyVendor = true;
  vendorHash = "sha256-Hoxpk/z0as0OlX2F2JjonOvS0Ii3UDvwKVs1FWq2B0c=";

  # xo/resvg and xo/blitz link bundled Rust staticlibs through `#cgo LDFLAGS:
  # -L<dir> -l<name>`, and those archives can carry LLVM bitcode (ELF
  # `.llvmbc`, Mach-O `__LLVM,__bitcode`). Go 1.27.4's cmd/go scans every -L
  # dir named in a #cgo directive and refuses archives with LTO sections
  # ("disallowed LTO section"), with no env override. Unpack the modules and
  # strip only those sections (a no-op on an archive without them); the machine
  # code is untouched, and iv links it statically as before. blitz ships one
  # module per platform, named macos-<arch>/linux-<arch>: macos-arm64 has a
  # single libblitz.a with bitcode, linux-amd64 has libblitz0.a and
  # libblitz1.a without it (stripping those is a byte-identical no-op).
  # postConfigure (not preBuild) so goModules, which inherits preBuild, keeps
  # its vendorHash; it runs after buildGoModule points GOPROXY at goModules.
  postConfigure = ''
    stripLto() {
      chmod -R u+w "$(dirname "$1")"
      llvm-objcopy ${
        if stdenv.hostPlatform.isDarwin then
          "--remove-section=__LLVM,__bitcode --remove-section=__LLVM,__cmdline"
        else
          "--remove-section=.llvmbc --remove-section=.llvmcmd"
      } "$1"
    }
    goos="$(go env GOOS)" goarch="$(go env GOARCH)"
    blitzMod="github.com/xo/blitz/libblitz/''${goos/darwin/macos}-$goarch"
    go mod download github.com/xo/resvg "$blitzMod"
    stripLto "$(go list -m -f '{{.Dir}}' github.com/xo/resvg)/libresvg/''${goos}_$goarch/libresvg.a"
    for a in "$(go list -m -f '{{.Dir}}' "$blitzMod")"/*.a; do stripLto "$a"; done
  '';

  buildInputs = [
    zlib
    bzip2
    xz
    zstd
    fontconfig
    freetype
    resvg
    vips
  ];

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${version}"
    "-X main.name=${pname}"
  ];

  trimpath = true;
  # decode tests render HTML/markdown through blitz, whose http client needs network
  doCheck = false;
  # env.CGO_LD_FLAGS = "-L ${resvg}/lib -lresvg";
  nativeBuildInputs = [
    pkg-config
    llvm # llvm-objcopy, see postConfigure
    vips
    makeWrapper
  ];

  postFixup = ''
    wrapProgram $out/bin/${pname} \
      --set LD_LIBRARY_PATH ${resvg}/lib \
      --set DYLD_LIBRARY_PATH ${resvg}/lib
  '';
  meta = {
    description = "A command-line image viewer using terminal graphics";
    homepage = "https://github.com/kenshaw/iv";
    license = lib.licenses.mit;
    maintainers = [ { github = "kriswill"; } ];
  };
}
