---
type: Sub-flake
title: Cognee
description: 'Cognee is a graph-backed agent memory service packaged here as a locked Apple Silicon Python runtime and a Next.js dashboard.'
resource: flakes/cognee
tags: [sub-flake, agent-memory, darwin]
generated: { by: codex/gpt-6, at: 2026-11-26T12:00:00-08:00 }
sources:
  - id: dependencies
    resource: https://github.com/topoteretes/cognee/blob/v1.6.11/pyproject.toml
    title: Cognee 1.6.11 dependency metadata
  - id: dashboard
    resource: https://github.com/topoteretes/cognee/tree/v1.6.11/cognee-frontend
    title: Cognee 1.6.11 frontend source
---

The [Cognee module](../modules/cognee.md) consumes the runtime directly.
The root also re-exports it as `packages.aarch64-darwin.cognee`.
The package uses uv2nix and a dedicated lockfile, following the
[Hermes packaging](hermes-agent.md) pattern.

The 1.6.11 Python backend is pinned to `2994c83` on the
`kriswill/cognee` branch `fix/ladybug-writer-ownership-1.6.11`, which carries
three fixes. The first keeps an evicted Ladybug worker's ownership reserved until
the worker closes, preventing another writer from opening the same graph. The
second repairs the global context index. When a build stops between writing a
summary's graph node and embedding it, the next build used to find the text
current and never write the node again. The routing mirror then failed every
improve on that dataset, and each failure made the next improve redo its paid
LLM work. `dotfiles-knowledge` hit this on 2026-11-30, after its Ladybug
buffer pool filled. The build now also rewrites every summary the dataset's
store has no vector for. The third lets a key replace a document it added
itself without "delete" on the dataset. An improve refreshes each session's
summary document in place with `update()`, which demanded "delete", so for
an agent key with read and write every improve of a session after its first
summary errored that stage and was recorded as failed (five on
`dotfiles-knowledge` on 2026-11-30). Replacing now takes "write" plus
"delete" or ownership of the row; deleting still takes "delete". The branch
also adds improve tickets: an improve answers with its run's `operation_id`,
and `GET /api/v1/improve/{operation_id}` reads its state, queued, running or
finished, so the plugin's uploader (from `1.8.14+custom.2`) submits in the
background and checks back every 30 seconds rather than timing out while the
run waits for the dataset's lock and asking again. Last, a dataset's name is
only a label. Lookups use its current name, and nothing recomputes an id from
it, so a rename breaks nothing. Creating a dataset under a name its owner
renamed away from used to derive the renamed dataset's id and fail with
`IntegrityError`; now the new dataset gets a random id. The
[sub-flake](../../flakes/cognee/README.md#updating) uses an immutable Git pin
without moving the dashboard, Hermes plugin, or other Python dependencies.

The Ladybug release supplies a macOS 15 wheel. The derivation sets its
wheel selection target accordingly and includes FastEmbed and PostgreSQL
dependencies in the immutable runtime. The packaged graph extractor uses a
configured LLM; the optional offline GLiNER stack is excluded to avoid its
vulnerable Transformers dependency. Embedding model weights are cached
separately at runtime.[^dependencies] The
[native hosting decision](../decisions/native-cognee-on-darwin.md)
explains where mutable state lives.

`cognee-frontend` builds the matching Next.js standalone bundle from the
upstream npm lockfile. The build uses Nix-packaged Geist fonts, and the
runtime serves its assets directly from the store.[^dashboard]

On **Datasets**, select a dataset and click a memory, plain-text, or Markdown
title in the **Documents** column. The separate dataset detail page’s file
table opens the same reader. **Formatted** renders Markdown;
**Original** preserves the source text. Both use the signed-in reader’s
dataset access. Above 128 KiB the preview offers a full-text download.

**Administration → Manage Users** is the instance's account administration:
create users, grant or remove superuser access, deactivate, set passwords,
issue and revoke API keys, edit per-dataset access, assign tenants and roles,
and delete. Its [admin router](../../flakes/cognee/backend/admin_users.py) requires a
superuser's dashboard session cookie on every route, even if the service
allows anonymous access elsewhere, and refuses API keys and bearer tokens.
Changes also need a header only the dashboard sends, so another site cannot
submit one with the operator's cookie. The router refuses to demote,
deactivate or delete the caller, or the last superuser who can sign in. It
never returns password hashes or stored keys; a new key is returned once.
Setting a password ends that user's sessions, because Cognee binds each
token to the password hash. Changes go through Cognee's own user manager,
key, permission, tenant and role functions. API key management also requires
an authenticated user and cannot fall back to the built-in account.

**The operator socket** is administration without the dashboard. With
`services.cognee.admin.operators` set, the launcher binds
`/var/lib/cognee-admin/admin.sock`, which only the `cognee-admins` group can
open, and serves
[`admin_socket.py`](../../flakes/cognee/backend/admin_socket.py) there
alone, with the Cognee process's own authority. `cognee-admin` is its client.
It creates passwordless service accounts and issues their keys as sops
ciphertext; a key that fails to encrypt is revoked. It also creates
datasets as their owners, sets grants and renames datasets no superuser
owns, and restarts the server. It has no deletes, password or superuser
changes, or SQL, and logs every change to `admin-audit.log`
([decision](../decisions/cognee-operator-socket.md)).

**Overview** replaces the four panels upstream ships as Cognee Cloud notices
with ones built from this server's own records
([decision](../decisions/cognee-local-overview.md)). A memory map shows
datasets, the server and agents, with wires as thick as the last day's
traffic. **LLM spend** shows recorded tokens priced at the configured model's
list rate and split by work type, with what operations that failed spent in
red: in the total, each work type's bar and its own column, and the chart.
**Memory by dataset** shows graph size,
whether a search can use each dataset now, and its failures. **Activity** is
one row per operation, with the pipeline runs it launched folded in. Totals
come from `GET /api/v1/local-overview/usage`
([router](../../flakes/cognee/backend/local_overview.py)), which sums the
activity table on the server.

The **Activity** page (`/activity`), also a Cloud notice upstream, is the
full log. It filters by agent type, work, failures, dataset, account and
session, and keeps the filters in its query string, so upstream's links in
(`?via=Claude%20Code` from an agent's dialog, `?session=<id>` from
Connections) open it filtered. An operation expands to the pipeline runs it
launched, with their errors. Older records load 500 at a time; the session
and dataset filters are applied by the feed itself, so their whole history
is reachable. A failed operation whose input the server still holds has a
**Retry** button (superusers only): an improve runs again for its sessions
while the session cache holds them, and the button follows its ticket to
the end; a failed remember runs cognify again over its dataset. Either runs
as the account the operation ran as. The button says why when a retry is
not possible. Accounts are named by their email without the domain (an
agent's `name+<parent id>@cognee.agent` reads `name`), shortened from the
middle in table columns (`coordi…-wowdps`) with the whole email on hover. A
superuser sees every account's name, read from Manage Users; anyone else,
only their own agents'.

No dashboard feature is a patch. Each is source under
`flakes/cognee/dashboard/<feature>/`, copied over the upstream tree at build
time and mounted by a few one-line edits to upstream files
([decision](../decisions/cognee-dashboard-source-overlays.md)):
`manage-users`, `api-keys` (the API Keys page and the agent setup dialogs
that create a key), `memory-reader` (the document reader above), `overview`
(the Overview panels and the Activity page above) and
`releases` (the release notes of the running version and of a newer stable
release, with an update link in the top bar). The build runs each feature's
tests. Two small patches remain for restyling upstream's own markup: the
sign-in form without pre-filled credentials, and a top bar that fits a
phone.

[^dependencies]: Cognee Python dependencies and platform support.
[^dashboard]: Cognee dashboard source and dependency lockfile.
