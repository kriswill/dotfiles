---
type: Darwin Module
title: PostgreSQL on mini
description: 'Enables the shared PostgreSQL server on mini, with k as its admin locally and over TLS from the home LAN at pg.mini.home.lan; each service on mini declares its own role and database.'
resource: modules/hosts/mini/postgres.nix
tags: [darwin-module, host-specific, postgres]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-01T09:55:00+00:00 }
---

[mini](../hosts/mini.md) runs one [shared PostgreSQL](postgres.md) server
for all of its services. k is its admin: on mini, `psql` logs in as the k
role (a superuser) and `psql -U postgres` as the superuser itself, both by
peer login through the socket that `PGHOST` points at, with no password.

From the home LAN (`192.168.0.0/24`) roles with a password log in over TLS
at `pg.mini.home.lan` or `mini.home.lan`. The certificate comes from the LAN
CA whose root key Caddy already uses (`caddy-ca-root-key` from sops), so
clients trust it through `lib/cognee-root.crt`. The k role's password is in
`modules/hosts/postgres-roles.yaml`, encrypted to mini, k and nebula; mini's
server sets it, and the [client module](postgres-client.md) on k and nebula
gives `psql service=mini`. `pg.mini.home.lan` needs an A record on the UniFi
gateway (`docs/unifi-dream-machine.md`) pointing at mini's wired address.

Each service declares its role and database next to its own configuration.
[Cognee on mini](mini-cognee.md) declares the `cognee` role (for the
`_cognee` account) and the `cognee` database with `vector`. Cognee's main
database and session cache moved there on 2026-12-01; its vectors stay on
LanceDB for now ([decision](../decisions/shared-postgres-on-mini.md)).

## Source

- Module: [`modules/hosts/mini/postgres.nix`](../../modules/hosts/mini/postgres.nix)
