---
title: Commits and PR bodies never carry Co-Authored-By or any Claude attribution
id: n-582b21b59f
kind: preference
date: 2026-09-30
source:
  - ~/.claude-me/CLAUDE.md
  - Kris, 2026-09
---

Never add `Co-Authored-By: Claude …`, a `Claude-Session:` trailer or a "Generated with Claude Code" footer to a commit message or PR body. settings.json sets `includeCoAuthoredBy: false` and empty attribution, yet commits 7e0a349..3bac11c still got the trailer because it was typed by hand. Cloud (claude.ai/code) sessions ignore those settings and author commits as Claude with trailers: before that work lands on main, replay the commits under Kris's identity with the trailers stripped (done for PR #57 on 2026-10-05).
