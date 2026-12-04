---
type: Darwin Module
title: pi
description: 'Host-selective darwin module (programs.pi.enable, on k and mini) that installs the pi coding agent wrapped with the Vertex AI project and location defaults nebula uses, so pi runs Gemini 4 Neon with Application Default Credentials; enabling it also lifts the home/pi stow skip so the shared settings link in.'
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
- **Credentials are per machine.** pi's `google-vertex` provider needs ADC, a
  project and a location;[^pi-providers] the wrapper supplies the last two.
  Each Mac makes its own ADC once with
  `, gcloud auth application-default login`, through comma from
  [user-packages](user-packages.md), ticking **Select all** on the consent
  page.[^gcp-adc] Until then pi starts but lists no `google-vertex` model.
  From a session with no terminal,
  `nix shell --inputs-from . nixpkgs#google-cloud-sdk -c gcloud auth application-default login`
  does the same and opens the browser. Verified on k, 2026-12-04: after the
  login `pi --list-models neon` lists `google-vertex` `gemini-4-neon`, and
  `pi -p` answered through it in about 6 s with no quota project set. The
  unwrapped `pkgs.pi` listed no model with the same credentials, and an
  exported `GOOGLE_CLOUD_LOCATION` replaced the default.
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
- Settings: [`home/pi/.pi/agent/settings.json`](../../home/pi/.pi/agent/settings.json)

[^pi-providers]: pi docs: Providers
[^gcp-adc]: Google Cloud: Set up ADC for a local development environment
