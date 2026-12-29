---
type: Decision
title: Keep Update Rules Beside the Pins They Check
description: 'Watch explicit literal pins in the live checkout instead of keeping a parallel version registry or evaluating host derivations on a timer.'
tags: [nix, updates]
status: stable
generated: { by: openai/codex, at: 2026-12-15T23:49:00+00:00 }
sources:
  - id: lock-job
    resource: ../../.github/workflows/update-flake-lock.yml
    title: Weekly flake lock workflow
---

## Context

The weekly lock job[^lock-job] cannot advance a literal `fetchFromGitHub`
revision, fixed release URL or tag in a sub-flake's input declaration.
[ccglass](../packages/ccglass.md) moved past its last tag in `02bc5da9`;
[Perforce](p4v-nix-apps-dont-strip.md) can replace a fixed URL without
changing its version at all (`e82d017`).

## Decision

Use [pin-watch rules](../packages/pin-watch.md) beside those literals.
One [user agent](../modules/pin-watch.md) can then check Linux-only and
Mac-only packages and private build dependencies without loading their
package sets, duplicating versions or fetching binaries. The checkout
supplies data, not update scripts. Alerts prompt review; changed refs don't
establish patch compatibility or authorize new fixed-output hashes.

## Consequences

Discovery is opt-in and reads tracked working files, even on a topic
branch. Remove a rule when retiring a pin. Upstream-owned lockfiles move with
the parent source.

Until 2026-12-29 several pins had no rule, and an "upgrade everything" run
that trusted pin-watch would have missed six updates, urllib3 with four CVE
fixes among them (2026-12-27). Kris asked for them to be added: Bun, the
Python fixes, discord-phoenix, P4V's release lines and Herdr, and nixploit
with them. A pin in a JSON file is named by the rule beside the Nix code that
reads it, so the rule still sits next to its use.

Herdr's app and core were left to
[its own checker](../packages/herdr.md) (`1e83f162`) to avoid duplicate
alerts. They are listed here now, marked `quiet`, so the alert still comes
from one place.

[^lock-job]: The separate flake.lock update workflow.
