---
title: Every agent sudo call is a new password prompt; batch root work into one call
id: n-cce9c31c6a
kind: preference
date: 2026-12-02
source: Kris, session 40856e7b on work, 2026-12-02
---

sudo caches credentials per tty, or per parent pid without one, and each Bash tool call is a fresh shell with no tty, so every `sudo -A` opens a new herdr-askpass dialog. After five in one investigation Kris asked: "why not just make a sudo terminal for yourself, and reuse it instead of asking me for my password over and over?", then offered to `sudo su -` in the next pane. Plan root work up front: one `sudo -A sh -c '…'` that does all of it, never sudo calls in parallel, or a root pane Kris opens.
