---
type: Darwin Module
title: Shared PostgreSQL
description: 'PostgreSQL 18 with pgvector as a system launchd daemon under macOS''s own _postgres account, with roles, databases and extensions declared per service, peer logins over a Unix socket, and password logins from listed networks over TLS with a certificate from the LAN CA; mini runs one for all its services.'
resource: modules/darwin/postgres.nix
tags: [darwin-module, postgres, database]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-01T09:55:00+00:00 }
sources:
  - id: pg-peer
    resource: https://www.postgresql.org/docs/18/auth-peer.html
    title: PostgreSQL 18 — Peer Authentication
  - id: pg-ident
    resource: https://www.postgresql.org/docs/18/auth-username-maps.html
    title: PostgreSQL 18 — User Name Maps
  - id: pg-alter-system
    resource: https://www.postgresql.org/docs/18/runtime-config-compatible.html
    title: PostgreSQL 18 — Version and Platform Compatibility (allow_alter_system)
  - id: pgvector
    resource: https://github.com/pgvector/pgvector
    title: pgvector
---

`services.postgres` runs one PostgreSQL server per Mac in the system launchd
domain, as macOS's built-in `_postgres` account (uid 216), so it serves before
any GUI login. It doesn't use nix-darwin's own `services.postgresql`, which
is a per-user agent and refuses `ensureDatabases`/`ensureUsers` on darwin; an
assertion keeps the two from being enabled together. [mini](mini-postgres.md)
is the only host that enables it.

## Layout

Everything lives under `stateDirectory` (`/var/lib/postgres`):

- `18/`: the cluster, one directory per major version, so a major upgrade
  initialises a new one beside the old (`pg_upgrade` by hand).
- `run/`: the Unix socket directory, the host clients give (exposed as the
  read-only `services.postgres.socketDirectory`). It isn't `/run/postgresql`
  because macOS clears `/var/run` at boot and boot activation doesn't
  recreate directories.
- `log/`: the server's own rotating logs (7 days, `postgresql-<day>.log`)
  and `launcher.log`. Admins read them through an inherited ACL entry.
- `tls/`: the server's certificate and key, when `tls.hostNames` is set.

## Logins

Every Unix-socket login is peer-authenticated through one ident map: `_postgres`
and the `admins` (k on mini) become the `postgres` superuser, and each role's
`osUsers` become that role.[^pg-peer][^pg-ident] No service needs a password.
A role with a `passwordFile` may also log in over loopback TCP with SCRAM,
and from `allowedNetworks` only over TLS (`hostssl`); without one its
password is cleared, so a service role can't log in over the network at
all. A role may be a `superuser`: meant for a person administering the
server, not for a service. A password file that can't be read (sops not yet
installed at boot) leaves the role's password as it was. Each declared database revokes
`CONNECT` and `TEMPORARY` from `PUBLIC`, so only its owner and superusers
connect.

## Provisioning

`postgres-provision` applies the declared roles (login, never superuser,
password or none), databases (owner, `CONNECT`) and extensions
(`CREATE EXTENSION`, then `ALTER EXTENSION … UPDATE` after a package
upgrade). A role with `createDatabases` gets `CREATEDB`: Cognee's does, since
its CSV ingestion (dlt) creates a database per dataset. Provisioning runs at
every server start and, while the server runs, at each activation, from
`/etc/postgres/provision.sql`. Adding a role or database
therefore doesn't restart the server. It never drops anything: a role or
database removed from the configuration stays until an admin drops it.

The configuration is a store file linked into the cluster, and
`allow_alter_system = off` keeps `postgresql.auto.conf` from overriding
it.[^pg-alter-system] `pg_stat_statements` is preloaded and created in the
`postgres` database for admins. pgvector is the only extension package
added;[^pgvector] contrib (`pgcrypto`, `pg_trgm`, `citext`, `uuid-ossp`, …)
ships with the server.

## TLS

With `tls.hostNames`, activation issues the server a certificate from a CA
it can read (`caCertificate`, and `caKeyFile` at runtime, read as root):
EC P-256, `serverAuth`, those names, 397 days. It issues again when the
certificate is missing, its names change, the CA no longer verifies it, or
it expires within 60 days, and a running server reloads it. On the first
switch launchd starts the server before sops installs the CA key, so the
launcher starts it without TLS when there is no certificate yet, and
activation restarts it once after issuing one. `allowedNetworks` needs TLS,
and listening widens to `*` when it's set; `pg_hba.conf` admits nothing
else. Tested against a throwaway CA and cluster: first switch, idempotent
re-runs, renewal with reload, and refusals for a wrong CA, host name or
password.

## Stopping

launchd stops a daemon with SIGTERM, which PostgreSQL treats as a smart
shutdown that waits for every client to disconnect. The launcher traps it
and sends SIGINT (fast shutdown) instead: tested at 0.4 s with a client
connected.

## Source

- Module: [`modules/darwin/postgres.nix`](../../modules/darwin/postgres.nix)
- Options under: `services.postgres`
- Decision: [One shared PostgreSQL on mini](../decisions/shared-postgres-on-mini.md)

[^pg-peer]: PostgreSQL 18 — Peer Authentication
[^pg-ident]: PostgreSQL 18 — User Name Maps
[^pg-alter-system]: PostgreSQL 18 — Version and Platform Compatibility (allow_alter_system)
[^pgvector]: pgvector
