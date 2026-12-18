---
name: boot-triage
description: >-
  Post-boot and post-switch health check for nebula (NixOS). Sweeps journald,
  the kernel log, coredumps, failed units, the clock/RTC, boot timing, the
  previous boot's shutdown and Hyprland's log, filtering out a catalogue of
  known-benign noise. Also reviews an `nrs` run, including one in another herdr
  pane. Use whenever the user asks to check logs after a reboot, whether
  anything in the logs looks "hinky" or weird, whether a boot or switch went OK,
  to examine an nrs/nrb run, or what a journal warning on nebula means.
---

# boot-triage

Two read-only scripts do the sweep. Your job is to run them, investigate every
`!` line, and report. Every check, filter and gotcha in them was learned the
hard way on 2026-11-29; don't rediscover them by hand.

## Run it

```bash
S=.agents/skills/boot-triage/scripts
$S/triage.sh            # boot sweep, no root (~1 s). Exits 1 on findings
$S/triage.sh --root     # + ESP layout and NVMe SMART: ONE sudo -v prompt to the user
$S/switch-review.sh     # latest nrs switch: pane output, closure diff, reboot need, journal
$S/switch-review.sh t2bj   # read that herdr terminal instead of auto-detecting it
```

Output: `ok` = checked and fine, `~` = context, `!` = a finding. Repeated lines
are grouped (`23x  <first example>`).

Then:

1. Look up each `!` in **Known findings** below. If it's there, apply what it
   says. If not, investigate: `journalctl -b -u <unit>`, `coredumpctl info
   <pid>`, the unit's module under `modules/`, and the relevant `docs/` manual.
2. Report the verdict first, then real findings with evidence (log line, time,
   unit), then one line on what was noise. Offer fixes; don't apply anything
   outside the repo without asking.
3. If a line turns out harmless, add it to `scripts/journal-noise.patterns` or
   `scripts/hyprland-noise.patterns` with a `#` comment saying why. If it was a
   real problem and you fixed it, add it to the **Fixed, watch for
   regressions** table instead. Never filter a fixed problem: its absence is
   the regression check.

## Known findings

| You see | It means | Do |
| --- | --- | --- |
| `RTC configured in localtime, applying delta of -480 minutes`, or `/etc/adjtime` says `LOCAL` | A stale `/etc/adjtime`. PID 1 shifts the clock 8 h at boot; rtc_cmos undoes it ~140 ms later | `sudo rm /etc/adjtime`. **Not** `timedatectl set-local-rtc 0`: on NixOS timedated reads and writes `/etc/static/adjtime` (`SYSTEMD_ETC_ADJTIME`), so it reports success and changes nothing that PID 1 reads |
| `Time jumped backwards, rotating` | The shift being undone, or NTP stepping a drifted RTC | Follows from the row above. A one-off small step after a long poweroff is fine |
| `journalctl --since X --until Y` prints nothing (or `--since` starts at early-boot lines) | Entries written during the shift are stamped hours in the future, and journalctl's time seek lands on them | For any boot that had the shift, use `-b` with grep, `-o short-monotonic`, or a cursor (`--show-cursor`, `--cursor=`). switch-review does this |
| RTC hours off UTC | Windows wrote local time into the RTC | In Windows, as admin: `reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f` |
| logind: `/boot/loader/entries/…: Version string … is not a valid version` | systemd-boot leftovers on the ESP; GRUB is the loader | Check that `grub.cfg` doesn't reference `EFI/nixos`, then remove `/boot/loader` and `/boot/EFI/nixos` (one root call) |
| fstab-generator: `… is not a device path, ignoring x-systemd.device-timeout=` | The option on a network mount does nothing | Use `x-systemd.mount-timeout=` |
| A switch `failed (status 4)`, with `systemd-machined.socket … already active, refusing` | The unit-start race during a systemd bump. The system is live, but the profile and boot entry stay old | Re-run `nrs` (the user runs it). See docs/nrs-pipeline.md §7 |
| switch-to-configuration: `the following new units were started: libvirtd.service, NetworkManager-dispatcher.service, …` | Inactive on-demand units that the switch pulled back up. libvirtd idles out after 120 s (`--timeout 120`); the dispatcher is D-Bus activated. An fstab change restarts local-fs/remote-fs targets and causes this | Nothing to do |
| Helium (or another GPU client) SIGTRAP or SIGABRT coredump during a switch | The NVIDIA userspace was swapped under it | Fine if it doesn't repeat after the reboot. New GPU programs need the reboot (docs/nrs-pipeline.md §7) |
| Hundreds of SIGBUS/SIGABRT `coord` coredumps under `~/.local/state/wowdps-suite/agents/*` or `~/src/wt/coordinator/*` | The user's mutation/review runs replacing binaries while they run | The user's own work, not the system. Mention it in one line |
| Kernel `Out of memory: Killed process … (coord / bun)` with ~40 GB RSS | A runaway dev process. Kernel OOM, not oomd | Report the process and time; worth raising with the user |
| Restart gap > 5 min, or the board stuck on debug code 44 / DRAM LED | DDR5 retraining hang (firmware) | Cold power cycle. Long term: BIOS update or Memory Context Restore |
| Firmware ~36 s in `systemd-analyze` | DDR5 memory training | Normal for this board |
| `nixploit.service` ~50 s in `systemd-analyze blame` | A background scan, not on the critical path | Ignore. The critical chain (printed by triage) shows what really gated boot (NetworkManager-wait-online, ~7 s) |
| Previous boot: `nvidia-drm … Flip event timeout on head 0` plus a `WARNING … __nv_drm_handle_flip_event` trace, within a second of Hyprland exiting at shutdown | A pageflip still pending while the compositor tears down. Seen once in nine boots (2026-11-29) | Ignore when it falls in the shutdown window. Deliberately not filtered: during normal use the same line means a display hang, so investigate (`journalctl -b -1 -k`, Hyprland's log) |
| Previous boot ends without `Journal stopped` | Crash, hang or power loss | `journalctl -b -1 -n 80`, `journalctl -b -1 -k -p warning`, `/sys/fs/pstore` |
| switch-review: `glibc changed since boot` | ly's PAM loads the boot-time glibc | Reboot before logging out, or the password is rejected |
| Emergency mode, or a new generation won't boot | Earlier classes: activation `exit 0`, GRUB initrd read errors, GC'd generations in grub.cfg | docs/bootloader-issues-jun-06.md |
| Instant wake from suspend | MSI BIOS "Wake Up Event By: BIOS" | docs/suspend.md |

## Fixed, watch for regressions

triage.sh flags each of these if it comes back.

| Fixed | What | How |
| --- | --- | --- |
| 2026-11-29 | `/etc/adjtime` said `LOCAL` (hwclock format, dated 2026-06-14); config and RTC were UTC | Removed the file |
| 2026-11-29 | 23 systemd-boot entries (gens 1-23, Linux 7.0.10) plus their kernel in `/boot/loader` and `/boot/EFI/nixos` | Removed both |
| 2026-11-29 | `x-systemd.device-timeout=5s` on the CIFS mount | `4c89c75` |
| 2026-12-17 | `git-signing-agent.service: Failed with result 'exit-code'` whenever a switch or shutdown stopped it (ssh-agent exits 2 on SIGTERM) | `SuccessExitStatus = 2` in `modules/nixos/git-signing-agent.nix`; takes effect from the stop after the next switch |

The first boot after these fixes still shows them, because the fixes came
after that boot started. Judge them on the next one.

## Gotchas

- **sudo:** the user allows `sudo -v`, which pops a herdr-askpass prompt. The
  cached credential doesn't survive into your next Bash tool call (no tty), so
  start each root call with `sudo -v &&` and batch all root work into it.
  Never sudo-switch: the user runs `nrs`. `nrb` is the no-root dry build.
- **`/boot` is root-only** and `efibootmgr` isn't installed. `bootctl status`
  works partly as a user. The EFI boot entry `NixOS-boot` is GRUB.
- **`uptime -s` doesn't exist here.** Take boot time from `/proc/stat` btime;
  `coredumpctl list --since @<epoch>` accepts it.
- **`nix eval --raw` on a boolean fails** ("cannot coerce a Boolean"). Drop
  `--raw`.
- **`cmd | grep -q` under pipefail** can fail the pipeline when grep exits
  early and SIGPIPE kills cmd. Capture first, then grep a here-string.
  `journalctl -g` exits 1 on no match.
- **Multi-line journal messages** (coredump stack traces) continue on
  unprefixed, indented lines. Drop lines that start with whitespace before
  counting.
- **herdr panes:** `hc ls --json` lists terminals; `where` is
  "workspace / tab", so panes in the same workspace share the prefix. `hc read
  <t>` returns only the current screen plus a little scrollback, and nothing
  once another program (lazygit) has taken the screen. Atuin's `atuin_output`
  can't recover it either: no atuin daemon is set up on nebula, so output
  capture is off. The journal, read by cursor, is the record that lasts.
- **Hyprland's log** is at `$XDG_RUNTIME_DIR/hypr/<instance>/hyprland.log`
  (tmpfs, so it's lost on reboot). Only `ERR`/`CRIT`/`WARN`-prefixed lines
  matter; DEBUG lines say "failed" constantly. Also run `hyprctl configerrors`.

## Related

- `docs/nrs-pipeline.md`: §3 exit codes, §7 troubleshooting, §8 learned
  behaviours
- `docs/bootloader-issues-jun-06.md`: how a boot failure was diagnosed
- `docs/suspend.md`, `docs/hyprland.md`
- `knowledge/playbooks/post-boot-triage.md`: this procedure in the knowledge
  bundle
