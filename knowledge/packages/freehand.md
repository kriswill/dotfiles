---
type: Nix Package
title: FreeHand
description: 'Microsoft’s agent harness, packaged for macOS and NixOS with a terminal connection picker, OpenRouter fixes and optional Herdr status reporting.'
resource: flakes/freehand
tags: [package]
generated: { by: openai/codex, at: 2026-12-17T09:21:51-08:00 }
sources:
  - id: connections
    resource: https://raw.githubusercontent.com/microsoft/FreeHand/v0.2.0/docs/config.md
    title: FreeHand 0.2.0 — Models settings
  - id: openrouter-models
    resource: https://openrouter.ai/docs/api/api-reference/models/get-models
    title: OpenRouter — List all models and their properties
---

## Switch between saved connections

`freehand -s` (`--select-provider`) opens a [filterable terminal picker](../../flakes/freehand/select-provider.patch).
Enter switches FreeHand’s default for new sessions; Esc cancels. Plain
`freehand` uses the last choice. To distinguish personal and work accounts
on one provider, name the connections in `freehand web` → **Settings → Models**
and give each its own credential settings and default model.[^connections]

`/provider` uses the same picker **between turns**. `/status` shows the
session’s actual connection, which may differ from the default. Confirming
**Switch** changes both, without logging out or starting a new session.
The next message sends prior context, including tool results and images,
to the new connection. For a clean boundary use `freehand -s` instead.

Since 0.2.0 upstream's `/model` moves a conversation too, to a model of
another connection, without asking and without changing the default. The patch
now uses that code and adds the picker by name, the confirmation, the new
default and a check that stops another window on the session from sending to
the connection it left. The [offline test](../../flakes/freehand/select-provider-test.py)
checks cancellation, conversion, resume and stale windows.

## Wrong context sizes on OpenRouter

FreeHand 0.2.0 takes context windows from a daily models.dev catalog and keeps
the smallest any reseller lists: too small for 181 of OpenRouter’s 493 models on
2026-12-26. It discards the `context_length` in OpenRouter’s own
list.[^openrouter-models] Both packages [patch discovery](../../flakes/freehand/openrouter-context.patch)
to keep OpenRouter’s limits by model ID, over the catalog’s, and to correct the
running session when the background request completes. Configured limits win.
Before a first headless run, `freehand models` populates the cache without
starting a conversation. See the [offline check](../../flakes/freehand/openrouter-context-test.py).

## Sudo in Herdr

The [Askpass patch](../../flakes/freehand/herdr-askpass.patch) lets sudo in
the interactive agent's Bash tool ask for approval through the connected
[Herdr dialog](../decisions/herdr-askpass-sudo-where-you-are.md). Run the
agent on the target host. A separate terminal has its own TTY, and an SSH
command or a bare `hc exec` may lack the target's Herdr terminal identity.

The helper must be executable in the system profile. FreeHand only supplies
missing defaults in the Bash child, under the configured shell environment
policy. No global export, no change to the plain build, no opt-in for
headless or coordinator-launched agents. The [package test](../../flakes/freehand/herdr-askpass-test.py)
uses a harmless child command, not a password prompt.

## Build notes

- Microsoft's FreeHand (`freehand-ai` on PyPI, MIT), built from the upstream
  tag with `buildPythonApplication`, in its own sub-flake
  (`flakes/freehand`). Hosts install it with [`programs.freehand.enable`](../modules/freehand.md)
  (one module for NixOS and nix-darwin, re-exported by
  `modules/{nixos,darwin}/freehand.nix`); [nebula](../hosts/nebula.md),
  [mini](../hosts/mini.md), [k](../hosts/k.md) and
  [SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md) do.
  There is no `pkgs.freehand` overlay: the module builds it from the host's
  pkgs.
- FreeHand requires `anthropic>=1.13,<2` and nixpkgs ships 2.x, so the
  package builds its own `anthropic` 1.17.0 (nixpkgs' derivation with the
  version and source swapped, tests off). It is in this package's closure
  only. Drop it once upstream accepts 2.x. `rich`, `prompt_toolkit` and
  `pillow` come from nixpkgs (since 0.1.6 it resizes large image attachments in the
  terminal with `pillow>=13`).
- Since 0.1.6 a provider's own key (`OPENAI_API_KEY`, `ANTHROPIC_API_KEY`)
  goes only to that provider's own address. A connection with another
  `api_base` must name its key (`api_key_env`), and API and HTTP MCP URLs
  must be final: redirects are no longer followed. The OpenRouter preset
  names `OPENROUTER_API_KEY`, so the [OpenRouter key](../modules/openrouter-api.md)
  on the Macs is unaffected.
- On this repo's hosts it is built on `pkgs.pythonFixes.packages`, not
  the plain `python3Packages`: [Python Fixes](../modules/python-fixes.md)
  (fixed httpx2, pydantic and opentelemetry-api, and a truststore without
  its bogus dependencies, which takes the closure from 77 paths to 53).
  `modules/{nixos,darwin}/freehand.nix` set `programs.freehand.package`
  for that. The sub-flake alone builds on its own nixpkgs, unfixed.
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
  reports `error`. In this build **F4** opens or backs out of a question;
  Herdr keeps F2 for tab rename. Enter submits and F3 skips. The plain
  package still uses F2. See the [keyboard test](../../flakes/freehand/herdr-status-test.py).
- **TEMPORARY:** `openrouter-attribution.patch`, in every build, is upstream's
  open PR [#589](https://github.com/microsoft/FreeHand/pull/589). Requests to
  `openrouter.ai` carry `HTTP-Referer`, `X-OpenRouter-Title: Freehand` and
  `X-OpenRouter-Categories: cli-agent`, so OpenRouter credits the usage to
  FreeHand instead of listing it as Unknown. 0.2.0 has no setting for request
  headers. Drop the patch once a release includes #589. How to check it
  without reaching OpenRouter: the sub-flake's README.

## Source

- Sub-flake: [`flakes/freehand`](../../flakes/freehand/README.md) ([`package.nix`](../../flakes/freehand/package.nix), [`module.nix`](../../flakes/freehand/module.nix))
- Version at last scaffold: `0.2.0`

[^openrouter-models]: [OpenRouter — List all models and their properties](https://openrouter.ai/docs/api/api-reference/models/get-models).

[^connections]: [FreeHand 0.2.0 — Models settings](https://raw.githubusercontent.com/microsoft/FreeHand/v0.2.0/docs/config.md).
