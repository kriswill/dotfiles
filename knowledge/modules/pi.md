---
type: Darwin Module
title: pi
description: 'Host-selective darwin module (programs.pi.enable, on k and mini) that installs the pi coding agent wrapped with the Vertex AI project and location defaults nebula uses and the sops-held key of a Vertex-only service account, so pi runs Gemini 4 Neon with no login; enabling it also lifts the home/pi stow skip so the shared settings link in.'
resource: modules/darwin/pi.nix
tags: [darwin-module, host-selective, ai-agent]
generated: { by: claude-code/fable-5.2, at: 2026-12-04T12:26:16-08:00 }
sources:
  - id: pi-providers
    resource: https://github.com/earendil-works/pi/blob/v1.8.0/packages/coding-agent/docs/providers.md
    title: 'pi docs: Providers (Google Vertex AI: API key or ADC + project + location)'
  - id: gcp-adc
    resource: https://cloud.google.com/docs/authentication/set-up-adc-local-dev-environment
    title: 'Google Cloud: Set up ADC for a local development environment'
---

The Macs' side of [pi (nebula)](nebula-pi.md): the same
[pi](../packages/pi.md) build, the same Vertex AI setup, gated behind
`programs.pi.enable` per the
[host-mounted modules pattern](../patterns/host-mounted-modules.md). Enabled
on [k](../hosts/k.md) and [mini](../hosts/mini.md). The packaging and provider reasoning is in
[pi-upstream-nix-on-vertex](../decisions/pi-upstream-nix-on-vertex.md).

- **One wrapper for both OSes.**
  [`lib/pi-vertex.nix`](../../lib/pi-vertex.nix) re-wraps `pkgs.pi` with
  `--set-default` `GOOGLE_CLOUD_PROJECT` and `GOOGLE_CLOUD_LOCATION=us`. This
  module and nebula's host file both import it, so the project lives in one
  place. Moving the wrapper there left nebula's system derivation unchanged
  (same `drvPath` before and after, 2026-12-04).
- **Credentials come from sops, with no login.** pi's `google-vertex`
  provider needs credentials, a project and a location.[^pi-providers] The
  wrapper supplies all three: the third default is
  `GOOGLE_APPLICATION_CREDENTIALS`, pointing at the key of the `pi-vertex`
  service account that this module renders from
  `modules/hosts/pi-vertex.json` for the primary user
  ([decision](../decisions/pi-vertex-service-account.md)). A Mac that enables
  the option must be a recipient of that file in `.sops.yaml`, or pi lists
  no Vertex model. Verified on k, 2026-12-04, with no gcloud login reachable.
  The first setup that day used a per-machine
  `gcloud auth application-default login`;[^gcp-adc] that login is no longer
  read, since Google's client takes the variable first.
- **The aidc key comes from sops too.** This module also renders
  `pi-aidc-api-key` from `modules/hosts/pi-aidc.yaml` (same recipients as
  `pi-vertex.json`) at `/run/secrets/pi-aidc-api-key`, which the stowed
  `models.json` reads with `"apiKey": "!cat …"`
  ([decision](../decisions/pi-aidc-key-in-sops.md)).
- **The stow skip follows the option.** `home/pi` is no longer on the darwin
  skip list outright: [dotfiles-stow](dotfiles-stow.md) appends it only when
  `programs.pi.enable` is off. On k the restow links
  `~/.pi/agent/settings.json` to the repo copy nebula also uses, so a
  `/model` change on either machine shows up as a repo diff. A Mac without
  the option still skips the package and gets no `~/.pi`.
- **An old global install was in the way on k.** `~/.bun/bin/pi` was
  `@mariozechner/pi-coding-agent` 0.73.0, the package's former name, with a
  plain `~/.pi/agent/settings.json` that would have conflict-skipped the stow
  package. Both were removed on 2026-12-04 before this module was enabled.

## Source

- Module: [`modules/darwin/pi.nix`](../../modules/darwin/pi.nix)
- Wrapper: [`lib/pi-vertex.nix`](../../lib/pi-vertex.nix)
- Keys: `modules/hosts/pi-vertex.json`, `modules/hosts/pi-aidc.yaml` ([sops](sops.md))
- Settings: [`home/pi/.pi/agent/settings.json`](../../home/pi/.pi/agent/settings.json)
- Providers: [`home/pi/.pi/agent/models.json`](../../home/pi/.pi/agent/models.json)

[^pi-providers]: pi docs: Providers
[^gcp-adc]: Google Cloud: Set up ADC for a local development environment
