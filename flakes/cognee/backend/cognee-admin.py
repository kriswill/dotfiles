"""cognee-admin: the command line for Cognee's operator socket.

Talks to cognee.api.admin_socket over its Unix socket, which only the
cognee-admins group can open (services.cognee.admin.operators). Prints JSON.
An issued API key arrives only as sops ciphertext, which --out writes to a
new file; the key itself is never printed.
"""

import argparse
import http.client
import json
import os
import socket
import sys
from typing import Any
from uuid import UUID

SOCKET = os.environ.get("COGNEE_ADMIN_SOCKET", "/var/lib/cognee-admin/admin.sock")
PERMISSIONS = ("read", "write", "delete", "share")


class UnixConnection(http.client.HTTPConnection):
    def __init__(self, path):
        super().__init__("localhost", timeout=120)
        self.path = path

    def connect(self):
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.settimeout(self.timeout)
        self.sock.connect(self.path)


def call(method, path, body=None) -> Any:
    connection = UnixConnection(SOCKET)
    try:
        payload = None if body is None else json.dumps(body).encode()
        headers = {"content-type": "application/json"} if payload is not None else {}
        connection.request(method, path, body=payload, headers=headers)
        response = connection.getresponse()
        data = response.read()
    except FileNotFoundError:
        sys.exit(f"cognee-admin: no socket at {SOCKET}; is Cognee's operator interface enabled?")
    except PermissionError:
        sys.exit(f"cognee-admin: permission denied on {SOCKET}; this account is not a Cognee operator")
    finally:
        connection.close()
    parsed = json.loads(data) if data else None
    if response.status >= 400:
        detail = parsed.get("detail") if isinstance(parsed, dict) else parsed
        sys.exit(f"cognee-admin: HTTP {response.status}: {json.dumps(detail) if not isinstance(detail, str) else detail}")
    return parsed


def account_id(value):
    """An account by id or email."""
    try:
        return str(UUID(value))
    except ValueError:
        pass
    matches = [a["id"] for a in call("GET", "/accounts") if a["email"].lower() == value.lower()]
    if not matches:
        sys.exit(f"cognee-admin: no account {value}")
    return matches[0]


def dataset_id(value):
    try:
        return str(UUID(value))
    except ValueError:
        sys.exit(f"cognee-admin: datasets are named by id here, not {value!r}")


def show(value):
    print(json.dumps(value, indent=2))


def main():
    parser = argparse.ArgumentParser(prog="cognee-admin", description=(__doc__ or "").split("\n\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("accounts", help="list accounts")
    commands.add_parser("status", help="show process and sampled capacity metrics")
    sub = commands.add_parser("account", help="one account: keys, datasets owned, access")
    sub.add_argument("account", help="id or email")
    commands.add_parser("datasets", help="list datasets with owners, item counts and grants")
    sub = commands.add_parser("create-account", help="a passwordless, non-superuser account")
    sub.add_argument("email")
    sub = commands.add_parser("issue-key", help="a new API key, written only as sops ciphertext")
    sub.add_argument("account", help="id or email")
    sub.add_argument("--name", required=True, help="the key's name in Cognee")
    sub.add_argument("--secret-name", required=True, help="the entry's name in the sops file")
    sub.add_argument("--recipients", required=True, help="comma-separated recipient names")
    sub.add_argument("--out", required=True, help="a new file for the ciphertext")
    sub = commands.add_parser("create-dataset", help="a dataset owned by a non-superuser account")
    sub.add_argument("owner", help="id or email")
    sub.add_argument("name")
    sub = commands.add_parser("grant", help="set an account's permissions on a dataset (none revokes)")
    sub.add_argument("account", help="id or email")
    sub.add_argument("dataset", help="dataset id")
    sub.add_argument("permissions", nargs="*", choices=PERMISSIONS)
    sub = commands.add_parser("rename", help="change a dataset's name; its id, content and grants stay")
    sub.add_argument("dataset", help="dataset id")
    sub.add_argument("from_name", help="its current name")
    sub.add_argument("to_name")
    commands.add_parser("restart", help="restart the Cognee server")
    args = parser.parse_args()

    if args.command == "accounts":
        show(call("GET", "/accounts"))
    elif args.command == "status":
        show(call("GET", "/service/status"))
    elif args.command == "account":
        show(call("GET", f"/accounts/{account_id(args.account)}"))
    elif args.command == "datasets":
        show(call("GET", "/datasets"))
    elif args.command == "create-account":
        show(call("POST", "/accounts", {"email": args.email}))
    elif args.command == "issue-key":
        if os.path.lexists(args.out):
            sys.exit(f"cognee-admin: {args.out} exists; choose a new file")
        target = account_id(args.account)
        recipients = [name.strip() for name in args.recipients.split(",") if name.strip()]
        issued = call("POST", f"/accounts/{target}/keys",
                      {"name": args.name, "secret_name": args.secret_name, "recipients": recipients})  # fmt: skip
        fd = os.open(args.out, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o644)
        with os.fdopen(fd, "w") as handle:
            handle.write(issued.pop("ciphertext"))
        show({**issued, "written": os.path.abspath(args.out)})
    elif args.command == "create-dataset":
        show(call("POST", "/datasets", {"name": args.name, "owner_id": account_id(args.owner)}))
    elif args.command == "grant":
        target, dataset = account_id(args.account), dataset_id(args.dataset)
        show(call("PUT", f"/accounts/{target}/datasets/{dataset}/permissions",
                  {"permissions": list(dict.fromkeys(args.permissions))}))  # fmt: skip
    elif args.command == "rename":
        show(call("POST", f"/datasets/{dataset_id(args.dataset)}/rename",
                  {"from_name": args.from_name, "to_name": args.to_name}))  # fmt: skip
    elif args.command == "restart":
        show(call("POST", "/service/restart"))


if __name__ == "__main__":
    main()
