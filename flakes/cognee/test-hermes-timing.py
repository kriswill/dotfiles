"""Run in Hermes' Python environment, without connecting to Cognee."""
import unittest
from cognee_integration_hermes import provider


class Timings(unittest.TestCase):
    def test_timing(self):
        @provider._mini_timed('wait')
        def sample(payload):
            if not payload:
                raise ValueError('private')
            return payload

        with self.assertLogs(provider.logger, 'INFO') as records:
            self.assertEqual(sample('private'), 'private')
            with self.assertRaises(ValueError):
                sample(None)
        self.assertEqual(len(records.records), 2)
        for record in records.records:
            self.assertRegex(record.getMessage(), r'^cognee_perf stage=wait ms=\d+$')


if __name__ == '__main__':
    unittest.main()
