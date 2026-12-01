"""Round trip for migrate-sqlite-to-postgres.py against a real PostgreSQL cluster.

Builds a SQLite fixture with Cognee's own schema (its migration chain on a
temp database) and Cognee's own writers (users, a dataset and its ACLs, data,
pipeline runs with enum statuses, dataset_database and global_database_version
rows, session-cache QA/context/trace rows with a seq gap), adds a few
hand-written timestamp spellings, migrates it with the tool into a scratch
database, and asserts that every table reads back equal through Cognee's
SQLAlchemy types, that a second run refuses the non-empty target, that the
SQLite files were not touched, and that Cognee can read and write the result.

Run with the Cognee package's interpreter, as an OS user that peer auth maps
to both the admin and the role:

    TEST_PG_SOCKET_DIR=/path/to/socket/dir TEST_PG_PORT=55434 \\
        [TEST_PG_ADMIN=postgres] [TEST_PG_ROLE=cognee] \\
        <cognee>/bin/python -I test-migrate-sqlite-to-postgres.py

It creates database cognee_migrate_test_<pid> owned by the role and drops it
at the end. The role must exist.
"""

import asyncio
import enum
import hashlib
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from decimal import Decimal
from uuid import UUID, uuid4

UTC = timezone.utc
HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(HERE, "migrate-sqlite-to-postgres.py")
PASSWORD = "fixture-only-migration-password!"
WRITTEN = {
    "users", "principals", "datasets", "acls", "permissions", "data", "pipeline_runs",
    "pipeline_run_sessions", "dataset_database", "global_database_version",
    "cache_qa_entries", "cache_session_context", "cache_trace_entries",
}  # fmt: skip


# ------------------------------------------------------------------ helpers


def base_env(work, side):
    env = {
        "PATH": "/usr/bin:/bin",
        "HOME": os.path.join(work, side, "home"),
        "SYSTEM_ROOT_DIRECTORY": os.path.join(work, side, "system"),
        "DATA_ROOT_DIRECTORY": os.path.join(work, side, "data"),
        "COGNEE_ENV_FILE": os.path.join(work, "empty.env"),
        "PYTHON_DOTENV_DISABLED": "1",
        "TELEMETRY_DISABLED": "1",
        "COGNEE_LOG_FILE": "false",
        "LOG_LEVEL": "ERROR",
        "ENABLE_BACKEND_ACCESS_CONTROL": "true",
        "ENABLE_AUTO_MIGRATIONS": "false",
    }
    for key in ("HOME", "SYSTEM_ROOT_DIRECTORY", "DATA_ROOT_DIRECTORY"):
        os.makedirs(env[key], exist_ok=True)
    return env


def pg_env(work, database):
    env = base_env(work, "pg")
    env.update(
        PGHOST=os.environ["TEST_PG_SOCKET_DIR"],
        DB_PROVIDER="postgres",
        DB_PORT=os.environ["TEST_PG_PORT"],
        DB_NAME=database,
        DB_USERNAME=os.environ.get("TEST_PG_ROLE", "cognee"),
        DB_PASSWORD="",
        CACHE_BACKEND="postgres",
    )
    return env


def norm(value):
    """One spelling for equal values, whichever backend returned them."""
    if value is None or isinstance(value, (bool, int, str)):
        return value
    if isinstance(value, float):
        return repr(value)
    if isinstance(value, Decimal):
        return str(value.normalize())
    if isinstance(value, UUID):
        return str(value)
    if isinstance(value, datetime):
        if value.tzinfo is None:
            value = value.replace(tzinfo=UTC)  # SQLite hands back UTC wall time
        return value.astimezone(UTC).isoformat()
    if isinstance(value, enum.Enum):
        return value.name
    if isinstance(value, dict):
        return {str(k): norm(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [norm(v) for v in value]
    if isinstance(value, bytes):
        return value.hex()
    raise TypeError(f"no normal form for {type(value).__name__}")


async def dump_all():
    """Every Cognee table this test writes, read through Cognee's own column types."""
    from sqlalchemy import inspect, select

    import cognee.modules.migrations.models  # noqa: F401  (registers the tables)
    from cognee.infrastructure.databases.cache.get_cache_engine import get_cache_engine
    from cognee.infrastructure.databases.cache.sql.tables import cache_metadata
    from cognee.infrastructure.databases.relational import Base, get_relational_engine

    dump = {}
    engine = get_relational_engine()
    async with engine.engine.connect() as conn:
        present = set(await conn.run_sync(lambda c: inspect(c).get_table_names()))
        for table in Base.metadata.sorted_tables:
            if table.name in present and table.name != "alembic_version":
                rows = (await conn.execute(select(table))).mappings().all()
                dump[table.name] = sorted(json.dumps(norm(dict(r)), sort_keys=True) for r in rows)
    cache = get_cache_engine()
    await cache._ensure_initialized()
    async with cache.engine.connect() as conn:
        for table in cache_metadata.sorted_tables:
            rows = (await conn.execute(select(table))).mappings().all()
            dump[table.name] = sorted(json.dumps(norm(dict(r)), sort_keys=True) for r in rows)
    await cache.close()
    await engine.engine.dispose()
    return dump


def file_state(directory):
    state = {}
    for name in sorted(os.listdir(directory)):
        with open(os.path.join(directory, name), "rb") as handle:
            state[name] = hashlib.sha256(handle.read()).hexdigest()
    return state


# ------------------------------------------------------------------- phases


async def phase_fixture(work):
    """SQLite side: Cognee's schema, Cognee's writers, a few hand-made spellings."""
    from cognee.infrastructure.databases.cache.get_cache_engine import get_cache_engine
    from cognee.infrastructure.databases.relational import get_relational_engine
    from cognee.modules.data.models import Data, Dataset
    from cognee.modules.migrations.models import GlobalDatabaseVersion
    from cognee.modules.pipelines.models.PipelineRun import PipelineRun, PipelineRunStatus
    from cognee.modules.pipelines.models.PipelineRunSession import PipelineRunSession
    from cognee.modules.users.methods import create_user
    from cognee.modules.users.models import DatasetDatabase
    from cognee.modules.users.permissions.methods import give_permission_on_dataset

    engine = get_relational_engine()
    await engine.create_database()  # the Alembic chain, as Cognee builds a fresh SQLite DB

    owner = await create_user("owner@example.com", PASSWORD, is_superuser=True, is_verified=True)
    reader = await create_user("reader@example.com", PASSWORD, parent_user_id=owner.id)
    dataset_id, data_id, run_ids = uuid4(), uuid4(), [uuid4(), uuid4(), uuid4()]
    async with engine.get_async_session() as session:
        session.add(Dataset(id=dataset_id, name="fixture dataset ✓", owner_id=owner.id))
        await session.commit()
    for permission in ("read", "write", "delete", "share"):
        await give_permission_on_dataset(owner, dataset_id, permission)
    await give_permission_on_dataset(reader, dataset_id, "read")

    created = datetime(2026, 1, 2, 3, 4, 5, 678901, tzinfo=UTC)
    async with engine.get_async_session() as session:
        session.add(
            Data(
                id=data_id, name="doc", extension="txt", mime_type="text/plain",
                loader_engine="text_loader", raw_data_location="/fixture/raw",
                original_data_location="/fixture/original", owner_id=owner.id,
                dataset_id=dataset_id, content_hash="c0ffee", raw_content_hash="c0ffee",
                external_metadata={"nested": {"list": [1, 2.5, None, True], "text": "é漢字🙂"}, "float": 1.0},
                node_set=["a", "b"], pipeline_status={"cognify": {str(dataset_id): "DATASET_PROCESSING_COMPLETED"}},
                token_count=42, data_size=1024, importance_weight=0.5, created_at=created,
            )
        )  # fmt: skip
        session.add_all(
            [
                PipelineRun(
                    id=run_ids[0], pipeline_run_id=uuid4(), pipeline_name="cognify_pipeline",
                    pipeline_id=uuid4(), dataset_id=dataset_id, user_id=owner.id,
                    status=PipelineRunStatus.DATASET_PROCESSING_COMPLETED, run_info={"data": [str(data_id)]},
                    operation_name="cognify", origin="api", outcome="succeeded", created_at=created,
                    started_at=created, ended_at=created, tokens_in=10, tokens_out=20,
                    embedding_tokens=30, background=True,
                ),
                PipelineRun(
                    id=run_ids[1], pipeline_run_id=uuid4(), operation_name="recall", origin="mcp",
                    user_id=reader.id, run_info={}, outcome="failed", error_class="ValueError",
                    error_message="scrubbed", background=False, created_at=created,
                ),
                PipelineRun(
                    id=run_ids[2], pipeline_run_id=uuid4(), operation_name="remember", origin="sdk",
                    user_id=owner.id, run_info=None, status=PipelineRunStatus.DATASET_PROCESSING_ERRORED,
                    created_at=created,
                ),
            ]
        )  # fmt: skip
        session.add(PipelineRunSession(pipeline_run_row_id=run_ids[0], session_id="session-1"))
        session.add(
            DatasetDatabase(
                owner_id=owner.id, dataset_id=dataset_id, vector_database_name="fixture.lance.db",
                graph_database_name="fixture.pkl", vector_database_provider="lancedb",
                graph_database_provider="ladybug", graph_dataset_database_handler="ladybug",
                vector_dataset_database_handler="lancedb", vector_database_url="/fixture/v",
                graph_database_url="/fixture/g", cognee_version="1.6.11", migration_revision="fixture-slug",
                graph_database_connection_info={"graph_database_username": "", "port": 0},
                vector_database_connection_info={}, created_at=created,
            )
        )  # fmt: skip
        session.add(GlobalDatabaseVersion(id=1, cognee_version="1.6.11"))
        await session.commit()

    cache = get_cache_engine()
    user, sid = str(owner.id), "session-1"
    for n in range(3):
        await cache.create_qa_entry(user, sid, f"question {n}", "context", f"answer {n} ✓", qa_id=f"qa-{n}")
    await cache.delete_qa_entry(user, sid, "qa-1")  # a seq gap: max(seq) > count
    await cache.create_session_context_entry(user, sid, {"id": "ctx-1", "kind": "context", "text": "x"})
    await cache.append_agent_trace_step(user, sid, "trace-1", "recall", "success", method_params={"k": 1.5})
    await cache.close()
    await engine.engine.dispose()

    # Spellings Cognee's writer doesn't produce but older rows may hold.
    con = sqlite3.connect(os.path.join(work, "sqlite", "system", "databases", "cognee_db"))
    con.execute("UPDATE pipeline_runs SET started_at = '2026-03-04 05:06:07' WHERE id = ?", (run_ids[1].hex,))
    con.execute("UPDATE pipeline_runs SET started_at = '2026-03-04T05:06:07.5+02:00' WHERE id = ?", (run_ids[2].hex,))
    con.commit()
    con.close()

    ids = {"owner": str(owner.id), "reader": str(reader.id), "dataset": str(dataset_id), "runs": [str(r) for r in run_ids]}
    return {"ids": ids, "dump": await dump_all()}


async def phase_readback(work):
    """PostgreSQL side: the same dump, then Cognee reading and writing the result."""
    from sqlalchemy import func, select

    from cognee.infrastructure.databases.cache.get_cache_engine import get_cache_engine
    from cognee.infrastructure.databases.cache.sql.tables import cache_qa_entries
    from cognee.infrastructure.databases.relational import get_relational_engine
    from cognee.modules.pipelines.models.PipelineRun import PipelineRun
    from cognee.modules.users.methods import get_user
    from cognee.modules.users.permissions.methods import get_all_user_permission_datasets

    with open(os.path.join(work, "fixture.json")) as handle:
        ids = json.load(handle)["ids"]
    dump = await dump_all()

    checks = {}
    owner = await get_user(UUID(ids["owner"]))
    reader = await get_user(UUID(ids["reader"]))
    checks["owner_is_superuser"] = owner.is_superuser is True and reader.is_superuser is False
    checks["reader_parent"] = reader.parent_user_id == owner.id
    readable = await get_all_user_permission_datasets(reader, "read")
    checks["reader_reads_dataset"] = [str(d.id) for d in readable] == [ids["dataset"]]
    engine = get_relational_engine()
    async with engine.get_async_session() as session:
        started = {
            str(r.id): r.started_at
            for r in (await session.scalars(select(PipelineRun).where(PipelineRun.id.in_([UUID(i) for i in ids["runs"]])))).all()
        }
        checks["naive_text_is_utc"] = started[ids["runs"][1]] == datetime(2026, 3, 4, 5, 6, 7, tzinfo=UTC)
        checks["offset_text_converted"] = started[ids["runs"][2]] == datetime(2026, 3, 4, 3, 6, 7, 500000, tzinfo=UTC)
        session.add(PipelineRun(id=uuid4(), pipeline_run_id=uuid4(), operation_name="post-migration", origin="test"))
        await session.commit()  # Cognee's role can write the copied tables
    cache = get_cache_engine()
    async with cache.engine.connect() as conn:
        before = (await conn.execute(select(func.max(cache_qa_entries.c.seq)))).scalar()
    await cache.create_qa_entry(ids["owner"], "session-1", "after", "c", "a", qa_id="qa-after")
    async with cache.engine.connect() as conn:
        after = (await conn.execute(select(func.max(cache_qa_entries.c.seq)))).scalar()
    checks["sequence_continues"] = before == 3 and after == 4
    entries = await cache.get_all_qa_entries(ids["owner"], "session-1")
    checks["cache_reads"] = [e.qa_id for e in entries] == ["qa-0", "qa-2", "qa-after"]
    await cache.close()
    await engine.engine.dispose()
    return {"dump": dump, "checks": checks}


# --------------------------------------------------------------------- main


async def admin_sql(statement, database="postgres"):
    import asyncpg

    conn = await asyncpg.connect(
        host=os.environ["TEST_PG_SOCKET_DIR"], port=int(os.environ["TEST_PG_PORT"]),
        user=os.environ.get("TEST_PG_ADMIN", "postgres"), database=database,
    )  # fmt: skip
    try:
        await conn.execute(statement)
    finally:
        await conn.close()


def run_phase(phase, work, env):
    result = subprocess.run(
        [sys.executable, "-I", os.path.abspath(__file__), phase, work], env=env, cwd=work,
        capture_output=True, text=True,
    )  # fmt: skip
    if result.returncode != 0:
        sys.stderr.write(result.stdout[-4000:] + result.stderr[-4000:])
        raise SystemExit(f"phase {phase} failed")


def run_tool(work, database):
    databases = os.path.join(work, "sqlite", "system", "databases")
    command = [
        sys.executable, "-I", TOOL,
        "--relational", os.path.join(databases, "cognee_db"), "--cache", os.path.join(databases, "cache.db"),
        "--socket-dir", os.environ["TEST_PG_SOCKET_DIR"], "--port", os.environ["TEST_PG_PORT"],
        "--database", database, "--role", os.environ.get("TEST_PG_ROLE", "cognee"),
        "--admin-user", os.environ.get("TEST_PG_ADMIN", "postgres"), "--work-dir", work,
    ]  # fmt: skip
    env = base_env(work, "tool")
    return subprocess.run(command, env=env, cwd=work, capture_output=True, text=True)


def main():
    for name in ("TEST_PG_SOCKET_DIR", "TEST_PG_PORT"):
        if not os.environ.get(name):
            raise SystemExit(f"{name} is required (see the docstring)")
    role = os.environ.get("TEST_PG_ROLE", "cognee")
    database = f"cognee_migrate_test_{os.getpid()}"
    work = tempfile.mkdtemp(prefix="cognee-migrate-test-")
    open(os.path.join(work, "empty.env"), "w").close()
    failures = []
    try:
        run_phase("fixture", work, {**base_env(work, "sqlite"), "CACHE_BACKEND": "sqlite"})
        databases = os.path.join(work, "sqlite", "system", "databases")
        before = file_state(databases)

        asyncio.run(admin_sql(f'CREATE DATABASE "{database}" OWNER "{role}"'))
        first = run_tool(work, database)
        print(first.stdout.rstrip())
        if first.returncode != 0:
            failures.append(f"the migration exited {first.returncode}: {first.stderr[-2000:]}")
        second = run_tool(work, database)
        if second.returncode != 1 or "REFUSED: the target already holds rows" not in second.stdout:
            failures.append(f"a second run did not refuse the non-empty target (exit {second.returncode})")
        else:
            print("second run refused: " + second.stdout.strip().splitlines()[-1])
        if file_state(databases) != before:
            failures.append("the SQLite fixture directory changed while the tool read it")

        run_phase("readback", work, pg_env(work, database))
        with open(os.path.join(work, "fixture.json")) as handle:
            expected = json.load(handle)["dump"]
        with open(os.path.join(work, "readback.json")) as handle:
            readback = json.load(handle)
        actual = readback["dump"]
        for table in sorted(set(expected) | set(actual)):
            if expected.get(table) != actual.get(table):
                failures.append(f"{table}: SQLite and PostgreSQL rows differ")
        missing = WRITTEN - {t for t, rows in expected.items() if rows}
        if missing:
            failures.append(f"the fixture wrote no rows to {', '.join(sorted(missing))}")
        for name, ok in readback["checks"].items():
            if not ok:
                failures.append(f"check {name} failed")
        print(
            f"round trip: {sum(len(r) for r in expected.values())} rows in {len(expected)} tables compared; "
            f"{sum(readback['checks'].values())}/{len(readback['checks'])} Cognee-level checks passed"
        )
    finally:
        try:
            asyncio.run(admin_sql(f'DROP DATABASE IF EXISTS "{database}" WITH (FORCE)'))
        finally:
            shutil.rmtree(work, ignore_errors=True)
    if failures:
        print("FAIL:\n  " + "\n  ".join(failures))
        return 1
    print("PASS")
    return 0


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] in ("fixture", "readback"):
        phase, work = sys.argv[1], sys.argv[2]
        result = asyncio.run(phase_fixture(work) if phase == "fixture" else phase_readback(work))
        with open(os.path.join(work, f"{phase}.json"), "w") as handle:
            json.dump(result, handle)
        sys.exit(0)
    sys.exit(main())
