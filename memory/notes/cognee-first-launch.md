# The Cognee plugin's first session on a host never runs SessionStart, so lookups 404

id: n-fb59638789
kind: lesson
date: 2026-11-29
source: knowledge/modules/dotfiles-cognee.md (Gotchas); k, plugin 1.8.14
verified: 2026-12-02 6197d1eb

Claude Code installs the plugin while the first session in a checkout is starting, and that session skips the plugin's SessionStart hook. Symptoms: `switch_failed` ("no launch record found") before the first prompt, then `runtime_state_connection_lookup_failed` (HTTP 404) one to three times a turn. Recall and capture still work. A 404 there doesn't mean the server is down. Restart the session, or run `session-start.py` by hand with `source: resume`, and look for `agent_register_result` with `registered: true` in hook.log.
