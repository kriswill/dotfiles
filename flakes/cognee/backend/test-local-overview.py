"""Run against the packaged Cognee app with scratch HOME and database paths."""

import asyncio
from datetime import datetime, timedelta, timezone
from uuid import uuid4

from fastapi.testclient import TestClient

from cognee.api.client import app
from cognee.infrastructure.databases.relational import get_relational_engine
from cognee.infrastructure.databases.relational.create_db_and_tables import create_db_and_tables
from cognee.modules.data.models.Dataset import Dataset
from cognee.modules.pipelines.models.PipelineRun import PipelineRun
from cognee.modules.pipelines.models.PipelineRunSession import PipelineRunSession
from cognee.modules.users.methods.create_user import create_user
from cognee.modules.users.permissions.methods import give_permission_on_dataset

USAGE = "/api/v1/local-overview/usage"
OWNER = "owner@example.com"
STRANGER = "stranger@example.com"
PASSWORD = "fixture-only-overview-password!"
NOW = datetime.now(timezone.utc)
ids = {}


def run(user, operation, hours_ago, *, dataset=None, outcome: str | None = "succeeded", tokens=(0, 0, 0),
        parent=None, pipeline=False, session=None, error=None, seconds=1.0):  # fmt: skip
    created = NOW - timedelta(hours=hours_ago)
    row = PipelineRun(
        id=uuid4(),
        pipeline_run_id=uuid4(),
        created_at=created,
        started_at=created - timedelta(seconds=seconds),
        ended_at=created,
        pipeline_name=operation if pipeline else None,
        operation_name=operation,
        outcome=outcome,
        error_class=error,
        tokens_in=tokens[0],
        tokens_out=tokens[1],
        embedding_tokens=tokens[2],
        dataset_id=dataset,
        user_id=user,
        parent_operation_id=parent,
    )
    extra = [PipelineRunSession(pipeline_run_row_id=row.id, session_id=session)] if session else []
    return row, extra


async def seed():
    await create_db_and_tables()
    owner = await create_user(OWNER, PASSWORD)
    stranger = await create_user(STRANGER, PASSWORD)
    async with get_relational_engine().get_async_session() as session:
        notes = Dataset(name="notes", owner_id=owner.id)
        private = Dataset(name="private", owner_id=stranger.id)
        shared = Dataset(name="shared", owner_id=stranger.id)
        session.add_all([notes, private, shared])
        await session.commit()
        ids.update(notes=str(notes.id), private=str(private.id), shared=str(shared.id))

        recall, recall_session = run(owner.id, "recall", 2, tokens=(100, 20, 50), session="claude_abc", seconds=0.5)  # fmt: skip
        improve, _ = run(owner.id, "improve", 3, dataset=notes.id, outcome="failed",
                         tokens=(1000, 500, 0), error="LLMError", seconds=60)  # fmt: skip
        # A child's tokens are already in its parent's, and a start row has none.
        child, _ = run(owner.id, "memify_pipeline", 3, dataset=notes.id, tokens=(900, 400, 0),
                       parent=improve.pipeline_run_id, pipeline=True)  # fmt: skip
        started, _ = run(owner.id, "cognify_pipeline", 1, dataset=notes.id, outcome=None,
                         tokens=(5, 5, 0), pipeline=True)  # fmt: skip
        # Another user's rows count only on a dataset shared with the caller.
        hidden, _ = run(stranger.id, "remember", 1, dataset=private.id, tokens=(7, 7, 0))
        visible, _ = run(stranger.id, "cognify_pipeline", 4, dataset=shared.id,
                         tokens=(200, 100, 30), pipeline=True)  # fmt: skip
        older, _ = run(owner.id, "recall", 72, tokens=(10, 10, 0))
        session.add_all([recall, improve, child, started, hidden, visible, older])
        await session.commit()
        session.add_all(recall_session)
        await session.commit()
    await give_permission_on_dataset(owner, shared.id, "read")


def login(client, email):
    client.cookies.clear()
    response = client.post("/api/v1/auth/login", data={"username": email, "password": PASSWORD})
    assert response.status_code == 200, (email, response.status_code)


def by(items, key):
    return {item[key]: item for item in items}


def main():
    asyncio.run(seed())
    client = TestClient(app, base_url="https://testserver")

    response = client.get(USAGE)
    assert response.status_code == 401, response.status_code

    login(client, OWNER)
    response = client.get(USAGE)
    assert response.status_code == 200, response.text
    assert response.headers["cache-control"] == "no-store"
    day = response.json()

    totals = day["totals"]
    assert totals["calls"] == 3, totals
    assert totals["failed"] == 1, totals
    assert totals["tokens_in"] == 100 + 1000 + 200, totals
    assert totals["tokens_out"] == 20 + 500 + 100, totals
    assert totals["embedding_tokens"] == 50 + 30, totals

    # gpt-5.6-luna lists at $0.20 in and $1.20 out per million; FastEmbed is free.
    assert day["llm_model"] == "openai/gpt-5.6-luna", day["llm_model"]
    assert day["rates"] == {"input_per_m": 0.2, "output_per_m": 1.2}, day["rates"]
    assert abs(totals["cost_usd"] - (1300 * 0.2 + 620 * 1.2) / 1e6) < 1e-9, totals
    # The failed improve's tokens count in the total and again as its failed part.
    assert (totals["failed_tokens_in"], totals["failed_tokens_out"]) == (1000, 500), totals
    failed_cost = (1000 * 0.2 + 500 * 1.2) / 1e6
    assert abs(totals["failed_cost_usd"] - failed_cost) < 1e-9, totals

    operations = by(day["operations"], "name")
    assert set(operations) == {"recall", "improve", "cognify_pipeline"}, operations
    assert operations["improve"]["median_s"] == 60.0, operations["improve"]
    assert operations["recall"]["p95_s"] == 0.5, operations["recall"]
    assert abs(operations["improve"]["failed_cost_usd"] - failed_cost) < 1e-9, operations["improve"]
    assert operations["recall"]["failed_cost_usd"] == 0, operations["recall"]

    assert day["bucket_seconds"] == 3600
    assert 24 <= len(day["series"]) <= 25, len(day["series"])
    starts = [datetime.fromisoformat(bar["t"]) for bar in day["series"]]
    assert all(b - a == timedelta(hours=1) for a, b in zip(starts, starts[1:])), starts
    assert sum(op["calls"] for bar in day["series"] for op in bar["ops"].values()) == 3
    failed_bars = [bar["ops"]["improve"] for bar in day["series"] if "improve" in bar["ops"]]
    assert [op["failed_tokens"] for op in failed_bars] == [1500], failed_bars
    assert abs(failed_bars[0]["failed_cost_usd"] - failed_cost) < 1e-9, failed_bars

    datasets = by(day["datasets"], "dataset_id")
    assert set(datasets) == {ids["notes"], ids["shared"]}, datasets
    assert datasets[ids["notes"]]["failed"] == 1
    assert datasets[ids["notes"]]["last_error"] == "LLMError"
    assert abs(datasets[ids["notes"]]["failed_cost_usd"] - failed_cost) < 1e-9
    assert datasets[ids["shared"]]["failed_cost_usd"] == 0

    agents = by(day["agents"], "type")
    assert agents["claude_code"]["calls"] == 1, agents
    assert agents["other"]["calls"] == 2, agents

    week = client.get(USAGE, params={"range": "7d"}).json()
    assert week["totals"]["calls"] == 4, week["totals"]
    assert week["bucket_seconds"] == 6 * 3600

    # Daily bars start at the viewer's local midnight: UTC-8 is 08:00 UTC.
    month = client.get(USAGE, params={"range": "30d", "utc_offset_minutes": -480}).json()
    assert month["bucket_seconds"] == 86400
    assert all(datetime.fromisoformat(bar["t"]).hour == 8 for bar in month["series"]), month["series"][0]

    assert client.get(USAGE, params={"range": "all"}).json()["totals"]["calls"] == 4
    # Cognee answers a request validation error with 400.
    assert client.get(USAGE, params={"range": "1y"}).status_code == 400
    assert client.get(USAGE, params={"utc_offset_minutes": 2000}).status_code == 400

    login(client, STRANGER)
    theirs = client.get(USAGE).json()
    assert theirs["totals"]["calls"] == 2, theirs["totals"]
    print("local overview usage: ok")


if __name__ == "__main__":
    main()
