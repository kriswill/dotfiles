---
type: Darwin Module
title: Cognee on mini
description: 'Mini serves Cognee agent memory and its dashboard over LAN HTTPS, with local storage and OpenAI inference.'
resource: modules/hosts/mini/cognee.nix
tags: [darwin-module, host-specific]
generated: { by: codex/gpt-6, at: 2026-11-26T16:57:51-08:00 }
---

[Mini](../hosts/mini.md) serves the [Cognee dashboard and API](cognee.md)
at `https://cognee.mini.home.lan`, a site on mini's shared [Caddy](caddy.md).
Its old address, `https://mini.home.lan:8443`, was removed on 2026-11-29. The
name is an A record on the UniFi gateway pointing at mini's wired address;
update it with the address. LAN clients trust the LAN CA's root,
`lib/cognee-root.crt`, through [client trust](cognee.md).

Cognee's main database and session cache are on mini's
[shared PostgreSQL](mini-postgres.md) since 2026-12-01 (`database.url`): the
`cognee` role (for `_cognee`, by peer login over the socket) owns the
`cognee` database, which has `vector` for when vectors move off LanceDB
([decision](../decisions/shared-postgres-on-mini.md)). The data was copied
from the SQLite files with `migrate-sqlite-to-postgres.py` (96,615 rows,
verified per table); those files stay in `/var/lib/cognee/system/databases`
as the rollback, frozen at 10:06 UTC that day.

k is a Cognee operator (`services.cognee.admin.operators`): `cognee-admin`
creates service accounts, issues their keys as sops ciphertext for the
nebula, k, mini and soc host keys, creates datasets as their owners, sets
grants and renames datasets no superuser owns, and restarts the server,
all without sudo, through the Cognee process's own socket. k can also read
and write everything under `/var/lib/cognee` through an inherited ACL entry,
which Kris chose on 2026-11-30. Hermes's cognee-manager uses the same socket
from its sandbox
([decision](../decisions/cognee-operator-socket.md)).

`cognee-admin status` reads the operator process's live counters and the
existing hourly capacity export. CPU seconds are cumulative and RSS is a
peak, not current memory. Use the export timestamp and age before comparing
samples; a missing or invalid export is unavailable, not zero. This command
does not scan the state directory or query SQLite, and a successful response
does not prove the frontend, TLS route or authenticated Recall is healthy.

Cognee reads its OpenAI credential from [sops-nix](sops.md). Ingestion
sends document chunks for graph extraction. Generated recall sends the
retrieved context to the model. Cognee stores data and generates FastEmbed
vectors on `mini`.

`POOL_ARGS` gives each of Cognee's two engines (the main database and the
session cache) 10 kept and 30 overflow connections, and a caller waits at most
60 s for one instead of Cognee's 360 s; up to 80 at a burst, of PostgreSQL's
200. A 4 + 4 pool jammed for minutes on 2026-12-01, when every signed-in
request held two connections at once
([decision](../decisions/shared-postgres-on-mini.md)).

## Capacity monitoring

The hourly Hermes watchdog retains 180 days of numeric samples in
`$HERMES_HOME/state/cognee-capacity/history.sqlite`. The watchdog scripts and
schedules are managed in the live Hermes profile, not installed by this
module. Run `python3 $HERMES_HOME/scripts/cognee_capacity.py` for the weekly
review's input.
The hourly `cognee-watch.py` checks loopback backend health separately from
the canonical HTTPS dashboard (`200`) and anonymous API auth gate (`401`).
On a Caddy route change, check the live profile script for stale hostnames or
ports. `python3 "$HERMES_HOME/scripts/cognee-watch.py" --baseline` verifies
the checks; the scheduled invocation must produce no output when healthy.

The profile-local `cognee-report` skill on mini is separate from monitoring.
It aggregates Hermes credit diagnostics and the authenticated principal's
Recall, Remember and Improve ledger rows without running those operations.
It reports server-side latency and distinguishes background acceptance from
completion; it cannot establish an overall recall hit rate or answer quality.

Host disk headroom, memory pressure, swap, load, API-account RSS/CPU and
health latency are distinct from Cognee's own growth. After `nrs`, the
`org.nixos.cognee-capacity` job publishes service-state bytes, document
and dataset counts, and recorded remember/recall activity for the trailing
hour at `/var/lib/cognee-capacity/latest.json`. It runs as the service user;
no document text, query, account identifier or API key is exported.
`psql` uses peer authentication and a bounded read-only query. `postgres_bytes`
measures the main database including session cache, **outside** `store_bytes`.
Only completed top-level operations ending in the trailing hour are counted.
After the December 1 cutover, samples without `postgres_bytes` are not valid
live database readings. SQLite and WAL sizes refer to rollback storage.
The profile watchdog pages for consecutive high-load hours or high load with
a health probe of at least three seconds. Endpoint failures still alert at once.
The weekly review writes the full report locally and delivers a short digest.
The `cognee-report` skill's `scripts/mini.ts` reads bounded numeric provider
timings (prefetch, consumer wait, explicit Recall and capture worker); no
prompt, response, identifier or operation outcome is included in those events.

Each sample also splits the state directory's allocated bytes by component
(`components`) and names the installed engine versions (`versions`: Cognee,
LanceDB, Lance format, Ladybug, FastEmbed, SQLite). The split is a path
classifier in [`cognee-capacity.py`](../../modules/hosts/mini/cognee-capacity.py):
`lancedb`, `ladybug`, `model_cache`, `sqlite`, `wal`, `logs`, `ingest` and
`other` (directories and strays). The components sum to `store_bytes`, which
now comes from the same walk instead of `du`. A store format the classifier
does not know, as an upgrade may bring, gets its own `other.<suffix>` key once
it holds 1 MiB, so it has a series from its first day; give it a real key and
label when it appears. Adding a key needs no other change. If an edit moves
bytes between existing keys, bump `COMPONENTS_SCHEMA`: the page then compares
only readings taken under the current definition. To record the version of a
new engine, add its distribution name to `ENGINES` in the exporter and its
label in the page script. The watchdog stores the exporter's JSON unchanged,
so none of this needs a change in the Hermes profile.

The forecast uses up to 28 days of daily medians and needs seven days with
at least 12 hourly samples each. Warn at 90 days to the disk reserve
(the larger of 10% or 20 GiB); escalate at 30 days. CPU, memory pressure
and latency warnings use sustained observations, not a linear RAM estimate.
Missing exporter data is unknown, not zero. On-host alerts cannot detect a
total host outage while it is happening.

Open `/capacity` on mini's existing Cognee HTTPS origin after signing in as the
human operator. Warnings and disk runway come first, then daily storage and
hourly operation-duration charts. **Storage by component** lists each
component's size, share, change and trend from one reading per UTC day over
up to 180 days, flags components that appeared or disappeared, and lists
version changes by date. The same series is served as JSON at
`/capacity/storage.json` (same session cookie and operator allowlist; API keys
are not accepted). Chart gaps are not interpolated; open
**Raw measurements** for exact readings and operation counts. Reload the page
to see the latest readings. Caddy routes `/capacity` and `/capacity/` to Bun
over a Unix socket, and Bun checks the session over Cognee's API socket.
When capacity is enabled, Caddy also uses the API socket for its HTTPS API
routes. Only the respective service accounts can replace the socket files;
if either listener is down, the request fails without a TCP fallback.
Cognee still uses one worker and retains its loopback TCP port for local
clients. On a fresh host, create `/var/lib/cognee-capacity-page/viewer.env`
(`k:_www`, `0640`) with
`CAPACITY_VIEWER` set to the operator's Cognee login email. Do not put this
allowlist or the operator's password in the repository. A separate publisher
copies the last 28 days of numeric history every five minutes, and the
180-day daily storage series to `storage.json` beside it, so the web
process does not need access to Hermes or Cognee databases. Discord delivery
is not configured.

## Release notes and updates

The dashboard's `/releases` page uses the version reported by the running
Cognee API's `/health`, not the version in the checkout. It fetches the
matching GitHub release notes and separately shows notes for GitHub's latest
stable release when its version is newer. The top-bar badge links to that
section. An unavailable check is not treated as up to date. The frontend
caches the upstream check for 15 minutes; no GitHub token or browser-side
GitHub request is needed. The badge does not install updates.

## The `dotfiles` dataset

The `dotfiles` dataset (owned by `dotfiles-sync`) holds the agent notes from
`memory/notes/`, which Claude Code sessions in the dotfiles checkout load and
recall ([Dotfiles Cognee](dotfiles-cognee.md)). Until 2026-12-02 an
[OKF mirror](okf-cognee-sync.md) also copied `knowledge/` and `docs/` into it
every 30 minutes. That job was retired: docs stay in the repo, and notes cite
them by path ([decision](../decisions/dotfiles-agent-memory-notes.md)).

## Source

- Module: [`modules/hosts/mini/cognee.nix`](../../modules/hosts/mini/cognee.nix)
- Capacity UI: [`cognee-capacity-page.js`](../../modules/hosts/mini/cognee-capacity-page.js)
- Releases UI and endpoint: [`dashboard/releases/`](../../flakes/cognee/dashboard/releases/src/modules/self-hosted-releases/ReleaseNotesPage.tsx)
