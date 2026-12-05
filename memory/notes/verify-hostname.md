---
title: Identify the machine with hostname; every Mac is /Users/k
id: n-9fd8823569
kind: lesson
date: 2026-12-02
source: session 56148634, 2026-12-02
---

The login name and home directory are the same on k, mini and the work laptop, so `/Users/k` paths say nothing about the host. Check `hostname` (or `scutil --get LocalHostName`). The work laptop is `SOC-Kris-Williams`, called `work` in hc and ssh; nebula is the only Linux host (`/home/k`). Per-host facts such as keys, secrets and plugin installs differ, so name the host you checked.
