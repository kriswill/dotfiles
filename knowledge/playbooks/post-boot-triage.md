---
type: Playbook
title: Triage a Boot or Switch on nebula
description: 'Check nebula after a reboot or an nrs switch with the boot-triage skill: journald, kernel, coredumps, clock, boot timing, Hyprland, with known-benign noise filtered.'
tags: [nebula, journald, boot, operations]
resource: .agents/skills/boot-triage/SKILL.md
generated: { by: claude-code/opus-5.5, at: 2026-11-29T14:30:00-08:00 }
---

After a reboot, or when an [nrs](../modules/nrs.md) run on
[nebula](../hosts/nebula.md) needs a second look, run the **`boot-triage`
skill** (`.agents/skills/boot-triage/`). Don't read the journal by hand.

## Examples

1. Ask "check the logs after the reboot for anything hinky", or run
   `.agents/skills/boot-triage/scripts/triage.sh`. It sweeps failed units,
   coredumps, journal warnings, kernel hardware errors, the clock and RTC,
   the critical boot chain, the previous boot's shutdown, and Hyprland's log.
   `--root` adds the ESP layout and NVMe SMART under one password prompt.
2. To examine a switch, run `scripts/switch-review.sh [terminal]`. It reads the
   herdr pane that ran nrs, diffs the last two generations' closures, says
   whether a reboot is needed, and reads the switch's journal by cursor.
3. Each `!` line is either in the skill's known-findings table or needs
   investigating. Harmless lines go into the skill's noise catalogues, each
   with a reason. Fixed problems go into its regression table and are never
   filtered.

Follows [Rebuild and Rollback](rebuild-and-rollback.md): that playbook
applies a generation, this one checks it.
