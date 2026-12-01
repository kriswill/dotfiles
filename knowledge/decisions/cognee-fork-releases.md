---
type: Decision
title: Release the Cognee Server Fork from a custom Branch, by Tag
description: 'kriswill/cognee keeps main as a mirror of upstream, carries its changes on a default custom branch built on the latest upstream release, and releases them as annotated v<upstream>+custom.<n> tags with a GitHub release marked Latest; mini pins the tag, and uv.lock records its commit.'
tags: [cognee, fork, releases]
status: stable
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-01T19:50:00+00:00 }
sources:
  - id: uv-git
    resource: https://docs.astral.sh/uv/concepts/projects/dependencies/#git
    title: uv — Git dependency sources (tag, branch, rev)
  - id: pep440-local
    resource: https://peps.python.org/pep-0440/#local-version-identifiers
    title: PEP 440 — Local version identifiers
---

**Where:** [Cognee package](../packages/cognee.md),
[Cognee on mini](../modules/mini-cognee.md), the fork's own `FORK.md`.

## Context

mini's Cognee server runs a fork, `kriswill/cognee`, because it needs fixes
upstream has not shipped. Until 2026-12-01 the fork had one long-lived branch
named after its first fix, `fix/ladybug-writer-ownership-1.6.11`, no tags and
no releases. Its 19 commits were described only in this repository's
README, and mini pinned a bare commit. Nothing said which commits made up a
deployable state, or how the branch would follow an upstream release. The
plugin fork, `kriswill/cognee-integrations`, already worked another way: a
`main` that mirrors upstream, a default `custom` branch, and
`cognee-memory-v1.8.14+custom.<n>` tags, each with a GitHub release.

## Decision

The server fork follows the plugin fork's scheme:

- `main` is an exact mirror of upstream `main`, changed only by syncing.
- `custom` is the default branch: upstream's latest release tag plus the
  fork's commits, in a straight line. When upstream releases, `custom` is
  rebuilt on the new tag by cherry-picking, dropping what upstream took, and
  force-pushed.
- A release is an annotated tag `v<upstream>+custom.<n>` on `custom` with a
  GitHub release of the same name marked Latest; `n` restarts at 1 for each
  upstream version. The first is `v1.6.11+custom.1`.
- The package version stays upstream's (`1.6.11`), unlike the plugin's. A
  local version label[^pep440-local] would reach `/health`, and the
  dashboard's Releases page looks up upstream's notes by that exact version
  and compares it as `X.Y.Z`, so it would stop working. The tag and mini's
  pin say which fork release runs.
- mini pins the tag in `flakes/cognee/pyproject.toml`; `uv.lock` records the
  commit it resolved to, so moving a tag cannot change a build.[^uv-git]
- The procedure and the per-release changelog live in the fork's `FORK.md`,
  a file upstream lacks, so rebases never conflict on it.

## Consequences

- Deploying fork work means cutting a release: the unit suite on `custom`,
  a changelog section in `FORK.md`, the tag, the GitHub release, then a pin
  bump here (`tag` in `pyproject.toml`, `uv lock`) and `nrs`.
- `custom` is force-pushed when it moves to a new upstream release. A clone
  then resets to `origin/custom` instead of pulling; older releases stay
  reachable through their tags.
- The fork's unit suite is part of a release. Tests that need an extra or a
  service skip with the reason, so a failure on a base install means
  something.

[^uv-git]: uv — Git dependency sources (tag, branch, rev)
[^pep440-local]: PEP 440 — Local version identifiers
