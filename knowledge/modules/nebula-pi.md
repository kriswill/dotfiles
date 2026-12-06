---
type: NixOS Module
title: pi (nebula)
description: 'Installs the pi coding agent on nebula from the pi sub-flake, wrapped with GOOGLE_CLOUD_PROJECT/GOOGLE_CLOUD_LOCATION defaults for the GCP project and "us" multi-region agy already uses, so pi runs Gemini 4 Neon on Vertex AI with the sops-held key of a Vertex-only service account; its default model lives in the stowed home/pi settings.'
resource: modules/hosts/nebula/pi.nix
tags: [nixos-module, host-specific, ai-agent]
generated: { by: claude-code/opus-5-5, at: 2026-12-04T01:10:00+00:00 }
sources:
  - id: pi-providers
    resource: https://github.com/earendil-works/pi/blob/v1.8.0/packages/coding-agent/docs/providers.md
    title: 'pi docs: Providers (Google Vertex AI: API key or ADC + project + location)'
  - id: pi-settings
    resource: https://github.com/earendil-works/pi/blob/v1.8.0/packages/coding-agent/docs/settings.md
    title: 'pi docs: Settings Reference (defaultProvider, defaultModel, defaultThinkingLevel)'
  - id: gcp-adc
    resource: https://cloud.google.com/docs/authentication/set-up-adc-local-dev-environment
    title: 'Google Cloud: Set up ADC for a local development environment'
---

Host-specific file for [nebula](../hosts/nebula.md), merged into the host per
the [host-mounted modules pattern](../patterns/host-mounted-modules.md). It
installs [pi](../packages/pi.md) set up for Gemini 4 Neon; the reasoning is in
[pi-upstream-nix-on-vertex](../decisions/pi-upstream-nix-on-vertex.md). The
Macs get the same setup through the host-selective [pi](pi.md) module.

- **Vertex defaults in a wrapper.** A `symlinkJoin` in
  [`lib/pi-vertex.nix`](../../lib/pi-vertex.nix), shared with the darwin
  module, re-wraps `pkgs.pi` with
  `--set-default` `GOOGLE_CLOUD_PROJECT` and `GOOGLE_CLOUD_LOCATION=us`, the
  project and location in agy's `~/.gemini/antigravity-cli/settings.json`.
  pi's `google-vertex` provider counts as authenticated only when
  credentials, a project and a location are all present.[^pi-providers] `@google/genai` 3.6
  sends the `us` multi-region to `aiplatform.us.rep.googleapis.com`. An
  exported variable still wins, and nothing else on the system sees them.
- **Credentials: a service-account key from sops.** The wrapper's third
  default is `GOOGLE_APPLICATION_CREDENTIALS`, the key of the `pi-vertex`
  service account rendered for k from `modules/hosts/pi-vertex.json`
  ([decision](../decisions/pi-vertex-service-account.md)). pi can't reuse
  agy's Google login. Until 2026-12-04 this host used
  `, gcloud auth application-default login` instead (a refresh token in
  `~/.config/gcloud/application_default_credentials.json`[^gcp-adc]); pi
  answered through it without a quota project (2026-12-03). That login is
  ignored once the host has switched, since Google's client reads the
  variable first. The key path has not been exercised on nebula yet: it was
  unreachable when the change was made.
- **The aidc provider: stowed file, key from sops.** The stowed
  `~/.pi/agent/models.json` defines `aidc` (Qwen 4 35B, the `q4`/`q4h`
  aliases) and reads its key with `"apiKey": "!cat
  /run/secrets/pi-aidc-api-key"`; this module renders that secret for k from
  `modules/hosts/pi-aidc.yaml`
  ([decision](../decisions/pi-aidc-key-in-sops.md)).
- **Default model via stow.** The `home/pi` package
  ([stow tree](../patterns/stow-tree.md)) links
  `~/.pi/agent/settings.json`: `openai-codex`, `gpt-6.2-sol`, thinking
  `medium`.[^pi-settings] The default was Neon on Vertex until 2026-12-04, when
  Kris switched it: Neon often waited tens of seconds (up to minutes) before its
  first token in Vertex's shared pay-as-you-go pool, while Codex answers in
  about a second. Neon stays a `/model` choice. The Codex login is per host
  (`pi auth login openai-codex`, kept in the local `auth.json`); a host without
  one has no credentials for this default. pi rewrites that file in place (`writeFileSync` under a
  sibling lock), so `/model` and `/settings` changes write through to the repo
  copy; `auth.json` and sessions stay local. A Mac stows the package only
  when it enables [pi](pi.md) ([dotfiles-stow](dotfiles-stow.md)); k does,
  so its `/model` changes land in the same file.
- **Measuring model speed.** [`scripts/pi-bench.ts`](../../scripts/pi-bench.ts)
  times the same prompt through pi (`--mode json`, per event), straight to
  Vertex with no harness (same key, project and location as the wrapper), and
  through the Codex CLI and agy, interleaved so a slow minute hits every
  target. Its columns split pi's own time (`start`, `other`) from the wait for
  the model's first byte. On 2026-12-04 pi's own time was 0.2 s per run.
  Neon's waits were the same through pi and direct: 3–200 s, with agy seeing
  `RESOURCE_EXHAUSTED` 429s. Hydrogen on the same route answered in about 2 s.
  Usage tiers only prioritize traffic on the `global` endpoint, not on the `us`
  multi-region the wrapper uses; a target takes `@global` to compare.

## Source

- Module: [`modules/hosts/nebula/pi.nix`](../../modules/hosts/nebula/pi.nix)
- Wrapper: [`lib/pi-vertex.nix`](../../lib/pi-vertex.nix)
- Keys: `modules/hosts/pi-vertex.json`, `modules/hosts/pi-aidc.yaml` ([sops](sops.md))
- Settings: [`home/pi/.pi/agent/settings.json`](../../home/pi/.pi/agent/settings.json)
- Providers: [`home/pi/.pi/agent/models.json`](../../home/pi/.pi/agent/models.json)

[^pi-providers]: pi docs: Providers
[^pi-settings]: pi docs: Settings Reference
[^gcp-adc]: Google Cloud: Set up ADC for a local development environment
