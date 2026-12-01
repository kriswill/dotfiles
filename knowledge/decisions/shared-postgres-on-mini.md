---
type: Decision
title: One Shared PostgreSQL on mini, Starting with Cognee's Main Database
description: 'mini runs one PostgreSQL server outside any service, which each service reaches by peer login over a Unix socket; Cognee''s main database and session cache move there from SQLite. The pool outages that prompted the move came from Cognee holding two connections per signed-in request, not from SQLite.'
tags: [postgres, cognee, mini]
status: stable
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-01T09:55:00+00:00 }
sources:
  - id: pg-peer
    resource: https://www.postgresql.org/docs/18/auth-peer.html
    title: PostgreSQL 18 — Peer Authentication
---

**Where:** [Shared PostgreSQL](../modules/postgres.md),
[PostgreSQL on mini](../modules/mini-postgres.md),
[Cognee on mini](../modules/mini-cognee.md).

## Context

Cognee on mini kept its main relational database and its session cache in
SQLite. Kris had meant it to run on PostgreSQL, but the Cognee module's
private cluster option was never enabled. On 2026-12-01 a burst of 153
remembers queued as many improves on one dataset. The server's pool then
kept running dry: "QueuePool limit of size 4 overflow 4 reached, connection
timed out, timeout 30.00", 906 times since 11-27, mostly in logins
(`get_user`, token reads), so every request failed together, health checks
included.

The diagnosis at the time blamed SQLite's single writer: a waiting writer
holds its connection for up to `busy_timeout` (120 s) while everyone else
gives up on the pool after 30 s. That was wrong, as the same jam on
PostgreSQL showed the same day (see Consequences). The index rebuild that
runs on the event loop after each write was ruled out: it took under 5 s in
nearly all of 467 runs.

## Decision

Run one PostgreSQL 18 server on mini, outside Cognee, for every service
there (Authelia is expected next). Each service declares its role, database
and extensions beside its own configuration. A role lists the macOS accounts
that may log in as it over the Unix socket, with peer authentication, so no
service holds a password.[^pg-peer] k is the admin. Postgres runs as macOS's
own `_postgres` account under launchd, because nix-darwin's
`services.postgresql` is a per-user agent that can't provision roles.

Cognee moves its main database and session cache there: role and database
`cognee`, with `vector` installed. Its vectors stay on LanceDB for now,
because each dataset's record names its own vector store, and moving them
means copying every dataset's vectors and rewriting those records. Cognee
must find the socket through `PGHOST` with `DB_HOST` unset. Alembic, the
Postgres session cache and dlt each render the URL to a string and parse it
back, which drops a socket directory given as the host.

## Consequences

- The move did not end the outages. At 17:21 UTC on 2026-12-01 the pool
  jammed on PostgreSQL: all 8 connections sat "idle in transaction" after a
  login's user lookup, and nothing, `/health` included, answered until a
  restart at 17:31. A cookie or Bearer request read its user through the
  request's session, which keeps its connection until the response is sent,
  then needed a second connection to read the user again; 8 requests at once
  (the dashboard's graph page and its polling) each held one and waited for
  another. SQLite's 30 s pool wait had cut each jam short; Cognee waits
  360 s on PostgreSQL. The fix is in the fork (kriswill/cognee
  `custom`, released as `v1.6.11+custom.1`): the login reads in a session of its
  own, five other places that took a second connection or held one across
  slow work are fixed with it, and `/health` reads an in-memory record of
  recent statements instead of taking a connection. With it, the pools are
  10 + 30 connections with a 60 s wait (live since 18:16 UTC that day), and
  PostgreSQL allows 200 connections.
- One `nrs` started the server and provisioned Cognee's role with Cognee
  still on SQLite. The cutover on 2026-12-01: Cognee stopped at 10:06 UTC
  (`launchctl bootout`), `migrate-sqlite-to-postgres.py` copied 96,615 rows
  in 42 tables and verified each by count and digest, then `nrs` started
  Cognee on PostgreSQL. The SQLite files are left untouched, so going back
  is reverting `database.url` and one `nrs`, though anything written after
  the cutover would be lost.
- Cognee's `prune_system` drops every table in `public`, so Cognee keeps a
  database of its own.
- Other machines on the home LAN log in over TLS only, with a role's
  password from sops (`modules/hosts/postgres-roles.yaml`), against a
  certificate the LAN CA issues at activation; service roles have no
  password, so they can't. k is a superuser role for Kris, with `psql
  service=mini` on k and nebula.
- Not yet done: backups.

[^pg-peer]: PostgreSQL 18 — Peer Authentication
