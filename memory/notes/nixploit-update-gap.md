---
title: 'Updating nixploit: nix flake update in the root does not move it, its rev is in the sub-flake lock'
id: n-2b2c79d612
kind: how-it-works
date: 2026-12-29
source:
  - flakes/nixploit/flake.lock
  - git log -S845724a -- flake.lock
  - session on k, 2026-12-24
---

The nixploit scanner follows upstream's default branch, but its rev is held by the sub-flake's own lock (input `upstream` in `flakes/nixploit/flake.lock`), which the root's `nix flake update` and the weekly lock PR copy without moving: it sat at its 2026-10-24 rev through six lock refreshes, two months. When `pin-watch` lists `nixploit` (it does since 2026-12-29), run:

`nix flake update upstream --flake ./flakes/nixploit && nix flake update nixploit`

then evaluate nebula, the only host that uses it. The other nested inputs have an owner: `pi-src` and `hermes-agent-src` are pinned to tags pin-watch checks, and Hermes's pyproject and uv2nix inputs follow its tag's lock on purpose.
