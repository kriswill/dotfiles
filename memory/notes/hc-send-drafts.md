# hc send submits a person's unsent draft along with the message

id: n-85b099a5e8
kind: lesson
date: 2026-12-02
source: hc 0.1.23, nebula/t290, 2026-12-02

`hc send <t> <text>` says it waits for a person's unfinished draft, but into a Claude Code TUI it appended the message to Kris's half-typed draft and submitted both, so the agent got a truncated instruction from Kris. Before sending to an agent terminal, run `hc read <t> | tail` and check the input line between the two rules. If it holds text, don't send: ask Kris or leave the message in a file. If it happens, tell the receiving agent the leading fragment was a draft, and tell Kris.
