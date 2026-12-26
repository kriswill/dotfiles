"""Offline package check: the actual picker, session files and context meter, in a scratch home."""
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Event
from unittest.mock import patch

from freehand import session, ui
from freehand.runtime import auth, providers

BASE = "https://openrouter.ai/api/v1"
MODEL = "vendor/new-model"
OTHER = "~vendor/alias"
CATALOG = {"data": [
    {"id": MODEL, "name": "New model", "context_length": 400000},
    {"id": OTHER, "top_provider": {"context_length": 128000}},
    {"id": "vendor/unknown"},
    {"context_length": 123},
]}


def read(d):
    return json.loads((d / "config.json").read_text())


with TemporaryDirectory() as tmp, patch.dict(os.environ, FREEHAND_HOME=tmp), \
        patch.object(auth, "get_json", return_value=CATALOG) as fetch, \
        patch.object(providers, "api_key", return_value="test"):
    home = Path(tmp)
    options = {"provider": providers.CHAT, "api_base": BASE, "model": MODEL, "auth": "api_key"}
    cache = {"models": {"earlier": {"context_window": 8192}}, "fetched": 123, "catalog_synced": 456}
    (home / "models.json").write_text(json.dumps(cache))
    d = session.create(home, interactive=True, overrides=options, project=False)
    assert read(d)["context_window"] is None
    app = ui.Interactive(d, home)
    app.agent.meta["last_context_tokens"] = 100000
    ready = Event()
    with patch.object(app, "refresh", side_effect=ready.set):
        app.warm_picker(startup=True)
        assert ready.wait(5), "background discovery did not update the current session"
    fetch.assert_called_once_with(BASE + "/models", "test", timeout=5)
    assert app.context_level() == 0.25 and read(d)["context_window"] == 400000
    assert app.models() == [MODEL, OTHER, "vendor/unknown"]
    assert session.context_window("vendor/unknown") is None
    assert session.context_window("earlier") == 8192
    assert session.models_cache()["fetched"] == 123 and session.models_cache()["catalog_synced"] == 456
    assert session.new_config(home, interactive=False, overrides=options)["context_window"] == 400000
    app.handle("/model " + OTHER)
    assert read(d)["context_window"] == 128000
    assert fetch.call_count == 1

    # Older sessions can have a null window even when the cache is now populated.
    with patch.object(ui, "WARM", False):
        for old, expected in [(None, 400000), (16000, 16000)]:
            saved = session.create(home, interactive=True, overrides={**options, "context_window": old}, project=False)
            app.open(saved)
            app.warm_picker()
            assert app.agent.cfg["context_window"] == read(saved)["context_window"] == expected
    assert fetch.call_count == 1
    assert session.model_changes(app.agent.cfg, OTHER)["context_window"] == 16000

    # Simulate discovery completing after a model change. Never write the old model's limit.
    switching = session.create(home, interactive=True, overrides=options, project=False)
    app.open(switching)
    with patch.object(ui, "warm_models") as warm:
        app.warm_picker()
        app.set_session_config("model", OTHER)
        app.set_session_config("context_window", None)
        warm.call_args.kwargs["on_ready"]()
        assert read(switching)["context_window"] == 128000

    # A saved picker list has names only, so the limits are still fetched. The picker keeps the saved names.
    with patch.object(ui.connections, "saved_models", return_value=[OTHER]), patch.object(ui, "warm_models") as warm:
        app.set_session_config("context_window", None)
        app.warm_picker()
        warm.assert_called_once()
        assert read(switching)["context_window"] == 128000 and ui.offered_models(options) == [OTHER]

    # 0.2.0 syncs a catalog that has the smallest window any reseller gives a model. A window from it is replaced
    # when OpenRouter answers, a later sync doesn't bring it back, and other models still take the catalog's.
    small = {"openrouter": {"id": "openrouter", "models": {
        m: {"id": m, "name": "From the catalog", "limit": {"context": 32000, "output": 8000}}
        for m in (MODEL, OTHER, "vendor/later")}}}
    with patch.object(auth, "get_json", return_value=small):
        assert session.sync_catalog()
    cached = session.models_cache()["models"]
    assert cached[MODEL]["context_window"] == 400000 and cached[MODEL]["display_name"] == "From the catalog"
    assert session.context_window(OTHER) == 128000 and session.context_window("vendor/later") == 32000
    guessed = session.create(home, interactive=True, overrides={**options, "model": "vendor/later"}, project=False)
    app.open(guessed)
    assert app.agent.cfg["context_window"] == 32000
    fetch.return_value = {"data": [*CATALOG["data"], {"id": "vendor/later", "context_length": 1000000}]}
    with patch.object(ui, "_models_seen", {}), patch.object(app, "refresh", side_effect=ready.set):
        ready.clear()
        app.warm_picker()
        assert ready.wait(5), "OpenRouter's limit did not replace the catalog's"
    assert app.agent.cfg["context_window"] == read(guessed)["context_window"] == 1000000

    # Same catalog for an explicit gateway; a different host should not update the cache.
    fetch.return_value = {"data": [{"id": MODEL, "context_length": 600000}]}
    assert ui.list_models({"gateway": {"api_base": BASE}}) == [MODEL]
    assert session.context_window(MODEL) == 600000
    fetch.return_value = {"data": [{"id": MODEL, "context_length": 999}]}
    assert ui.list_models({**options, "api_base": "https://openrouter.ai.example/v1"}) == [MODEL]
    assert session.context_window(MODEL) == 600000
