"""Run one Cognee/Uvicorn instance on loopback and service-owned sockets.

The optional --unix socket serves the Cognee API to the capacity proxy. The
optional --admin-unix socket serves only the operator interface
(cognee.api.admin_socket), and only that socket reaches it.
"""
import argparse
from contextlib import ExitStack
import os
from pathlib import Path
import socket
import stat

from uvicorn import Config, Server  # type: ignore[import-not-found]
from uvicorn.importer import import_from_string  # type: ignore[import-not-found]
from uvicorn.middleware.proxy_headers import ProxyHeadersMiddleware  # type: ignore[import-not-found]


def bind_unix(path, mode=0o666):
    if not path.is_absolute() or path.suffix != ".sock" or len(os.fsencode(path)) >= 104:
        raise ValueError("Cognee requires a short absolute Unix socket path")
    parent = path.parent.lstat()
    if not stat.S_ISDIR(parent.st_mode) or parent.st_uid != os.getuid() or parent.st_mode & 0o022:
        raise PermissionError("The Cognee socket directory must be writable only by the service owner")
    try:
        existing = path.lstat()
    except FileNotFoundError:
        pass
    else:
        if not stat.S_ISSOCK(existing.st_mode) or existing.st_uid != parent.st_uid:
            raise PermissionError("Refusing to replace a non-service socket path")
        with socket.socket(socket.AF_UNIX) as probe:
            probe.settimeout(1)
            try:
                probe.connect(str(path))
            except ConnectionRefusedError:
                path.unlink()
            else:
                raise OSError("The Cognee socket is already listening")
    sock = socket.socket(socket.AF_UNIX)
    try:
        sock.bind(str(path))
        # Connecting needs write on the socket; the directory decides who can
        # reach it, and nobody else can replace the directory entry.
        path.chmod(mode)
    except BaseException:
        sock.close()
        raise
    return sock


def bind_tcp(port):
    sock = socket.socket(socket.AF_INET)
    try:
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        sock.bind(("127.0.0.1", port))
    except BaseException:
        sock.close()
        raise
    return sock


def make_config(app, path=None, env_file=None, admin_path=None, admin_app=None):
    config = Config(app, env_file=env_file, workers=1, timeout_graceful_shutdown=10, proxy_headers=False)
    config.load()
    trusted = config.forwarded_allow_ips
    if isinstance(trusted, str):
        trusted = [item.strip() for item in trusted.split(",")]
    if trusted != ["*"] and path is not None:
        trusted = [*trusted, str(path)]
    proxied = ProxyHeadersMiddleware(config.loaded_app, trusted_hosts=trusted)

    async def with_unix_peer(scope, receive, send):
        # Unnamed Unix peers have no ASGI client address. Label only requests
        # arriving on this listener so the Caddy HTTPS scheme and client survive.
        if path is not None and scope.get("server") == (str(path), None):
            scope = {**scope, "client": (str(path), 0)}
        await proxied(scope, receive, send)

    config.loaded_app = with_unix_peer
    if admin_path is None:
        return config

    # Requests that arrive on the admin socket go to the operator interface
    # and nowhere else; every other listener keeps the Cognee app. Lifespan
    # events belong to the Cognee app, which owns the shared engines.
    admin = import_from_string(admin_app) if isinstance(admin_app, str) else admin_app
    admin_server = (str(admin_path), None)

    async def by_listener(scope, receive, send):
        if scope["type"] != "lifespan" and scope.get("server") == admin_server:
            await admin(scope, receive, send)
        else:
            await with_unix_peer(scope, receive, send)

    config.loaded_app = by_listener
    return config


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, required=True)
    parser.add_argument("--unix", type=Path)
    parser.add_argument("--admin-unix", type=Path)
    parser.add_argument("--env-file", type=Path)
    args = parser.parse_args()
    config = make_config(
        "cognee.api.client:app", args.unix, args.env_file,
        admin_path=args.admin_unix, admin_app="cognee.api.admin_socket:app",
    )  # fmt: skip
    with ExitStack() as stack:
        sockets = [stack.enter_context(bind_tcp(args.port))]
        if args.unix is not None:
            sockets.append(stack.enter_context(bind_unix(args.unix)))
        if args.admin_unix is not None:
            # Only the admin directory's group (the operators) may connect.
            sockets.append(stack.enter_context(bind_unix(args.admin_unix, mode=0o660)))
        server = Server(config)
        server.run(sockets=sockets)
        if not server.started:
            raise SystemExit(3)


if __name__ == "__main__":
    main()
