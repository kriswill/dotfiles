# Cognee on Apple Silicon

This flake packages Cognee 1.6.18 for Apple Silicon Macs running macOS 15 or
newer. The `cognee` and `default` package outputs provide a Python 3.12
environment with `cognee-cli`, `uvicorn`, FastEmbed, and the Postgres drivers.
Graph extraction requires a configured LLM provider. The offline GLiNER
extractor is not packaged: it pulls in Transformers, whose patched releases
require a newer Hugging Face Hub than the pinned Cognee release allows. Local
FastEmbed embeddings do not need Transformers.
`uv.lock` pins the wheel and source hashes. Dependencies install during the
Nix build. Local model weights download into the service's cache on first use.
The optional `cognee-frontend` package builds the Next.js dashboard from the
upstream 1.6.21 tag and its npm lockfile. Its standalone bundle includes the
static assets and Nix-packaged Geist fonts.
The `lib.mkHermesPlugin` output builds the pinned native Cognee memory
plugin against Hermes' Python package set for use in
`services.hermes-agent.extraPythonPackages`.

```sh
nix build .#cognee
./result/bin/cognee-cli --version
```

For direct CLI use, point `DATA_ROOT_DIRECTORY` and
`SYSTEM_ROOT_DIRECTORY` at writable directories. Connect to the shared
service over its API so it owns access to its live graph files.

The dotfiles root imports this flake via `./flakes/cognee` and follows its
own nixpkgs and flake-parts inputs. Other flakes can consume
`inputs.cognee.darwinModules.cognee` in a nix-darwin host.

## Host configuration

For loopback with the embedded databases, import the module and set
`services.cognee.enable = true`. The API listens at
`http://127.0.0.1:8000`. The package and this module are available from the
dotfiles root. Enable the service in the host you choose.

For a shared LAN deployment, pick a DNS name for an HTTPS front. This module
runs no proxy of its own: `https.origin` is the public URL, and
`https.caddyRoutes` holds the routes for a Caddy site that serves it. The
dotfiles hosts serve it through `flakes/caddy` (`services.caddy.sites`). The
dashboard requires HTTPS. Set `database.url` to keep the main database and
session cache in an external PostgreSQL instead of SQLite (below). The
example values are placeholders.

```nix
{ config, ... }:
{
  sops.secrets.cognee-env = {
    sopsFile = ./cognee-secrets.yaml;
    owner = "_cognee";
    mode = "0400";
  };

  services.cognee = {
    enable = true;
    frontend.enable = true;
    secretsFile = config.sops.secrets.cognee-env.path;
    https = {
      enable = true;
      origin = "https://cognee.home.arpa";
    };
  };

  services.caddy = {
    enable = true;
    sites.cognee = {
      hostNames = [ "cognee.home.arpa" ];
      extraConfig = config.services.cognee.https.caddyRoutes;
    };
  };
}
```

Set the encrypted `cognee-env` value to dotenv lines. Use a long random
`FASTAPI_USERS_JWT_SECRET` to preserve login tokens across restarts.
The initial administrator email defaults to `default_user@example.com`.
Set `DEFAULT_USER_EMAIL` before the first startup to choose a different email.
Set `DEFAULT_USER_PASSWORD` to give a passwordless default account a login.
Use the configured password in the browser. The sign-in form supports
password-manager autofill. To provision additional accounts, register them on
loopback. Optional provider keys belong in the same runtime file.
`services.cognee.environment` is for non-secret settings.
When `nrs` installs changed dotenv contents, launchd restarts Cognee so the
new process reads them. Rotating the JWT signing key invalidates existing
login tokens.

Verify the service account IDs are free on the target host before enabling
the system jobs. The defaults are 451 for the API and 454 for the dashboard.
Each ID is configurable. (452 was this module's own PostgreSQL account and
453 its own Caddy, `_cognee-proxy`, before both moved out.)
On the dotfiles hosts, apply the enabled configuration with `nrs`.

## Connect and operate

- Check `/health` on loopback after activation. For HTTPS, the example URL
  is `https://cognee.home.arpa`. With the dashboard enabled, that URL
  opens the sign-in page. The routes in `https.caddyRoutes` forward
  `/api/v1/*` to the loopback API and serve the dashboard from its loopback
  service on port 3000. Both use the same HTTPS origin so the browser can
  use the Cognee login cookie.
- The Caddy in front signs the site with its local CA. Trust that CA's
  root on the clients that use the dashboard (`clientTrust` below).
- Signup through the LAN proxy is disabled. On the host, log in using
  `POST /api/v1/auth/login` with the email as `username` and the password
  as form fields. HTTPS mode sets the `Secure` flag on the login cookie.
  Use the resulting bearer token to call
  `POST /api/v1/auth/api-keys` with a JSON `name`. Save the returned key
  when it is issued. For everyday clients, provision agent accounts with
  the dataset permissions they need, then configure each harness with
  `COGNEE_BASE_URL` and `COGNEE_API_KEY`.
- The self-hosted dashboard can create and revoke keys through **API Keys**.
  The Codex, Claude Code, and Hermes setup dialogs create keys on request
  and show their setup instructions. Save the key when it is issued. The
  server stores its hash, and the dashboard can only list a masked value
  afterward.
- In the dashboard, **Administration → Manage Users** is where a signed-in
  superuser manages every account on the instance. The list can be searched
  by email and filtered by role, and **Add user** creates an account with a
  password or, for an agent, with none. Opening a user gives one page to:
  - grant or remove superuser access, deactivate or reactivate the account,
    and record its email as verified
  - set a new password, which signs that user out everywhere; their API
    keys keep working unless revoked in the same step
  - list API keys by name and date, create one on the user's behalf (shown
    once) and revoke any of them
  - see the datasets the user owns and those shared with them, and grant,
    change or remove their access to another dataset
  - add or remove tenant membership and roles, where tenants exist
  - delete the account, which keeps the datasets it owns but leaves them
    without an owner; give another account full access first

  You cannot remove your own superuser access, deactivate or delete your own
  account, or remove the last superuser who can sign in. The built-in
  account cannot be deleted because Cognee recreates it. Cognee sends no
  email, so pass a new password on yourself. Email addresses must be ones
  Cognee accepts at sign-up; it rejects reserved domains such as `.test`
  and `.local`.
- The system jobs are `org.nixos.cognee` and `org.nixos.cognee-frontend`
  for the enabled components. Inspect them with
  `launchctl print system/<label>`. The jobs write logs in their state
  directories. With default paths these are `/var/lib/cognee/cognee.log`
  and the dashboard's `/var/lib/cognee-frontend/cognee-frontend.log`.
  Accounts in `services.cognee.logs.readers` can read these logs without
  sudo. They join the `cognee-logs` group (GID `logs.gid`, default 456).
  An ACL on each log lets that group read the file, and one on each
  directory above it lets the group pass through. The directories stay
  0700, so members cannot list them or read the database, datasets or key
  hashes beside the logs. Activation reapplies the ACLs, because a log its
  job deletes and recreates loses its ACL until then. Emptying the list
  deletes the group.
- Accounts in `services.cognee.admin.operators` can administer Cognee without
  sudo, a dashboard sign-in or a superuser account. They join the
  `cognee-admins` group (GID `admin.gid`, default 457), the only group that
  can pass through `/var/lib/cognee-admin` to `admin.sock`. The Cognee process
  serves its operator interface there with its own authority, so the socket's
  permissions are the whole authentication. The TCP port and the Caddy socket
  never reach it, and it never reaches the Cognee API. `cognee-admin` is the
  client:

  | Command | Does |
  | --- | --- |
  | `accounts`, `account <id or email>`, `datasets` | List accounts, one account's keys and datasets, every dataset's owner, item count and grants. Key values and password hashes are never shown. |
  | `status` | Read process PID, operator uptime, cumulative CPU seconds and peak RSS, plus the age and approved aggregates of the configured capacity snapshot. |
  | `create-account <email>` | Creates an active, passwordless, non-superuser account. |
  | `issue-key <account> --name … --secret-name … --recipients mini,k --out file.yaml` | Creates an API key for a passwordless, non-superuser account and writes it as sops ciphertext to a new file. The key goes from Cognee to `sops` on stdin and is never shown. Recipients are names from `admin.recipients`. If encryption fails, the key is revoked. |
  | `create-dataset <owner> <name>` | Creates the dataset as that account, so the owner holds read, write, delete and share. The owner can't be a superuser. |
  | `grant <account> <dataset-id> [read] [write] [delete] [share]` | Sets the account's direct permissions on the dataset; none revokes them. Neither the account nor the dataset's owner can be a superuser. |
  | `rename <dataset-id> <current name> <new name>` | Changes the label only. The id, owner, items and grants are checked unchanged before it commits, and a name the owner already uses is refused. |
  | `restart` | Stops the server gracefully; launchd's KeepAlive starts the next one. |

  Nothing can be deleted through it, and it can't set passwords, change
  superusers, touch a superuser's datasets or run SQL. Each change is
  appended to `admin-audit.log` in the state directory, which log readers can
  read, without key values. Operators can also read and write everything
  under the state directory (`/var/lib/cognee`: the Ladybug graphs, LanceDB
  vectors, ingested files and logs). An ACL entry on every directory is
  inherited by what Cognee creates later, and one on each existing file.
  Activation applies it once, when the top directory lacks the entry. A file
  moved in from outside the tree misses it until the entry is removed from
  the top directory and the system is activated again. Because operators
  can write there, the audit log is a record, not tamper-proof evidence.
- `database.url` points the main database and the session cache
  (`CACHE_BACKEND=postgres`) at an external PostgreSQL, as a libpq-style URL
  with no password: `postgresql://cognee@/cognee?host=/var/lib/postgres/run`
  over a Unix socket (peer login), or `postgresql://cognee@host:port/cognee`
  with `database.passwordFile`. A socket directory is passed as `PGHOST` with
  `DB_HOST` unset, because Cognee's Alembic, Postgres session cache and dlt
  render the URL to a string and parse it back, which loses a socket host.
  Cognee's role must own the database: on first start Cognee builds its
  schema there with Alembic and creates enum types in `public`. It never
  creates the database itself. Give Cognee a database of its own, since
  `prune_system` drops every table in `public`. CSV ingestion (dlt) also
  needs the role to have `CREATEDB`. The start script waits up to a minute
  for the server to accept connections. LanceDB vectors and Ladybug graphs
  stay in the state directory either way. On the dotfiles hosts the server
  is `modules/darwin/postgres.nix`.
- Back up Cognee state together with its database.
  The HTTPS front's CA key belongs to `flakes/caddy` (on the dotfiles hosts
  it is in sops, `modules/hosts/caddy-ca.yaml`). Switching
  an existing embedded instance to Postgres requires an explicit data
  migration: `backend/migrate-sqlite-to-postgres.py`, run once with Cognee
  stopped, copies both SQLite databases into the empty PostgreSQL database
  (schema built by Cognee's own code as Cognee's role) and verifies every
  row; its docstring has the steps and refusals, and
  `backend/test-migrate-sqlite-to-postgres.py` tests it against a scratch
  database. A Nix generation rollback does not restore database contents.

The service starts one API worker,
limits active datasets to two, and sets the Ladybug buffer pool to 1 GiB
per graph. 256 MiB ran out during an improve of a 24-manual dataset
("The buffer pool is full and no memory could be freed"), when all graphs
together took 592 MB on disk; the pool is allocated as pages are used.
Measure memory during ingestion and concurrent recall before
expanding capture. Size the model cache, data directory, database, and
backups using the amount of content you plan to ingest.

## Trust the CA on clients

Import `inputs.cognee.darwinModules.clientTrust` on macOS or
`inputs.cognee.nixosModules.clientTrust` on NixOS. Set
`services.cognee.clientTrust.enable = true` and point `certificateFile` at
the public root PEM available to the Nix build. The client module adds the
root to the system CA bundle. On macOS it also manages TLS trust in the
System Keychain. On NixOS, set `chromiumDnsNames` to issue a managed Chromium
policy for the dashboard hostname.

The dotfiles hosts (`k`, `mini`, `SOC-Kris-Williams`, `nebula`) use the same
certificate: the public PEM is committed as `lib/cognee-root.crt`, and
`lib/cognee-root-ca.nix` checks it against a pinned sha256 on every
evaluation, so a new build machine needs no manual step. It used to be a
`requireFile` that each machine seeded with `nix-store --add-fixed`; the
committed file lands at the same store path. Keep the signing keys with
Caddy. Changing the root CA means replacing the PEM with mini's new
`root.crt`, after checking its fingerprint against what mini serves, and
updating the hash. For macOS removal, keep the client module imported and
switch once with `clientTrust.enable = false` to remove its admin trust entry.

## Dashboard changes

A change to the upstream dashboard is a feature directory, plus the few
lines of `frontend.nix` that mount it.

`dashboard/<feature>/` holds a feature as ordinary source files, at the
paths they have in the upstream `cognee-frontend` tree. `frontend.nix`
copies each feature over the unpacked source and fails the build if upstream
already has a file at one of those paths. Each module directory has an
`upstream.ts` through which all of its imports of upstream code pass, so a
rename upstream breaks one file. Tests live with the feature, and the build
runs every `*.test.ts(x)` file under `dashboard/`.

An upstream file is edited only at a seam: a `substituteInPlace
--replace-fail` line in `frontend.nix` that names a string upstream must
still contain and what replaces it. A seam adds an import, puts one line of
JSX inside a feature's component, or hands a call to a feature's function.
No upstream test file is edited.

| Feature | What it adds | Upstream files with a seam |
| --- | --- | --- |
| `manage-users` | **Administration → Manage Users**, pages under `src/app/(app)/manage-users/` | `CustomAppShellNavbar.tsx` |
| `api-keys` | Working **API Keys**, and agent setup dialogs that create a key on request | the three stubs in `src/modules/apiKeys/`; the import of the setup modal in `OverviewPage.tsx` and `SetupConnectorSection.tsx` |
| `memory-reader` | The document reader on **Datasets** and on a dataset's own page | `datasets/[id]/page.tsx`, `FilesTable.tsx`, `DocumentsPanel.tsx`, `DocumentList.tsx` |
| `dataset-ontology` | The dataset's own ontology on the server, on its page's **Ontology** menu. An account that can write to the dataset sets it to one of its own uploads with `PUT /api/v1/datasets/{id}/schema`. **Automatic** sends no ontology, so the server uses that one: the menu names it, and names who uploaded it when the viewer is that account or a superuser. Upstream's menu lists only the signed-in account's uploads and keeps its pick per account, so it showed neither | `datasets/[id]/page.tsx`, `MemoryCustomizationBar.tsx` |
| `permission-errors` | A 403 from the server is a permission the account lacks, not a lost session. Upstream signed the browser out on a 401 or a 403, so a superuser deleting a dataset it had no grant on was logged out. Only a 401 still goes to sign-in; a refused write shows **Not allowed** with the server's reason, a page's own refused reads stay quiet, and the datasets list reloads after a refused delete it had already dropped from view | `localFetch.ts`, `useBrainsData.ts` |
| `releases` | The `/api/releases` route, the self-hosted **Release notes** page, the update link in the top bar | `releases/page.tsx`, `useReleases.ts`, `HelpMenu.tsx` |
| `overview` | The four **Overview** panels upstream ships as Cognee Cloud notices: a memory map of datasets, server and agents; LLM spend by work type; memory health per dataset; an activity log. Also the **Activity** page, `/activity`, the full log, filterable by agent type, work, failures, dataset, account and session from its query string (upstream's `?via=` and `?session=` links), with **Retry** on a failed operation the server can still run again | the four panel imports and the subtitle in `OverviewPage.tsx`; the default export of `activity/page.tsx` |

Next's router is file-based, so a new page or route handler needs no seam.
The `api-keys` build step also fails if any other upstream file starts
importing the setup modal directly, because that file would skip the wrapper.

Two patch files remain, each restyling one upstream component in place,
which a feature directory cannot do:

- `dashboard-login.patch` empties the sign-in form's pre-filled default
  credentials and names its fields for password managers.
- `dashboard-topbar-narrow.patch` lets the top bar fit a phone-width screen.

To work on a feature with editor tooling, unpack `cognee-frontend`, apply
the patches and seams, copy `dashboard/*/` over it and run `npm ci`; then
`npx jest`, `npx tsc --noEmit` and `npx eslint` work on the feature's files.

Python that runs inside the Cognee server lives in `backend/`, apart from the
Nix files that define this flake. Nothing there is run by hand:
`admin_users.py` and `admin_socket.py` are installed into the package,
`dual-listener.py` is the service's launcher when the capacity proxy or the
operator socket is on, `cognee-admin.py` is the operator socket's client, and
the `test-*.py` files are their tests.

The backend half of Manage Users is `backend/admin_users.py`, installed into the
Cognee package by `package.nix` and mounted with one `--replace-fail` edit to
`cognee/api/client.py`. The same edit mounts `backend/local_overview.py`,
the read-only `GET /api/v1/local-overview/usage` behind the Overview. It sums
the activity table's terminal, top-level rows over a window on the server,
because the activity feed returns at most 500 rows and a busy server writes
that many in hours. Its visibility is the feed's own, and it prices tokens at
the configured LLM's rate from Cognee's pricing table. Every total also carries
the part its failed operations spent (`failed_tokens_*`, `failed_cost_usd`).
A background record written at launch (a remember before `941ca40`, a session
remember bridging to an improve) has none of its work's tokens, and its runs
are not top-level, so the route folds the runs that ended after the record
into its row: their tokens and end, and a failed stage of its own fails it.
The same module serves the Activity page's Retry: `POST
/api/v1/local-overview/retryable` says which failed operations can run again
and why not, and `POST /api/v1/local-overview/retry/{operation_id}` runs one
again in the background as the account it ran as: an improve for its
sessions while the session cache still holds them (answering with its
ticket), a remember's cognify over its dataset. Recalls and deletes are not
retried. Both are superuser-only through the dashboard's session cookie, with
the admin routes' intent header.
`checks.cognee-local-overview` runs `backend/test-local-overview.py`. Every route requires a superuser's dashboard session
cookie; API keys and bearer tokens are refused. `checks.cognee-admin-users`
runs `backend/test-admin-users.py` against the packaged app. `checks.cognee-dual-listener`
runs `backend/test-dual-listener.py` with the packaged Python and Uvicorn,
including that only the admin socket reaches the operator interface.
`checks.cognee-admin-socket` runs `backend/test-admin-socket.py` against the
packaged app with a throwaway age key: every operation, every refusal, and an
issued key that decrypts and signs in as its account while its value appears
nowhere else. All run under `nix flake check` from this directory.

## Updating

The Python backend runs a release of `kriswill/cognee`, a fork whose default
branch, `custom`, is upstream's latest release plus the fixes and features mini
needs first. `pyproject.toml` pins the release tag (`v1.6.18+custom.1`), and
`uv.lock` records the commit it resolved to. The fork's `FORK.md` lists what
each release changes and how a release is cut
([decision](../../knowledge/decisions/cognee-fork-releases.md)). To deploy a
new release, change `tag` in `pyproject.toml`, run `uv lock`, build, and run
`nrs`; the server migrates its database on start. Remove the Git source
override once upstream ships everything the fork carries. The frontend and
Hermes plugin keep their separate upstream pins.

For a version upgrade, change the Python pin in `pyproject.toml` and run
`uv lock`. Update the separately pinned dashboard tag and hashes in `frontend.nix` and
check its source substitutions against the new tag. A failed `--replace-fail`, an overlay
collision, a type error in an `upstream.ts`, or a failing feature test names
what moved upstream. Build both packages on Apple Silicon and
check dashboard access and an authenticated remember and recall. Back up
existing state before activating a new version because Cognee can migrate
data on startup.

Since 1.6.11, `mini` keeps its explicit FastEmbed provider and
`BAAI/bge-small-en-v1.5` model. The migration to the new default local embedding
model is for installs that leave the provider and model unconfigured; do not
drop the existing pins during the upgrade. The 1.6.12 frontend uses the same
npm lockfile as 1.6.11, and the 1.6.18 and 1.6.19 frontends are identical to 1.6.17's. 1.6.21
changes only its npm lockfile.
1.6.18 cuts chunks at 2048 tokens by default, or at the embedding model's limit
where that is smaller, so mini's 512-token model keeps its chunk size. The 1.6.12
frontend's sign-out became a page that calls the backend and
then opens the login page by a relative path, so the substitution that fixed
the old `/api/local-signout` route's absolute redirect is gone.
