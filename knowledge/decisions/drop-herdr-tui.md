---
type: Decision
title: Drop the herdr TUI and Keep Only the Herdr App and hc
description: 'The herdr terminal multiplexer TUI (our kriswill/herdr fork, programs.herdr-cli), herdr-nav and the home/herdr stow package are removed because upstream stopped maintaining the TUI; Herdr''s desktop app and herdr-core (hc) are what every host runs, with herdr-md now on the Macs too and dotbar in a module of its own.'
tags: [herdr, tooling]
status: stable
generated: { by: claude-code/fable-5.2, at: 2026-12-05T12:20:00-08:00 }
sources:
  - id: subflake-readme
    resource: ../../flakes/herdr/README.md
    title: 'flakes/herdr/README.md ("The herdr TUI is gone", outputs, modules)'
---

**Where:** [herdr](../modules/herdr.md), [herdr sub-flake](../packages/herdr.md),
[dotbar](../packages/dotbar.md). Ends
[vim-aware-pane-navigation](vim-aware-pane-navigation.md) for herdr and the
tab-bar records [herdr-ansi-tab-bar-entries](herdr-ansi-tab-bar-entries.md),
[herdr-token-bar-patch](herdr-token-bar-patch.md) and
[herdr-usage-tab-indicator](herdr-usage-tab-indicator.md).

## Context

The flake carried two herdrs. The TUI, `herdr`, was built from source from
our fork on every host, rebased onto each upstream release for two patch
sets (ANSI tab-bar entries, nested-shell agent detection). It had already
been replaced, piece by piece (Kris, 2026-12-05):

- **The TUI itself** by herdr-core (`hc`) plus the Herdr app.
- **Its cost tracker**, the tab-bar usage bars, by a custom mod for the
  app: the `ai-usage` sidebar panel in `home/herdr-app`, fed by the
  [ai-usage](../packages/ai-usage.md) daemon
  ([decision](ai-usage-collector-daemon.md)).
- **herdr-nav and the rotate script** by the app's `vim-nav` and
  `pane-rotate` mods ([decision](herdr-app-keys-via-hosted-mods.md)).

On k the TUI's server log was last written on 2026-11-13. On 2026-12-05
Kris said: "herdr cli is no longer maintained upstream, so we are dropping
it."

## Decision

Removed, in one change:[^subflake-readme]

- **The sub-flake's TUI half:** the `herdr-cli` input (and its rust-overlay
  pin), the `herdr-cli` and `herdr-nav` packages, `programs.herdr-cli` with
  its `nav` and `python` options (python3 was there for the TUI's agent
  hooks), and the update check's fork tracking and `herdr server` staleness
  test. The modules no longer take the flake's `self`; `default` is the app.
- **The root's wiring:** `programs.herdr-cli.enable` in both class modules,
  the `herdr` and `herdr-nav` flake outputs, and the lock entries.
- **Config:** the `home/herdr` stow package (`config.toml`, the rotate
  script, `dotbar-usage`), the herdr backend of nvim's
  `config/multiplexer.lua`, and the `herdr-cli` rows of the `herdr-updates`
  and `herdr-changelog` mods.

Added alongside:

- **herdr-md on the Macs.** `programs.herdr-md.enable` moved into the darwin
  class module, so k, mini and the work Mac get the viewer mod and `mdh` that
  only nebula had.
- **dotbar in its own module.** It was a line in the user-package lists and
  documented through the TUI's tab bar. Kris: "dotbar is still used in my
  claude statusline. move that to its own thing." It is now
  `modules/{darwin,nixos}/dotbar.nix`, installed on every host for the
  Claude Code statuslines.

## Consequences

Nothing compiles for herdr any more: the fork's Rust build is gone from
every system, and a release no longer means a rebase. `herdr` and
`herdr-nav` leave PATH at the next switch.

Left behind on each machine, for a person to remove: `~/.config/herdr`
(logs, the socket link, and a now-dangling `config.toml` link) and
`~/.local/bin/dotbar-usage`. Restow doesn't clean up after a package that no
longer exists.

hermes-agent's Herdr integration lost its TUI half in a follow-up the same
day: the hook no longer calls `herdr pane report-agent-session`, and the
`hermes` wrapper marks only herdr-core terminals. Its Herdr-app half (OSC
7501 status) is unchanged
([record](hermes-herdr-integration-shell-hook.md)). The work profile's own
`herdr-*` Claude hooks in `~/.claude-work` are outside this repository.

[^subflake-readme]: flakes/herdr/README.md
