"""Offline regression: exercise the real agent and bash command environment, never sudo."""
import os
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import Mock, patch

from freehand import ui


HELPER = "/run/current-system/sw/bin/herdr-askpass"
HERDR = {"HC_TERMINAL_ID": "t123"}


def open_ui(root, tty=True):
    # Real Interactive.open, without the provider, background jobs, or repository hooks.
    app = Mock(cwd=root, question_boxes={root: Mock()})
    del app.dir
    app.trusted.return_value = False
    with patch.object(ui.Agent, "start", return_value=False), patch.object(ui.hooks, "attach"), \
            patch.object(ui, "Snapshots"), patch.object(os, "isatty", return_value=tty):
        ui.Interactive.open(app, root)
    return app.agent


def environment(extra=None, *, tty=True, policy=None, exists=True, executable=True, interactive=True):
    parent = {**HERDR, **(extra or {})}
    with patch.dict(os.environ, parent, clear=True):
        agent = open_ui(root, tty)
        agent.cfg["shell_environment_policy"] = policy
        agent._interactive = interactive
        with patch.object(os.path, "isfile", return_value=exists), patch.object(os, "access", return_value=executable):
            env = agent._bash_env()
        assert dict(os.environ) == parent
        return env


with TemporaryDirectory() as tmp:
    root = Path(tmp)
    assert environment() == {**HERDR, "DISPLAY": "x", "SUDO_ASKPASS": HELPER}
    assert environment({"DISPLAY": ":0"}) == {**HERDR, "DISPLAY": ":0", "SUDO_ASKPASS": HELPER}
    for name in ("COORD_LAUNCHED_BY", "SUITE_LAUNCHED_BY"):
        assert environment({name: "worker"}) == {**HERDR, name: "worker"}
    for setting in ("", "/custom/agent"):
        assert environment({"SUDO_ASKPASS": setting}) == {**HERDR, "SUDO_ASKPASS": setting}
    assert environment({"HC_TERMINAL_ID": ""}) == {"HC_TERMINAL_ID": ""}
    assert environment(tty=False) == HERDR
    assert environment(interactive=False) == HERDR
    assert environment(exists=False) == HERDR
    assert environment(executable=False) == HERDR
    assert environment(policy={"inherit": "core"}) == {}
    assert environment(policy={"exclude": ["HC_TERMINAL_ID"]}) == {}
    assert environment(policy={"exclude": ["SUDO_ASKPASS"]}) == HERDR
    assert environment(policy={"exclude": ["DISPLAY"]}) == HERDR
    assert environment(policy={"set": {"SUDO_ASKPASS": "/custom"}}) == {**HERDR, "SUDO_ASKPASS": "/custom"}
    with patch.dict(os.environ, {**HERDR, "HOME": tmp, "PATH": os.environ["PATH"]}, clear=True):
        agent = open_ui(root)
        agent.cfg["workdir"] = tmp
        # A login shell could run the builder's profiles. Exercise the same child process without them.
        with patch.object(ui.Agent, "journal"), patch.object(os.path, "isfile", return_value=True), \
                patch.object(os, "access", return_value=True), \
                patch("freehand.runtime.osutil.bash_argv", side_effect=lambda sh, cmd, env: [sh, "-c", cmd]):
            assert "SUDO_ASKPASS" not in ui.Agent(root)._bash_env()  # not opened by the UI
            result = agent.tool_bash({"command": 'test ! -t 0 && printf "%s %s %s" "$SUDO_ASKPASS" "$DISPLAY" "$HC_TERMINAL_ID"'}, 1)
        assert result.startswith(f"{HELPER} x t123\n[exit 0,"), result
        assert "SUDO_ASKPASS" not in os.environ and "DISPLAY" not in os.environ
