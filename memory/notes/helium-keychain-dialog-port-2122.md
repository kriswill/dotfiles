---
title: Headless Helium pops "couldn't access the macOS Keychain" and quits in terminals started over port 2122
id: n-d84eb3f223
kind: lesson
date: 2026-12-04
source:
  - a session's screenshot loop on k, 2026-12-03
  - reproduced over ssh -p 2122, 2026-12-04
  - docs/helium.md#Learned behaviours & workarounds
see-also: n-43f0552d2a
---

Helium 0.22.1.1 run from a shell that descends from `org.nixos.agent-remote` logs `Failed to talk to secd after 4 attempts`, can't read its `Helium Storage Key` keychain item, shows "Helium couldn't access the macOS Keychain … the browser will close" on Kris's screen and exits. `--headless=new` and a throwaway `--user-data-dir` don't avoid it, and every retry pops another dialog. For headless runs with a scratch profile pass `--use-mock-keychain`: verified from a port-2122 ssh session to render and exit 0 with no dialog. The keychain item and its ACL are fine; don't touch them.
