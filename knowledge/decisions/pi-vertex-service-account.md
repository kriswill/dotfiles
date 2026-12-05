---
type: Decision
title: Give pi a Vertex-Only Service Account Key in sops
description: 'pi authenticates to Vertex AI with the key of a dedicated service account (pi-vertex, Vertex AI User on the one project), encrypted in modules/hosts/pi-vertex.json for the hosts that install pi and named by the wrapper in GOOGLE_APPLICATION_CREDENTIALS, replacing a per-machine gcloud login whose lifetime the Google Cloud organization controls.'
tags: [ai-agent, secrets, sops]
status: stable
generated: { by: claude-code/fable-5.2, at: 2026-12-04T15:44:47-08:00 }
sources:
  - id: gcp-reauth
    resource: https://docs.cloud.google.com/docs/authentication/reauthentication
    title: 'Google Cloud: Reauthentication (session length applies to gcloud and ADC user credentials)'
  - id: pi-providers
    resource: https://github.com/earendil-works/pi/blob/v1.8.0/packages/coding-agent/docs/providers.md
    title: 'pi docs: Providers (Vertex AI: a service-account key through GOOGLE_APPLICATION_CREDENTIALS)'
---

**Where:** [pi (darwin)](../modules/pi.md),
[pi (nebula)](../modules/nebula-pi.md), [sops](../modules/sops.md). Replaces
the credentials choice in
[pi-upstream-nix-on-vertex](pi-upstream-nix-on-vertex.md).

## Context

pi first reached Vertex through `gcloud auth application-default login`, once
per machine. Enabling pi on [mini](../hosts/mini.md) on 2026-12-04 showed the
cost: mini is headless, so the browser login doesn't fit, and Kris asked how
long the login lasts and whether it could go into sops for every machine.

The login is a refresh token for Kris's own account with the
`cloud-platform` scope, so it can do everything that account can in Google
Cloud. The project sits under a Google Cloud organization, and an
organization's session length applies to these credentials: when it passes,
the refresh token is invalidated and the login is repeated. New organizations
default to 16 hours.[^gcp-reauth] Sharing that file through sops would put a
broad personal credential, encrypted, in a public repository, and an expiry
would mean a new login, a re-encrypt and a rebuild on every host.

The repo already keeps a narrower kind of Google credential in sops: the
`ai-usage-reader` service-account key behind
[ai-usage](../packages/ai-usage.md)'s billing panel.

## Decision

- **A dedicated service account.**
  `pi-vertex@singular-array-330521.iam.gserviceaccount.com` holds
  `roles/aiplatform.user` on the project and nothing else. A user-managed
  key has no expiry and is outside session control.
- **Key in sops, for the hosts that install pi.**
  `modules/hosts/pi-vertex.json` has one value, `pi-vertex-credentials`,
  the key file as a string, encrypted to k, mini and nebula (`.sops.yaml`).
  The work Mac doesn't install pi and isn't a recipient.
- **The wrapper names it.** Each module renders the secret for k (mode 0400)
  and passes its path to [`lib/pi-vertex.nix`](../../lib/pi-vertex.nix),
  which adds `--set-default GOOGLE_APPLICATION_CREDENTIALS`. pi documents
  that variable for a service-account key,[^pi-providers] and Google's client
  reads it before a gcloud login in `~/.config/gcloud`, so an old login on a
  machine is ignored rather than in the way.

## Consequences

No machine needs a Google login for pi, and mini works after a plain switch.
Verified on k (2026-12-04): with `HOME` pointed at an empty directory, so no
gcloud login was reachable, `pi --list-models neon` listed `google-vertex`
`gemini-4-neon` and `pi -p` answered; with the variable pointed at a missing
file pi listed no model; and the account's token was refused
`storage.buckets.list` with a 403.

A host that enables pi must be a recipient of the file, or pi lists no
Vertex model: the wrapper's default points at a path that doesn't exist
there, and pi doesn't fall back to a gcloud login when the variable is set.

A leaked key can spend on Vertex in this project and do nothing else. To
rotate it, create a new key, re-encrypt, switch the hosts, then delete the
old key:

```sh
gcloud iam service-accounts keys create key.json \
  --iam-account=pi-vertex@singular-array-330521.iam.gserviceaccount.com
jq -c '{"pi-vertex-credentials": tojson}' key.json |
  sops encrypt --input-type json --output-type json \
    --filename-override modules/hosts/pi-vertex.json /dev/stdin \
    > modules/hosts/pi-vertex.json
gcloud iam service-accounts keys list --iam-account=…   # then `keys delete` the old id
```

The account and its first key were made with gcloud run from
`nix shell nixpkgs#google-cloud-sdk`, authorized by an access token from
Kris's existing ADC login (`CLOUDSDK_AUTH_ACCESS_TOKEN`), with the key written
to a mode-700 scratch directory, encrypted and removed in the same script.
The gcloud logins on k and nebula are no longer used by pi and can be
revoked with `gcloud auth application-default revoke`.

[^gcp-reauth]: Google Cloud: Reauthentication
[^pi-providers]: pi docs: Providers
