---
title: Scripts are bun + TypeScript, never Python
id: n-8dbb34ccf4
kind: preference
date: 2026-11-28
source:
  - Kris, 2026-11-28 ("root out that evil pestilence")
  - earlier sessions
---

Write every script (skill drivers, eval tooling, data munging, generators) as `*.ts` run with bun: `Bun.$` for git and nix, `fetch` for HTTP, `Bun.file` for IO. Don't reach for python3 even for ad-hoc JSON, and reimplement a bundled Python helper in bun rather than running it. Kris had the Python scripts Hermes wrote into the cognee sub-flake replaced with TypeScript. macOS's /usr/bin/python3 is an old 3.9 anyway. Plain Bash is fine for short fixed observations.
