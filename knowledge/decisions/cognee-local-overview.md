---
type: Decision
title: Build the Self-Hosted Cognee Overview from the Server's Own Records
description: 'The four Overview panels the open-source dashboard ships as Cognee Cloud notices are rebuilt from records the self-hosted server already keeps: a memory map, measured LLM spend, memory health per dataset and an activity log, with one read-only backend route that sums the activity table server-side.'
tags: [cognee, dashboard, observability, mini]
status: stable
generated: { by: claude-code/opus-5.5, at: 2026-11-30T10:30:00-08:00 }
sources:
  - id: subflake-readme
    resource: ../../flakes/cognee/README.md
    title: 'flakes/cognee/README.md, "Dashboard changes" (the overview feature and its seams)'
  - id: cloud-dashboard
    resource: https://docs.cognee.ai/cognee-cloud/ui/dashboard.md
    title: 'Cognee Cloud docs: Dashboard (cost savings: 7x tokens at frontier list price)'
  - id: cloud-coverage
    resource: https://docs.cognee.ai/cognee-cloud/ui/memory-coverage.md
    title: 'Cognee Cloud docs: Memory Coverage (LLM-as-judge replay of recall questions)'
  - id: activity-router
    resource: https://github.com/topoteretes/cognee/blob/v1.6.11/cognee/api/v1/activity/routers/get_activity_router.py
    title: 'Cognee 1.6.11 GET /api/v1/activity/pipeline-runs (500-row pages, dedupe and tree rules)'
---

**Where:** [Cognee](../packages/cognee.md) (`dashboard/overview/`,
`backend/local_overview.py`), [Cognee on mini](../modules/mini-cognee.md).

## Context

Cognee 1.6.11's dashboard renders its Overview, but the memory graph, Cost
Savings, Memory Coverage and Activity panels are stubs that say "is a Cognee
Cloud feature". In Cloud they read the tenant billing backend, a credit balance
and an LLM-judge coverage service.[^cloud-dashboard] None of those exist on a
self-hosted server, and the coverage backend is not in 1.6.11 at all; it lives
on an unmerged upstream branch.[^cloud-coverage]

Cloud's "savings" figure is an estimate. It assumes the same work would take 7
times the tokens without Cognee, priced at frontier list rates.[^cloud-dashboard]
On mini the meaningful number is what the server itself spends at OpenAI. That
spend is mostly background `improve` runs, which no session is charged for, so
`/sessions/stats` undercounts it. On 2026-11-30 the stats endpoint reported
$0.37 across all sessions, while `improve` had sent 2.1M tokens in 17 hours.

The activity feed records every operation's tokens and outcome, but it returns
at most 500 rows per page. A busy server writes that many in hours, so totals
summed in the browser are truncated without warning.[^activity-router]

## Decision

- **Replace the four stubs under the names `OverviewPage.tsx` imports**:
  four `--replace-fail` import swaps plus the subtitle line, following the
  [source overlay](cognee-dashboard-source-overlays.md) pattern. Each
  replacement keeps its stub's props.
- **Add one read-only route, `GET /api/v1/local-overview/usage`**, mounted
  through the same `client.py` seam as Manage Users. It sums terminal,
  top-level `pipeline_runs` rows over a window (24h, 7d, 30d or all), with the
  activity feed's visibility. A background record written at launch carries
  none of its work's tokens, so the runs that ended after it fold into its
  row (the Activity views read it the same way); the server writes a
  background remember's record when its work ends from fork commit
  `941ca40`. It prices tokens at the configured LLM's rate from Cognee's
  own pricing table (the one sessions are priced with) and
  returns per-operation, per-bar, per-dataset and per-agent totals.
- **Show measured spend, not estimated savings.** The spend panel is titled
  "LLM spend". It reports cost by work type (improve, remember, recall,
  forget) and says so when the model has no list price. What operations that
  failed spent is broken out, in total and per work type (added 2026-11-30):
  a failed operation's tokens were still paid for, and on `dotfiles-knowledge`
  the improves that failed had spent about six times what the ones that
  succeeded did.
- **Coverage becomes memory health per dataset**: graph size from
  `/datasets/graph-summary`, searchability from `/datasets/status/memory`, and
  24h operations and failures from the new route.
- **No metrics stack.** Cognee can push OpenTelemetry metrics over OTLP, but
  `pipeline_runs` already holds durable, timestamped per-operation records, so
  nothing else (such as Prometheus) needs to run.
- **`/activity` is the full log, read straight from the feed** (added
  2026-11-30). Upstream stubs that page too, while its own links still point
  at it: an agent's dialog opens `/activity?via=Claude%20Code`, and
  Connections opens `/activity?session=<id>`. The page keeps those parameters
  and adds work, failures, dataset and account, all in the query string. It
  pages the feed with `offset`, 500 rows at a time, and passes the session
  and dataset filters to the feed (`session_id`, `dataset_id`), which
  supports them, so no new route is needed. Agent type is read the way the
  rest of the dashboard reads it: the session id's client prefix, then the
  account's client type, then the surface the call arrived on.
- **Retry a failed operation from `/activity`** (added 2026-11-30). Two
  superuser-only routes in `backend/local_overview.py`: `retryable` reports,
  per failed operation, whether its input is still on the server and why not;
  `retry` runs it again in the background **as the account it ran as**. That
  is a requirement, not a choice: a session's turns are cached under its own
  user, so an improve run as the dashboard's superuser would find no session.
  Improves need their session still cached and answer with a ticket the page
  follows; remembers rerun cognify over their dataset. Recalls are questions
  to ask again, and deletes are never repeated from a button.

## Consequences

- The Overview now shows that `improve` drives most of the LLM bill (81% of 7
  days' $1.55 on 2026-11-30). It also shows that `improve` keeps failing on
  `dotfiles-knowledge` (LookupError and RuntimeError in memify).
- Rows written before SDK-399 carry no tokens and count as zero. Pipeline rows
  do not record their model, so a change of `LLM_MODEL` reprices history at
  the new rate.
- An upstream bump that renames a panel import, or changes the activity
  table's columns, fails the build at the seam or in
  `checks.cognee-local-overview`.

[^cloud-dashboard]: Cognee Cloud dashboard documentation.
[^cloud-coverage]: Cognee Cloud memory coverage documentation.
[^activity-router]: Cognee 1.6.11 activity router.
