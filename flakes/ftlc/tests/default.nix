# What a consumer relies on. Each check builds with the sub-flake's own
# functions and runs the result.
{ pkgs, ftlcPackages }:
let
  inherit (pkgs) lib;
  inherit (ftlcPackages)
    ftlc
    ftlcStdenv
    runCommandFtlc
    writeFtlcCBin
    writeFtlcCxxBin
    ;

  expect =
    name: program: expected:
    pkgs.runCommand "ftlc-${name}" { } ''
      actual=$(${program})
      if [[ "$actual" != ${lib.escapeShellArg expected} ]]; then
        echo "expected ${expected}, got: $actual" >&2
        exit 1
      fi
      touch $out
    '';

  # A static library whose objects say __FILE__ and read a header it doesn't
  # install, by an include path that goes through `..` and a symlink.
  counter = ftlcStdenv.mkDerivation {
    pname = "counter";
    version = "1.0";
    src = ./counter;
    outputs = [
      "out"
      "dev"
    ];
    buildPhase = ''
      runHook preBuild
      src_dir=$PWD
      mkdir build
      ln -s "$src_dir/private" build/include
      (cd build && $CXX -I../build/include -c "$src_dir/counter.cpp" -o counter.o)
      $AR rcs libcounter.a build/counter.o
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm644 libcounter.a -t $out/lib
      install -Dm644 counter.h -t $dev/include
      runHook postInstall
    '';
  };

  # Only buildInputs and -l, as with any library.
  countdown = ftlcStdenv.mkDerivation {
    name = "countdown";
    src = ./countdown.cpp;
    dontUnpack = true;
    buildInputs = [ counter ];
    buildPhase = ''
      runHook preBuild
      $CXX $src -lcounter -o countdown
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 countdown -t $out/bin
      runHook postInstall
    '';
    # The program is one static file: no library, no header, no compiler.
    allowedReferences = [ ];
  };

  zlibUser =
    runCommandFtlc "zlib-user"
      {
        buildInputs = [
          (pkgs.zlib.override {
            stdenv = ftlcStdenv;
            shared = false;
          })
        ];
        allowedReferences = [ ];
      }
      ''
        mkdir -p $out/bin
        $CC ${./zlib-user.c} -lz -o $out/bin/zlib-user
      '';
in
{
  c = expect "c" (lib.getExe (
    writeFtlcCBin "hello-c" ''
      #include <stdio.h>
      int main(void) { printf("C %ld\n", __STDC_VERSION__); }
    ''
  )) "C 202311";

  cxx = expect "cxx" (lib.getExe (
    writeFtlcCxxBin "hello-cxx" ''
      #include <print>
      #include <vector>
      int main() { std::println("C++ {}", std::vector{1, 2, 3}); }
    ''
  )) "C++ [1, 2, 3]";

  library = expect "library" "${countdown}/bin/countdown" "3 2 1 from /build/counter/counter.cpp";

  # The names build systems call a compiler by, and the driver's subcommands.
  driver = runCommandFtlc "ftlc-driver" { } ''
    [[ "$CC $CXX" == "ftlc ftlc++" ]]
    echo 'int main(void) { return sizeof(char) != sizeof(char); }' > ok.c
    for cc in cc gcc ftlc c++ g++ ftlc++; do
      [[ "$(command -v $cc)" == ${ftlc}/bin/* ]]
      $cc -O2 ok.c -o ok
      ./ok
    done

    # A .c file is C++ to the C++ driver only, also among other inputs.
    echo '#ifndef __cplusplus
    #error C
    #endif
    extern "C" int lang() { return 0; }' > lang.c
    echo 'extern "C" int lang(); int main() { return lang(); }' > main.cpp
    g++ lang.c main.cpp -o lang
    ./lang
    g++ -c lang.c -o lang.o
    g++ main.cpp lang.o -o lang
    ./lang
    if gcc -c lang.c -o lang.o; then exit 1; fi

    echo 'int main(int n, char** v) { return n != 3 || v[1][0] != 45; }' > args.cpp
    ftlc run -O0 args.cpp -L/x two
    if ftlc upgrade; then exit 1; fi
    touch $out
  '';

  # nixpkgs packages with their compiler swapped, and their own tests run:
  # libtool, CMake, and zlib's handwritten configure script.
  expat = pkgs.expat.override { stdenv = ftlcStdenv; };
  lz4 = pkgs.lz4.override { stdenv = ftlcStdenv; };
  zlib = expect "zlib" "${zlibUser}/bin/zlib-user" "round trip";
}
