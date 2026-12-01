---
type: Darwin Module
title: PostgreSQL on mini
description: 'Enables the shared PostgreSQL server on mini, with k as its admin; each service on mini declares its own role and database.'
resource: modules/hosts/mini/postgres.nix
tags: [darwin-module, host-specific, postgres]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-01T09:55:00+00:00 }
---

[mini](../hosts/mini.md) runs one [shared PostgreSQL](postgres.md) server
for all of its services. k is its admin: `psql -U postgres` logs in as the
superuser through the socket that `PGHOST` points at, with no password.

Each service declares its role and database next to its own configuration.
[Cognee on mini](mini-cognee.md) declares the `cognee` role (for the
`_cognee` account) and the `cognee` database with `vector`. Cognee still
uses SQLite until its data is copied across, and its vectors stay on
LanceDB for now ([decision](../decisions/shared-postgres-on-mini.md)).

## Source

- Module: [`modules/hosts/mini/postgres.nix`](../../modules/hosts/mini/postgres.nix)
