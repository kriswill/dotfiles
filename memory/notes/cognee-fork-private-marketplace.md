---
title: The cognee-memory fork installs from a private git marketplace; a host needs GitHub access
id: n-24595ad1df
kind: reference
date: 2026-12-02
source:
  - .claude/settings.json
  - checks on k and SOC-Kris-Williams, 2026-12-02
verified: 2026-12-02 eb26412b
---

The tracked `.claude/settings.json` enables `cognee-memory@cognee-local` from the git marketplace `https://github.com/kriswill/cognee-integrations.git` at ref `cognee-memory-v1.8.14+custom.8`, and disables upstream `cognee-memory@cognee`. The repo is private, so Claude Code can install it only on a host whose git can clone it. SOC-Kris-Williams couldn't until `gh auth` was set up there. After a switch, `/reload-plugins` or restart, and stop any old upstream `_cloud_worker.py` uploader so two don't serve one key. A new release needs the ref moved in the settings and in `~/.claude/plugins/known_marketplaces.json`.
