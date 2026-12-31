---
title: ZeroTier must not be installed on any computer; its cask uninstall leaves files behind
id: n-fbea2fa1aa
kind: preference
date: 2026-12-30
source:
  - Kris, 2026-12-30
  - knowledge/modules/homebrew.md
---

Kris: "complete remove all zerotier software" and "do not keep it on ANY computer". Don't add the `zerotier-one` cask back to `modules/darwin/homebrew.nix`, install it by hand, or propose ZeroTier for remote access on k, mini, SOC-Kris-Williams or nebula. The hosts reach each other without it.

`brew uninstall --zap --cask zerotier-one`, which `nrs` also does once the cask is unlisted, is not a complete removal. It leaves dead `/usr/local/bin/zerotier-cli` and `zerotier-idtool` links and the root-owned `/Library/Application Support/ZeroTier` (identity key, tokens, joined networks). Delete those with sudo, after checking that `One/controller.d` holds no hosted network.
