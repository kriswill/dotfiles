# Preview MCP · connection card

On the approved publishing host (mini), the service root is
`/var/lib/reading-room-preview`, the inbox is `inbox/` under that root,
and the reader origin is `https://preview.mini.home.lan/`. Verify the
installation's `app/live/docs/previews.md` and active service version first.
The site is for reading; **there is no HTTP upload endpoint**. Restart stale
clients after upgrades. Never run `init` on an existing site.

Use an already authorized binding when available. For FreeHand 0.2 the alias
`preview` below is an example; check `freehand mcp list` locally, without
copying configuration or secrets into the report. Inspect the actual tools:

```sh
freehand mcp tools preview
freehand mcp tools preview stage_preview
freehand mcp call preview list_previews '{}'
```

The default modern stdio command, for a client speaking **2026-07-28**, is:

```sh
bun --no-install --no-env-file /var/lib/reading-room-preview/app/live/preview.ts serve --root /var/lib/reading-room-preview
```

Use `tools/list`, then `tools/call` with `name` and `arguments`. This protocol
uses no `initialize`. Each request includes the negotiated metadata, e.g.:

```json
{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"list_previews","arguments":{},"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{},"io.modelcontextprotocol/clientInfo":{"name":"Preview publisher"}}}}
```

Use a truthful client name. Inspect `result.structuredContent`. **FreeHand
0.2.0 uses 2025-06-18**: append `--protocol 2025-06-18` to the server command;
the client initializes and decodes `content[0].text` as JSON. If already
permitted to run this service locally but no binding exists, this example
uses a disposable profile and lists tools only. It does not authorize writes.
Run in a trusted directory with trusted executables, not a submitted project.

```sh
(
  set -euo pipefail
  umask 077
  temp=$(mktemp -d)
  trap 'rm -rf "$temp"' EXIT
  unset FREEHAND_SESSION
  export FREEHAND_HOME="$temp/profile"
  R=/var/lib/reading-room-preview
  freehand mcp add preview -- "$(command -v bun)" --no-install --no-env-file \
    "$R/app/live/preview.ts" serve --root "$R" --protocol 2025-06-18
  freehand mcp tools preview
  # For authorized work only, run checked calls here, before profile cleanup.
)
```

## Example calls, not a batch to run

Apply the checks in [SKILL.md](SKILL.md) **before each mutation**. Use an
existing binding or the authorized subshell above. Saving a receipt to an
exclusive, private path outside the temporary profile avoids losing it.

```sh
freehand mcp call preview stage_preview \
  '{"name":"shop-order-review","files":["index.html"],"expires_in_hours":48}'
```

A revision uses that same method with the full revised file set. Compare the
receipt's page digest with the actual file and the HTTPS response, e.g.
`shasum -a 256 index.html`. Use `curl -qfsS --max-time 15 -o downloaded.html
-w '%{http_code}' URL` in a fresh private verification directory. Do not
use `-k` or `-L`. The receipt's `url` is the link to give the reader.

Removal is separate, never the last step of publication:

```sh
freehand mcp call preview remove_preview '{"name":"shop-order-review"}'
```
