"""Usage totals for the self-hosted Overview page.

The activity feed (GET /api/v1/activity/pipeline-runs) pages at most 500 rows,
and a busy server writes that many in a few hours, so a spend chart summed
from it in the browser is silently truncated. This route sums the same table
over a time window on the server instead.

It is read-only. Visibility is the activity feed's own: rows the caller or
their agents wrote, plus rows on datasets shared with them. Only terminal,
top-level rows are counted. A pipeline run writes a start row and a terminal
row with the same id, and only the terminal row carries tokens. A child run's
tokens are already included in its parent's, so summing both would count
them twice (the feed's own docstring states both rules).

Pipeline rows do not record which model they called. They are priced at the
configured LLM model's rate from Cognee's pricing table, the same table that
prices session usage. A model missing from that table costs nothing, and
`rates` is then null so the page can say the figure is unpriced.
"""

from collections import defaultdict
from datetime import datetime, timedelta, timezone
from math import ceil
from typing import Literal

from fastapi import APIRouter, Depends, Query
from fastapi.responses import JSONResponse
from sqlalchemy import or_, select

from cognee.infrastructure.databases.relational import get_relational_engine
from cognee.modules.pipelines.models import PipelineRun
from cognee.modules.pipelines.operations.run_sessions import get_run_session_ids
from cognee.modules.session_lifecycle.usage_tracking import estimate_cost_usd
from cognee.modules.users.methods import get_authenticated_user, get_visible_user_ids
from cognee.modules.users.models import User
from cognee.modules.users.permissions.methods import get_permitted_dataset_ids

router = APIRouter(prefix="/api/v1/local-overview", tags=["local-overview"])

Range = Literal["24h", "7d", "30d", "all"]
WINDOWS = {"24h": timedelta(hours=24), "7d": timedelta(days=7), "30d": timedelta(days=30)}
HOUR = 3600
DAY = 24 * HOUR
# Bars per window: hourly for a day, six-hourly for a week, daily beyond.
BUCKETS = {"24h": HOUR, "7d": 6 * HOUR, "30d": DAY}
# "all" is daily until the chart would pass this many bars, then weekly.
MAX_DAILY_BARS = 120
# Session lookups go to the database in batches below SQLite's variable limit.
SESSION_BATCH = 500
NO_STORE = {"Cache-Control": "no-store"}


def utc(value: datetime | None) -> datetime | None:
    """SQLite returns naive datetimes; every stored time is UTC."""
    if value is None:
        return None
    return value if value.tzinfo else value.replace(tzinfo=timezone.utc)


def iso(value: datetime | None) -> str | None:
    return value.isoformat() if value else None


def bucket_start(at: datetime, size: int, offset_s: int) -> datetime:
    """The start of the bar `at` falls in, aligned to the viewer's local midnight."""
    local = int(at.timestamp()) + offset_s
    return datetime.fromtimestamp(local - local % size - offset_s, tz=timezone.utc)


def percentile(sorted_values: list[float], fraction: float) -> float | None:
    if not sorted_values:
        return None
    index = min(len(sorted_values) - 1, max(0, ceil(fraction * len(sorted_values)) - 1))
    return round(sorted_values[index], 3)


def session_agent(session_id: str) -> str | None:
    """The client a session id names, by the prefixes the agent plugins use."""
    lowered = session_id.lower()
    for prefix, agent in (
        ("claude_desktop_", "claude_desktop"),
        ("claude_", "claude_code"),
        ("cc_", "claude_code"),
        ("codex_", "codex"),
        ("hermes_", "hermes_agent"),
        ("opencode_", "opencode"),
        ("openclaw_", "openclaw"),
        ("cursor_", "cursor"),
        ("gemini_", "gemini_cli"),
        ("search-ui-", "dashboard"),
    ):
        if lowered.startswith(prefix):
            return agent
    return None


async def user_agent_types(user_ids: set) -> dict:
    """Each user's most recently active registered client type, if any."""
    from cognee.modules.agents.registry import (
        list_persisted_agent_connections,
        list_registered_agent_connections,
    )

    connections = await list_persisted_agent_connections(list(user_ids), active_only=False)
    connections += [c for c in list_registered_agent_connections() if c.user_id in user_ids]
    oldest = datetime.min.replace(tzinfo=timezone.utc)
    latest = {}
    for connection in sorted(connections, key=lambda c: utc(c.last_active_at) or oldest):
        if connection.user_id is not None and connection.type not in ("unknown", "sdk"):
            latest[connection.user_id] = connection.type
    return latest


async def session_ids_of(row_ids: list) -> dict:
    sessions = {}
    for start in range(0, len(row_ids), SESSION_BATCH):
        sessions.update(await get_run_session_ids(row_ids[start : start + SESSION_BATCH]))
    return sessions


def blank():
    return {
        "calls": 0, "failed": 0, "noop": 0,
        "tokens_in": 0, "tokens_out": 0, "embedding_tokens": 0,
        # The part of the tokens above that operations which failed spent.
        "failed_tokens_in": 0, "failed_tokens_out": 0, "failed_embedding_tokens": 0,
    }  # fmt: skip


def tally(total: dict, row) -> None:
    total["calls"] += 1
    if row.outcome == "failed":
        total["failed"] += 1
        total["failed_tokens_in"] += row.tokens_in or 0
        total["failed_tokens_out"] += row.tokens_out or 0
        total["failed_embedding_tokens"] += row.embedding_tokens or 0
    elif row.outcome == "noop":
        total["noop"] += 1
    total["tokens_in"] += row.tokens_in or 0
    total["tokens_out"] += row.tokens_out or 0
    total["embedding_tokens"] += row.embedding_tokens or 0


@router.get("/usage")
async def usage(
    range: Range = Query("24h", description="Window ending now: 24h, 7d, 30d, or all."),
    utc_offset_minutes: int = Query(
        0,
        ge=-14 * 60,
        le=14 * 60,
        description="The viewer's offset from UTC, so daily bars start at local midnight.",
    ),
    user: User = Depends(get_authenticated_user),
):
    """Token, cost, failure and duration totals over a window.

    ## Response
    - **range**, **since**, **until**, **bucket_seconds**: the window and bar size.
    - **llm_model** / **embedding_model**: the configured models.
    - **rates**: `{input_per_m, output_per_m}` in USD for the LLM model, or null
      when Cognee's pricing table does not list it.
    - **totals**: calls, failed, noop, tokens_in, tokens_out, embedding_tokens,
      cost_usd, and the share of those failed operations spent:
      failed_tokens_in, failed_tokens_out, failed_embedding_tokens,
      failed_cost_usd. A failed operation's tokens were still paid for.
    - **operations**: the same per operation, plus median_s and p95_s.
    - **series**: one entry per bar, oldest first, with per-operation calls,
      failed, tokens, cost_usd, failed_tokens and failed_cost_usd. Bars with
      no activity are included.
    - **datasets**: per dataset id, calls, failed, tokens, cost_usd, last_at and
      the latest failure's error class.
    - **agents**: per client type (claude_code, codex, hermes_agent, ... or
      `other`), calls, failed, tokens, cost_usd and last_at.
    """
    from cognee.infrastructure.databases.vector.embeddings.config import get_embedding_config
    from cognee.infrastructure.llm.config import get_llm_config

    now = datetime.now(timezone.utc)
    since = now - WINDOWS[range] if range in WINDOWS else None
    offset_s = utc_offset_minutes * 60

    visible_user_ids = await get_visible_user_ids(user.id)
    permitted_dataset_ids = set(await get_permitted_dataset_ids(user.id))
    visibility_terms = [PipelineRun.user_id.in_(visible_user_ids)]
    if permitted_dataset_ids:
        visibility_terms.append(PipelineRun.dataset_id.in_(permitted_dataset_ids))

    statement = select(
        PipelineRun.id,
        PipelineRun.created_at,
        PipelineRun.started_at,
        PipelineRun.ended_at,
        PipelineRun.operation_name,
        PipelineRun.pipeline_name,
        PipelineRun.outcome,
        PipelineRun.error_class,
        PipelineRun.tokens_in,
        PipelineRun.tokens_out,
        PipelineRun.embedding_tokens,
        PipelineRun.dataset_id,
        PipelineRun.user_id,
    ).where(
        or_(*visibility_terms),
        PipelineRun.outcome.is_not(None),
        PipelineRun.parent_operation_id.is_(None),
    )
    if since is not None:
        statement = statement.where(PipelineRun.created_at >= since)
    statement = statement.order_by(PipelineRun.created_at)

    async with get_relational_engine().get_async_session() as session:
        rows = (await session.execute(statement)).all()

    llm_model = get_llm_config().llm_model
    embedding_model = get_embedding_config().embedding_model
    input_rate = estimate_cost_usd(llm_model, 1_000_000, 0)
    output_rate = estimate_cost_usd(llm_model, 0, 1_000_000)
    embedding_rate = estimate_cost_usd(embedding_model, 1_000_000, 0)
    rates = (
        {"input_per_m": input_rate, "output_per_m": output_rate}
        if input_rate or output_rate
        else None
    )

    def cost(total: dict, part: str = "") -> float:
        """The total's cost, or with part="failed_" what its failed operations cost."""
        return round(
            (total[f"{part}tokens_in"] * input_rate
             + total[f"{part}tokens_out"] * output_rate
             + total[f"{part}embedding_tokens"] * embedding_rate) / 1_000_000,
            6,
        )  # fmt: skip

    if range in BUCKETS:
        size = BUCKETS[range]
    else:
        first = utc(rows[0].created_at) if rows else now
        size = DAY if (now - first).total_seconds() <= MAX_DAILY_BARS * DAY else 7 * DAY
    window_start = since or (utc(rows[0].created_at) if rows else now)
    series = {}
    bar = bucket_start(window_start, size, offset_s)
    while bar <= now:
        series[bar] = defaultdict(blank)
        bar += timedelta(seconds=size)

    session_ids = await session_ids_of([row.id for row in rows])
    agent_of_user = await user_agent_types({row.user_id for row in rows if row.user_id})

    totals = blank()
    operations = defaultdict(blank)
    durations = defaultdict(list)
    datasets = defaultdict(lambda: {**blank(), "last_at": None, "last_error": None})
    agents = defaultdict(lambda: {**blank(), "last_at": None})

    for row in rows:
        created = utc(row.created_at)
        name = row.operation_name or row.pipeline_name or "unknown"
        tally(totals, row)
        tally(operations[name], row)
        tally(series[bucket_start(created, size, offset_s)][name], row)
        started, ended = utc(row.started_at), utc(row.ended_at)
        if started and ended:
            durations[name].append(max(0.0, (ended - started).total_seconds()))

        if row.dataset_id is not None:
            dataset = datasets[str(row.dataset_id)]
            tally(dataset, row)
            dataset["last_at"] = created
            if row.outcome == "failed":
                dataset["last_error"] = row.error_class

        agent_type = next(
            (a for a in map(session_agent, session_ids.get(row.id, [])) if a), None
        ) or agent_of_user.get(row.user_id, "other")
        agent = agents[agent_type]
        tally(agent, row)
        agent["last_at"] = created

    def priced(total: dict, **extra) -> dict:
        return {**total, "cost_usd": cost(total), "failed_cost_usd": cost(total, "failed_"), **extra}

    body = {
        "range": range,
        "since": iso(since),
        "until": iso(now),
        "bucket_seconds": size,
        "llm_model": llm_model,
        "embedding_model": embedding_model,
        "rates": rates,
        "totals": priced(totals),
        "operations": sorted(
            (
                priced(
                    total,
                    name=name,
                    median_s=percentile(sorted(durations[name]), 0.5),
                    p95_s=percentile(sorted(durations[name]), 0.95),
                )
                for name, total in operations.items()
            ),
            key=lambda o: (-o["cost_usd"], -o["calls"]),
        ),
        "series": [
            {
                "t": iso(start),
                "ops": {
                    name: {
                        "calls": total["calls"],
                        "failed": total["failed"],
                        "tokens": total["tokens_in"] + total["tokens_out"],
                        "cost_usd": cost(total),
                        "failed_tokens": total["failed_tokens_in"] + total["failed_tokens_out"],
                        "failed_cost_usd": cost(total, "failed_"),
                    }
                    for name, total in ops.items()
                },
            }
            for start, ops in series.items()
        ],
        "datasets": [
            priced(
                {k: v for k, v in total.items() if k != "last_at"},
                dataset_id=dataset_id,
                last_at=iso(total["last_at"]),
            )
            for dataset_id, total in datasets.items()
        ],
        "agents": sorted(
            (
                priced(
                    {k: v for k, v in total.items() if k != "last_at"},
                    type=agent_type,
                    last_at=iso(total["last_at"]),
                )
                for agent_type, total in agents.items()
            ),
            key=lambda a: -a["calls"],
        ),
    }
    return JSONResponse(body, headers=NO_STORE)
