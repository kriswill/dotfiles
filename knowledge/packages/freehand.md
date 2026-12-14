---
type: Nix Package
title: Freehand
description: 'Agent harness that leaves the decisions to the model, including what stays in its context.'
resource: flakes/freehand
tags: [package]
generated: { by: okflight/0.5.0, at: 2026-12-13T05:09:07+00:00 }
---

Agent harness that leaves the decisions to the model, including what stays in its context.

Added per the [add-package playbook](../playbooks/add-package.md).

## Build notes

- Microsoft's FreeHand (`freehand-ai` on PyPI, MIT), built from the upstream
  tag with `buildPythonApplication`, in its own sub-flake
  (`flakes/freehand`). Hosts install it with `programs.freehand.enable`
  (one module for NixOS and nix-darwin, re-exported by
  `modules/{nixos,darwin}/freehand.nix`); nebula, k and SOC-Kris-Williams
  do (the Macs since 2026-12-14); mini does not.
  There is no `pkgs.freehand` overlay: the module builds it from the host's
  pkgs.
- FreeHand requires `anthropic>=1.13,<2` and nixpkgs ships 2.x, so the
  package builds its own `anthropic` 1.13.0 (nixpkgs' derivation with the
  version and source swapped, tests off). It is in this package's closure
  only. Drop it once upstream accepts 2.x. `rich` and `prompt_toolkit` come
  from nixpkgs.
- `postFixup` moves the real script to `libexec/freehand/freehand`, so the
  process is called `freehand` and not `.freehand-wrapped`.
- The Herdr app shows it with its name and icon through the stowed
  `programs.json` (`home/herdr-app`). That needs `"interpreters":
  ["python3.14"]` there: the process is Python running the script, and
  without it the app shows a generic program. Checked on nebula 2026-12-12
  with app 0.1.19. The name follows nixpkgs' default Python, so it needs
  changing when that moves to 3.15.
- `freehand update` (upgrade through uv, pipx or pip) does not apply to this
  build: bump `version` and the hash in `flakes/freehand/package.nix`
  (steps in the sub-flake's README).
- Its state is `~/.freehand`; sign in with `freehand login`.
- The [Herdr activity patch](../decisions/freehand-herdr-status.md) reports
  interactive turns for the Agents list, separately from icon registration.
  `programs.freehand.herdrStatus.enable` (or the `freehand-herdr` package)
  turns it on; in this repo it defaults to `programs.herdr-core.enable`, so
  every host that runs Herdr gets it. A turn that ends without a reply
  reports `error`.
- **TEMPORARY:** `openrouter-attribution.patch`, in every build, is upstream's
  open PR [#589](https://github.com/microsoft/FreeHand/pull/589). Requests to
  `openrouter.ai` carry `HTTP-Referer`, `X-OpenRouter-Title: Freehand` and
  `X-OpenRouter-Categories: cli-agent`, so OpenRouter credits the usage to
  FreeHand instead of listing it as Unknown. 0.1.5 has no setting for request
  headers. Drop the patch once a release includes #589. How to check it
  without reaching OpenRouter: the sub-flake's README.

## Source

- Sub-flake: [`flakes/freehand`](../../flakes/freehand/README.md) ([`package.nix`](../../flakes/freehand/package.nix), [`module.nix`](../../flakes/freehand/module.nix))
- Version at last scaffold: `0.1.5`
