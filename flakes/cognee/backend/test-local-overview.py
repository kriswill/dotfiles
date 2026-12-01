"""Run against the packaged Cognee app with scratch HOME and database paths."""

import asyncio
from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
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
RETRYABLE = "/api/v1/local-overview/retryable"
RETRY = "/api/v1/local-overview/retry"
INTENT = {"X-Cognee-Admin": "1"}
OWNER = "owner@example.com"
STRANGER = "stranger@example.com"
ADMIN = "admin@example.com"
RETRIER = "retrier@example.com"
LAUNCHER = "launcher@example.com"
PASSWORD = "fixture-only-overview-password!"
NOW = datetime.now(timezone.utc)
ids = {}


def run(user, operation, hours_ago, *, dataset=None, outcome: str | None = "succeeded", tokens=(0, 0, 0),
        parent=None, pipeline=False, session=None, error=None, seconds=1.0, background=None):  # fmt: skip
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
        background=background,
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

    # Background remembers on an account of their own. A launch record (written
    # when remember returned) gets the tokens, end and failed stages of the runs
    # it started that ended after it; a record written when its work ended
    # already has them.
    launcher = await create_user(LAUNCHER, PASSWORD)
    after = lambda hours, seconds: hours - seconds / 3600  # noqa: E731
    async with get_relational_engine().get_async_session() as session:
        launched = Dataset(name="launched", owner_id=launcher.id)
        session.add(launched)
        await session.commit()
        ids.update(launched=str(launched.id))
        launch, _ = run(launcher.id, "remember", 2, dataset=launched.id, background=True, seconds=0.01)
        cognify, _ = run(launcher.id, "cognify_pipeline", after(2, 15), dataset=launched.id,
                         tokens=(300, 50, 10), parent=launch.pipeline_run_id, pipeline=True)  # fmt: skip
        bridged, _ = run(launcher.id, "improve", after(2, 30), dataset=launched.id, outcome="failed",
                         tokens=(1000, 200, 0), parent=launch.pipeline_run_id, seconds=28)  # fmt: skip
        closed, _ = run(launcher.id, "remember", 3, dataset=launched.id, background=True,
                        tokens=(500, 100, 0), seconds=20)  # fmt: skip
        inside, _ = run(launcher.id, "cognify_pipeline", after(3, -5), dataset=launched.id,
                        tokens=(500, 100, 0), parent=closed.pipeline_run_id, pipeline=True)  # fmt: skip
        broken, _ = run(launcher.id, "remember", 4, dataset=launched.id, background=True, seconds=0.01)
        stage, _ = run(launcher.id, "cognify_pipeline", after(4, 20), dataset=launched.id, outcome="failed",
                       tokens=(40, 10, 0), parent=broken.pipeline_run_id, pipeline=True, error="LLMAPIError")  # fmt: skip
        session.add_all([launch, cognify, bridged, closed, inside, broken, stage])
        await session.commit()

    # Failed operations to retry: another account's, on its own dataset, so
    # the usage totals above never see them.
    await create_user(ADMIN, PASSWORD, is_superuser=True)
    retrier = await create_user(RETRIER, PASSWORD)
    async with get_relational_engine().get_async_session() as session:
        retries = Dataset(name="retries", owner_id=retrier.id)
        session.add(retries)
        await session.commit()
        ids.update(retrier=str(retrier.id), retries=str(retries.id))
        rows = {
            "cognify": run(retrier.id, "cognify", 1, dataset=retries.id, outcome="failed"),
            "improve_lost": run(retrier.id, "improve", 1, dataset=retries.id, outcome="failed",
                                session="claude_gone"),  # fmt: skip
            "improve_cached": run(retrier.id, "improve", 1, dataset=retries.id, outcome="failed",
                                  session="claude_kept"),  # fmt: skip
            "delete": run(retrier.id, "delete", 1, dataset=retries.id, outcome="failed"),
            "recall": run(retrier.id, "recall", 1, dataset=retries.id, outcome="failed"),
            "succeeded": run(retrier.id, "cognify", 1, dataset=retries.id),
        }
        session.add_all([row for row, _ in rows.values()])
        await session.commit()
        session.add_all([link for _, extra in rows.values() for link in extra])
        await session.commit()
        ids.update({f"op_{key}": str(row.pipeline_run_id) for key, (row, _) in rows.items()})

    # A dataset made through the API grants its owner; this one is inserted.
    await give_permission_on_dataset(retrier, retries.id, "write")

    from cognee.infrastructure.session.get_session_manager import get_session_manager

    qa = await get_session_manager(retries.id).add_qa(
        user_id=str(retrier.id), question="q", context="", answer="a", session_id="claude_kept"
    )
    assert qa is not None, "the session cache is not available to the test"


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

    check_launches(client)
    print("local overview launches: ok")

    check_retries(client)
    print("local overview retry: ok")


def check_launches(client):
    login(client, LAUNCHER)
    day = client.get(USAGE).json()
    totals = day["totals"]
    # Three remembers, the runs they started folded in: none counted twice.
    assert totals["calls"] == 3, totals
    assert (totals["tokens_in"], totals["tokens_out"], totals["embedding_tokens"]) == (
        300 + 1000 + 500 + 40, 50 + 200 + 100 + 10, 10), totals  # fmt: skip
    # A failed stage of its own fails a launch; the improve it started does not.
    assert totals["failed"] == 1, totals
    assert (totals["failed_tokens_in"], totals["failed_tokens_out"]) == (40, 10), totals
    remember = by(day["operations"], "name")["remember"]
    # Launch to last run: 30 s and 20 s; the record written at the end, 20 s.
    assert 20 <= remember["median_s"] < 20.1, remember
    assert remember["p95_s"] >= 30.0, remember
    assert set(by(day["operations"], "name")) == {"remember"}, day["operations"]
    assert by(day["datasets"], "dataset_id")[ids["launched"]]["last_error"] == "LLMAPIError"


def check_retries(client):
    unknown = str(uuid4())
    asked = [ids[f"op_{key}"] for key in
             ("cognify", "improve_lost", "improve_cached", "delete", "recall", "succeeded")] + [unknown]  # fmt: skip

    # Superusers only, and only from the dashboard.
    login(client, OWNER)
    assert client.post(RETRYABLE, json={"operation_ids": asked}, headers=INTENT).status_code == 403
    login(client, ADMIN)
    assert client.post(RETRYABLE, json={"operation_ids": asked}).status_code == 400

    answers = client.post(RETRYABLE, json={"operation_ids": asked}, headers=INTENT).json()
    verdict = {key: answers[ids[f"op_{key}"]] for key in
               ("cognify", "improve_lost", "improve_cached", "delete", "recall", "succeeded")}  # fmt: skip
    assert verdict["cognify"]["retryable"] and verdict["cognify"]["kind"] == "cognify", verdict
    assert verdict["improve_cached"]["retryable"], verdict
    assert verdict["improve_cached"]["kind"] == "improve", verdict
    assert not verdict["improve_lost"]["retryable"], verdict
    assert "no longer in the server's cache" in verdict["improve_lost"]["reason"], verdict
    assert verdict["delete"] == {"retryable": False, "reason": "Deletes are not repeated from the dashboard."}
    assert verdict["recall"]["reason"].startswith("A recall"), verdict
    assert verdict["succeeded"] == {"retryable": False, "reason": "It did not fail."}, verdict
    assert answers[unknown] == {"retryable": False, "reason": "No such operation."}, answers

    response = client.post(f"{RETRY}/{ids['op_improve_lost']}", headers=INTENT)
    assert response.status_code == 409, response.text

    # A retry runs as the account the operation ran as, in the background.
    import sys

    import cognee.api.v1.cognify
    import cognee.api.v1.improve

    # The parent packages re-export functions under these names: take the
    # packages themselves, whose attribute the route imports at call time.
    cognify_package = sys.modules["cognee.api.v1.cognify"]
    improve_package = sys.modules["cognee.api.v1.improve"]

    calls = []

    async def fake_cognify(**kwargs):
        calls.append(("cognify", kwargs))

    async def fake_improve(**kwargs):
        calls.append(("improve", kwargs))
        return SimpleNamespace(operation_id=uuid4())

    real = cognify_package.cognify, improve_package.improve
    cognify_package.cognify, improve_package.improve = fake_cognify, fake_improve
    try:
        started = client.post(f"{RETRY}/{ids['op_cognify']}", headers=INTENT)
        assert (started.status_code, started.json()["kind"]) == (202, "cognify"), started.text
        queued = client.post(f"{RETRY}/{ids['op_improve_cached']}", headers=INTENT)
        assert queued.status_code == 202 and queued.json()["ticket"], queued.text
    finally:
        cognify_package.cognify, improve_package.improve = real

    (_, cognified), (_, improved) = calls
    assert str(cognified["user"].id) == ids["retrier"] and cognified["run_in_background"] is True
    assert [str(d) for d in cognified["datasets"]] == [ids["retries"]], cognified
    assert improved["session_ids"] == ["claude_kept"] and str(improved["dataset"]) == ids["retries"]
    assert str(improved["user"].id) == ids["retrier"] and improved["run_in_background"] is True


if __name__ == "__main__":
    main()
