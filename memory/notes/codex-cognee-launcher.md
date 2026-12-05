---
title: Plain Codex in dotfiles has no Cognee recall; use scripts/codex-cognee
id: n-b0f7227d40
kind: how-it-works
date: 2026-12-03
source:
  - .codex/config.toml
  - scripts/codex-cognee.ts
---

Start a local dotfiles session with `scripts/codex-cognee` (or pass `exec` for a one-off prompt). The project leaves `cognee@cognee` disabled for plain Codex. The launcher enables it for this process, passes the project settings to the hooks, and stays in the checkout. Codex's `shell_environment_policy.set` supplies tool shells, so setting it alone did not give the hooks Cognee credentials. Automatic capture is off.
