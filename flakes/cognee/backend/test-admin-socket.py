"""The operator interface, against the packaged Cognee app with scratch paths.

Needs COGNEE_ADMIN_SOPS (a sops binary), TEST_AGE_KEY_FILE (an age identity)
and TEST_AGE_RECIPIENT (its public key): issued keys are decrypted with them to
prove the ciphertext holds a key that works.
"""

import asyncio
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any
from uuid import UUID, uuid4

from fastapi.testclient import TestClient
from sqlalchemy import select

try:
    import cognee.api.admin_socket as admin_socket
except ModuleNotFoundError:  # a package built before the module existed
    spec = importlib.util.spec_from_file_location(
        "cognee.api.admin_socket", Path(__file__).with_name("admin_socket.py")
    )
    admin_socket = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = admin_socket
    spec.loader.exec_module(admin_socket)

from cognee.api.client import app as cognee_app
from cognee.infrastructure.databases.relational import get_relational_engine
from cognee.infrastructure.databases.relational.create_db_and_tables import create_db_and_tables
from cognee.modules.data.methods.create_authorized_dataset import create_authorized_dataset
from cognee.modules.data.models import Data, Dataset
from cognee.modules.users.methods.create_user import create_user
from cognee.modules.users.models import ACL, Permission
from cognee.modules.users.models.UserApiKey import UserApiKey

PASSWORD = "fixture-only-inventory-password!"
SECRETS = ("hashed_password", "hashedPassword", "$argon2", "$2b$", "pbkdf2_sha256")
ids = {}


async def seed():
    await create_db_and_tables()
    admin = await create_user("operator@example.org", PASSWORD, is_superuser=True)
    human = await create_user("human@example.org", PASSWORD)
    service = await create_user("service@mini.home.lan", None)
    reader = await create_user("reader@mini.home.lan", None)
    private = await create_authorized_dataset("private", admin)
    shared = await create_authorized_dataset("shared", service)
    async with get_relational_engine().get_async_session() as session:
        session.add(Data(id=uuid4(), name="item", dataset_id=shared.id, owner_id=service.id,
                         raw_data_location="/dev/null", extension="txt", mime_type="text/plain"))  # fmt: skip
        await session.commit()
    ids.update(admin=str(admin.id), human=str(human.id), service=str(service.id),
               reader=str(reader.id), private=str(private.id), shared=str(shared.id))  # fmt: skip


async def scalars(query):
    async with get_relational_engine().get_async_session() as session:
        return (await session.execute(query)).scalars().all()


def held(account_id, dataset_id):
    query = (
        select(Permission.name)
        .join(ACL, ACL.permission_id == Permission.id)
        .where(ACL.principal_id == UUID(account_id), ACL.dataset_id == UUID(dataset_id))
    )
    return sorted(asyncio.run(scalars(query)))


def keys_of(account_id):
    return len(asyncio.run(scalars(select(UserApiKey.id).where(UserApiKey.user_id == UUID(account_id)))))


def check(response, status=200) -> Any:
    assert response.status_code == status, (response.request.method, response.request.url, response.status_code, response.text)
    assert not any(secret in response.text for secret in SECRETS), response.text
    return response.json() if response.content else None


def decrypt(ciphertext, secret_name):
    with tempfile.NamedTemporaryFile("w", suffix=".yaml", delete=False) as handle:
        handle.write(ciphertext)
    try:
        result = subprocess.run(
            [os.environ["COGNEE_ADMIN_SOPS"], "decrypt", "--extract", f'["{secret_name}"]', handle.name],
            capture_output=True, check=True, env={**os.environ, "SOPS_AGE_KEY_FILE": os.environ["TEST_AGE_KEY_FILE"]},
        )  # fmt: skip
    finally:
        os.unlink(handle.name)
    return result.stdout.decode()


def main():
    asyncio.run(seed())
    audit_log = Path(tempfile.mkdtemp()) / "admin-audit.log"
    os.environ["COGNEE_ADMIN_AUDIT_LOG"] = str(audit_log)
    os.environ["COGNEE_ADMIN_RECIPIENTS"] = json.dumps({"test": os.environ["TEST_AGE_RECIPIENT"]})
    client = TestClient(admin_socket.app)
    api = TestClient(cognee_app)
    try:
        # --- reading ---
        with tempfile.TemporaryDirectory() as fixture:
            sample = Path(fixture) / "latest.json"
            sample.write_text(json.dumps({
                "sampled": 100, "store_bytes": 512, "postgres_bytes": 1234,
                "components": {"sqlite": 512, PASSWORD: 99},
                "ops_hour": {"recall": {"calls": 4, "failed": 0, "mean_s": 0.5, "payload": PASSWORD}},
                "secret": PASSWORD,
            }))
            os.environ["COGNEE_ADMIN_CAPACITY_SNAPSHOT"] = str(sample)
            status = check(client.get("/service/status"))
            assert status["process"]["pid"] == os.getpid()
            assert status["process"]["peak_rss_bytes"] > 0
            assert status["capacity"]["sample"]["store_bytes"] == 512
            assert status["capacity"]["sampled_at"] == 100
            assert status["capacity"]["sample"]["postgres_bytes"] == 1234
            assert status["capacity"]["age_seconds"] > 0
            assert status["capacity"]["sample"]["ops_hour"] == {"recall": {"calls": 4, "failed": 0, "mean_s": 0.5}}
            assert PASSWORD not in json.dumps(status)
            check(api.get("/service/status"), 404)
            check(client.post("/service/status"), 405)
            for invalid in (
                {"sampled": 100},
                {"sampled": 100, "store_bytes": True, "components": {"sqlite": -1},
                 "versions": {"cognee": "1.6.11"}, "ops_hour": {"recall": {"payload": PASSWORD}}},
            ):
                sample.write_text(json.dumps(invalid))
                assert check(client.get("/service/status"))["capacity"]["state"] == "unavailable"
            sample.write_text(json.dumps({"sampled": 100, "datasets": 0, "ops_hour": {}}))
            assert check(client.get("/service/status"))["capacity"]["state"] == "available"
            sample.write_text("broken json")
            assert check(client.get("/service/status"))["capacity"]["state"] == "unavailable"
            sample.unlink()
            assert check(client.get("/service/status"))["capacity"]["state"] == "unavailable"
            del os.environ["COGNEE_ADMIN_CAPACITY_SNAPSHOT"]
            assert check(client.get("/service/status"))["capacity"]["state"] == "unconfigured"
        accounts = check(client.get("/accounts"))
        assert {a["email"] for a in accounts} >= {"operator@example.org", "service@mini.home.lan"}
        service = check(client.get(f"/accounts/{ids['service']}"))
        assert service["has_password"] is False and service["owns"] == [{"id": ids["shared"], "name": "shared"}]
        assert service["api_keys"] == []
        datasets = {d["name"]: d for d in check(client.get("/datasets"))}
        assert datasets["shared"]["items"] == 1 and datasets["private"]["owner_is_superuser"] is True

        # --- the surface: no deletes, no Cognee API, and the API has none of this ---
        check(client.delete(f"/accounts/{ids['service']}"), 405)
        check(client.delete(f"/datasets/{ids['shared']}"), 404)
        check(client.put(f"/accounts/{ids['human']}/password", json={"password": PASSWORD}), 404)
        check(client.get("/api/v1/datasets"), 404)
        check(client.get("/docs"), 404)
        check(client.get("/openapi.json"), 404)
        check(api.get("/accounts"), 404)
        check(api.post("/datasets/" + ids["shared"] + "/rename", json={}), 404)

        # --- accounts ---
        created = check(client.post("/accounts", json={"email": "New.Service@mini.home.lan"}), 201)
        assert created["email"] == "new.service@mini.home.lan"
        assert (created["is_superuser"], created["has_password"], created["is_active"]) == (False, False, True)
        check(client.post("/accounts", json={"email": "new.service@MINI.home.lan"}), 409)
        check(client.post("/accounts", json={"email": "x@y.local"}), 422)
        check(client.post("/accounts", json={"email": "admin2@mini.home.lan", "is_superuser": True}), 422)
        check(client.post("/accounts", json={"email": "pw@mini.home.lan", "password": PASSWORD}), 422)

        # --- keys ---
        body = {"name": "sops test", "secret_name": "cognee-test-api-key", "recipients": ["test"]}
        issued = check(client.post(f"/accounts/{ids['service']}/keys", json=body), 201)
        assert issued["ciphertext"].count("recipient:") == 1 and "ENC[" in issued["ciphertext"]
        key = decrypt(issued["ciphertext"], "cognee-test-api-key")
        assert len(key) >= 32 and key not in json.dumps(issued)
        me = api.get("/api/v1/users/me", headers={"X-Api-Key": key})
        assert me.status_code == 200 and me.json()["email"] == "service@mini.home.lan", me.text
        check(client.post(f"/accounts/{ids['admin']}/keys", json=body), 403)
        check(client.post(f"/accounts/{ids['human']}/keys", json=body), 403)
        check(client.post(f"/accounts/{ids['service']}/keys", json={**body, "recipients": ["elsewhere"]}), 400)
        check(client.post(f"/accounts/{ids['service']}/keys", json={**body, "secret_name": "../x"}), 400)
        check(client.post(f"/accounts/{uuid4()}/keys", json=body), 404)
        before = keys_of(ids["service"])
        sops = os.environ["COGNEE_ADMIN_SOPS"]
        os.environ["COGNEE_ADMIN_SOPS"] = "/nonexistent/sops"
        try:
            check(client.post(f"/accounts/{ids['service']}/keys", json=body), 500)
        finally:
            os.environ["COGNEE_ADMIN_SOPS"] = sops
        assert keys_of(ids["service"]) == before, "a key that failed to encrypt must be revoked"

        # --- datasets ---
        made = check(client.post("/datasets", json={"name": "fresh", "owner_id": ids["reader"]}), 201)
        assert held(ids["reader"], made["id"]) == ["delete", "read", "share", "write"]
        check(client.post("/datasets", json={"name": "fresh", "owner_id": ids["reader"]}), 409)
        check(client.post("/datasets", json={"name": "two words", "owner_id": ids["reader"]}), 400)
        check(client.post("/datasets", json={"name": "mine", "owner_id": ids["admin"]}), 403)

        # --- permissions ---
        grant = f"/accounts/{ids['reader']}/datasets/{ids['shared']}/permissions"
        assert check(client.put(grant, json={"permissions": ["read", "write"]}))["permissions"] == ["read", "write"]
        assert held(ids["reader"], ids["shared"]) == ["read", "write"]
        assert check(client.put(grant, json={"permissions": ["read", "write", "delete", "share"]}))["permissions"] == [
            "read", "write", "delete", "share"]  # fmt: skip
        assert check(client.put(grant, json={"permissions": []}))["permissions"] == []
        check(client.put(grant, json={"permissions": ["own"]}), 400)
        check(client.put(f"/accounts/{ids['reader']}/datasets/{ids['private']}/permissions",
                         json={"permissions": ["read"]}), 403)  # fmt: skip
        check(client.put(f"/accounts/{ids['admin']}/datasets/{ids['shared']}/permissions",
                         json={"permissions": ["read"]}), 403)  # fmt: skip
        check(client.put(f"/accounts/{ids['service']}/datasets/{ids['shared']}/permissions",
                         json={"permissions": ["read"]}), 409)  # fmt: skip
        check(client.put(grant.replace(ids["shared"], str(uuid4())), json={"permissions": ["read"]}), 404)
        check(client.put(grant, json={"permissions": ["read"]}))

        # --- rename: a label change ---
        rename = f"/datasets/{ids['shared']}/rename"
        check(client.post(rename, json={"from_name": "wrong", "to_name": "renamed"}), 409)
        check(client.post(rename, json={"from_name": "shared", "to_name": "has space"}), 400)
        check(client.post(f"/datasets/{ids['private']}/rename", json={"from_name": "private", "to_name": "p2"}), 403)
        check(client.post("/datasets", json={"name": "taken", "owner_id": ids["service"]}), 201)
        check(client.post(rename, json={"from_name": "shared", "to_name": "taken"}), 409)
        renamed = check(client.post(rename, json={"from_name": "shared", "to_name": "renamed"}))
        assert renamed == {"id": ids["shared"], "name": "renamed", "owner_id": ids["service"], "items": 1, "grants": 5}
        after = {d["id"]: d for d in check(client.get("/datasets"))}[ids["shared"]]
        assert after["name"] == "renamed" and after["items"] == 1
        assert held(ids["reader"], ids["shared"]) == ["read"]
        assert held(ids["service"], ids["shared"]) == ["delete", "read", "share", "write"]
        # The old name is free again, for a dataset with an id of its own.
        again = check(client.post("/datasets", json={"name": "shared", "owner_id": ids["service"]}), 201)
        assert again["id"] != ids["shared"]

        # --- restart, without stopping this process ---
        stopped = []
        admin_socket.stop_server = lambda: stopped.append(True)
        admin_socket.RESTART_DELAY_SECONDS = 0
        with TestClient(admin_socket.app) as live:
            check(live.post("/service/restart"), 202)
            for _ in range(100):
                if stopped:
                    break
                time.sleep(0.01)
        assert stopped == [True]

        # --- the audit log: every change, no key ---
        log = audit_log.read_text()
        assert key not in log
        operations = [json.loads(line)["operation"] for line in log.splitlines()]
        for operation in ("create_account", "issue_key", "issue_key_failed", "create_dataset",
                          "set_permissions", "rename_dataset", "restart"):  # fmt: skip
            assert operation in operations, operation
    finally:
        client.close()
        api.close()
    print("PASS: the operator interface does its bounded operations and refuses the rest")


if __name__ == "__main__":
    main()
