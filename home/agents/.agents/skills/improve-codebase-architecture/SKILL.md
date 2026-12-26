---
name: improve-codebase-architecture
description: Review a codebase or proposed feature for shallow modules, leaky seams and hard-to-test behaviour. Produce a visual before/after architecture report, then explore a chosen improvement. Read-only, not a patch review.
disable-model-invocation: true
---

# Improve codebase architecture

Find the smallest change that would let a future engineer understand, change
and test a behaviour in fewer places. Review first. **Do not refactor, edit
project documents, open issues, publish or start other agents just because
this skill was invoked.** Respect the project's delegation and review rules.

## Follow a real change

1. Use the named pain point, subsystem or upcoming feature. Otherwise inspect
   recent history, e.g. `git log -60 --no-merges --name-only --format=`, and
   select a frequently changed path. Exclude mechanical churn. If there is
   no history, trace a concrete use case and disclose the limitation.
2. Record the revision, working-tree differences in scope and gaps in access.
   Read local instructions, `GLOSSARY.md`, relevant `docs/adr/` records and
   equivalent project decisions where present. Use the domain's own names.
3. Follow one behaviour from caller to effect and back through the tests.
   Where must a caller know the implementation? Which decision is duplicated?
   Which test only exercises a helper? Compare another caller and look for a
   reason the apparent duplication is intentional. If an independent reader
   is available and authorized, ask them to trace the same change without
   seeing your shortlist; distinguish their observations from your own.
4. Apply the **deletion test**. If deleting a module would scatter its knowledge
   into callers, preserve that depth. If removing or combining shallow steps
   would concentrate a decision behind a smaller interface, show where it
   would live. Moving complexity sideways is not an improvement.

A **module** offers an **interface** and hides an **implementation**. **Depth**
is how much useful behaviour that small interface buys. **Leverage** is what
callers gain; **locality** is how few places must change for one decision.
A **seam** separates responsibilities; an **adapter** connects a concrete
implementation. A second real adapter is evidence for a seam. Don't invent
one to justify a new abstraction. Test observable behaviour at the interface.

## Present choices

Keep only evidenced candidates. For each, give repository-relative paths and
symbols, the observed cost, the proposed change in plain language, before and
after diagrams, locality and leverage, the test that should survive, and a
trade-off or counterexample. Distinguish observations from predictions. Mark
an ADR conflict by ID and explain what changed enough to warrant reopening it.

Rank as **Strong** (repeated observed pain, clear gain), **Worth exploring**
(real friction, important uncertainty) or **Speculative** (testable hypothesis
with weak evidence). Finish with one recommendation, why now, and the cheapest
way to disprove it. If nothing qualifies, report what you inspected and why
keeping the present design is better. Do not manufacture candidates.

Read the shared [html-doc](../html-doc/SKILL.md) skill and this skill's
[report guide](HTML-REPORT.md). Use the canonical shared copy under
`~/.agents/skills/` when invoked via an alias. Preserve a dated Markdown
source and independent standalone HTML outside the target checkout. Keep
sensitive material private. For an authorized Preview handoff only, use
[preview-publish](../preview-publish/SKILL.md); rendering is never publishing.

## After the choice

Ask which candidate to explore. **Defer interface designs until the choice.**
Then resolve one consequential question at a time: invariants, dependencies,
what belongs behind the seam, which tests must survive, migration cost. Compare
two materially different designs with leaving it alone. Recommend an answer
and say what evidence would change it. Offer a glossary entry or a decision
record for a durable conclusion; write it only if asked. Implementation is a
separate task.

Adapted from [Matt Pocock's skill](https://github.com/mattpocock/skills/tree/688f28b1fffc493a91d0d92f4a41ec1a8a853194/skills/engineering/improve-codebase-architecture)
([MIT](LICENSE)). This edition is self-contained apart from `html-doc`: no
other upstream skills, CDN, background dispatch or automatic repository edits.
