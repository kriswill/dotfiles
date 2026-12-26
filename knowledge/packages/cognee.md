---
type: Sub-flake
title: Cognee
description: 'Cognee is a graph-backed agent memory service packaged here as a locked Apple Silicon Python runtime and a Next.js dashboard.'
resource: flakes/cognee
tags: [sub-flake, agent-memory, darwin]
generated: { by: openai/codex, at: 2026-12-17T09:21:51-08:00 }
sources:
  - id: dependencies
    resource: https://github.com/topoteretes/cognee/blob/v1.6.18/pyproject.toml
    title: Cognee 1.6.18 dependency metadata
  - id: dashboard
    resource: https://github.com/topoteretes/cognee/tree/v1.6.19/cognee-frontend
    title: Cognee 1.6.19 frontend source
---

The [Cognee module](../modules/cognee.md) consumes the runtime directly.
The root also re-exports it as `packages.aarch64-darwin.cognee`.
The package uses uv2nix and a dedicated lockfile, following the
[Hermes packaging](hermes-agent.md) pattern.

The 1.6.18 Python backend runs a release of the `kriswill/cognee` fork,
pinned by its tag in the [sub-flake](../../flakes/cognee/README.md#updating)
(`v1.6.18+custom.1`; `uv.lock` records the commit) without moving the
dashboard (upstream 1.6.19, pinned in `frontend.nix`), Hermes plugin, or other Python dependencies. The fork's default
branch, `custom`, is upstream's release plus its own commits, and its
`FORK.md` lists each release's changes
([decision](../decisions/cognee-fork-releases.md)). Among them:
- Ladybug writer ownership stays reserved until an evicted worker closes, so
  no second writer opens the same graph.
- The global context index rewrites summaries the dataset's store has no
  vector for. A build interrupted between node and vector used to fail every
  later improve on that dataset, each redoing its paid LLM work
  (`dotfiles-knowledge`, 2026-11-30).
- A key may replace a document it added itself without "delete" on the
  dataset, so an agent key's improves can refresh session summaries in place.
- Improve tickets: an improve answers with its run's `operation_id`, and
  `GET /api/v1/improve/{operation_id}` reads its state, which the plugin's
  uploader (from `1.8.14+custom.2`) polls instead of holding a request open.
- A dataset renamed away from a name no longer blocks a new dataset under it,
  and a background remember writes its activity record when its work ends.
- From `+custom.1`: a request holds at most one pooled connection at a time
  (the login fix and five others behind the 2026-12-01 jam), `/health` takes
  no connection, and a dataset can name the ontology its extraction uses.
- From `+custom.2`: a part's `importance_weight` and `node_set` travel in its
  `external_metadata` entry on `/remember` and `/add`, a pinned `CHUNKS` or
  `CHUNKS_LEXICAL` recall returns raw chunks only (no skill-gate lane, no
  warm-up marker in place of the search), and Ladybug's JSON extension ships
  in the package. Ladybug 0.22.3's macOS wheel loads that extension at run
  time and downloaded it into the service's home; the package's copy (Nix
  strips and re-signs it, so its hash differs from the fork's file) loads
  with no network, which `checks.cognee-ladybug-json` proves.
- From `v1.6.18+custom.1`: adding an item again sets its stored
  `importance_weight` again (upstream's rule since 1.6.13); its chunks keep the
  weight they were built with until they are rebuilt. A background remember
  cancelled before it starts closes the runs it reserved, which otherwise left
  the dataset reading as processing until a restart.

The Ladybug release supplies a macOS 15 wheel. The derivation sets its
wheel selection target accordingly and includes FastEmbed and PostgreSQL
dependencies in the immutable runtime. The packaged graph extractor uses a
configured LLM; the optional offline GLiNER stack is excluded to avoid its
vulnerable Transformers dependency. orjson is excluded too: its bugs
CVE-2026-120506 (critical), CVE-2026-111182, CVE-2026-111186 and CVE-2026-111189
have no fixed release. dlt cannot be imported without the module, so
`pyproject.toml` adds `meteorjson[orjson]`, Trail of Bits' drop-in fork with
the fixes, whose extra makes every `import orjson` load it. Trail of Bits
maintains it until 2027-05-31. dlt 1.34 depends on it itself; drop our two
entries when Cognee admits that release (1.6.18 wants dlt below 1.31). Embedding model weights are cached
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

A background remember's record used to be written at launch, so it read
"Started" forever, took milliseconds and carried no tokens; the runs it
started carried them, and as children they were in no total. Since `941ca40`
the server writes that record when the work ends, as it does for a
background improve. For the older launch records, the Activity views and the
spend totals fold in the runs that ended after the record: their tokens and
end time, and a failed stage of its own fails it (a failed improve it started
does not). A launch record with nothing finished under it still reads
"Started". Stages whose operation has no record yet (a background improve or
remember still running) show on their own until it is written.

No dashboard feature is a patch. Each is source under
`flakes/cognee/dashboard/<feature>/`, copied over the upstream tree at build
time and mounted by a few one-line edits to upstream files
([decision](../decisions/cognee-dashboard-source-overlays.md)):
`manage-users`, `api-keys` (the API Keys page and the agent setup dialogs
that create a key), `memory-reader` (the document reader above), `overview`
(the Overview panels and the Activity page above), `dataset-ontology`
(a dataset's own ontology on the server, named by the **Automatic** choice of
its page's Ontology menu, which otherwise lists only the signed-in account's
uploads), `permission-errors` (a 403 shows as **Not allowed** with the
server's reason instead of signing the browser out; only a 401 does) and
`releases` (the release notes of the running version and of a newer stable
release, with an update link in the top bar). The build runs each feature's
tests. Two small patches remain for restyling upstream's own markup: the
sign-in form without pre-filled credentials, and a top bar that fits a
phone.

[^dependencies]: Cognee Python dependencies and platform support.
[^dashboard]: Cognee dashboard source and dependency lockfile.
