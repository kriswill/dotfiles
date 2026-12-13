"""Package check: terminal status is opt-in by environment and never required for a turn."""
from threading import Lock
from unittest.mock import Mock, call, patch

from freehand import ui


def reports(env, tty=True):
    with patch.dict(ui.os.environ, env, clear=True), patch.object(ui.os, "isatty", return_value=tty), \
            patch.object(ui.os, "write") as write:
        for state in ("idle", "working", "done"):
            ui._herdr_status(state)
        return [c.args for c in write.call_args_list]


herdr = {"HC_TERMINAL_ID": "t1"}
assert reports(herdr) == [
    (1, b"\x1b]7501;state=idle:app=freehand\x07"),
    (1, b"\x1b]7501;state=working:app=freehand\x07"),
    (1, b"\x1b]7501;state=done:app=freehand\x07"),
]
assert not reports({})
assert not reports(herdr, tty=False)
assert not reports({**herdr, "COORD_LAUNCHED_BY": "worker"})
with patch.dict(ui.os.environ, herdr, clear=True), patch.object(ui.os, "isatty", return_value=True), \
        patch.object(ui.os, "write", side_effect=OSError("closed")):
    ui._herdr_status("done")


# Use the actual UI worker thread with a scripted send: no provider, model or account.
for outcomes in ([True], [False], [True, True]):
    app = Mock(turns_started=0, queue_lock=Lock())
    app.send.side_effect = outcomes
    app.agent.take_inbox.side_effect = [["queued"]] * (len(outcomes) - 1) + [[]]
    with patch.object(ui, "_herdr_status") as report:
        ui.Interactive.start_turn(app, "test")
        app.worker.join(5)
        assert not app.worker.is_alive() and not app.busy
        assert app.send.call_count == len(outcomes)
        assert report.call_args_list == [call("working"), call("done")]
