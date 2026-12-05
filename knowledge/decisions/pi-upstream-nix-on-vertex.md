---
type: Decision
title: Build pi from Upstream's nix/ and Run Gemini 4 Neon on Vertex with ADC
description: 'pi is built in flakes/pi from a copy of upstream''s nix/package.nix rather than an override of nixpkgs'' pi-coding-agent, so bumps need no npm hash and local patches have a home; on nebula it reaches Gemini 4 Neon through Vertex AI on the GCP project agy uses, authenticated by gcloud Application Default Credentials (Kris''s choice over an op-read API key), with gcloud fetched by comma instead of installed.'
tags: [ai-agent, sub-flake]
status: stable
generated: { by: claude-code/opus-5-5, at: 2026-12-04T01:10:00+00:00 }
sources:
  - id: subflake-readme
    resource: ../../flakes/pi/README.md
    title: 'flakes/pi/README.md'
  - id: upstream-nix-v1-8-0
    resource: https://github.com/earendil-works/pi/tree/v1.8.0/nix
    title: 'Upstream nix/ at v1.8.0'
  - id: nixpkgs-pi-coding-agent
    resource: https://github.com/NixOS/nixpkgs/blob/master/pkgs/by-name/pi/pi-coding-agent/package.nix
    title: 'nixpkgs pi-coding-agent'
  - id: pi-providers
    resource: https://github.com/earendil-works/pi/blob/v1.8.0/packages/coding-agent/docs/providers.md
    title: 'pi docs: Providers'
---

**Where:** [pi sub-flake](../packages/pi.md), [pi (nebula)](../modules/nebula-pi.md),
[pi (darwin)](../modules/pi.md).

## Context

Kris wanted pi on nebula, running Gemini 4 Neon ("Neon 4"), the model agy
already runs on Vertex AI. No earlier derivation survived; an old pi had been
a global bun install. pi had moved from `@mariozechner/pi-coding-agent` to
`@earendil-works/pi-coding-agent`, at 1.8.0 on 2026-12-03, while nixpkgs had
1.6.1. Kris asked for a sub-flake because pi will likely get local changes.

Two packaging bases were weighed. nixpkgs' `buildNpmPackage` derivation
carries an `npmDepsHash` and a model-data hash per bump, and an
`overrideAttrs` bump must replace `npmDeps` itself: `buildNpmPackage` builds
it from its original arguments.[^nixpkgs-pi-coding-agent] Upstream's own
`nix/package.nix` uses `importNpmLock`, so it needs no deps hash, and pins
the model catalog by content hash in the source tree.[^upstream-nix-v1-8-0]
Upstream's flake itself takes no patches and locks a months-old nixpkgs.

Both pi versions list `gemini-4-neon` under `google` (a Gemini API key) and
`google-vertex`. Vertex takes either a Google Cloud API key or ADC plus a
project and a location.[^pi-providers]

## Decision

- **Packaging:** `flakes/pi/` copies upstream's `nix/package.nix` (marked
  `Ours:` where changed) and builds it against `pi-src`, the source at a
  release tag (`flake = false`), following the root's nixpkgs. The same
  vendored-`nix/` approach as
  [hermes-agent-vendored-nix](hermes-agent-vendored-nix.md), with less
  divergence: three small changes, one of them the `patches` hook for local
  customizations.[^subflake-readme]
- **Provider:** `google-vertex` on the GCP project and `us` multi-region in
  agy's settings, so Neon bills where agy's usage already does (the
  [ai-usage](../packages/ai-usage.md) Antigravity panel reads that project's
  billing).
- **Credentials:** gcloud ADC. Kris chose it over two off-disk options: a
  Vertex API key read with `op read` at launch, whose express-mode endpoint
  may not serve Gemini 4, and the ADC JSON kept in 1Password and copied to
  tmpfs per launch. The refresh token sits in `~/.config/gcloud`.
- **gcloud via comma, not installed.** Its closure was about 1 GiB of Python
  for a one-time login; the first `nrb` showed +854 MiB, against +237 MiB
  without it.

## Consequences

Bumps are a tag change, a re-lock of both flakes and a diff of upstream's
`nix/package.nix` against ours. A patch that touched a `package.json` or a
lock would be silently ignored by the npm locks, which read the unpatched
source. If the ADC refresh token is revoked or expires, pi's `google-vertex`
models vanish from `/model` until `, gcloud auth application-default login`
runs again. pi rewrites the stowed `settings.json` in place, so model changes
show up as repo diffs.

On 2026-12-04 Kris had pi enabled on k as well. The wrapper moved to
`lib/pi-vertex.nix` so both OSes share the project and location, and a Mac
opts in with `programs.pi.enable`; each machine made its own ADC.

Later that day the credentials choice above was replaced: pi now uses a
Vertex-only service-account key from sops on every host, with no gcloud
login ([pi-vertex-service-account](pi-vertex-service-account.md)). The
packaging and provider decisions stand.

Also on 2026-12-04, what hosts install changed from upstream's npm bundle on
Node 22 to a bun-compiled executable built from the same workspace build
([pi-bun-compiled-binary](pi-bun-compiled-binary.md)).

[^subflake-readme]: flakes/pi/README.md
[^upstream-nix-v1-8-0]: Upstream nix/ at v1.8.0
[^nixpkgs-pi-coding-agent]: nixpkgs pi-coding-agent
[^pi-providers]: pi docs: Providers
