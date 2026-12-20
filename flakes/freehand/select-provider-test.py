"""Drive the real filterable picker and create sessions, stopping before the chat loop."""
from contextlib import redirect_stderr
from io import StringIO
import json
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from unittest.mock import patch

from prompt_toolkit.input import create_pipe_input
from prompt_toolkit.output import DummyOutput

from freehand import cli, connections, session, tui, ui
from freehand.runtime import providers
from freehand.runtime.agent import SessionBusy


# Same protocol and model: only the saved connection identifies the intended account.
common = {"provider": "openai-chat", "model": "vendor/model", "auth": "none"}
personal = {**common, "api_base": "https://personal.example/v1", "reasoning_effort": "low"}
work = {**common, "api_base": "https://work.example/v1", "reasoning_effort": "high"}
profiles = {"p": {"name": "Personal", "config": personal}, "w": {"name": "Work", "config": work}}
select = tui.select


def launch(args, keys=None):
    def picker(*args, **kwargs):
        assert keys is not None
        with create_pipe_input() as inp:
            inp.send_text(keys)
            return select(*args, input=inp, output=DummyOutput(), **kwargs)

    with patch.object(tui, "select", side_effect=picker) as pick, \
            patch.object(ui.Interactive, "run", autospec=True, return_value=0) as run:
        assert cli.main(args) == 0
        assert pick.call_count == int(keys is not None)
        if keys == "\x1b":
            run.assert_not_called()
            return None
        run.assert_called_once()
        return run.call_args.args[0]


with TemporaryDirectory() as tmp, patch.dict(os.environ, FREEHAND_HOME=tmp), \
        patch.object(sys.stdin, "isatty", return_value=True), patch.object(session, "trust", return_value=False):
    session.write_settings({"theme": "dark", "active_connection": "p", "connections": profiles, **personal})
    first = launch(["-s", "initial prompt"], "woR\r")
    assert first.first == "initial prompt" and first.agent.cfg["connection_id"] == "w"
    assert first.agent.cfg["api_base"] == work["api_base"] and first.agent.cfg["reasoning_effort"] == "high"
    assert session.read_settings()["active_connection"] == "w"
    assert launch([]).agent.cfg["connection_id"] == "w"
    assert launch(["--select-provider"], "\r").agent.cfg["connection_id"] == "w"
    before = session.settings_path().read_bytes(), set(session.sessions_dir().iterdir())
    launch(["-s"], "\x1b")
    assert before == (session.settings_path().read_bytes(), set(session.sessions_dir().iterdir()))
    assert launch(["--select-provider"], "\x1b[A\r").agent.cfg["connection_id"] == "p"
    assert launch([]).agent.cfg["reasoning_effort"] == "low"
    assert session.read_settings()["connections"] == profiles
    assert not (Path(tmp) / "auth.json").exists()

    for flags in (["--resume"], ["-c"], ["-p", "task"], ["--provider", "anthropic"], ["status"]):
        with redirect_stderr(StringIO()) as err:
            try:
                cli.main(["-s", *flags])
            except SystemExit as exc:
                assert exc.code == 2 and "error: --select-provider" in err.getvalue()
            else:
                raise AssertionError(flags)


# Live switches: use real agent, on-disk session, picker keys and provider request builders.
def switch(app, *keys):
    answers = iter(keys)

    def picker(*args, **kwargs):
        with create_pipe_input() as inp:
            inp.send_text(next(answers))
            return select(*args, **{**kwargs, "input": inp, "output": DummyOutput()})

    with patch.object(tui, "select", side_effect=picker) as pick:
        app.handle("/provider")
        assert pick.call_count == len(keys)


with TemporaryDirectory() as tmp, patch.dict(os.environ, FREEHAND_HOME=tmp), patch.object(ui, "WARM", False):
    home = Path(tmp)
    old = {**personal, "request_extra": {"old_option": True}, "context_window": 16000}
    new = {"provider": "openai-responses", "model": "example", "auth": "none", "api_base": "https://example.test/v1",
           "model_options": {"example": {"reasoning_effort": "medium", "context_window": 64000}}}
    profiles = {"p": {"name": "Personal", "config": old}, "w": {"name": "Work", "config": work},
                "r": {"name": "Responses", "config": new}}
    session.write_settings({"theme": "dark", "active_connection": "p", "connections": profiles, **old})
    d = session.create(home, interactive=True, project=False, overrides={"bash_timeout_s": 42})
    app = ui.Interactive(d, home, overrides={"model": "once"})
    agent = app.agent
    agent.items = [{"role": "user", "content": "Remember my question"},
                   {"role": "assistant", "content": "", "reasoning_details": [{"text": "old reasoning"}],
                    "tool_calls": [{"id": "call_1", "type": "function",
                                    "function": {"name": "bash", "arguments": "{}"}}]},
                   {"role": "tool", "tool_call_id": "call_1", "content": "tool result"},
                   {"role": "assistant", "content": "An answer"}]
    agent.meta.update(auth="api_key", last_context_tokens=8000)
    agent.save_transcript()
    agent.save_meta()
    stale = ui.Interactive(d, home)
    # Another terminal already picked Responses as the default. Highlight the session, not that default.
    connections.mutate({"operation": "activate", "id": "r"})
    files = [session.settings_path(), d / "config.json", d / "transcript.json", d / ".state/meta.json",
             d / ".state/transcript.last_good.json"]
    before = [p.read_bytes() for p in files]
    switch(app, "\r")
    switch(app, "work\r", "\r")  # Stay is the default
    switch(app, "work\r", "\x1b")
    app.busy = True
    switch(app)
    app.busy = False
    try:
        connections.switch_session(agent, "w", {**profiles["w"], "name": "Renamed during confirmation"})
    except ValueError as exc:
        assert "changed" in str(exc)
    else:
        raise AssertionError("switched a profile without confirming its latest version")
    with patch.object(session, "write_settings", side_effect=OSError("save failed")):
        switch(app, "work\r", "\x1b[B\r")
    assert [p.read_bytes() for p in files] == before
    assert agent.cfg["connection_id"] == "p" and agent.provider.name == providers.CHAT
    assert agent.items[1]["reasoning_details"]

    switch(app, "responses\r", "\x1b[B\r")
    assert app.dir == d and agent.cfg["connection_id"] == "r" and agent.provider.name == providers.RESPONSES
    assert agent.cfg["reasoning_effort"] == "medium" and app.context_level() == 0.125
    assert agent.cfg["request_extra"] is None and agent.cfg["bash_timeout_s"] == 42
    assert not agent.cfg["project_instructions"] and not app.overrides and agent.meta["auth"] is None
    # 0.1.6 sends a provider's own key only to its own address. A switch must not bring OPENAI_API_KEY back.
    assert agent.cfg["api_key_env"] is None and json.loads((d / "config.json").read_text())["api_key_env"] is None
    body = agent.provider.body(agent, False)
    assert body["input"][2] == {"type": "function_call_output", "call_id": "call_1", "output": "tool result"}
    assert "old reasoning" not in json.dumps(body) and "Remember my question" in json.dumps(body)
    resumed = ui.Interactive(d, home)
    assert resumed.agent.provider.name == providers.RESPONSES and resumed.agent.items == agent.items
    try:
        stale.agent.submit("must not send")
    except SessionBusy:
        pass
    else:
        raise AssertionError("another window still had the old connection")
    with patch.object(app.renderer, "info") as info:
        app.status()
        table = info.call_args.args[0]
        assert "Responses" in [str(c) for c in table.columns[1].cells]
    switch(app, "work\r", "\x1b[B\r")
    assert session.read_settings()["active_connection"] == "w" and agent.cfg["connection_id"] == "w"
    assert agent.provider.body(agent)["messages"][-2]["content"] == "tool result"
    assert agent.items[-1]["content"] == "An answer" and agent.cfg.get("model_options") is None
    agent.items[-1]["reasoning_content"] = "not portable"
    agent.save_transcript()
    agent.save_meta()
    switch(app, "personal\r", "\x1b[B\r")
    assert agent.cfg["api_base"] == personal["api_base"] and agent.cfg["context_window"] == 16000
    assert "reasoning_content" not in agent.items[-1] and agent.items[-1]["content"] == "An answer"
    assert session.read_settings()["active_connection"] == "p"
