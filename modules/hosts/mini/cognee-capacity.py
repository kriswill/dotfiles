"""Emit only aggregate capacity metrics from Cognee's private state, never payloads."""
import importlib.metadata
import json
import os
import re
import sqlite3
import stat
import subprocess
import sys
import tempfile
import time
from pathlib import Path

# Bump when classify() moves bytes between existing keys, so readers do not
# compare a component across two definitions. A new key needs no bump.
COMPONENTS_SCHEMA = 1
# Storage engines whose on-disk formats decide the component sizes. Absent
# distributions are skipped, so a replaced engine drops out and its successor
# appears once it is listed here.
ENGINES = ('cognee', 'lancedb', 'pylance', 'ladybug', 'kuzu', 'fastembed')
LANCE = ('.lance', '.lance.db', '.lancedb')
LADYBUG = re.compile(r'\.lbug(?:$|[.-])')
JOURNAL = re.compile(r'[.-](?:wal|shm|journal)$')
LOG = re.compile(r'\.log(?:\.\d+)?(?:\.gz)?$')
SUFFIX = re.compile(r'[a-z][a-z0-9_]{0,15}')
MAX_UNCLASSIFIED = 12
MIN_UNCLASSIFIED = 2**20  # smaller strays stay in 'other'


def classify(parts, is_dir=False):
    """Map a path relative to the state root to a component key."""
    name = parts[-1] if parts else ''
    if any(p.endswith(LANCE) for p in parts):
        return 'lancedb'
    if any(LADYBUG.search(p) for p in parts):
        return 'wal' if JOURNAL.search(name) else 'ladybug'
    if parts[:1] == ('data',):
        return 'ingest'
    if parts[:1] == ('cache',):
        return 'model_cache'
    if name in ('cognee_db', 'cache.db'):
        return 'sqlite'
    if JOURNAL.search(name):
        return 'wal'
    if LOG.search(name):
        return 'logs'
    if not is_dir:
        # A store format this table does not know yet, usually from an upgrade.
        # Key it by the outermost suffix so it gets its own series from day one.
        for part in parts:
            stem, dot, suffix = part.lower().rpartition('.')
            if dot and stem.strip('.') and SUFFIX.fullmatch(suffix):
                return 'other.' + suffix
    return 'other'


def measure(root, deadline):
    """Allocated bytes per component: `du -x` semantics, hard links counted once."""
    sizes: dict = {}
    seen = set()
    device = root.lstat().st_dev
    for path, dirs, files in os.walk(root, followlinks=False):
        if time.monotonic() > deadline:
            raise TimeoutError
        here = Path(path)
        try:
            if here.lstat().st_dev != device:
                dirs.clear()
                continue
        except OSError:
            continue
        for entry in (here, *(here / name for name in files)):
            try:
                s = entry.lstat()
            except OSError:
                continue
            if s.st_nlink > 1 and not stat.S_ISDIR(s.st_mode):
                if s.st_ino in seen:
                    continue
                seen.add(s.st_ino)
            key = classify(entry.relative_to(root).parts, entry is here)
            sizes[key] = sizes.get(key, 0) + s.st_blocks * 512
    extra = sorted((k for k in sizes if k.startswith('other.')), key=sizes.get, reverse=True)
    for key in [k for k in extra if sizes[k] < MIN_UNCLASSIFIED] + [k for k in extra[MAX_UNCLASSIFIED:] if sizes[k] >= MIN_UNCLASSIFIED]:
        sizes['other'] = sizes.get('other', 0) + sizes.pop(key)
    return sizes


def versions():
    found = {'sqlite': sqlite3.sqlite_version}
    for name in ENGINES:
        try:
            found[name] = importlib.metadata.version(name)
        except importlib.metadata.PackageNotFoundError:
            pass
    return found


# One snapshot, completed top-level operations only. The session cache is
# already in this database. Do not add its size to the state-directory walk.
QUERY = """
BEGIN READ ONLY;
SET LOCAL statement_timeout = '4s';
SET LOCAL lock_timeout = '500ms';
WITH ops AS (
  SELECT operation_name, count(*) AS calls,
         count(*) FILTER (WHERE outcome = 'failed') AS failed,
         avg(extract(epoch FROM ended_at - started_at)) AS mean_s
  FROM pipeline_runs
  WHERE ended_at >= now() - interval '1 hour' AND ended_at < now()
    AND parent_operation_id IS NULL AND operation_name IN ('remember','recall')
  GROUP BY operation_name
)
SELECT json_build_object(
  'postgres_bytes', pg_database_size(current_database()),
  'data', (SELECT count(*) FROM data), 'datasets', (SELECT count(*) FROM datasets),
  'ops_hour', coalesce((SELECT json_object_agg(operation_name,
      json_build_object('calls', calls, 'failed', failed, 'mean_s', mean_s)) FROM ops), '{}'::json));
ROLLBACK;
"""


def collect(root, psql, socket_dir):
    result: dict = {"sampled": int(time.time()), 'versions': versions()}
    try:
        sizes = measure(root, time.monotonic() + 45)
        # A partial walk is unknown, not a smaller store.
        result.update(store_bytes=sum(sizes.values()), components=sizes, components_schema=COMPONENTS_SCHEMA)
    except (OSError, TimeoutError):
        pass
    try:
        raw = subprocess.check_output(
            [psql, '-XqwAt', '-v', 'ON_ERROR_STOP=1', '-h', socket_dir,
             '-U', 'cognee', '-d', 'cognee', '-c', QUERY],
            timeout=7, stderr=subprocess.DEVNULL, env={'PGCONNECT_TIMEOUT': '2'})
        result.update(json.loads(raw))
    except (OSError, subprocess.SubprocessError, ValueError):
        # No SQLite fallback: publish file measurements without false zeroes.
        print('Cognee PostgreSQL aggregates unavailable', file=sys.stderr)
    return result


if __name__ == '__main__':
    out = Path(sys.argv[2]); data = collect(Path(sys.argv[1]), sys.argv[3], sys.argv[4])
    # Directory traversal is restricted to the service owner and the reader group.
    with tempfile.NamedTemporaryFile(mode='w', dir=out.parent, delete=False) as f:
        json.dump(data, f); f.flush(); os.fchmod(f.fileno(), 0o644)
    os.replace(f.name, out)
