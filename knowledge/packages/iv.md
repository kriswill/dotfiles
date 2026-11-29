---
type: Nix Package
title: Iv
description: 'A command-line image viewer using terminal graphics; links the bitcode-stripped resvg archive bundled with xo/resvg.'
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

## Source

- Package: [`pkgs/iv.nix`](../../pkgs/iv.nix)
- Version at last scaffold: `0.17.3`
