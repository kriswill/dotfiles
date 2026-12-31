---
type: Darwin Module
title: Homebrew
description: 'nix-darwin''s homebrew module — declares the casks/brews/taps that must come from Homebrew rather than nixpkgs, with zap cleanup so anything not listed is uninstalled on rebuild.'
resource: modules/darwin/homebrew.nix
tags: [darwin-module]
generated: { by: okflight/0.4.0, at: 2026-06-03T08:57:29-07:00 }
sources:
  - id: nix-darwin-homebrew-options
    resource: https://nix-darwin.github.io/nix-darwin/manual/index.html
    title: nix-darwin homebrew options
---

Declarative Homebrew via nix-darwin: taps (`steipete/tap`, `marcus/tap`),
casks (rwts-pdfwriter, 1password-cli, karabiner-elements, launchcontrol) and brews (`td`, `sidecar`). Everything here is a thing nixpkgs
can't sensibly provide on macOS (GUI apps, kexts, PDF print services).

Gotchas that shape the config:

- `onActivation.cleanup = "zap"` — removing a cask from the list uninstalls
  **and zaps** it (app + its data) on the next rebuild. That's deliberate:
  the Brewfile is the single source of truth. The chromium cask was removed
  this way on 2026-07-10 (Helium replaced it; the
  [Helium Chrome shim](helium-chrome-shim.md) keeps Chrome-only tooling
  working).
- The `zerotier-one` cask was removed on 2026-12-30: Kris wants no ZeroTier on
  any computer, so don't add it back. Its zap leaves two dead links,
  `/usr/local/bin/zerotier-{cli,idtool}`, and the root-owned
  `/Library/Application Support/ZeroTier` (node identity, tokens, joined
  networks), which have to be deleted by hand on each Mac.
- Homebrew ≥ 5.1 refuses `brew bundle --cleanup` non-interactively without a
  force flag, so `extraFlags = [ "--force-cleanup" ]` pre-authorizes the zap
  during activation.
- `masApps` (Xcode) is commented out — MAS installs are too slow for every
  rebuild.

Mounted ungated on every darwin host (see the [host-mounted modules pattern](../patterns/host-mounted-modules.md)), auto-discovered
via the [Dendritic module layout](../patterns/dendritic-modules.md).

## Source

- Module: [`modules/darwin/homebrew.nix`](../../modules/darwin/homebrew.nix)
