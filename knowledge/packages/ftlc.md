---
type: Sub-flake
title: ftlc
description: 'FTLC, a C23/C++23 compiler with its own C and C++ libraries, as upstream''s release binary in nixpkgs'' cc-wrapper, with ftlcStdenv, runCommandFtlc and writeFtlc*Bin beside it so C and C++ can be built with it the way gccStdenv builds them.'
resource: flakes/ftlc/
tags: [sub-flake, package, compiler, build-support]
generated: { by: claude-code/opus-5.6, at: 2027-01-01T16:10:00-08:00 }
sources:
  - id: subflake-readme
    resource: ../../flakes/ftlc/README.md
    title: 'flakes/ftlc/README.md (use, differences from gccStdenv, the relocation hook, checks)'
  - id: ftlc-differences
    resource: https://github.com/rysana-os/ftlc/blob/master/docs/differences.md
    title: 'How FTLC differs from GCC and Clang (upstream)'
---

Like [replace-dependencies](replace-dependencies.md), this is mostly a build
helper: the functions are in `legacyPackages.<system>` and `overlays.default`,
and [`modules/packages.nix`](../../modules/packages.nix) re-exports only the
wrapped compiler. No host has the overlay or installs the compiler.

FTLC links nothing but its own objects, so every library a program uses has to
be built with `ftlcStdenv` as well, statically.[^ftlc-differences]

## Why overrideCC alone isn't enough

An FTLC object is source text plus the absolute path and hash of each header it
read, and the link reads those headers again. A library built with a plain
`overrideCC stdenv ftlc` installs fine and then fails in whatever links it,
because its private headers were in the build directory. `ftlcStdenv` adds a hook
that builds in a directory padded to the length of a path in the output, moves
the headers there, and swaps the two paths byte for byte.[^subflake-readme]

Alternatives passed over:

- **Parse and rewrite the objects.** It ties the hook to an internal format that
  changes with the compiler, which has had several releases a day.
- **Preprocess before compiling.** Each header would be copied into every object,
  and every file compiled in two steps.
- **Build inside the output.** `$out` would exist before `installPhase`, and
  plenty of packages run `mkdir $out`.

FTLC also applies only the first object's `-fmacro-prefix-map` at a link. Without
the env hook that passes each dependency's map on, `__FILE__` in a library puts
the library in the closure of every program that uses it.

## Testing it

On 2027-01-01 all seven checks passed on aarch64-darwin, on x86_64-linux
([nebula](../hosts/nebula.md)) and in the Mac's aarch64-linux builder. The
Mac's x86_64-linux builder can't run them: FTLC checks the CPU for XSAVEOPT, which
Rosetta lacks. [pin-watch](pin-watch.md) follows upstream's releases quietly.

Consumed by the root flake as a relative-path input — see the
[sub-flake extraction pattern](../patterns/subflake-extraction.md).

## Source

- Flake: [`flakes/ftlc/`](../../flakes/ftlc/)
- README: [`flakes/ftlc/README.md`](../../flakes/ftlc/README.md)

[^subflake-readme]: flakes/ftlc/README.md (use, differences from gccStdenv, the relocation hook, checks)
[^ftlc-differences]: How FTLC differs from GCC and Clang (upstream)
