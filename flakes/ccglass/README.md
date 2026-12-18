# ccglass

A Nix derivation for [`ccglass`](https://github.com/jianshuo/ccglass) — a local logging
reverse-proxy + web dashboard that shows exactly what a coding agent (Claude Code, Codex,
DeepSeek, Reasonix, Kimi, …) sends to the model.

Upstream is a pure-ESM Node app published to npm. Here it is built into a **single standalone
executable** with `bun build --compile`, so nothing depends on a global `bun -g i ccglass`.

## Files

| File | Purpose |
| --- | --- |
| [`flake.nix`](flake.nix) | Standalone flake (flake-parts) exposing the `ccglass` package per system. |
| [`package.nix`](package.nix) | The derivation: `buildNpmPackage` for reproducible deps + `bun build --compile`. |
| [`fork.patch`](fork.patch) | Source patch required to survive compilation (see below). |

## How it builds

1. `buildNpmPackage` fetches the source from GitHub (the `v<version>` tag, or a pinned `rev` of main between releases) and populates
   `node_modules` **offline** from the upstream `package-lock.json` (pinned by `npmDepsHash`).
   This runs in `configurePhase`, before our build.
2. `fork.patch` is applied (`patches = [ ./fork.patch ]`).
3. A custom `buildPhase` runs `bun build --compile ./bin/ccglass.js --outfile ccglass`, bundling
   the JS module graph + the three deps (`@modelcontextprotocol/sdk`, `cross-spawn`, `zod`) and the
   bun runtime into one native binary (Mach-O on darwin, ELF on linux). With bun 1.5.0 or newer
   it adds `--trim` (experimental), which leaves the bun command line out: 70 MiB on
   aarch64-darwin with bun 1.5.0 instead of 134 MiB. A trimmed binary can't run as bun under
   `BUN_BE_BUN=1`; ccglass re-runs itself through its own `__mcp__` sentinel, not that way.
4. A custom `installPhase` installs only that binary to `$out/bin/ccglass`.

## Why the fork (`fork.patch`)

A compiled single-file binary cannot do the **script-relative disk reads** upstream relies on
(`bun build --compile` only embeds the statically-analyzable `import` graph, not computed `fs`
reads). The patch makes three behaviors survive compilation:

| Upstream behavior | Problem when compiled | Patch |
| --- | --- | --- |
| `src/cli.js` reads `../package.json` for the version **at module load** | File isn't on disk → crash on launch | Hardcode `const VERSION = "<version>"`. |
| `src/server.js` serves `web/` via `path.join(__dirname, "..", "web", file)` | Computed path → dashboard 404s | `import … with { type: "file" }` to embed the 5 web assets, served from an in-memory cache. |
| `src/cli.js` spawns the MCP server as `process.execPath` + `__dirname/mcp.js` | Can't re-exec an arbitrary `.js` | Self-exec sentinel: spawn `<ccglass> __mcp__`; `main()` routes it to `import("./mcp.js")`. |

This is a **maintained fork** — the patch is pinned to upstream's source shape and must be
re-checked on every version bump.

## Capture features (`request-capture.patch`)

A second patch, applied after `fork.patch`, adds three features to what the proxy stores. They are
not compile fixes and could go upstream; drop the patch when upstream has them.

- **Compressed request bodies are decoded for the log** (`src/decode-body.js`, used by both
  proxies): `gzip`, `deflate`, `br` and `zstd`, including stacked codings. pi on the ChatGPT
  (Codex) sign-in posts `/backend-api/codex/responses` with `content-encoding: zstd`, which used to
  be stored as `request.rawBody`, a string of mangled bytes. The original bytes still go upstream
  unchanged. A body that cannot be decoded is stored as a short placeholder.
- **Responses `instructions` are stored as `request.system`** (`src/blobs.js`), the slot Anthropic
  and chat-completions requests already use, so one reader works for every provider. The manifest
  records `systemKey: "instructions"` and `unpackRecord` rebuilds the body as it was sent; captures
  written before this still read back (their instructions stay under `request.meta`).
- **Cookie values are masked** (`src/store.js`): `cookie` on requests and `set-cookie` on
  responses keep their names and attributes and lose their values, as `authorization` already
  did. Upstream stored them whole; chatgpt.com answers with `__oailb`, a signed load-balancer
  cookie. Response headers were not masked at all before. The client still receives the real
  headers, and `--no-redact` keeps them. Captures written earlier still hold their cookies.

The patch carries its own tests (`test/decode-body.test.js`, `test/redact-cookies.test.js`; the Nix build does not run them). In
an upstream checkout with the patch applied: `node --test test/decode-body.test.js test/blobs.test.js`.
The `patch-ccglass` driver's `prepare` only checks `fork.patch`, so on a bump also run
`git apply --check -p1` for `request-capture.patch` and then `auth-command.patch` in the clone after
applying `fork.patch` (each builds on the one before). To change
this patch, edit a clean clone that holds only these edits and `git diff` into it: `regen-patch`
writes the clone's whole diff to `fork.patch`.

## Supplying the upstream token (`auth-command.patch`)

A third patch, applied last, for clients that refuse to send their sign-in to a local address
(FreeHand on the ChatGPT sign-in does, correctly): the request reaches the proxy without a usable
token and the upstream answers 401. Both options are off unless given, and work with
`ccglass proxy` and the wrapping commands (not the forward-proxy providers).

```bash
export CCGLASS_CLIENT_KEY=$(openssl rand -hex 24)
ccglass proxy --provider openai --upstream https://chatgpt.com \
  --client-key-env CCGLASS_CLIENT_KEY \
  --auth-command 'pi auth print-bearer-token --provider openai-codex'
```

- `--client-key-env NAME`: every proxy request must present the key held in env var `NAME`
  (16 characters or more), as `x-ccglass-key`, as `x-api-key`, or as the bearer token (so setting
  the client's API key to the client key is enough). Anything else gets a 401 from ccglass and is
  neither forwarded nor recorded. Usable on its own to close a proxy to other local processes.
- `--auth-command CMD`: the proxy sets `Authorization: Bearer <stdout of CMD>` on what it forwards.
  `CMD` runs through the shell, its result is cached for four minutes, and it runs again when the
  upstream answers 401 (the request is retried once).

What makes this safe to leave in the package:

- `--auth-command` refuses to start without `--client-key-env`, with `--no-redact`, or with an
  upstream that is neither https nor loopback. Loopback is not a boundary by itself: sandboxed
  workers share it.
- The token exists only in the proxy's memory and the outgoing request. Captures store
  `authorization: "[set by --auth-command]"`; the client key is dropped from captures and never
  sent upstream; a failing command's output is not logged (only its exit status).
- Not built: a unix-socket listener (`--proxy-socket`). The client key covers the same risk, and
  the clients in question take an http base URL.

The dashboard port stays open on loopback as before: it shows captured prompts, not credentials.
Tests: `test/upstream-auth.test.js` in the patch.

## Flake outputs

This directory is a **standalone flake** (`flake.nix`, flake-parts). For `aarch64-darwin`,
`aarch64-linux`, and `x86_64-linux` it exposes:

- `packages.<system>.ccglass` — the compiled binary.
- `packages.<system>.default` — alias of `ccglass`.

Build it on its own:

```sh
nix build .#ccglass        # or .#packages.<system>.ccglass
./result/bin/ccglass --version
```

## Consuming it from another flake

The parent dotfiles flake references this sub-flake by **relative path**, so one git tree
serves both — and extracting it to its own repo later is just a URL swap to `github:…`:

```nix
# parent flake.nix
inputs.ccglass.url = "./flakes/ccglass";
inputs.ccglass.inputs.nixpkgs.follows = "nixpkgs";
inputs.ccglass.inputs.flake-parts.follows = "flake-parts";
```

The parent then uses `inputs.ccglass.packages.${system}.ccglass` in an overlay (so
`pkgs.ccglass` is available to home-manager) and re-exports it as a package output. Sub-flake
files must be **git-tracked** for the parent to see them.

Two consequences of the relative-path + `follows` setup:

- The parent builds ccglass against the **parent's** nixpkgs (via `follows`); this sub-flake's own
  `flake.lock` only governs standalone `nix build` in this directory.
- The input has no pinned rev, so the parent picks up edits here **automatically** on the next
  evaluation — `nix flake update ccglass` is a no-op until the input is swapped to a `github:` URL.

## Updating to a new ccglass version

The parent repo's `patch-ccglass` skill automates this end to end. Manually:

1. Bump `version` in [`package.nix`](package.nix).
2. Set `src.hash` and `npmDepsHash` to `lib.fakeHash`, run `nix build .#ccglass`, and copy the
   real `got:` hashes from the two build errors (src first, then npm-deps).
3. Re-confirm the patch still applies — fetch the new tag and `git apply --check -p1 fork.patch`.
   If it fails, re-apply the three edits above by hand against the new source and regenerate
   (`git diff > fork.patch`). Also bump the hardcoded `VERSION` string in the patch.
4. Re-run the regression checks below, then `darwin-rebuild switch --flake .` in the parent repo —
   the relative-path input picks these edits up automatically. (Only after a future `github:` swap
   does advancing the pin require `nix flake update ccglass` first.)

## Verifying a build

```sh
nix build .#ccglass

# Edit A — must not crash on launch:
./result/bin/ccglass --version            # -> 1.1.2

# Edit D — dashboard serves embedded assets (start live mode, then probe the port it prints):
./result/bin/ccglass run --no-open -- sleep 10
#   GET /  /app.js  /style.css  /stream.css  /theme.js  -> 200 ;  GET /nope.js -> 404

# Edits B/C — MCP stdio server initializes and lists tools:
printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}' \
  '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
  | ./result/bin/ccglass __mcp__
```
