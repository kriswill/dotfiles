---
title: 'Testing a Linux build from k: "Could not resolve host" in the builder VM, and x86_64 programs that need newer CPU features'
id: n-a34cbe19a5
kind: how-it-works
date: 2027-01-01
source:
  - session on k, 2027-01-01 (flakes/ftlc)
  - Kris, 2027-01-01 ("you can use nebula to test x86_64 linux")
see-also: n-ef6d94773c
---

k builds `aarch64-linux` and `x86_64-linux` itself, in Determinate's builder VM (`nix config show external-builders`). Two limits:

- The VM has no DNS, so `fetchurl` of something no cache has fails with `curl: (6) Could not resolve host`. Fetch it on the Mac first, under the same name: `nix-prefetch-url --name <name> <url> <sha256>`. The store path is the same.
- x86_64 runs under Rosetta, which lacks XSAVEOPT. A program that checks for it refuses to start (FTLC: `this build needs a CPU with AVX2 and BMI2 … missing: XSAVEOPT`).

For real x86_64, use nebula; no commit or push needed: send a tarball of the sub-flake with `hc file write --on nebula`, then run `hc exec --on nebula 'nix flake check path:/tmp/<dir>/<flake>'`. Then delete the directory.
