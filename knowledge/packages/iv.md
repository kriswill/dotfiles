---
type: Nix Package
title: Iv
description: Terminal image viewer built for both platforms with Go 1.27 and the bundled Blitz renderer.
resource: pkgs/iv.nix
tags: [package]
generated: { by: openai/codex, at: 2026-12-17T09:23:53-08:00 }
sources:
  - id: upstream
    resource: https://github.com/xo/iv/blob/v0.24.5/go.mod
    title: iv 0.24.5 Go dependencies
---

The [iv module](../modules/iv.md) installs the [package](../../pkgs/iv.nix)
on both platforms. Version 0.24.5 uses `xo/okage` for SVG instead of
`xo/resvg`.[^upstream] No resvg library or loader-path wrapper is needed.

## Build notes

`proxyVendor` keeps the static archives in xo/magic and xo/blitz that
`go mod vendor` would drop. Go 1.27.4 rejects LLVM bitcode in archives
on a cgo library path. The macOS Blitz archive carries it, so
`postConfigure` strips just those sections from the current platform’s
Blitz archives, leaving the machine code intact. This runs after GOPROXY
points at the module cache, not in `preBuild`, which the `goModules`
derivation would inherit.

[^upstream]: iv 0.24.5 Go dependencies
