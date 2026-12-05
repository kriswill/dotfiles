---
title: 'On the Macs, rm and stat are GNU coreutils: BSD flags like rm -P fail'
id: n-a5fabe5a0d
kind: lesson
date: 2026-12-02
source: hc exec on SOC-Kris-Williams, 2026-12-02
---

Nix puts GNU coreutils ahead of the system tools on every Mac here, so `rm -P` says "invalid option -- 'P'" and `stat -f` reads the format as a filename. A cleanup that relied on `rm -P` silently left plaintext files behind. In scripts that need BSD behaviour, call `/bin/rm`, `/usr/bin/stat` or `/bin/ls` by full path; `/usr/bin/arch` likewise, since coreutils' `arch` shadows it. Check a destructive cleanup's result instead of trusting its exit code.
