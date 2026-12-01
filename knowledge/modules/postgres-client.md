---
type: Dual Module
title: PostgreSQL Client for mini
description: 'psql plus a libpq service entry and a sops-rendered pgpass file, so `psql service=mini` logs in to mini''s shared PostgreSQL as k over verified TLS; on k (darwin) and nebula (NixOS).'
resource: modules/darwin/postgres-client.nix
tags: [darwin-module, nixos-module, postgres, sops]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-01T10:05:00+00:00 }
sources:
  - id: pg-service
    resource: https://www.postgresql.org/docs/18/libpq-pgservice.html
    title: PostgreSQL 18 — The Connection Service File
  - id: pg-pgpass
    resource: https://www.postgresql.org/docs/18/libpq-pgpass.html
    title: PostgreSQL 18 — The Password File
---

Twins: `modules/darwin/postgres-client.nix` (host-selective,
`programs.postgres-client.enable`, on [k](../hosts/k.md)) and
`modules/nixos/postgres-client.nix` (on [nebula](../hosts/nebula.md) while
the ciphertext is tracked). Both install PostgreSQL 18's client tools and
link libpq's default paths in k's home to two files:

- `~/.pg_service.conf` → `/etc/pg_service.conf`: service `mini` is
  `pg.mini.home.lan:5432`, user `k`, database `postgres`, with
  `sslmode=verify-full` against the LAN CA root, `lib/cognee-root.crt`, by
  store path.[^pg-service] libpq doesn't read the macOS keychain, so the
  file is named explicitly.
- `~/.pgpass` → a pgpass file rendered by sops-nix from
  `modules/hosts/postgres-roles.yaml` (key `k`), under `/run/secrets/rendered`,
  owned by k and mode 0400.[^pg-pgpass] It matches both `pg.mini.home.lan` and
  `mini.home.lan`, so `psql "service=mini host=mini.home.lan"` works
  without the `pg` name.

Links, not `PGSERVICEFILE`/`PGPASSFILE`: on NixOS, shells in a running
login session inherit `__NIXOS_SET_ENVIRONMENT_DONE` and skip
`/etc/set-environment`, so new variables reach only a new desktop login (seen
on nebula on 2026-12-01). A real file already at either path is left alone;
NixOS makes the links with `systemd.tmpfiles` (`L`), darwin in activation.

The server side is [PostgreSQL on mini](mini-postgres.md): the k role is a
superuser, and the server sets its password from the same file.

## Source

- Modules: [`modules/darwin/postgres-client.nix`](../../modules/darwin/postgres-client.nix),
  [`modules/nixos/postgres-client.nix`](../../modules/nixos/postgres-client.nix)

[^pg-service]: PostgreSQL 18 — The Connection Service File
[^pg-pgpass]: PostgreSQL 18 — The Password File
