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
from types import SimpleNamespace
from typing import Literal

from uuid import UUID

from fastapi import APIRouter, Body, Depends, Query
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


async def with_launched_work(rows: list) -> list:
    """Each top-level row with the work its record left out.

    A background call's record is written either when its work ends (improve,
    and remember since the server deferred its close) or at launch (remember
    before that, and a session remember whose improve bridges the session).
    A launch record carries none of the tokens its work spent, and the runs it
    started are not top-level, so that spend counted nowhere. The runs that
    ended after the record fold into its row: their tokens, their end, and a
    failed stage of its own failing it (a failed improve it started does
    not), as the Activity page reads it (ActivityLog.tsx ``settledResult``).
    """
    launches = {
        row.pipeline_run_id: row
        for row in rows
        if row.background and row.outcome == "succeeded" and row.pipeline_run_id
    }
    if not launches:
        return rows
    ids = list(launches)
    children = []
    async with get_relational_engine().get_async_session() as session:
        for start in range(0, len(ids), SESSION_BATCH):
            statement = select(
                PipelineRun.parent_operation_id,
                PipelineRun.pipeline_name,
                PipelineRun.outcome,
                PipelineRun.error_class,
                PipelineRun.tokens_in,
                PipelineRun.tokens_out,
                PipelineRun.embedding_tokens,
                PipelineRun.ended_at,
            ).where(
                PipelineRun.parent_operation_id.in_(ids[start : start + SESSION_BATCH]),
                PipelineRun.outcome.is_not(None),
            )
            children += (await session.execute(statement)).all()

    later = defaultdict(list)
    for child in children:
        closed = utc(launches[child.parent_operation_id].ended_at)
        ended = utc(child.ended_at)
        if closed and ended and ended > closed:
            later[child.parent_operation_id].append(child)

    settled = []
    for row in rows:
        work = later.get(row.pipeline_run_id)
        if not work:
            settled.append(row)
            continue
        failed = next((c for c in work if c.pipeline_name and c.outcome == "failed"), None)
        fields = row._asdict()
        for column in ("tokens_in", "tokens_out", "embedding_tokens"):
            fields[column] = (fields[column] or 0) + sum(getattr(c, column) or 0 for c in work)
        fields["ended_at"] = max(utc(c.ended_at) for c in work)
        if failed is not None:
            fields["outcome"] = "failed"
            fields["error_class"] = row.error_class or failed.error_class
        settled.append(SimpleNamespace(**fields))
    return settled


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
        PipelineRun.pipeline_run_id,
        PipelineRun.background,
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
    rows = await with_launched_work(rows)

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


# ── Retrying a failed operation ──
#
# The dashboard's Activity page offers Retry on a failed operation whose input
# is still on the server. A failed improve is run again for its sessions while
# the server's session cache still holds them; a failed remember (add, cognify,
# indexing) runs cognify again over its dataset, which picks up what did not
# finish. Either runs as the account the operation ran as: a session's turns
# are cached under its own user, and the run keeps that user's permissions.
# Recalls are questions to ask again, and deletes are never repeated from here.
#
# Superuser only, through the dashboard's session cookie (API keys and bearer
# tokens are refused, as on the admin routes), and a POST must carry the
# dashboard's intent header.

RETRY_IMPROVE = {"improve", "memify", "memify_pipeline"}
RETRY_COGNIFY = {"remember", "add", "add_pipeline", "cognify", "cognify_pipeline", "indexing_pipeline"}
NOT_RETRIED = {
    "recall": "A recall is a question; ask it again.",
    "search": "A search is a question; ask it again.",
    "delete": "Deletes are not repeated from the dashboard.",
    "forget": "Deletes are not repeated from the dashboard.",
    "prune": "Deletes are not repeated from the dashboard.",
}
MAX_RETRYABLE_QUERY = 200


def _retry_dependencies():
    from fastapi import HTTPException, Request, Response

    from cognee.api.admin_users import INTENT_HEADER, require_superuser

    async def guard(request: Request, response: Response):
        response.headers.update(NO_STORE)
        if request.headers.get("sec-fetch-site", "same-origin") not in ("same-origin", "same-site"):
            raise HTTPException(status_code=403, detail="Cross-site requests cannot retry operations.")
        if request.headers.get(INTENT_HEADER) != "1":
            raise HTTPException(status_code=400, detail="Retries must come from the dashboard.")

    return [Depends(require_superuser), Depends(guard)]


async def _failed_operation(operation_id):
    """The terminal row of a top-level operation, by its id (the feed's pipeline_run_id)."""
    statement = (
        select(PipelineRun)
        .where(
            PipelineRun.pipeline_run_id == operation_id,
            PipelineRun.parent_operation_id.is_(None),
            PipelineRun.outcome.is_not(None),
        )
        .order_by(PipelineRun.created_at.desc())
        .limit(1)
    )
    async with get_relational_engine().get_async_session() as session:
        return (await session.execute(statement)).scalars().first()


async def _sessions_in_cache(user_id, dataset_id, session_ids: list) -> list:
    from cognee.infrastructure.session.get_session_manager import get_session_manager

    manager = get_session_manager(dataset_id)
    present = []
    for session_id in session_ids:
        try:
            entries = await manager.get_session(
                user_id=str(user_id), session_id=session_id, last_n=1
            )
        except Exception:
            entries = None
        if entries:
            present.append(session_id)
    return present


async def assess_retry(row) -> dict:
    """Whether a failed operation can run again, how, and as whom."""
    if row is None:
        return {"retryable": False, "reason": "No such operation."}
    if row.outcome != "failed":
        return {"retryable": False, "reason": "It did not fail."}
    name = row.operation_name or row.pipeline_name or ""
    if name in NOT_RETRIED:
        return {"retryable": False, "reason": NOT_RETRIED[name]}
    kind = "improve" if name in RETRY_IMPROVE else "cognify" if name in RETRY_COGNIFY else None
    if kind is None:
        return {"retryable": False, "reason": f"A {name or 'unnamed'} operation is not retried."}
    if row.user_id is None or row.dataset_id is None:
        return {"retryable": False, "reason": "It was recorded without its account or dataset."}

    from cognee.modules.data.methods import get_authorized_dataset
    from cognee.modules.users.methods import get_user

    try:
        user = await get_user(row.user_id)
        writable = await get_authorized_dataset(user, row.dataset_id, "write")
    except Exception:
        writable = None
    if writable is None:
        return {"retryable": False, "reason": "Its account can no longer write that dataset."}
    found = {"retryable": True, "kind": kind, "user": user, "dataset_id": row.dataset_id}
    if kind == "cognify":
        return {**found, "reason": "Runs cognify again over its dataset."}

    recorded = (await get_run_session_ids([row.id])).get(row.id, [])
    if not recorded:
        return {"retryable": False, "reason": "It was recorded without its session."}
    present = await _sessions_in_cache(row.user_id, row.dataset_id, recorded)
    if not present:
        return {"retryable": False, "reason": "Its session is no longer in the server's cache."}
    return {**found, "session_ids": present, "reason": "Runs the improve again for its session."}


def _public(assessment: dict) -> dict:
    return {key: assessment[key] for key in ("retryable", "kind", "reason") if key in assessment}


@router.post("/retryable", dependencies=_retry_dependencies())
async def retryable(operation_ids: list[UUID] = Body(..., embed=True, max_length=MAX_RETRYABLE_QUERY)):
    """Which of these failed operations can run again, and why not, by operation id."""
    answers = {}
    for operation_id in dict.fromkeys(operation_ids):
        answers[str(operation_id)] = _public(await assess_retry(await _failed_operation(operation_id)))
    return JSONResponse(answers, headers=NO_STORE)


@router.post("/retry/{operation_id}", dependencies=_retry_dependencies())
async def retry(operation_id: UUID):
    """Run a failed operation again, as the account it ran as, in the background.

    An improve answers with its ticket (`GET /api/v1/improve/{ticket}`); a
    cognify starts and shows in the activity feed. 409 when it cannot run again.
    """
    from fastapi import HTTPException

    assessment = await assess_retry(await _failed_operation(operation_id))
    if not assessment["retryable"]:
        raise HTTPException(status_code=409, detail=assessment["reason"], headers=NO_STORE)
    if assessment["kind"] == "improve":
        from cognee.api.v1.improve import improve

        result = await improve(
            dataset=assessment["dataset_id"],
            session_ids=assessment["session_ids"],
            user=assessment["user"],
            run_in_background=True,
        )
        body = {"kind": "improve", "ticket": str(result.operation_id) if result.operation_id else None}
    else:
        from cognee.api.v1.cognify import cognify

        await cognify(
            datasets=[assessment["dataset_id"]], user=assessment["user"], run_in_background=True
        )
        body = {"kind": "cognify", "ticket": None}
    return JSONResponse(body, status_code=202, headers=NO_STORE)
