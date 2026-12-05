---
title: work's hc link to k uses work's machine key on k's agent-remote port 2122
id: n-85d74ee3ed
kind: reference
date: 2026-12-02
source:
  - knowledge/modules/soc-ssh-client.md
  - checks from work, 2026-12-02
---

hc on SOC-Kris-Williams reached k as `k@k.local` on port 22 through the 1Password agent, which nobody can approve on an unattended Mac. It sat at `needs_login`, and key-only ssh was refused. Work now has its own key (`~/.ssh/id_ed25519_soc`, sops, trusted through `lib/ssh-machines.nix`). After `nrs` on work and k, re-add the machine as `hc machine rm k && hc machine add k@k:2122 --name k`. Port 2122 on k is reachable from work as `k`, `k.local` and `k.home.lan`.
