"""Run with: python3 -I cognee-capacity.test.py"""
import importlib.util
import os
import sys
import tempfile
import time
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location('capacity', Path(__file__).with_name('cognee-capacity.py'))
capacity = importlib.util.module_from_spec(spec)
spec.loader.exec_module(capacity)

DATASET = '0f8fad5b-d9cb-469f-a165-70867728950e'
LAYOUT = {
    f'system/databases/user/{DATASET}.lance.db/Chunk_text.lance/data/0.lance': 'lancedb',
    f'system/databases/user/{DATASET}.lance.db/Chunk_text.lance/_versions/1.manifest': 'lancedb',
    f'system/databases/user/{DATASET}.lbug': 'ladybug',
    f'system/databases/user/{DATASET}.lbug.wal': 'wal',
    'system/databases/cognee_db': 'sqlite',
    'system/databases/cognee_db-wal': 'wal',
    'system/databases/cognee_db-shm': 'wal',
    'system/databases/cache.db': 'sqlite',
    'cache/huggingface/hub/model.onnx': 'model_cache',
    'data/text_abc.txt': 'ingest',
    'data/upload.db-wal': 'ingest',
    'cognee.log': 'logs',
    'logs/cognee.log.1': 'logs',
    'system/databases/user/graph.duckdb': 'other.duckdb',
    'system/databases/user/store.qdrant/segments/0001': 'other.qdrant',
    '.DS_Store': 'other',
    'system/README': 'other',
}


class Classify(unittest.TestCase):
    def test_known_and_new_stores(self):
        for path, key in LAYOUT.items():
            self.assertEqual(capacity.classify(tuple(path.split('/'))), key, path)

    def test_plain_directories_are_overhead_not_new_components(self):
        self.assertEqual(capacity.classify(('system', 'v1.2'), True), 'other')
        self.assertEqual(capacity.classify(('system', 'x.lance.db'), True), 'lancedb')
        self.assertEqual(capacity.classify((), True), 'other')


class Measure(unittest.TestCase):
    def test_no_database_is_unknown_and_not_sqlite(self):
        with tempfile.TemporaryDirectory() as folder:
            result = capacity.collect(Path(folder), '/missing/psql', folder)
            self.assertIn('store_bytes', result)
            self.assertFalse({'data', 'datasets', 'ops_hour', 'postgres_bytes'} & result.keys())
            self.assertFalse((Path(folder) / 'system').exists())

    def test_components_sum_to_the_store_and_hard_links_count_once(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for path in LAYOUT:
                (root / path).parent.mkdir(parents=True, exist_ok=True)
                (root / path).write_bytes(b'x' * 8192)
            os.link(root / 'cognee.log', root / 'cognee-copy.log')
            sizes = capacity.measure(root, time.monotonic() + 30)
            block = (root / 'cognee.log').stat().st_blocks * 512
            self.assertEqual(sizes['logs'], 2 * block)
            self.assertNotIn('other.duckdb', sizes)  # below the 1 MiB floor
            self.assertGreaterEqual(sizes['lancedb'], 2 * block)
            self.assertEqual(set(sizes), {k for k in LAYOUT.values() if not k.startswith('other.')})
            with self.assertRaises(TimeoutError):
                capacity.measure(root, time.monotonic() - 1)

    def test_excess_unclassified_keys_fold_into_other(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for i in range(capacity.MAX_UNCLASSIFIED + 5):
                (root / f'store.fmt{chr(97 + i)}').write_bytes(b'x' * 2**20 * (i + 1))
            sizes = capacity.measure(root, time.monotonic() + 30)
            self.assertEqual(sum(k.startswith('other.') for k in sizes), capacity.MAX_UNCLASSIFIED)
            self.assertIn('other.fmtq', sizes)
            self.assertNotIn('other.fmta', sizes)

    def test_versions_name_only_installed_engines(self):
        found = capacity.versions()
        self.assertRegex(found['sqlite'], r'^\d+\.\d+')
        self.assertTrue(set(found) <= {'sqlite', *capacity.ENGINES})


if __name__ == '__main__':
    unittest.main()
