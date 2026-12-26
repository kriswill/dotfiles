---
type: Decision
title: Report FreeHand activity from the interactive turn loop
description: FreeHand reports OSC 7501 from its interactive UI because command hooks miss the start of a turn and the program table only supplies an icon.
tags: [freehand, herdr]
status: draft
generated: { by: freehand/0.1.5, at: 2026-12-13T07:23:56.005012+00:00 }
sources:
  - id: freehand-ui
    resource: https://github.com/microsoft/FreeHand/blob/v0.1.5/src/freehand/ui.py
    title: FreeHand 0.1.5 interactive loop
---

**Where:** [FreeHand package](../packages/freehand.md), introduced in `65d80e92`.

## Context

Herdr Core 0.1.23 and the desktop 0.1.21 see a foreground program even when
it has not reported activity. The name and icon are insufficient for the
Agents list. FreeHand 0.1.5 user hooks have no turn-start event, capture
output and can miss cancellations on the post-turn path.

## Decision

Carry a [small package patch](../../flakes/freehand/herdr-status.patch) until upstream
offers equivalent terminal reporting. The interactive loop reports idle;
`start_turn` reports working and its cleanup reports once per busy
interval, even when input is queued: done when the model replied or the
person stopped the turn, error when the turn ended on its own without a
reply (Kris, 2026-12-13; the first version reported done for both). No
prompts, filenames or model output enter the status. Do not report for
redirected output or a coordinator worker: its supervisor owns reporting.
A worker is one with `COORD_LAUNCHED_BY` or `SUITE_LAUNCHED_BY` set: the
coordinator uses the second name on hosts that keep its older variables,
nebula's among them. The patch is optional
(`programs.freehand.herdrStatus.enable`). The sub-flake's default is off;
this repo's module twins default it to `programs.herdr-core.enable`, so a
host that runs Herdr gets the patch with FreeHand and can still override it.

The original periodic 120 ms redraw caused `hc send` to report that output
had not settled at startup. Use a one-second periodic redraw on reporting
terminals. Keys trigger redraws directly. The activity line does not: its
dot, light and clocks are drawn from the time of each redraw, so with the
one-second interval alone they moved once a second. While a turn runs the
patch therefore redraws every 120 ms itself (review, 2026-12-13).
On Unix Herdr clears status when the interactive shell takes the foreground.

Since 0.2.0 the model can stop and wait for an answer. The patch reports
blocked for that and working once it is answered (2026-12-26); before, the
terminal read as working for as long as the question stood. A question the
model works on past reports nothing.

## Verification on upgrades

Build the package and check the idle desktop entry, then send two messages
from another terminal. Expect working followed by done (error when the
provider cannot be reached), turn counts one and two, and no agent status on return to Zsh. Use a disposable home and a
local test provider, and have it call `request_user_input` with `wait` to see
blocked. Recheck when upstream changes its UI or hook API;
remove the patch before enabling another reporter for the same terminal.
