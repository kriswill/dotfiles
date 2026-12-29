"""Package check: terminal status is opt-in by environment and never required for a turn."""
from threading import Lock, RLock, Thread
from time import sleep
from unittest.mock import Mock, call, patch

from freehand import ui
from freehand.questions import Questions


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
assert not reports({**herdr, "SUITE_LAUNCHED_BY": "agent:worker"})
with patch.dict(ui.os.environ, herdr, clear=True), patch.object(ui.os, "isatty", return_value=True), \
        patch.object(ui.os, "write", side_effect=OSError("closed")):
    ui._herdr_status("done")


# Use the actual UI worker thread with a scripted send: no provider, model or account.
# A turn that ends without a reply is an error, unless the person stopped it.
def stopped(app):
    def send(*_):
        app.stopping = True
        return False
    return send


for outcomes, last in (([True], "done"), ([False], "error"), ([True, True], "done"), ([True, False], "error"),
                       (stopped, "done")):
    app = Mock(turns_started=0, queue_lock=RLock())
    if callable(outcomes):
        outcomes, app.send.side_effect = [False], outcomes(app)
    else:
        app.send.side_effect = outcomes
    app.agent.take_inbox.side_effect = [["queued"]] * (len(outcomes) - 1) + [[]]
    with patch.object(ui, "_herdr_status") as report:
        ui.Interactive.start_turn(app, "test")
        app.worker.join(5)
        assert not app.worker.is_alive() and not app.busy
        assert app.send.call_count == len(outcomes)
        assert report.call_args_list == [call("working"), call(last)], (outcomes, report.call_args_list)

# The model can stop and wait for an answer: that is blocked. A question it works on past is not, until it waits for
# that one by its id (0.2.1; asking the same again is refused). A new question can wait from the start.
app = Mock(busy=True, stopping=False, blocked=False)
app.questions = Questions(RLock(), lambda: ui.Interactive.questions_changed(app), app.send_answer)
ask = {"questions": [{"title": "Which one?"}]}
with patch.object(ui, "_herdr_status") as report:
    app.questions(ask, lambda: None)
    assert not report.called
    for request in ({"request_id": app.questions.snapshot()[0]["id"], "wait": True}, {**ask, "wait": True}):
        report.reset_mock()
        asker = Thread(target=app.questions, args=(request, lambda: None))
        asker.start()
        for _ in range(100):
            if report.called:
                break
            sleep(0.02)
        assert report.call_args_list == [call("blocked")], (request, report.call_args_list)
        app.questions.answer(app.questions.snapshot()[0]["id"], ["This one"])
        asker.join(5)
        assert not asker.is_alive() and report.call_args_list == [call("blocked"), call("working")]
    # Esc during a question: interrupt() clears it, and only the end of the turn reports.
    app.blocked, app.stopping = True, True
    app.questions.clear()
    app.busy = False
    ui.Interactive.questions_changed(app)
    assert report.call_args_list[2:] in ([], [call("working")])

# While a turn runs the screen is redrawn at the rate the idle interval gave up, and that stops with the turn.
import threading
import time
app = Mock(turns_started=0, queue_lock=Lock())
gate = threading.Event()
app.send.side_effect = lambda *_: gate.wait(5) and False
app.agent.take_inbox.return_value = []
with patch.object(ui, "_herdr_status", return_value=True):
    ui.Interactive.start_turn(app, "test")
    time.sleep(0.5)
    during = app.refresh.call_count
    gate.set()
    app.worker.join(5)
assert during >= 3, during
time.sleep(0.4)
after = app.refresh.call_count
time.sleep(0.4)
assert app.refresh.call_count == after and not app.busy

# Outside a reporting terminal nothing redraws on a timer.
app = Mock(turns_started=0, queue_lock=Lock())
app.send.return_value = False
app.agent.take_inbox.return_value = []
with patch.object(ui, "_herdr_status", return_value=False):
    ui.Interactive.start_turn(app, "test")
    app.worker.join(5)
assert app.refresh.call_count == 1


# Exercise the real question controls without a terminal or model. Herdr owns F2.
import asyncio
from prompt_toolkit.application.current import set_app
from prompt_toolkit.history import InMemoryHistory
from prompt_toolkit.input import DummyInput
from prompt_toolkit.input.vt100_parser import Vt100Parser
from prompt_toolkit.output import DummyOutput
from freehand.tui import InputArea


async def check_question_keys():
    host = Mock(busy=False, queued=[])
    host.questions.snapshot.return_value = [{"id": "q", "wait": True, "questions": [
        {"title": "Which one?", "options": ["first", "second"]}]}]
    with patch.object(InputArea, "_animate", return_value=None):
        area = InputArea(host, commands={}, files=None, history=InMemoryHistory(), style=None,
                         input=DummyInput(), output=DummyOutput())
    with set_app(area.app):
        assert "F4 to answer" in "".join(text for _, text in area._question_text())
        processor = area.app.key_processor
        parser = Vt100Parser(processor.feed)

        def press(sequence):
            parser.feed(sequence)
            parser.flush()
            processor.process_keys()

        press("\x1bOQ")  # F2
        assert area.question is None
        press("\x1bOS")  # F4
        assert area.question and area.app.layout.has_focus(area.answer)
        press("\x1bOS")
        assert area.question is None and area.app.layout.has_focus(area.buffer)
        host.questions.answer.assert_not_called()
        press("\x1bOS\x1b[B\r")  # F4, Down, Enter
        host.questions.answer.assert_called_once_with("q", ["first"])
        press("\x1bOS\x1bOR")  # F4, F3 skips
        host.questions.answer.assert_called_with("q", None)


asyncio.run(check_question_keys())
