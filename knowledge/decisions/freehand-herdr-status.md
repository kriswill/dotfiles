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

Carry a [small package patch](../../pkgs/freehand-herdr.patch) until upstream
offers equivalent terminal reporting. The interactive loop reports idle;
`start_turn` reports working and its cleanup reports done once per busy
interval, even when input is queued. Done is not a claim of success. No
prompts, filenames or model output enter the status. Do not report for
redirected output or a coordinator worker: its supervisor owns reporting.

The original periodic 120 ms redraw caused `hc send` to report that output
had not settled at startup. Use a one-second periodic redraw on reporting
terminals. Keys and the activity animation still trigger redraws directly.
On Unix Herdr clears status when the interactive shell takes the foreground.

## Verification on upgrades

Build the package and check the idle desktop entry, then send two messages
from another terminal. Expect working followed by done, turn counts one
and two, and no agent status on return to Zsh. Use a disposable home and a
local test provider. Recheck when upstream changes its UI or hook API;
remove the patch before enabling another reporter for the same terminal.
