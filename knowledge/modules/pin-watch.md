---
type: Darwin Module
title: pin-watch
description: 'A launchd user agent on k that checks repository pins on load and at 09:15 local time and opens the native Pin Watch report for newly seen updates.'
resource: modules/darwin/pin-watch.nix
tags: [darwin-module, launchd, updates]
generated: { by: openai/codex, at: 2026-12-16T00:17:35+00:00 }
sources:
  - id: darwin
    resource: https://nix-darwin.github.io/nix-darwin/manual/index.html#opt-launchd.user.agents
    title: nix-darwin launchd.user.agents
  - id: apple
    resource: https://developer.apple.com/documentation/usernotifications/unusernotificationcenterdelegate
    title: Apple — UNUserNotificationCenterDelegate
---

Only [k](../hosts/k.md) enables `services.pin-watch.enable`. Its user agent
runs [pin-watch](../packages/pin-watch.md) `--notify` against the live
checkout for **both** OSes, not the installed system. The module uses
nix-darwin's launchd service configuration[^darwin]; activation with `nrs`
loads `org.nixos.pin-watch`. No separate plist or root daemon is needed.

## Check a notification

New changes open [Pin Watch](../packages/pin-watch.md#inspect-a-report-on-macos)
and request a notification from that app, not from `osascript` (whose
notifications open Script Editor). Allow **Pin Watch** in System Settings →
Notifications for banners. The window still works without permission.
Clicking a Pin Watch notification brings the report forward.[^apple]
Notifications sent by the old agent retain their original sender.

The agent publishes the report atomically before asking Launch Services
to open it. A failed launch leaves those updates pending. Opening the app
normally (`pin-watch --window` or Spotlight) reads the cache without
requesting a banner. No viewer needs to stay resident.

`pin-watch --cached` shows the timestamp, changes and failures in
`~/.cache/pin-watch/report.json` (`$XDG_CACHE_HOME` if set). An unchanged
upstream target won't notify again, even after a failed lookup. Manual live
checks don't consume notifications. See the [tracking decision](../decisions/pin-watch.md)
for the boundary with [Herdr](herdr.md).

If the report is missing or stale, inspect `~/Library/Logs/pin-watch.log`
and `launchctl print gui/$(id -u)/org.nixos.pin-watch`. Run
`launchctl kickstart gui/$(id -u)/org.nixos.pin-watch` to refresh it now.

[^darwin]: nix-darwin launchd user agent options.
[^apple]: Apple foreground presentation and notification response callbacks.
