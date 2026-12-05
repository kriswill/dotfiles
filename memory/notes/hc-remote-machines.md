---
title: hc reaches the other machines' terminals and files; use exec and file instead of ssh
id: n-ef6d94773c
kind: how-it-works
date: 2026-12-02
source:
  - hc 0.1.23 help
  - sessions on k, 2026-12-02
---

`hc machine ls` lists work, mini and nebula, connected over ssh to port 2122. `hc ls` shows every machine's terminals as `machine/tN`. `hc exec --on nebula '<cmd>'` runs a command and prints its output. `hc file write --on nebula <path>` writes stdin to a file there, and `hc file read` prints one. `hc read <t> --lines N` shows a terminal's history. `hc wait <t>` waits for its turn to end, and a message sent with `hc send` arrives in the other session wrapped in an `<hc from=…>` envelope.
