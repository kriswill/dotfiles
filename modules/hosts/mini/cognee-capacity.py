"""Emit only aggregate capacity metrics from Cognee's private state, never payloads."""
import importlib.metadata
import json
import os
import re
import sqlite3
import stat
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


def collect(root):
    result: dict = {"sampled": int(time.time()), 'versions': versions()}
    try:
        sizes = measure(root, time.monotonic() + 45)
        # A partial walk is unknown, not a smaller store.
        result.update(store_bytes=sum(sizes.values()), components=sizes, components_schema=COMPONENTS_SCHEMA)
    except (OSError, TimeoutError):
        pass
    with sqlite3.connect((root/'system/databases/cognee_db').as_uri() + '?mode=ro', uri=True, timeout=1) as db:
        deadline = time.monotonic() + 4
        db.set_progress_handler(lambda: int(time.monotonic() > deadline), 10000)
        for table in ('data', 'datasets'):
            result[table] = db.execute(f'SELECT count(*) FROM {table}').fetchone()[0]
        # A fixed trailing UTC hour; these are recorded operations, not HTTP traffic.
        rows = db.execute('''SELECT operation_name, count(*), sum(outcome='failed'),
            avg((julianday(ended_at)-julianday(started_at))*86400)
            FROM pipeline_runs WHERE created_at >= datetime('now','-1 hour')
            AND operation_name IN ('remember','recall') GROUP BY operation_name''').fetchall()
        result['ops_hour'] = {op: {'calls': n, 'failed': fail, 'mean_s': sec} for op,n,fail,sec in rows}
    return result


if __name__ == '__main__':
    out = Path(sys.argv[2]); data = collect(Path(sys.argv[1]))
    # Directory traversal is restricted to the service owner and the reader group.
    with tempfile.NamedTemporaryFile(mode='w', dir=out.parent, delete=False) as f:
        json.dump(data, f); f.flush(); os.fchmod(f.fileno(), 0o644)
    os.replace(f.name, out)
