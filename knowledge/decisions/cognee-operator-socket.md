---
type: Decision
title: Administer Cognee Through an Operator Socket, Not a Manager Superuser
description: 'k, and so Hermes''s cognee-manager, administers mini''s Cognee through a Unix socket the Cognee process serves with its own authority; the cognee-admins group is the whole authentication, no superuser account or password exists for it, and the operations are bounded rather than the callers.'
tags: [cognee, agent-memory, security]
status: stable
generated: { by: claude-code/opus-5.5, at: 2026-11-30T16:30:00-08:00 }
sources:
  - id: cognee-readme
    resource: ../../flakes/cognee/README.md
    title: flakes/cognee/README.md (Connect and operate)
---

**Where:** [Cognee](../packages/cognee.md), [Cognee on mini](../modules/mini-cognee.md),
[Hermes on mini](../modules/mini-hermes-agent.md).

## Context

mini's cognee-manager is a Hermes session. It provisions service accounts,
their keys and their datasets. Cognee's account administration only
answers a superuser's dashboard session: the admin routes refuse API keys
and bearer tokens.[^cognee-readme] On 2026-11-30 the manager could not start
a browser to sign in. Kris provisioned `cognee@mini.home.lan` himself with a
one-off script that signed in from a terminal on mini
([Cognee Project Memory Key](../modules/cognee-cognee.md)).

The manager then asked for a dedicated superuser account,
`cognee-manager@mini.home.lan`. Its password would sit in a sops secret that
a separate service context could read, behind a local interface for Hermes.
Two facts undid that design. First, Hermes runs as k, and its sandbox
deliberately grants full herdr-core access, which runs commands as k
outside the sandbox. So does every Claude session. No local interface can
tell Hermes from any other k process, and anything Hermes can read, they
can read too. Second, Kris wanted k itself to operate Cognee, without a
new OS user: the sandbox around Cognee is there to keep it in, not to keep
k out.

## Decision

- **The Cognee process serves the interface.** `dual-listener.py` binds a
  second Unix socket, `/var/lib/cognee-admin/admin.sock`, and sends the
  requests that arrive on it to `cognee.api.admin_socket` and nowhere else.
  The TCP port and the Caddy socket never reach that app, and it never
  reaches the Cognee API. It uses Cognee's own functions in-process, so
  there is no superuser account, password, cookie or sops credential to
  protect or leak.
- **The socket's permissions are the authentication.** The directory is
  `0750 _cognee:cognee-admins` and the socket `0660`, so only
  `services.cognee.admin.operators` (k) can connect. Any k process can,
  which is accepted.
- **The operations are what's bounded.** Callers can read metadata, create
  passwordless non-superuser accounts, and issue their keys straight into
  sops ciphertext for configured host recipients; a key that fails to
  encrypt is revoked. They can create datasets as their owners, set
  read/write/delete/share for non-superusers on datasets no superuser owns
  (Kris's scope choice), rename those datasets, and restart the server.
  There are no deletes, password changes, superuser changes or SQL, and
  every change goes to `admin-audit.log` without key values.
- **A rename changes only the label.** A dataset is found by its current
  name and used by its id. The fork's `2994c83` stopped `create_dataset`
  from failing on a renamed dataset's old name, so a name is free once it
  is renamed away.

## Consequences

cognee-manager can provision without a browser, a password or sudo, and
from inside Hermes's sandbox, which lists the socket (checked on
2026-11-30). Every Claude session on mini can do the same. On the live
server, every out-of-scope request was refused (403/409/405), and the
operator paths answer 404 on HTTPS, the loopback port and the API socket,
with or without an API key. The audit log records what changed but not who
did it: the socket can't tell one k process from another. Kris also gave the
operators read-write access to Cognee's state directory (an inherited ACL
entry on `/var/lib/cognee`, not on PostgreSQL's data). So k can inspect or
repair the graphs, vectors and files directly, and the audit log is a
record rather than tamper-proof evidence. Landed in
commits on `main` after `55b575c2`, with the fork fix `2994c83`.

[^cognee-readme]: flakes/cognee/README.md (Connect and operate)
