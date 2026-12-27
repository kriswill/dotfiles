---
type: Decision
title: Keep the private MCP client out of public lock updates
description: 'Pin a private flake directly at its package export so public host builds and scheduled lock updates need no new credentials.'
tags: [nix, ci, mcp]
status: stable
generated: { by: freehand/0.2.0, at: 2026-12-26T19:34:24-08:00 }
sources:
  - id: update
    resource: https://nix.dev/manual/nix/stable/command-ref/new-cli/nix3-flake-update.html
    title: Nix manual — nix flake update
---

## Context

The [original private okf input](okflight-extraction.md) predates today’s
[credential-free host builds](ci-github-actions.md). The weekly job updates
all declared inputs.[^update] In a disposable test with a Git input pinned
to a full revision, metadata and unrelated evaluations still worked after
the remote went away, but an all-input update tried to fetch it and failed.

## Decision

Resolve [mcp-client](../packages/mcp-client.md) only at the
[package export](../modules/packages.md), initially at `5a97bb5`. One Git
pin and the upstream lock are enough. Do not wire it into a default host
or the shared shell. The public tree identifies the source and revision,
not its contents or any credential.

## Consequences

Ordinary host builds do not need the private repository. Selecting the
package or forcing every package, including a full `nix flake check`, can
require Git access. Keep public CI targeted at the host outputs. Revisit
this choice before making the CLI part of a system closure.

[^update]: [Nix manual — nix flake update](https://nix.dev/manual/nix/stable/command-ref/new-cli/nix3-flake-update.html)
