# ftlc

[FTLC](https://github.com/rysana-os/ftlc), a C23 and C++23 compiler with its
own C and C++ libraries, packaged the way nixpkgs packages gcc.

| nixpkgs | here | |
| --- | --- | --- |
| `gcc-unwrapped` | `ftlc-unwrapped` | upstream's release binary |
| `gcc` | `ftlc` | the same in nixpkgs' cc-wrapper; also runs as `cc`, `gcc`, `c++`, `g++` |
| `gccStdenv` | `ftlcStdenv` | `ftlcStdenv.mkDerivation { … }` |
| `runCommandCC` | `runCommandFtlc` | |
| `writeCBin` | `writeFtlcCBin`, `writeFtlcCxxBin` | |

Systems: `x86_64-linux`, `aarch64-linux` and `aarch64-darwin`. Upstream calls
the last two experimental. The x86-64 compiler needs a CPU with AVX2 and
XSAVEOPT, which Rosetta doesn't have.

## Use

Everything is in `legacyPackages.<system>`, or on `pkgs` with
`overlays.default`.

```nix
let
  inherit (inputs.ftlc.legacyPackages.${system}) ftlcStdenv writeFtlcCxxBin;

  mylib = ftlcStdenv.mkDerivation {
    pname = "mylib";
    version = "1.0";
    src = ./mylib; # configure, CMake, or a Makefile that uses $CC and $CXX
  };
in
{
  app = ftlcStdenv.mkDerivation {
    name = "app";
    src = ./app;
    buildInputs = [ mylib ]; # adds its -I and -L; the Makefile says -lmylib
  };

  hello = writeFtlcCxxBin "hello" ''
    #include <print>
    int main() { std::println("hello"); }
  '';

  # A nixpkgs package with its compiler swapped
  zlib = pkgs.zlib.override {
    stdenv = ftlcStdenv;
    shared = false;
  };

  shell = pkgs.mkShell.override { stdenv = ftlcStdenv; } { buildInputs = [ mylib ]; };
}
```

`env.NIX_CFLAGS_COMPILE`, `hardeningDisable`, `NIX_DEBUG` and the rest work as
with gcc, because it is the same wrapper.

## What differs from gccStdenv

- **Every library has to be built with `ftlcStdenv` too.** FTLC links only its
  own objects: no `.so`, no `.dylib`, no `.a` from another compiler. It says so
  at the link.
- **Libraries are static.** The stdenv passes `--disable-shared`,
  `-DBUILD_SHARED_LIBS=OFF` and their like. A package that insists on a shared
  library fails; many nixpkgs packages have an argument for it, as zlib does. A
  library that needs another one should have it in `propagatedBuildInputs`.
- **Programs are one file** with nothing from the store in their closure.
- **No stripping.** FTLC's objects hold no machine code, and programs only have
  symbols with `-g`.
- **Less hardening.** FTLC doesn't have fortify, zerocallusedregs,
  strictflexarrays and some others, so the wrapper leaves them out. The list is
  in `unwrapped.nix`.
- **x86-64 programs need AVX2**, FTLC's default. For any x86-64 CPU, set
  `env.NIX_CFLAGS_COMPILE = "-march=x86-64"`.

What doesn't work, as of 0.6.2:

- Meson stops with `Unknown compiler(s): [['ftlc']]`.
- Of 14 nixpkgs packages tried on macOS, six built: bzip2, expat, libyaml, lz4,
  lzip and zlib. The others: cJSON (a lint its `-Werror` makes fatal), fmt
  (stdio functions), gzip (gnulib's `fpurge`), hello (nixpkgs gives it
  `-liconv`), jansson and lua (shared libraries), jsoncpp (a CMake export) and
  xxhash (inline assembly on arm64).
- Objects installed by `runCommandFtlc` keep pointing into its build directory.
  Use `mkDerivation` for libraries.

## How static libraries survive their build

An FTLC object isn't machine code. It is the source file's text plus the
absolute path and hash of each header it read, and the link reads those headers
again. In Nix the build directory is gone by then, so an installed library
would fail with:

```
'libz.a(adler32.o)' was compiled with '/build/…/zutil.h', which is gone: compile it again
```

`relocate-objects-hook.sh`, part of `ftlcStdenv`, prevents that:

1. Before unpacking, it enters a directory whose name is padded with
   underscores, so its path is exactly as long as
   `$out/share/ftlc-headers____`.
2. In the fixup phase, it finds the installed files that contain FTLC objects
   and copies the headers they name to that place in the output, along with the
   tree's directories and symlinks, which include paths may go through.
3. It replaces the one path with the other in those files. Both have the same
   length, so nothing in them moves, and the hook needn't know the format.

An object that needs a header from anywhere else outside the store fails the
build there, rather than the next one.

`__FILE__` would now name the library's output and pull it into the closure of
every program linked with it. `-fmacro-prefix-map` turns that path into
`/build/…`. FTLC applies only the first object's map at a link, so the hook
also adds each dependency's map to the flags of whoever uses it.

## The wrapper

`wrapper.nix` is nixpkgs' `wrapCCWith` without a libc, so that glibc's and the
macOS SDK's headers stay out of the search path. `cc-wrapper-hook.sh` runs
inside it and:

- drops what nixpkgs adds and FTLC rejects: `-B`, `-frandom-seed`, `-iframework`
- compiles `.c` files as C++ under the C++ names, as `g++` does
- puts the flags where `ftlc run` takes them, and refuses `ftlc upgrade`,
  `install` and `uninstall`
- limits FTLC's threads to `NIX_BUILD_CORES`; it takes every core otherwise

## Checks

`nix flake check ./flakes/ftlc` builds and runs C and C++ programs, a library
with a private header behind a symlink and a program that uses it, the
driver's names and subcommands, and expat (libtool), lz4 (CMake) and zlib from
nixpkgs with their own tests.

## Updating

In `unwrapped.nix`, set `version` and copy the three hashes from the release's
`checksums.txt`. Then run the checks: options FTLC rejects and the object format
may both change between releases.
