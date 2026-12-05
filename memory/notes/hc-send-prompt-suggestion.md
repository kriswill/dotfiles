---
title: hc send merges Claude Code's grey prompt suggestion into the message
id: n-85b099a5e8
kind: lesson
date: 2026-12-02
source:
  - hc 0.1.23, nebula/t290, 2026-12-02
  - Kris
---

An idle Claude Code session shows a grey prompt suggestion in its input box. `hc read` prints it like typed text, so it looks like Kris's unsent draft, but it isn't. `hc send` into such a box submitted the suggestion merged with the message. First check the screen for a dialog ("Enter to select"): `hc send` refuses one, but `hc keys` would answer it. To tell the two apart, `hc keys <t> x` and read the input line: only `x` means it was a suggestion; then `hc keys <t> backspace`. To send, `hc keys <t> space` first, then `hc send`. A real draft is Kris's: don't send into it. Never press `esc`: it interrupts a working agent.
