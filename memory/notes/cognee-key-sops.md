---
title: The dotfiles key lives in sops and reaches the plugin through COGNEE_ENV_FILE
id: n-bd5eb98a09
kind: how-it-works
date: 2026-11-29
source:
  - knowledge/modules/dotfiles-cognee.md
  - modules/hosts/cognee-dotfiles.yaml
verified: 2026-12-03 46eb9cf0
---

The API key of `dotfiles-claude@mini.home.lan` is encrypted in `modules/hosts/cognee-dotfiles.yaml` to the nebula, k, mini and soc host keys. sops-nix renders `/run/secrets/rendered/cognee-dotfiles.env` (one `COGNEE_API_KEY=` line, 0400, the primary user) on every host, and the tracked `COGNEE_ENV_FILE` points at it, keeping the plugin away from `~/.cognee/.env`. A host that isn't a recipient, or hasn't run nrs, shows "missing key". A rotated key takes effect in the next session.
