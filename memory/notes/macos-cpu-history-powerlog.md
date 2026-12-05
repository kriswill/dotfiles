---
title: 'macOS CPU history per process: powerlog''s CoalitionInterval table'
id: n-03223d95f2
kind: how-it-works
date: 2026-12-02
source: session 40856e7b on work, 2026-12-02
---

macOS keeps about 2.5 days of per-process CPU history in `/var/db/powerlog/Library/BatteryLife/CurrentPowerlog.PLSQL`, readable only by root: copy it with its `-wal` and `-shm` files, chown the copies, then query them with sqlite3. Table `PLCoalitionAgent_EventInterval_CoalitionInterval` has one row per launchd coalition (`LaunchdName`, `BundleId`) per ~30-min interval, with `cpu_time` in seconds. `tasks_started` counts since boot. `cpu_time / (timestampEnd - timestamp)` gives cores busy. For totals since each process started, use `ps -Ao time`. `launchctl print system/<label>` shows `runs`, its restart count.
