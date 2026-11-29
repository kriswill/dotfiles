---
type: Nix Package
title: Iv
description: 'A command-line image viewer using terminal graphics; links the bitcode-stripped resvg and blitz archives bundled with xo/resvg and xo/blitz.'
resource: pkgs/iv.nix
tags: [package]
generated: { by: okflight/0.4.0, at: 2026-11-29T13:30:00-08:00 }
---

A command-line image viewer using terminal graphics.

Added per the [add-package playbook](../playbooks/add-package.md).

## Build notes

- Builds with Go 1.27 (`buildGo127Module`) and `proxyVendor`: the
  xo/magic, xo/blitz and xo/resvg modules ship prebuilt static archives
  that `go mod vendor` would drop.
- resvg is linked statically from xo/resvg's bundled `libresvg.a`
  (v0.48.1 in xo/resvg v0.8.0), not from nixpkgs' resvg. The `resvg`
  build input and the `LD_LIBRARY_PATH` wrapper are leftovers: the binary
  needs no `libresvg.so`.
- Go 1.27.4 (from nixpkgs `f684076`) makes cmd/go reject archives with LLVM bitcode in any `-L`
  directory named by a `#cgo LDFLAGS` directive ("disallowed LTO section"),
  and nothing in the environment turns that off. The bundled Rust archive has
  bitcode (ELF `.llvmbc`/`.llvmcmd`, Mach-O `__LLVM,__bitcode`/`__cmdline`),
  so `postConfigure` unpacks the module and strips those sections with
  `llvm-objcopy` before the build. It is `postConfigure` rather than
  `preBuild` because buildGoModule's `goModules` inherits `preBuild`, and
  that would risk the `vendorHash`. Verified 2026-11-29: Go's markers go to
  zero in all three archives with every member kept, and the nebula build
  renders SVG.
- xo/blitz hits the same check on macOS. It ships one module per platform
  (`libblitz/macos-arm64`, `libblitz/linux-amd64`, …). On macos-arm64 it
  has a single `libblitz.a` with `__LLVM,__bitcode`. On linux-amd64 it has
  `libblitz0.a` and `libblitz1.a` with no bitcode, which is why nebula built
  without the strip. `postConfigure` strips every `*.a` in the current
  platform's blitz module; on Linux that leaves the archives byte-identical.
  Verified 2026-11-29: mini builds and `iv --version` runs, and the
  `goModules` output path is unchanged.

## Source

- Package: [`pkgs/iv.nix`](../../pkgs/iv.nix)
- Version at last scaffold: `0.17.3`
