"""Copy Cognee's relational data from SQLite into an empty PostgreSQL database, once.

Run it with the interpreter of the Cognee package the server will run, with
Cognee stopped, as an OS user that peer auth maps to the PostgreSQL superuser.
On mini that is k, which is not mapped to role cognee, hence --set-role:

    <cognee>/bin/python -I migrate-sqlite-to-postgres.py \\
        --relational /var/lib/cognee/system/databases/cognee_db \\
        --cache /var/lib/cognee/system/databases/cache.db \\
        --socket-dir /var/lib/postgres/run --port 5432 \\
        --database cognee --role cognee --admin-user postgres --set-role \\
        [--schema-ready] [--dry-run]

Without --set-role the schema is built by logging in as --role, which needs
peer auth to map the OS user to it as well.

What it does, in order:

1. Snapshots both SQLite files with the backup API into a private work
   directory, opening each source read-only. A WAL database whose -wal and
   -shm exist is opened with mode=ro&readonly_shm=1 (every file O_RDONLY); one
   with neither (a clean shutdown) with mode=ro&immutable=1 plus a check that
   the file did not change while it was read, because a read-only SQLite
   connection otherwise CREATES the missing -wal/-shm in the source directory.
   Every later read uses the snapshots.
2. Unless --schema-ready, builds the schema with Cognee's own code, connected
   as --role so the tables are owned by it: the relational schema through
   Cognee's startup path (create_database(), i.e. the Alembic chain, under
   Cognee's migration lock), and the session-cache tables through
   SqlCacheAdapter's table creation. Cognee's graph/vector data-migration chain
   is NOT run: it would write the global_database_version row this tool copies.
   --set-role logs in as --admin-user and issues SET ROLE <role> on every
   connection instead, for an OS user that peer auth maps only to the admin.
3. Refuses unless the SQLite and PostgreSQL alembic revisions are equal (and
   equal to the installed package's head), every target table is empty, every
   target table is owned by --role, and every source table and column has a
   target to go to.
4. In ONE transaction, as --admin-user: locks every target table, re-checks
   that they are empty, copies every table except alembic_version (binary
   COPY, values converted by the reflected TARGET column types, tables in
   foreign-key order), sets each owned sequence to its column's maximum, checks
   every foreign key with a query, then reads every table back and compares row
   counts and a SHA-256 digest of each canonicalised row with the converted
   source rows. Any mismatch rolls the whole copy back.
5. After the commit, re-counts every table on a fresh connection and ANALYZEs.

--dry-run does steps 1 and 3 and converts every source row against the target
types (when the schema exists), writing nothing.

Exit status: 0 copied and verified (or dry run clean), 1 refused or a check
failed, 2 bad arguments. Row contents are never printed: users holds password
hashes and user_api_key key hashes. Errors name the table, column and row
number only.
"""

import argparse
import asyncio
import hashlib
import json
import os
import re
import shutil
import sqlite3
import struct
import sys
import tempfile
import time
import urllib.parse
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from datetime import date, datetime, timezone
from decimal import Decimal
from uuid import UUID

UTC = timezone.utc
NAME = re.compile(r"^[A-Za-z_][A-Za-z0-9_]{0,62}$")
SKIP_TABLES = {"alembic_version"}


class Refusal(Exception):
    """A precondition failed; nothing was written by the copy."""


class ConvertError(Exception):
    """A source value cannot be stored in its target column. Never holds the value."""


def say(message=""):
    print(message, flush=True)


# ---------------------------------------------------------------- arguments


def parse_args(argv=None):
    parser = argparse.ArgumentParser(
        description="One-shot copy of Cognee's relational data from SQLite into PostgreSQL.",
    )
    parser.add_argument("--relational", required=True, help="Cognee's relational SQLite file (cognee_db)")
    parser.add_argument("--cache", required=True, help="Cognee's session-cache SQLite file (cache.db)")
    parser.add_argument("--socket-dir", required=True, help="PostgreSQL Unix socket directory")
    parser.add_argument("--port", required=True, type=int, help="PostgreSQL port (names the socket)")
    parser.add_argument("--database", default="cognee", help="target database (default cognee)")
    parser.add_argument("--role", default="cognee", help="role Cognee logs in as; owns the tables (default cognee)")
    parser.add_argument("--admin-user", default="postgres", help="superuser that copies the rows (default postgres)")
    parser.add_argument("--schema-ready", action="store_true", help="the schema exists already; do not build it")
    parser.add_argument(
        "--set-role",
        action="store_true",
        help="build the schema over --admin-user connections that SET ROLE --role, "
        "instead of logging in as --role",
    )
    parser.add_argument("--dry-run", action="store_true", help="checks and counts only; write nothing")
    parser.add_argument(
        "--work-dir",
        default=None,
        help="parent for the private scratch directory (snapshots, Cognee's HOME); default $TMPDIR",
    )
    parser.add_argument("--keep-work-dir", action="store_true", help="keep the scratch directory")
    args = parser.parse_args(argv)
    for option in ("database", "role", "admin_user"):
        if not NAME.match(getattr(args, option)):
            parser.error(f"--{option.replace('_', '-')} must be a plain SQL identifier")
    if not os.path.isabs(args.socket_dir):
        parser.error("--socket-dir must be an absolute path")
    if args.set_role and args.schema_ready:
        parser.error("--set-role only applies when this tool builds the schema")
    return args


# ---------------------------------------------------------- SQLite snapshots


def _is_wal_database(path):
    with open(path, "rb") as handle:
        header = handle.read(100)
    if len(header) < 100 or not header.startswith(b"SQLite format 3\x00"):
        raise Refusal(f"{path} is not a SQLite database")
    return header[18] == 2 or header[19] == 2


def _fingerprint(path):
    st = os.stat(path)
    return (st.st_ino, st.st_size, st.st_mtime_ns)


def snapshot_sqlite(source, destination):
    """Copy ``source`` to ``destination`` with the backup API, never writing near the source.

    Returns a note about the source's state for the report.
    """
    source = os.path.abspath(source)
    if not os.path.isfile(source):
        raise Refusal(f"{source} does not exist")
    wal, shm = source + "-wal", source + "-shm"
    quoted = urllib.parse.quote(source)
    note = "rollback-journal database"
    before = None
    if _is_wal_database(source):
        has_wal, has_shm = os.path.exists(wal), os.path.exists(shm)
        if has_wal and has_shm:
            # All three files are opened O_RDONLY; the WAL is read through a
            # private copy of its index, so no reader mark is written either.
            uri = f"file:{quoted}?mode=ro&readonly_shm=1"
            note = "WAL database with -wal/-shm present (Cognee running or not shut down cleanly)"
        elif not has_wal and not has_shm:
            # Cleanly closed: everything is in the main file. Read it as
            # immutable so SQLite creates no -wal/-shm beside it, and make sure
            # nothing opened it meanwhile.
            uri = f"file:{quoted}?mode=ro&immutable=1"
            before = _fingerprint(source)
            note = "WAL database, cleanly closed"
        else:
            raise Refusal(
                f"{source} has {'a -wal but no -shm' if has_wal else 'a -shm but no -wal'}; "
                "opening it read-only would make SQLite create the missing file next to it. "
                "Let Cognee open and close it cleanly first."
            )
    else:
        uri = f"file:{quoted}?mode=ro"

    src = sqlite3.connect(uri, uri=True)
    try:
        dst = sqlite3.connect(destination)
        try:
            src.backup(dst)  # one step: one read transaction, a consistent snapshot
            dst.execute("PRAGMA journal_mode=DELETE")
        finally:
            dst.close()
    finally:
        src.close()

    if before is not None:
        if _fingerprint(source) != before or os.path.exists(wal) or os.path.exists(shm):
            raise Refusal(f"{source} changed while it was read; stop Cognee and run again")
    check = sqlite3.connect(f"file:{urllib.parse.quote(destination)}?mode=ro", uri=True)
    try:
        result = check.execute("PRAGMA integrity_check").fetchone()[0]
    finally:
        check.close()
    if result != "ok":
        raise Refusal(f"the snapshot of {source} fails integrity_check")
    return note


@dataclass
class SourceTable:
    name: str
    path: str  # snapshot file
    columns: list
    rows: int


def read_source_tables(snapshot):
    con = sqlite3.connect(f"file:{urllib.parse.quote(snapshot)}?mode=ro", uri=True)
    try:
        tables = {}
        names = [
            row[0]
            for row in con.execute(
                "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name"
            )
        ]
        for name in names:
            columns = [row[1] for row in con.execute(f'PRAGMA table_info("{name}")')]
            rows = con.execute(f'SELECT count(*) FROM "{name}"').fetchone()[0]
            tables[name] = SourceTable(name, snapshot, columns, rows)
        version = None
        if "alembic_version" in tables:
            versions = [row[0] for row in con.execute("SELECT version_num FROM alembic_version")]
            if len(versions) != 1:
                raise Refusal(f"{snapshot}: alembic_version holds {len(versions)} rows, expected 1")
            version = versions[0]
        return tables, version
    finally:
        con.close()


def iter_source_rows(table, columns):
    con = sqlite3.connect(f"file:{urllib.parse.quote(table.path)}?mode=ro", uri=True)
    try:
        select = ", ".join(f'"{c}"' for c in columns)
        yield from con.execute(f'SELECT {select} FROM "{table.name}"')
    finally:
        con.close()


# ------------------------------------------------------------ Cognee schema


def prepare_cognee_environment(args, work):
    """Point Cognee's settings at the target and keep its files in ``work``.

    Must run before anything imports cognee: its settings are cached.
    """
    home = os.path.join(work, "home")
    for sub in ("home", "system", "data"):
        os.makedirs(os.path.join(work, sub), exist_ok=True)
    empty_env = os.path.join(work, "empty.env")
    open(empty_env, "w").close()
    for key in ("DB_HOST", "CACHE_DB_URL", "DB_PATH", "DATABASE_CONNECT_ARGS", "POOL_ARGS"):
        os.environ.pop(key, None)
    os.environ.update(
        {
            "HOME": home,
            "SYSTEM_ROOT_DIRECTORY": os.path.join(work, "system"),
            "DATA_ROOT_DIRECTORY": os.path.join(work, "data"),
            "COGNEE_ENV_FILE": empty_env,
            "PYTHON_DOTENV_DISABLED": "1",
            "COGNEE_LOG_FILE": "false",
            "TELEMETRY_DISABLED": "1",
            "LOG_LEVEL": os.environ.get("LOG_LEVEL", "WARNING"),
            "ENABLE_BACKEND_ACCESS_CONTROL": "true",
            # A Unix-socket host only survives Alembic's and the cache's URL
            # round trip as an empty host that libpq/asyncpg fill from PGHOST.
            "PGHOST": args.socket_dir,
            "DB_PROVIDER": "postgres",
            "DB_PORT": str(args.port),
            "DB_NAME": args.database,
            "DB_USERNAME": args.admin_user if args.set_role else args.role,
            "DB_PASSWORD": "",
            # The session cache shares the relational database, as Cognee will.
            "CACHE_BACKEND": "postgres",
        }
    )


def alembic_head():
    from alembic.script import ScriptDirectory

    from cognee.modules.migrations.startup import _build_alembic_config

    heads = ScriptDirectory.from_config(_build_alembic_config()).get_heads()
    if len(heads) != 1:
        raise Refusal(f"the installed Cognee has {len(heads)} alembic heads")
    return heads[0]


def install_set_role(role):
    """Make every SQLAlchemy connection in this process act as ``role``."""
    from sqlalchemy import event
    from sqlalchemy.pool import Pool

    statement = f'SET ROLE "{role}"'

    @event.listens_for(Pool, "connect")
    def _set_role(dbapi_connection, _record):
        if "asyncpg" not in type(dbapi_connection).__module__:
            return
        prior = dbapi_connection.autocommit
        dbapi_connection.autocommit = True  # outside a transaction, so a rollback keeps it
        cursor = dbapi_connection.cursor()
        try:
            cursor.execute(statement)
        finally:
            cursor.close()
        dbapi_connection.autocommit = prior


async def build_schema(args):
    """Cognee's own startup schema build, minus the graph/vector data chain."""
    if args.set_role:
        install_set_role(args.role)

    from cognee.infrastructure.databases.cache.get_cache_engine import _resolve_cache_db_url
    from cognee.infrastructure.databases.cache.sql.SqlCacheAdapter import SqlCacheAdapter
    from cognee.infrastructure.databases.relational import get_relational_engine
    from cognee.modules.migrations.runner import migration_lock
    from cognee.modules.migrations.startup import (
        _relational_schema_exists,
        run_relational_migrations,
    )

    engine = get_relational_engine()
    try:
        async with migration_lock():
            if await _relational_schema_exists():
                await run_relational_migrations("head")
            else:
                await engine.create_database()
    finally:
        await engine.engine.dispose()

    cache = SqlCacheAdapter(_resolve_cache_db_url("postgres", None))
    try:
        await cache._ensure_initialized()
    finally:
        await cache.close()


# ------------------------------------------------------------ target schema


INT_RANGES = {"int2": 2**15, "int4": 2**31, "int8": 2**63}


@dataclass
class TargetColumn:
    name: str
    typname: str
    typtype: str
    notnull: bool
    has_default: bool
    identity: str
    generated: str
    maxlen: int | None
    labels: frozenset

    @property
    def kind(self):
        return "enum" if self.typtype == "e" else self.typname


@dataclass
class TargetTable:
    name: str
    owner: str
    columns: dict = field(default_factory=dict)  # name -> TargetColumn, in attnum order


COLUMNS_SQL = """
SELECT c.relname, pg_get_userbyid(c.relowner) AS owner, a.attname, a.attnotnull,
       a.atthasdef, a.attidentity::text, a.attgenerated::text, t.typname, t.typtype::text,
       CASE WHEN t.typname IN ('varchar', 'bpchar') AND a.atttypmod > 4
            THEN a.atttypmod - 4 END AS maxlen,
       CASE WHEN t.typtype = 'e' THEN
            (SELECT array_agg(e.enumlabel ORDER BY e.enumsortorder) FROM pg_enum e WHERE e.enumtypid = t.oid)
       END AS labels
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
JOIN pg_type t ON t.oid = a.atttypid
WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p')
ORDER BY c.relname, a.attnum
"""

FOREIGN_KEYS_SQL = """
SELECT con.conname, src.relname AS child, dst.relname AS parent,
       (SELECT array_agg(a.attname ORDER BY k.ord) FROM unnest(con.conkey) WITH ORDINALITY k(attnum, ord)
          JOIN pg_attribute a ON a.attrelid = con.conrelid AND a.attnum = k.attnum) AS child_columns,
       (SELECT array_agg(a.attname ORDER BY k.ord) FROM unnest(con.confkey) WITH ORDINALITY k(attnum, ord)
          JOIN pg_attribute a ON a.attrelid = con.confrelid AND a.attnum = k.attnum) AS parent_columns
FROM pg_constraint con
JOIN pg_class src ON src.oid = con.conrelid
JOIN pg_class dst ON dst.oid = con.confrelid
JOIN pg_namespace n ON n.oid = src.relnamespace
WHERE con.contype = 'f' AND n.nspname = 'public'
ORDER BY src.relname, con.conname
"""

SEQUENCES_SQL = """
SELECT c.relname AS table_name, a.attname AS column_name,
       pg_get_serial_sequence(format('%I.%I', n.nspname, c.relname), a.attname) AS sequence
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p')
  AND pg_get_serial_sequence(format('%I.%I', n.nspname, c.relname), a.attname) IS NOT NULL
ORDER BY 1, 2
"""


async def inspect_target(conn):
    tables = {}
    for row in await conn.fetch(COLUMNS_SQL):
        table = tables.setdefault(row["relname"], TargetTable(row["relname"], row["owner"]))
        table.columns[row["attname"]] = TargetColumn(
            name=row["attname"],
            typname=row["typname"],
            typtype=row["typtype"],
            notnull=row["attnotnull"],
            has_default=row["atthasdef"],
            identity=row["attidentity"],
            generated=row["attgenerated"],
            maxlen=row["maxlen"],
            labels=frozenset(row["labels"] or ()),
        )
    foreign_keys = [dict(row) for row in await conn.fetch(FOREIGN_KEYS_SQL)]
    sequences = [dict(row) for row in await conn.fetch(SEQUENCES_SQL)]
    all_sequences = {
        row["relname"]
        for row in await conn.fetch(
            "SELECT c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace "
            "WHERE n.nspname = 'public' AND c.relkind = 'S'"
        )
    }
    version = None
    if "alembic_version" in tables:
        versions = [r[0] for r in await conn.fetch("SELECT version_num FROM public.alembic_version")]
        if len(versions) != 1:
            raise Refusal(f"target alembic_version holds {len(versions)} rows, expected 1")
        version = versions[0]
    return tables, foreign_keys, sequences, all_sequences, version


async def count_rows(conn, names):
    return {name: await conn.fetchval(f'SELECT count(*) FROM public."{name}"') for name in names}


def foreign_key_order(names, foreign_keys):
    """Tables parents-first; returns (order, has_cycle). Self-references are fine."""
    parents = {name: set() for name in names}
    for fk in foreign_keys:
        if fk["child"] in parents and fk["parent"] in parents and fk["child"] != fk["parent"]:
            parents[fk["child"]].add(fk["parent"])
    order, done = [], set()
    remaining = sorted(names)
    while remaining:
        ready = [n for n in remaining if parents[n] <= done]
        if not ready:
            return order + remaining, True
        for n in ready:
            order.append(n)
            done.add(n)
        remaining = [n for n in remaining if n not in done]
    return order, False


# --------------------------------------------------------------- conversion


def _reject_constant(name):
    raise ValueError(name)


def _json_has_nul(value):
    if isinstance(value, str):
        return "\x00" in value
    if isinstance(value, dict):
        return any("\x00" in k or _json_has_nul(v) for k, v in value.items())
    if isinstance(value, list):
        return any(_json_has_nul(v) for v in value)
    return False


def make_converter(column, notes):
    """A function from a SQLite value to the Python value asyncpg stores in ``column``.

    ``notes`` counts the values that needed more than the plain mapping.
    """
    kind = column.kind
    key = column.name

    def text(v):
        if isinstance(v, int) and not isinstance(v, bool):
            notes[f"{key}: integer stored in a text column"] += 1
            v = str(v)
        if not isinstance(v, str):
            raise ConvertError(f"{type(v).__name__} value for a {column.typname} column")
        if "\x00" in v:
            raise ConvertError("text holds a NUL character, which PostgreSQL cannot store")
        if column.maxlen is not None and len(v) > column.maxlen:
            raise ConvertError(f"text longer than {column.typname}({column.maxlen})")
        return v

    def uuid(v):
        if isinstance(v, str):
            try:
                return UUID(v)
            except ValueError:
                raise ConvertError("malformed UUID text") from None
        if isinstance(v, int) and not isinstance(v, bool) and 0 <= v < 10**32:
            # NUMERIC affinity turned an all-digit hex string into an integer.
            notes[f"{key}: UUID stored as an integer"] += 1
            return UUID(hex=str(v).zfill(32))
        if isinstance(v, bytes) and len(v) == 16:
            notes[f"{key}: UUID stored as 16 bytes"] += 1
            return UUID(bytes=v)
        raise ConvertError(f"{type(v).__name__} value for a uuid column (lossy or unknown storage)")

    def boolean(v):
        if isinstance(v, int) and v in (0, 1):
            return bool(v)
        raise ConvertError("boolean column holds something other than 0/1")

    def integer(v):
        if isinstance(v, float) and v.is_integer():
            notes[f"{key}: integral real in an integer column"] += 1
            v = int(v)
        if not isinstance(v, int) or isinstance(v, bool):
            raise ConvertError(f"{type(v).__name__} value for an integer column")
        limit = INT_RANGES[column.typname]
        if not -limit <= v < limit:
            raise ConvertError(f"integer out of range for {column.typname}")
        return v

    def floating(v):
        if isinstance(v, (int, float)) and not isinstance(v, bool):
            return float(v)
        raise ConvertError(f"{type(v).__name__} value for a float column")

    def numeric(v):
        if isinstance(v, (int, float)) and not isinstance(v, bool):
            return Decimal(str(v))
        if isinstance(v, str):
            try:
                return Decimal(v)
            except ArithmeticError:
                raise ConvertError("malformed numeric text") from None
        raise ConvertError(f"{type(v).__name__} value for a numeric column")

    def json_value(v):
        if isinstance(v, (int, float)) and not isinstance(v, bool):
            # JSON's NUMERIC affinity stored a bare JSON number as a number.
            notes[f"{key}: JSON number stored as a SQLite number"] += 1
            v = json.dumps(v)
        if not isinstance(v, str):
            raise ConvertError(f"{type(v).__name__} value for a {kind} column")
        try:
            parsed = json.loads(v, parse_constant=_reject_constant)
        except ValueError:
            raise ConvertError("not standard JSON (malformed, or NaN/Infinity)") from None
        if kind == "jsonb" and _json_has_nul(parsed):
            raise ConvertError("JSON holds \\u0000, which jsonb cannot store")
        return v  # the exact text: json keeps it verbatim, jsonb parses it

    def timestamp(v):
        if not isinstance(v, str):
            raise ConvertError(f"{type(v).__name__} value for a {kind} column")
        try:
            parsed = datetime.fromisoformat(v)
        except ValueError:
            raise ConvertError("malformed timestamp text") from None
        if kind == "timestamptz":
            if parsed.tzinfo is None:
                return parsed.replace(tzinfo=UTC)  # SQLAlchemy stored UTC wall-clock time
            notes[f"{key}: timestamp text carried an offset"] += 1
            return parsed.astimezone(UTC)
        if parsed.tzinfo is not None:
            raise ConvertError("offset-carrying text for a timestamp-without-time-zone column")
        return parsed

    def date_value(v):
        if not isinstance(v, str):
            raise ConvertError(f"{type(v).__name__} value for a date column")
        try:
            return date.fromisoformat(v[:10]) if len(v) > 10 else date.fromisoformat(v)
        except ValueError:
            raise ConvertError("malformed date text") from None

    def bytea(v):
        if isinstance(v, bytes):
            return v
        raise ConvertError(f"{type(v).__name__} value for a bytea column")

    def enum(v):
        if isinstance(v, str) and v in column.labels:
            return v
        raise ConvertError("value is not a label of the target enum")

    table = {
        "uuid": uuid,
        "bool": boolean,
        "int2": integer,
        "int4": integer,
        "int8": integer,
        "float4": floating,
        "float8": floating,
        "numeric": numeric,
        "json": json_value,
        "jsonb": json_value,
        "timestamptz": timestamp,
        "timestamp": timestamp,
        "date": date_value,
        "bytea": bytea,
        "text": text,
        "varchar": text,
        "bpchar": text,
        "enum": enum,
    }
    if kind not in table:
        raise Refusal(f"column {key} has target type {column.typname}, which this tool does not convert")
    inner = table[kind]

    def convert(v):
        return None if v is None else inner(v)

    return convert


# ----------------------------------------------------------- canonical form


def _json_default(value):
    if isinstance(value, Decimal):
        return "#n:" + str(value.normalize())
    raise TypeError(type(value).__name__)


def canonical(column, value):
    """A JSON-able form two equal values share, whichever side they come from."""
    if value is None:
        return None
    kind = column.kind
    if kind == "uuid":
        return str(value if isinstance(value, UUID) else UUID(str(value)))
    if kind == "timestamptz":
        return value.astimezone(UTC).isoformat()
    if kind in ("timestamp", "date"):
        return value.isoformat()
    if kind in ("json", "jsonb"):
        parsed = json.loads(value, parse_float=Decimal, parse_int=Decimal)
        return json.dumps(parsed, sort_keys=True, separators=(",", ":"), default=_json_default)
    if kind == "bool":
        return bool(value)
    if kind in INT_RANGES:
        return int(value)
    if kind == "float8":
        return repr(float(value))
    if kind == "float4":
        return repr(struct.unpack("f", struct.pack("f", float(value)))[0])
    if kind == "numeric":
        return "#n:" + str(Decimal(value).normalize())
    if kind == "bytea":
        return bytes(value).hex()
    return str(value)


def row_digest(columns, values):
    canon = [canonical(c, v) for c, v in zip(columns, values, strict=True)]
    return hashlib.sha256(json.dumps(canon, separators=(",", ":")).encode()).digest()


def table_digest(digests):
    h = hashlib.sha256()
    for d in sorted(digests):
        h.update(d)
    return h.hexdigest()[:16]


# --------------------------------------------------------------- the copy


@dataclass
class Plan:
    name: str
    source: SourceTable | None
    target: TargetTable
    columns: list  # TargetColumn, copied
    source_columns: list  # matching source column names


def safe_error(error):
    """Describe a database error without the values its detail/message may quote."""
    import asyncpg

    parts = [type(error).__name__]
    if isinstance(error, asyncpg.PostgresError):
        parts.append(f"SQLSTATE {error.sqlstate}")
        for attr in ("table_name", "column_name", "constraint_name"):
            value = getattr(error, attr, None)
            if value:
                parts.append(f"{attr.split('_')[0]} {value}")
        if isinstance(
            error,
            (
                asyncpg.ForeignKeyViolationError,
                asyncpg.UniqueViolationError,
                asyncpg.NotNullViolationError,
                asyncpg.CheckViolationError,
            ),
        ):
            parts.append(error.message)  # these name constraints, not values
    return ", ".join(parts)


def plan_tables(source_tables, target_tables):
    """Match source tables/columns to the target. Raises Refusal on anything lossy."""
    problems, warnings, plans = [], [], {}
    for name, target in target_tables.items():
        if name in SKIP_TABLES:
            continue
        source = source_tables.get(name)
        if source is None:
            warnings.append(f"{name}: no source table; stays empty")
            plans[name] = Plan(name, None, target, [], [])
            continue
        copied, source_columns = [], []
        for column in target.columns.values():
            if column.generated:
                continue
            if column.name in source.columns:
                copied.append(column)
                source_columns.append(column.name)
            elif column.notnull and not column.has_default and not column.identity:
                problems.append(f"{name}.{column.name}: NOT NULL in the target, absent from the source")
            else:
                warnings.append(f"{name}.{column.name}: absent from the source; gets its default")
        for column in source.columns:
            if column not in target.columns:
                problems.append(f"{name}.{column}: in the source, not in the target")
        plans[name] = Plan(name, source, target, copied, source_columns)
    for name, source in source_tables.items():
        if name not in target_tables and name not in SKIP_TABLES:
            if source.rows:
                problems.append(f"{name}: {source.rows} source rows and no target table")
            else:
                warnings.append(f"{name}: empty source table with no target table; skipped")
    return plans, problems, warnings


def convert_table(plan, notes):
    """Converted rows of one table. Raises ConvertError naming column and row only."""
    if plan.source is None:
        return []
    converters = [make_converter(c, notes) for c in plan.columns]
    rows = []
    for index, raw in enumerate(iter_source_rows(plan.source, plan.source_columns), start=1):
        converted = []
        for converter, column, value in zip(converters, plan.columns, raw, strict=True):
            try:
                converted.append(converter(value))
            except ConvertError as error:
                raise ConvertError(f"{plan.name}.{column.name}, source row {index}: {error}") from None
        rows.append(tuple(converted))
    return rows


async def check_foreign_keys(conn, foreign_keys, names):
    bad = []
    for fk in foreign_keys:
        if fk["child"] not in names:
            continue
        child_cols, parent_cols = fk["child_columns"], fk["parent_columns"]
        not_null = " AND ".join(f'c."{col}" IS NOT NULL' for col in child_cols)
        match = " AND ".join(f'p."{pc}" = c."{cc}"' for cc, pc in zip(child_cols, parent_cols, strict=True))
        orphans = await conn.fetchval(
            f'SELECT count(*) FROM public."{fk["child"]}" c WHERE {not_null} '
            f'AND NOT EXISTS (SELECT 1 FROM public."{fk["parent"]}" p WHERE {match})'
        )
        if orphans:
            bad.append(f'{fk["child"]} -> {fk["parent"]} ({fk["conname"]}): {orphans} orphan rows')
    return bad


async def run(args):
    import asyncpg

    started = time.monotonic()
    work_parent = args.work_dir or tempfile.gettempdir()
    work = tempfile.mkdtemp(prefix="cognee-pg-migrate-", dir=work_parent)
    os.chmod(work, 0o700)
    try:
        return await _run(args, work, started, asyncpg)
    finally:
        if args.keep_work_dir:
            say(f"work directory kept: {work}")
        else:
            shutil.rmtree(work, ignore_errors=True)


async def _run(args, work, started, asyncpg):
    mode = "DRY RUN" if args.dry_run else "COPY"
    say(f"== Cognee SQLite -> PostgreSQL ({mode})")
    say(f"target: database {args.database} on {args.socket_dir}:{args.port}, tables owned by {args.role}")

    # 1. snapshots
    snapshots = {}
    for label, path in (("relational", args.relational), ("cache", args.cache)):
        destination = os.path.join(work, f"{label}.sqlite")
        t0 = time.monotonic()
        note = snapshot_sqlite(path, destination)
        snapshots[label] = destination
        say(f"[snapshot] {label}: {path} ({note}) in {time.monotonic() - t0:.1f}s")

    relational_tables, source_version = read_source_tables(snapshots["relational"])
    cache_tables, cache_version = read_source_tables(snapshots["cache"])
    if cache_version is not None:
        raise Refusal("the cache database has an alembic_version table; is --cache the relational file?")
    clash = (set(relational_tables) & set(cache_tables)) - SKIP_TABLES
    if clash:
        raise Refusal(f"tables in both source files: {', '.join(sorted(clash))}")
    if source_version is None:
        raise Refusal("the relational source has no alembic_version; is --relational the cache file?")
    source_tables = {**relational_tables, **cache_tables}
    say(f"[source] {len(source_tables) - 1} tables, {sum(t.rows for n, t in source_tables.items() if n not in SKIP_TABLES)} rows, alembic {source_version}")

    prepare_cognee_environment(args, work)
    head = alembic_head()
    if source_version != head:
        raise Refusal(f"SQLite is at alembic {source_version}, the installed Cognee's head is {head}")

    connect = dict(host=args.socket_dir, port=args.port, database=args.database)
    conn = await asyncpg.connect(user=args.admin_user, **connect)
    try:
        is_super = await conn.fetchval("SELECT rolsuper FROM pg_roles WHERE rolname = current_user")
        role_exists = await conn.fetchval("SELECT count(*) FROM pg_roles WHERE rolname = $1", args.role)
        if not role_exists:
            raise Refusal(f"role {args.role} does not exist")
        db_owner = await conn.fetchval(
            "SELECT pg_get_userbyid(datdba) FROM pg_database WHERE datname = current_database()"
        )
        if db_owner != args.role:
            say(f"[warn] database {args.database} is owned by {db_owner}, not {args.role}")

        tables, _, _, _, target_version = await inspect_target(conn)
        nonempty = {n: c for n, c in (await count_rows(conn, tables)).items() if c and n not in SKIP_TABLES}
        if nonempty:
            raise Refusal(
                f"the target already holds rows in {len(nonempty)} tables "
                f"({', '.join(sorted(nonempty)[:5])}{', ...' if len(nonempty) > 5 else ''})"
            )

        # 2. schema
        if not args.schema_ready and not args.dry_run:
            t0 = time.monotonic()
            how = f"as {args.admin_user} with SET ROLE {args.role}" if args.set_role else f"as {args.role}"
            say(f"[schema] building with Cognee's migrations and cache tables, {how}")
            await build_schema(args)
            say(f"[schema] done in {time.monotonic() - t0:.1f}s")
        elif args.dry_run and not tables:
            say("[schema] absent; a real run builds it (target types cannot be checked yet)")

        tables, foreign_keys, sequences, all_sequences, target_version = await inspect_target(conn)

        # 3. refusals
        if tables or not args.dry_run:
            if target_version is None:
                raise Refusal("the target has no alembic_version; build the schema or drop --schema-ready")
            if target_version != source_version:
                raise Refusal(f"alembic versions differ: SQLite {source_version}, PostgreSQL {target_version}")
            say(f"[check] alembic: SQLite {source_version} = PostgreSQL {target_version} = package head")
            foreign = sorted(n for n, t in tables.items() if t.owner != args.role)
            if foreign:
                raise Refusal(f"tables not owned by {args.role}: {', '.join(foreign)}")
            say(f"[check] all {len(tables)} target tables are owned by {args.role}")
            counts = await count_rows(conn, tables)
            nonempty = sorted(n for n, c in counts.items() if c and n not in SKIP_TABLES)
            if nonempty:
                raise Refusal(f"target tables are not empty: {', '.join(nonempty)}")
            say("[check] every target table is empty")
            plans, problems, warnings = plan_tables(source_tables, tables)
            for warning in warnings:
                say(f"[note] {warning}")
            if problems:
                raise Refusal("schema mismatch:\n  " + "\n  ".join(problems))
            unowned = all_sequences - {s["sequence"].split(".", 1)[-1].strip('"') for s in sequences}
            for name in sorted(unowned):
                say(f"[note] sequence {name} is not owned by a column; left as it is")
            order, cycle = foreign_key_order(list(plans), foreign_keys)
        else:
            plans, order, cycle = {}, [], False

        # Convert everything up front: a bad value refuses before any write.
        notes_by_table = {}
        converted = {}
        t0 = time.monotonic()
        for name in order:
            notes = Counter()
            converted[name] = convert_table(plans[name], notes)
            if notes:
                notes_by_table[name] = notes
        if order:
            say(f"[convert] {sum(len(r) for r in converted.values())} rows converted to target types in {time.monotonic() - t0:.1f}s")
        for name, notes in notes_by_table.items():
            for what, count in sorted(notes.items()):
                say(f"[note] {name}.{what}: {count} values")

        if args.dry_run:
            say("")
            say(f"{'table':<34} {'source rows':>11}")
            for name in sorted(n for n in source_tables if n not in SKIP_TABLES):
                say(f"{name:<34} {source_tables[name].rows:>11}")
            say(f"dry run clean in {time.monotonic() - started:.1f}s; nothing written")
            return 0

        if cycle and not is_super:
            raise Refusal("the foreign keys form a cycle and --admin-user is not a superuser")

        # 4. the copy, verified before it commits
        names = set(order)
        source_digests = {}
        transaction = conn.transaction()
        await transaction.start()
        try:
            await conn.execute(
                "LOCK TABLE " + ", ".join(f'public."{n}"' for n in sorted(tables)) + " IN ACCESS EXCLUSIVE MODE"
            )
            locked = await count_rows(conn, names)
            if any(locked.values()):
                raise Refusal("a target table received rows after the check; is Cognee running against it?")
            if cycle:
                await conn.execute("SET LOCAL session_replication_role = replica")
                say("[copy] foreign keys form a cycle: loading with session_replication_role=replica")
            copy_started = time.monotonic()
            for name in order:
                plan, rows = plans[name], converted[name]
                t0 = time.monotonic()
                if rows:
                    try:
                        await conn.copy_records_to_table(
                            name, records=rows, columns=[c.name for c in plan.columns], schema_name="public"
                        )
                    except Exception as error:
                        raise Refusal(f"copying {name} failed: {safe_error(error)}") from None
                source_digests[name] = [row_digest(plan.columns, r) for r in rows]
                say(f"[copy] {name}: {len(rows)} rows in {time.monotonic() - t0:.2f}s")
            say(f"[copy] {sum(len(r) for r in converted.values())} rows in {time.monotonic() - copy_started:.1f}s")

            for seq in sequences:
                if seq["table_name"] not in names:
                    continue
                top = await conn.fetchval(
                    f'SELECT max("{seq["column_name"]}") FROM public."{seq["table_name"]}"'
                )
                if top is not None:
                    await conn.execute("SELECT setval($1::regclass, $2, true)", seq["sequence"], top)
                last, called = await conn.fetchrow(
                    f'SELECT last_value, is_called FROM {seq["sequence"]}'
                )
                ok = (top is None and not called) or (top is not None and called and last == top)
                if not ok:
                    raise Refusal(f"sequence {seq['sequence']} did not take its column's maximum")
                say(f"[sequence] {seq['sequence']} -> {top if top is not None else 'unused (table empty)'}")

            bad = await check_foreign_keys(conn, foreign_keys, names)
            if bad:
                raise Refusal("foreign key check failed:\n  " + "\n  ".join(bad))
            say(f"[verify] {sum(1 for fk in foreign_keys if fk['child'] in names)} foreign keys hold")

            failures = []
            summary = []
            for name in order:
                plan = plans[name]
                expected = source_digests[name]
                if plan.columns:
                    select = ", ".join(f'"{c.name}"' for c in plan.columns)
                    fetched = await conn.fetch(f'SELECT {select} FROM public."{name}"')
                    actual = [row_digest(plan.columns, tuple(r)) for r in fetched]
                else:
                    actual = [b""] * await conn.fetchval(f'SELECT count(*) FROM public."{name}"')
                source_rows = plan.source.rows if plan.source else 0
                same = Counter(expected) == Counter(actual)
                missing = sum((Counter(expected) - Counter(actual)).values())
                extra = sum((Counter(actual) - Counter(expected)).values())
                counts_ok = source_rows == len(expected) == len(actual)
                summary.append((name, source_rows, len(actual), same and counts_ok, table_digest(actual)))
                if not counts_ok:
                    failures.append(f"{name}: source {source_rows}, converted {len(expected)}, PostgreSQL {len(actual)} rows")
                if not same:
                    failures.append(f"{name}: {missing} source rows missing, {extra} unexpected rows in PostgreSQL")

            say("")
            say(f"{'table':<34} {'source':>8} {'postgres':>8}  {'content':<7} digest")
            for name, src, dst, ok, digest in sorted(summary):
                say(f"{name:<34} {src:>8} {dst:>8}  {'ok' if ok else 'DIFFERS':<7} {digest}")
            if failures:
                raise Refusal("verification failed; rolled back:\n  " + "\n  ".join(failures))
            await transaction.commit()
        except BaseException:
            await transaction.rollback()
            raise
        say("[commit] copy committed")

        # 5. after the commit, on a fresh connection
        verify = await asyncpg.connect(user=args.admin_user, **connect)
        try:
            after = await count_rows(verify, names)
            wrong = [n for n in names if after[n] != (plans[n].source.rows if plans[n].source else 0)]
            if wrong:
                raise Refusal(f"after the commit, row counts differ in: {', '.join(sorted(wrong))}")
            await verify.execute("ANALYZE " + ", ".join(f'public."{n}"' for n in sorted(names)))
        finally:
            await verify.close()
        say(f"[verify] committed row counts match in all {len(names)} tables; analyzed")
        say(f"done in {time.monotonic() - started:.1f}s")
        return 0
    finally:
        await conn.close()


def main(argv=None):
    args = parse_args(argv)
    try:
        return asyncio.run(run(args))
    except (Refusal, ConvertError) as error:
        say(f"REFUSED: {error}")
        return 1
    except Exception as error:
        # Unexpected: say where, but not the message, which may quote a row
        # value. MIGRATE_TRACEBACK=1 shows everything (values included).
        if os.environ.get("MIGRATE_TRACEBACK") == "1":
            raise
        import traceback

        frame = traceback.extract_tb(error.__traceback__)[-1]
        say(f"FAILED: {type(error).__name__} at {os.path.basename(frame.filename)}:{frame.lineno} ({frame.name})")
        return 1


if __name__ == "__main__":
    sys.exit(main())
