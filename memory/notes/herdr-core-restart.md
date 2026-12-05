---
title: After a herdr-core bump, nrs then hc server restart keeps every terminal running
id: n-e0f327f366
kind: how-it-works
date: 2026-12-02
source: session d8828204 (herdr-core 0.1.23, commit 101c16a)
---

`nrs` installs the new core; `hc server restart` then moves the server to it without ending terminal programs. All 16 terminals on nebula survived the 0.1.23 upgrade. New terminals get the new holder, and existing ones stay on the old holder until the last one closes. Since 0.1.23 the core builds terminal environments from a login shell, so CLAUDE_* variables no longer leak into terminals; that takes effect only when the core starts from stopped, such as after a reboot. Other machines pick up the new core at their next nrs.
