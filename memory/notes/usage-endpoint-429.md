# Claude's OAuth usage endpoint returns 429 for minutes after a burst of calls

id: n-1ea7427a37
kind: lesson
date: 2026-08-30
source: herdr usage tab indicator work, 2026-08-30

About 25 calls in 10 minutes to the OAuth usage endpoint locked the account out for over 5 minutes, despite `retry-after: 1`. The herdr tab indicator therefore takes the weekly figure from the statusline's JSON and polls nothing itself: `~/.claude/statusline.sh` starts `herdr-usage-watcher.ts`, which publishes the `usage` and `usage_fable` workspace metadata tokens on `tab.focused` events (15 s TTL). The token bar needs a local herdr patch; plugin v1 cannot draw it.
