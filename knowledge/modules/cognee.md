---
type: Darwin Module
title: Cognee
description: 'Cognee provides persistent agent memory through a native launchd API, optionally on an external PostgreSQL, with a dashboard behind LAN HTTPS.'
resource: modules/darwin/cognee.nix
tags: [darwin-module, agent-memory, launchd]
generated: { by: codex/gpt-6, at: 2026-11-26T12:00:00-08:00 }
sources:
  - id: launchd
    resource: https://nix-darwin.github.io/nix-darwin/manual/
    title: nix-darwin launchd options
  - id: cognee
    resource: https://docs.cognee.ai/setup-configuration/permissions
    title: Cognee permissions
---

The [Cognee sub-flake](../packages/cognee.md) supplies the module and
runtime. `services.cognee.enable` is opt-in. The API listens on loopback
with dataset access control. The module runs no proxy: `https.origin` is
the public URL, and the read-only `https.caddyRoutes` holds the routes for
the [Caddy](caddy.md) site that serves it, which blocks signup at the
proxy. The host can still provision users on loopback. HTTPS mode adds the
`Secure` flag to the login cookie.[^cognee]

`services.cognee.database.url` moves the main database and session cache
from SQLite to an external PostgreSQL, given as a libpq-style URL without a
password; a socket directory goes in `?host=` and reaches Cognee as `PGHOST`,
since Cognee's Alembic, cache and dlt paths drop a socket host given as
`DB_HOST`. On mini that's the [shared PostgreSQL](postgres.md)
([decision](../decisions/shared-postgres-on-mini.md)). The module's own
private cluster (`postgresql.enable`, never enabled) is gone.

`services.cognee.frontend.enable` adds a separate loopback dashboard job.
Caddy serves the UI and API on one HTTPS origin. Node route handlers reach
the backend directly over loopback, while browsers use the HTTPS origin
for API requests and authentication.

[k](../hosts/k.md) and [nebula](../hosts/nebula.md) import the sub-flake's
standalone `clientTrust` modules. They pin the same public CA by file hash.
Both use the system trust bundle, `k` also uses the System Keychain, and
`nebula` gets a managed [Helium](helium.md) policy for `mini.home.lan`.

Until 2026-11-29 the module ran its own Caddy (`_cognee-proxy`, port 8443)
and other apps appended raw site blocks to it through `https.extraSites`.
The proxy moved to [flakes/caddy](../packages/caddy.md), where each app
declares a site; `extraSites`, `hostName`, `listenAddress`, `port` and the
proxy UID are gone. `/var/lib/cognee-proxy` is left in place as a backup of
the old CA state.

The activation hook runs after SOPS installs runtime files and requests a
graceful Cognee restart when the dotenv contents change. A private digest
under `/var/run` lets unchanged activations leave the API running.

Each job logs to its own state directory. Launchd opens the files as the
service account, which can write there at first startup. Accounts in
`services.cognee.logs.readers` join a `cognee-logs` group whose ACLs let it
open each log and pass through the directories above it, not list them, so
reading logs needs no sudo while the database and datasets stay the service's
alone (mini lists `k`).

The [native hosting decision](../decisions/native-cognee-on-darwin.md)
covers boot ordering, the database credential, and the roles of launchd
and Nix. [Mini's configuration](mini-cognee.md) enables the API and LAN
dashboard.
The [sub-flake manual](../../flakes/cognee/README.md) has
configuration and operating instructions.[^launchd]

[^launchd]: nix-darwin configuration options.
[^cognee]: Cognee dataset permissions.
