"""The operator interface: Cognee administration on a Unix socket.

dual-listener.py serves this app on its own socket and nowhere else; the TCP
port and the Caddy-facing socket never reach it, and it never reaches the
Cognee API. It runs inside the Cognee process with the server's own
authority, so no superuser account, password or session cookie is involved.
The socket's file permissions are the authentication: its directory admits
the cognee-admins group (services.cognee.admin.operators), and nobody else.

What it does is bounded by the routes below:

- read account, API key, dataset and grant metadata (never a key value or a
  password hash)
- create an active, passwordless, non-superuser account
- issue a passwordless non-superuser account's API key straight into sops
  ciphertext for configured age recipients; the key never leaves this process
- create a dataset owned by a non-superuser account
- set a non-superuser account's direct permissions on a dataset no superuser
  owns
- rename a dataset no superuser owns: a label change that keeps its id,
  owner, content and grants
- restart the server (launchd's KeepAlive starts the next one)

It cannot delete anything, set or reset passwords, change superusers, touch a
superuser's datasets, or run SQL. Each change is appended to the audit log,
without key values.
"""

from __future__ import annotations

import asyncio
import json
import os
import re
import resource
import signal
import subprocess
import tempfile
import time
from datetime import datetime, timezone
from pathlib import Path
from uuid import UUID

from fastapi import FastAPI, HTTPException
from fastapi_users import exceptions as user_errors
from pydantic import BaseModel, ConfigDict, EmailStr, Field
from sqlalchemy import func, select

from cognee.api.admin_users import cognee_errors, find_user
from cognee.infrastructure.databases.relational import get_relational_engine
from cognee.modules.data.methods.check_dataset_name import check_dataset_name
from cognee.modules.data.methods.create_authorized_dataset import create_authorized_dataset
from cognee.modules.data.models import Data, Dataset
from cognee.modules.users.api_key.create_api_key import create_api_key
from cognee.modules.users.api_key.delete_api_key import delete_api_key
from cognee.modules.users.api_key.exceptions import ApiKeyCreationError
from cognee.modules.users.methods.create_user import NO_PASSWORD_SENTINEL, create_user
from cognee.modules.users.models import ACL, Permission, User
from cognee.modules.users.models.UserApiKey import UserApiKey
from cognee.modules.users.permissions.methods import give_permission_on_dataset
from cognee.modules.users.permissions.methods.revoke_permission_on_dataset import (
    revoke_permission_on_dataset,
)
from cognee.modules.users.permissions.permission_types import PERMISSION_TYPES

SECRET_NAME = re.compile(r"^[a-z0-9][a-z0-9_-]{0,127}$")
SOPS_TIMEOUT_SECONDS = 30
RESTART_DELAY_SECONDS = 0.5
STATUS_STARTED = time.monotonic()
CAPACITY_MAX_BYTES = 65536
CAPACITY_COMPONENTS = ("sqlite", "ladybug", "lancedb", "wal", "ingest", "model_cache", "logs", "other")
CAPACITY_VERSIONS = ("cognee", "sqlite", "ladybug", "kuzu", "lancedb", "pylance", "fastembed")

app = FastAPI(
    title="Cognee operator interface", docs_url=None, redoc_url=None, openapi_url=None
)


class Body(BaseModel):
    model_config = ConfigDict(extra="forbid")


class NewAccount(Body):
    email: EmailStr


class NewKey(Body):
    name: str = Field(min_length=1, max_length=80)
    secret_name: str
    recipients: list[str] = Field(min_length=1)


class NewDataset(Body):
    name: str = Field(min_length=1, max_length=200)
    owner_id: UUID


class Permissions(Body):
    permissions: list[str]


class Rename(Body):
    from_name: str
    to_name: str = Field(min_length=1, max_length=200)


def capacity_status(sampled_at: int) -> dict:
    path = os.environ.get("COGNEE_ADMIN_CAPACITY_SNAPSHOT")
    if not path:
        return {"state": "unconfigured"}
    try:
        with Path(path).open("rb") as handle:
            raw = handle.read(CAPACITY_MAX_BYTES + 1)
        if len(raw) > CAPACITY_MAX_BYTES:
            return {"state": "unavailable"}
        source = json.loads(raw)
    except (OSError, ValueError, RecursionError):
        return {"state": "unavailable"}
    if not isinstance(source, dict):
        return {"state": "unavailable"}
    stamp = source.get("sampled")
    if type(stamp) is not int or not 0 < stamp <= sampled_at:
        return {"state": "unavailable"}
    sample = {}
    for key in ("store_bytes", "postgres_bytes", "components_schema", "data", "datasets"):
        value = source.get(key)
        if type(value) is int and value >= 0:
            sample[key] = value
    components = source.get("components")
    if isinstance(components, dict):
        sample["components"] = {
            key: components[key] for key in CAPACITY_COMPONENTS
            if type(components.get(key)) is int and components[key] >= 0
        }
    versions = source.get("versions")
    if isinstance(versions, dict):
        sample["versions"] = {
            key: versions[key] for key in CAPACITY_VERSIONS
            if isinstance(versions.get(key), str)
            and re.fullmatch(r"[0-9][0-9A-Za-z.+!_-]{0,63}", versions[key])
        }
    operations = source.get("ops_hour")
    if isinstance(operations, dict):
        sample["ops_hour"] = {}
        for op in ("recall", "remember", "improve"):
            row = operations.get(op)
            if not isinstance(row, dict):
                continue
            counts: dict[str, int | float | None] = {
                key: row[key] for key in ("calls", "failed")
                if type(row.get(key)) is int and row[key] >= 0
            }
            mean = row.get("mean_s")
            if "mean_s" in row and (
                mean is None or (type(mean) in (int, float) and 0 <= mean < float("inf"))
            ):
                counts["mean_s"] = mean
            if counts:
                sample["ops_hour"][op] = counts
    if not (
        any(key in sample for key in ("store_bytes", "data", "datasets"))
        or sample.get("components")
        or any(
            any(value is not None for value in row.values())
            for row in sample.get("ops_hour", {}).values()
        )
    ):
        return {"state": "unavailable"}
    return {"state": "available", "sampled_at": stamp, "age_seconds": sampled_at - stamp, "sample": sample}


@app.get("/service/status")
def service_status() -> dict:
    sampled_at = int(time.time())
    usage = resource.getrusage(resource.RUSAGE_SELF)
    return {
        "schema_version": 1,
        "sampled_at": sampled_at,
        "process": {
            "pid": os.getpid(),
            "operator_uptime_seconds": round(time.monotonic() - STATUS_STARTED, 3),
            "user_cpu_seconds": usage.ru_utime,
            "system_cpu_seconds": usage.ru_stime,
            # This operator service is packaged for Darwin, where ru_maxrss is bytes.
            "peak_rss_bytes": usage.ru_maxrss,
        },
        "capacity": capacity_status(sampled_at),
    }


def refuse(status: int, detail: str) -> HTTPException:
    return HTTPException(status_code=status, detail=detail)


def is_passwordless(user) -> bool:
    return user.hashed_password == NO_PASSWORD_SENTINEL


def recipients() -> dict[str, str]:
    """The age recipients keys may be encrypted to, by name."""
    configured = json.loads(os.environ.get("COGNEE_ADMIN_RECIPIENTS") or "{}")
    return {str(name): str(key) for name, key in configured.items()}


def audit(operation: str, **details) -> None:
    """Append one change to the audit log. Key values are never passed here."""
    path = os.environ.get("COGNEE_ADMIN_AUDIT_LOG")
    if not path:
        return
    record = {"at": datetime.now(timezone.utc).isoformat(), "operation": operation}
    record.update({name: str(value) if isinstance(value, UUID) else value for name, value in details.items()})
    line = json.dumps(record, sort_keys=True) + "\n"
    fd = os.open(path, os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o640)
    try:
        os.write(fd, line.encode())
    finally:
        os.close(fd)


def account_row(user) -> dict:
    return {
        "id": str(user.id),
        "email": user.email,
        "is_superuser": bool(user.is_superuser),
        "is_active": bool(user.is_active),
        "has_password": not is_passwordless(user),
        "is_agent": user.parent_user_id is not None,
        "tenant_id": str(user.tenant_id) if user.tenant_id else None,
        "created_at": user.created_at.isoformat() if user.created_at else None,
    }


async def load_user(session, user_id: UUID):
    user = (await session.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
    if user is None:
        raise refuse(404, "Account not found.")
    return user


async def grants_by_dataset(session, dataset_ids=None) -> dict[UUID, dict[UUID, set[str]]]:
    query = select(ACL.dataset_id, ACL.principal_id, Permission.name).join(
        Permission, Permission.id == ACL.permission_id
    )
    if dataset_ids is not None:
        query = query.where(ACL.dataset_id.in_(dataset_ids))
    grants: dict[UUID, dict[UUID, set[str]]] = {}
    for dataset_id, principal_id, permission in await session.execute(query):
        grants.setdefault(dataset_id, {}).setdefault(principal_id, set()).add(permission)
    return grants


def ordered(permissions) -> list[str]:
    return [name for name in PERMISSION_TYPES if name in permissions]


# --- reading --------------------------------------------------------------------


@app.get("/accounts")
async def list_accounts():
    async with get_relational_engine().get_async_session() as session:
        users = (await session.execute(select(User).order_by(func.lower(User.email)))).scalars()
        return [account_row(user) for user in users]


@app.get("/accounts/{account_id}")
async def get_account(account_id: UUID):
    async with get_relational_engine().get_async_session() as session:
        user = await load_user(session, account_id)
        # Named columns only: the stored key or its hash is never selected.
        keys = (
            await session.execute(
                select(UserApiKey.id, UserApiKey.name, UserApiKey.label, UserApiKey.created_at,
                       UserApiKey.last_used_at)
                .where(UserApiKey.user_id == account_id)
                .order_by(UserApiKey.created_at, UserApiKey.id)
            )
        ).all()
        datasets = (await session.execute(select(Dataset).order_by(func.lower(Dataset.name)))).scalars().all()
        grants = await grants_by_dataset(session)
    return {
        **account_row(user),
        "api_keys": [
            {"id": str(k.id), "name": k.name, "label": k.label,
             "created_at": k.created_at.isoformat() if k.created_at else None,
             "last_used_at": k.last_used_at.isoformat() if k.last_used_at else None}
            for k in keys
        ],  # fmt: skip
        "owns": [{"id": str(d.id), "name": d.name} for d in datasets if d.owner_id == account_id],
        "access": [
            {"dataset_id": str(d.id), "name": d.name, "permissions": ordered(grants[d.id][account_id])}
            for d in datasets
            if d.owner_id != account_id and account_id in grants.get(d.id, {})
        ],
    }


@app.get("/datasets")
async def list_datasets():
    async with get_relational_engine().get_async_session() as session:
        datasets = (await session.execute(select(Dataset).order_by(func.lower(Dataset.name)))).scalars().all()
        users = {u.id: u for u in (await session.execute(select(User))).scalars()}
        sizes = dict(
            (await session.execute(select(Data.dataset_id, func.count()).group_by(Data.dataset_id))).all()
        )
        grants = await grants_by_dataset(session)
    rows = []
    for d in datasets:
        owner = users.get(d.owner_id)
        rows.append({
            "id": str(d.id),
            "name": d.name,
            "owner_id": str(d.owner_id) if d.owner_id else None,
            "owner_email": owner.email if owner else None,
            "owner_is_superuser": bool(owner and owner.is_superuser),
            "tenant_id": str(d.tenant_id) if d.tenant_id else None,
            "items": sizes.get(d.id, 0),
            "grants": [
                {"account_id": str(pid), "email": users[pid].email if pid in users else None,
                 "permissions": ordered(perms)}
                for pid, perms in sorted(grants.get(d.id, {}).items(), key=lambda item: str(item[0]))
                if pid != d.owner_id
            ],
        })  # fmt: skip
    return rows


# --- accounts and keys ----------------------------------------------------------


@app.post("/accounts", status_code=201)
async def create_account(payload: NewAccount):
    email = str(payload.email).lower()
    async with get_relational_engine().get_async_session() as session:
        clash = (
            await session.execute(select(User.id).where(func.lower(User.email) == email))
        ).first()
    if clash is not None:
        raise refuse(409, f"An account with this email already exists: {clash[0]}.")
    try:
        created = await create_user(email, None, is_superuser=False, is_active=True, is_verified=True)
    except user_errors.UserAlreadyExists:
        raise refuse(409, "An account with this email already exists.") from None
    audit("create_account", account_id=created.id, email=email)
    return account_row(created)


def encrypt(secret_name: str, value: str, keys: list[str]) -> str:
    """sops ciphertext of one YAML entry; the value goes in on stdin only."""
    sops = os.environ.get("COGNEE_ADMIN_SOPS")
    if not sops:
        raise RuntimeError("no sops is configured")
    document = f"{secret_name}: {json.dumps(value)}\n"
    # An empty directory, so no .sops.yaml above it can add or swap recipients.
    with tempfile.TemporaryDirectory(prefix="cognee-admin-") as scratch:
        result = subprocess.run(
            [sops, "encrypt", "--age", ",".join(keys),
             "--input-type", "yaml", "--output-type", "yaml", "/dev/stdin"],
            input=document.encode(), capture_output=True, cwd=scratch, timeout=SOPS_TIMEOUT_SECONDS,
            env={"PATH": "/usr/bin:/bin", "HOME": scratch}, check=False,
        )  # fmt: skip
    if result.returncode != 0:
        raise RuntimeError(f"sops exited {result.returncode}")
    ciphertext = result.stdout.decode()
    if value in ciphertext or ciphertext.count("recipient:") != len(keys):
        raise RuntimeError("sops output failed verification")
    return ciphertext


@app.post("/accounts/{account_id}/keys", status_code=201)
async def issue_key(account_id: UUID, payload: NewKey):
    if not SECRET_NAME.fullmatch(payload.secret_name):
        raise refuse(400, "secret_name must be lowercase letters, digits, - and _.")
    known = recipients()
    unknown = sorted(set(payload.recipients) - set(known))
    if unknown:
        raise refuse(400, f"Unknown recipients: {', '.join(unknown)}. Configured: {', '.join(sorted(known))}.")
    names = list(dict.fromkeys(payload.recipients))
    target = await find_user(account_id)
    if target.is_superuser or not is_passwordless(target):
        raise refuse(403, "Keys are issued only for passwordless, non-superuser accounts.")
    try:
        created = await create_api_key(target, name=payload.name.strip())
    except ApiKeyCreationError as error:
        raise refuse(409, error.message) from None
    try:
        ciphertext = await asyncio.to_thread(
            encrypt, payload.secret_name, created.api_key, [known[n] for n in names]
        )
    except Exception as error:
        # A key nobody can decrypt must not stay valid.
        await delete_api_key(target, created.id)
        audit("issue_key_failed", account_id=account_id, key_id=created.id, reason=str(error))
        raise refuse(500, f"Encryption failed ({error}); the new key was revoked.") from None
    audit("issue_key", account_id=account_id, key_id=created.id, key_name=created.name,
          secret_name=payload.secret_name, recipients=names)  # fmt: skip
    return {"key_id": str(created.id), "name": created.name, "secret_name": payload.secret_name,
            "recipients": names, "ciphertext": ciphertext}  # fmt: skip


# --- datasets -------------------------------------------------------------------


def valid_name(name: str) -> str:
    name = name.strip()
    try:
        check_dataset_name(name)
    except ValueError as error:
        raise refuse(400, str(error)) from None
    if not name:
        raise refuse(400, "A dataset needs a name.")
    return name


@app.post("/datasets", status_code=201)
async def create_owned_dataset(payload: NewDataset):
    name = valid_name(payload.name)
    owner = await find_user(payload.owner_id)
    if owner.is_superuser:
        raise refuse(403, "Datasets are created here only for non-superuser accounts.")
    async with get_relational_engine().get_async_session() as session:
        existing = (
            await session.execute(
                select(Dataset.id).where(
                    Dataset.name == name, Dataset.owner_id == owner.id, Dataset.tenant_id == owner.tenant_id
                )
            )
        ).first()
    if existing is not None:
        raise refuse(409, f"{owner.email} already has a dataset named {name}: {existing[0]}.")
    with cognee_errors():
        dataset = await create_authorized_dataset(name, owner)
    audit("create_dataset", dataset_id=dataset.id, name=name, owner_id=owner.id)
    return {"id": str(dataset.id), "name": dataset.name, "owner_id": str(owner.id)}


@app.put("/accounts/{account_id}/datasets/{dataset_id}/permissions")
async def set_permissions(account_id: UUID, dataset_id: UUID, payload: Permissions):
    wanted = set(payload.permissions)
    unknown = sorted(wanted - set(PERMISSION_TYPES))
    if unknown:
        raise refuse(400, f"Unknown permissions: {', '.join(unknown)}.")
    target = await find_user(account_id)
    if target.is_superuser:
        raise refuse(403, "Superusers' access is not changed here.")
    async with get_relational_engine().get_async_session() as session:
        dataset = (await session.execute(select(Dataset).where(Dataset.id == dataset_id))).scalar_one_or_none()
        if dataset is None:
            raise refuse(404, "Dataset not found.")
        owner = (await session.execute(select(User).where(User.id == dataset.owner_id))).scalar_one_or_none()
    if owner is None or owner.is_superuser:
        raise refuse(403, "Datasets a superuser owns, or that have no owner, are not shared here.")
    if dataset.owner_id == account_id:
        raise refuse(409, "The owner's access to their own dataset is not changed here.")
    if wanted and dataset.tenant_id != target.tenant_id:
        raise refuse(409, "This dataset is outside the account's current tenant.")
    with cognee_errors():
        for permission in PERMISSION_TYPES:
            if permission in wanted:
                await give_permission_on_dataset(target, dataset_id, permission)
            else:
                await revoke_permission_on_dataset(target, dataset_id, permission)
    async with get_relational_engine().get_async_session() as session:
        held = (await grants_by_dataset(session, [dataset_id])).get(dataset_id, {}).get(account_id, set())
    audit("set_permissions", account_id=account_id, dataset_id=dataset_id, permissions=ordered(held))
    return {"account_id": str(account_id), "dataset_id": str(dataset_id), "permissions": ordered(held)}


async def snapshot(session, dataset_id: UUID):
    """Everything a rename must leave as it was."""
    dataset = (await session.execute(select(Dataset).where(Dataset.id == dataset_id))).scalar_one()
    data = sorted(str(i) for i in (await session.execute(select(Data.id).where(Data.dataset_id == dataset_id))).scalars())
    acl = sorted(
        (str(p), str(m))
        for p, m in (await session.execute(select(ACL.principal_id, ACL.permission_id).where(ACL.dataset_id == dataset_id))).all()
    )  # fmt: skip
    return (str(dataset.id), str(dataset.owner_id), str(dataset.tenant_id), dataset.created_at, data, acl)


@app.post("/datasets/{dataset_id}/rename")
async def rename_dataset(dataset_id: UUID, payload: Rename):
    to_name = valid_name(payload.to_name)
    async with get_relational_engine().get_async_session() as session:
        dataset = (await session.execute(select(Dataset).where(Dataset.id == dataset_id))).scalar_one_or_none()
        if dataset is None:
            raise refuse(404, "Dataset not found.")
        owner = (await session.execute(select(User).where(User.id == dataset.owner_id))).scalar_one_or_none()
        if owner is None or owner.is_superuser:
            raise refuse(403, "Datasets a superuser owns, or that have no owner, are not renamed here.")
        if dataset.name != payload.from_name:
            raise refuse(409, f"The dataset is named {dataset.name!r}, not {payload.from_name!r}.")
        if to_name == dataset.name:
            raise refuse(409, "The dataset already has that name.")
        # Lookups by name search the owner's datasets, so a name stays unique there.
        clash = (
            await session.execute(
                select(Dataset.id).where(
                    Dataset.owner_id == dataset.owner_id, Dataset.tenant_id == dataset.tenant_id,
                    Dataset.name == to_name, Dataset.id != dataset_id,
                )
            )
        ).first()  # fmt: skip
        if clash is not None:
            raise refuse(409, f"The owner already has a dataset named {to_name}: {clash[0]}.")
        before = await snapshot(session, dataset_id)
        dataset.name = to_name
        await session.flush()
        after = await snapshot(session, dataset_id)
        if after != before:
            await session.rollback()
            raise refuse(500, "The rename changed more than the name; it was rolled back.")
        await session.commit()
    audit("rename_dataset", dataset_id=dataset_id, from_name=payload.from_name, to_name=to_name)
    return {"id": str(dataset_id), "name": to_name, "owner_id": before[1], "items": len(before[4]),
            "grants": len(before[5])}  # fmt: skip


# --- the service ----------------------------------------------------------------


def stop_server() -> None:
    # Uvicorn drains on SIGTERM, as it does when launchd stops the job.
    os.kill(os.getpid(), signal.SIGTERM)


@app.post("/service/restart", status_code=202)
async def restart():
    """Stop gracefully after answering; launchd's KeepAlive starts the next server."""
    audit("restart", pid=os.getpid())
    asyncio.get_running_loop().call_later(RESTART_DELAY_SECONDS, lambda: stop_server())
    return {"pid": os.getpid(), "status": "restarting"}
