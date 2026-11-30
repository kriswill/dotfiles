"""Regression checks against the pinned Hermes memory manager and injection gate."""
import json
import unittest
from types import SimpleNamespace
from unittest.mock import patch

from agent.memory_manager import MemoryManager
from agent.memory_manager_tools import inject_memory_provider_tools


class CogneeFixture:
    name = 'cognee'

    def get_tool_schemas(self):
        return [{'name': name, 'parameters': {}} for name in
                ('cognee_recall', 'cognee_remember', 'cognee_forget', 'cognee_switch_dataset')]

    def initialize(self, **kwargs):
        pass

    def handle_tool_call(self, name, args):
        return json.dumps({'called': name})


class SubagentCogneeRecallTest(unittest.TestCase):
    def test_delegation_capture_requires_explicit_opt_in(self):
        from cognee_integration_hermes.config import load_config
        from cognee_integration_hermes.provider import CogneeMemoryProvider

        for value, expected in [(None, 0), ('false', 0), ('true', 1)]:
            env = {'COGNEE_CAPTURE': 'true'}
            if value is not None:
                env['COGNEE_CAPTURE_DELEGATION'] = value
            with self.subTest(value=value), patch.dict('os.environ', env, clear=True):
                provider = CogneeMemoryProvider()
                with patch('cognee_integration_hermes.config.config_path', return_value=None), \
                     patch.object(provider, 'sync_turn') as sync:
                    provider._config = load_config()
                    provider.on_delegation('fixture task', 'fixture result')
                self.assertEqual(sync.call_count, expected)

    def test_child_provider_startup_does_not_write(self):
        from cognee_integration_hermes.http_backend import HttpBackend
        from cognee_integration_hermes.provider import CogneeMemoryProvider

        backend = HttpBackend()
        provider = CogneeMemoryProvider(backend=backend)
        config = {'service_url': 'https://example.invalid', 'api_key': 'fixture-only'}
        with patch('cognee_integration_hermes.provider.load_config', return_value=config), \
             patch.object(backend, '_request', return_value={}) as request, \
             patch.object(provider, '_arm_exit_watcher') as watcher:
            provider.initialize('test-child', agent_context='subagent_recall')
        self.assertEqual([c.args[:2] for c in request.call_args_list], [('GET', '/health')])
        watcher.assert_not_called()
        self.assertFalse(backend.registered)
        self.assertFalse(provider._writes_enabled)

    def test_recall_only_child_tool_surface(self):
        manager = MemoryManager()
        with patch('hermes_cli.config.load_config', return_value={}):
            manager.add_provider(CogneeFixture())
        manager.initialize_all('test-child', agent_context='subagent_recall')
        child = SimpleNamespace(_memory_manager=manager, tools=[], valid_tool_names=set(),
                                memory_agent_context='subagent_recall',
                                enabled_toolsets=['hermes-cli'], disabled_toolsets=['memory'])
        self.assertEqual(inject_memory_provider_tools(child), 1)
        self.assertEqual(child.valid_tool_names, {'cognee_recall'})
        self.assertEqual(manager.get_all_tool_names(), {'cognee_recall'})
        self.assertFalse(manager.has_tool('cognee_remember'))
        self.assertIn('error', json.loads(manager.handle_tool_call('cognee_forget', {})))
        self.assertEqual(json.loads(manager.handle_tool_call('cognee_recall', {})), {'called': 'cognee_recall'})
        self.assertTrue(manager._fork_turn_hooks_suppressed())
        self.assertNotIn('cognee_remember', manager.build_system_prompt())


if __name__ == '__main__':
    unittest.main()
