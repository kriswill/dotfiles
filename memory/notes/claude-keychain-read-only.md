---
title: 'security -i truncates long lines: never hand-write a Claude Code keychain item'
id: n-f430c85e37
kind: lesson
date: 2026-11-04
source: incident 2026-11-04 on k
---

`Claude Code-credentials-<sha256(configDir)[:8]>` also holds the MCP OAuth tokens, so a rewrite is about 9 KB of hex. `security -i` splits stdin lines at about 4 KB, runs the truncated first chunk, and left the item with 2,011 bytes of broken JSON. The login and its MCP tokens were lost and needed `claude auth login`, and the error output echoed hex-encoded tokens into the transcript. Treat these items as read-only; the ai-usage daemon and statusline only read them. If a write is ever unavoidable, back up first and pass `-X` in argv.
