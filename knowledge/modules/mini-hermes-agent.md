---
type: Darwin Module
title: Hermes Agent (mini)
description: 'Hermes gateway and CLI on mini share private state and a Seatbelt sandbox with checkout access, plus explicit delegation through the existing Herdr Core socket into user k''s host authority.'
resource: modules/hosts/mini/hermes-agent.nix
tags: [darwin-module, host-specific, ai-agent, sandbox, secrets]
generated: { by: openai/codex, at: 2026-12-17T09:21:51-08:00 }
sources:
  - id: cua-launch-grants
    resource: https://github.com/trycua/cua/pull/5690
    title: CuaDriver per-application launch authorization
  - id: subflake-readme
    resource: ../../flakes/hermes-agent/README.md
    title: 'flakes/hermes-agent/README.md (the nix-darwin module and its sandbox)'
  - id: sops-nix
    resource: https://github.com/Mic92/sops-nix
    title: sops-nix
  - id: cognee-hermes
    resource: https://github.com/topoteretes/cognee-integrations/tree/main/integrations/hermes-agent
    title: Cognee Memory Plugin for Hermes Agent
  - id: codex-speed
    resource: https://developers.openai.com/codex/speed
    title: Codex speed (fast mode)
---

Turns on [hermes-agent](hermes-agent.md) for [mini](../hosts/mini.md),
merged into the host per the
[host-mounted modules pattern](../patterns/host-mounted-modules.md). nebula's
counterpart is [nebula-hermes-agent](nebula-hermes-agent.md).

Mini overrides the gateway's launchd `ProcessType` to `Standard`; the
sub-flake's `Background` default is unchanged. Generation 26 started its
process at about boot +20 s, but the existing `logs/gateway.log` completion
marker (`Press Ctrl+C to stop`, after startup wiring in pinned Hermes
0.23.0) arrived at +72.6 s. Use that marker alongside runtime state and a
functional check for the next comparison; it does not prove model-provider
or desktop-driver readiness. The related [headless login policy](headless-login.md)
reduces automatic GUI launches. See the
[startup manual](../../docs/shell-startup-performance.md).
Generation 27's warm restart with this scheduling override
started PID 5206 at about 14:06:18 and reached the initialization marker at
14:06:21.316. Generation 28's cold reboot reached the same marker at
boot +28.413 s, versus +72.647 s in generation 26. Runtime state reports
`running`; provider and desktop-driver readiness remain unverified. These
are separate warm and cold measurements, with multiple changes between boots.

- **Sandboxed, with `~/src` granted.** The gateway and the CLI read
  the system and write `~/.hermes-agent`, a private `TMPDIR` and
  `/Users/k/src` (`sandbox.readWritePaths`, added 2026-11-11 so the agent
  can work on the checkouts there). Direct sandbox access excludes the rest
  of the real home, keychain, launchd, arbitrary applications, and tmux,
  1Password and [git-signing](git-signing-agent.md) sockets. Mini explicitly
  allows the existing Herdr Core socket and the bounded desktop-driver
  endpoint; these grant the authority of those servers, not just access to
  their filesystem paths
  ([decision](../decisions/hermes-agent-macos-seatbelt-sandbox.md)).[^subflake-readme]
- **`~/src` is trusted the moment its code runs outside the sandbox.** The
  agent can edit any checkout's hooks, `.envrc` and build scripts, and this
  repo is one of them: `nrs` builds and activates it as root. Review the
  agent's changes here before rebuilding. It can also read everything under
  `~/src` (untracked `.env` files included) and the network is open.
- **Direct Git and delegated Git have different authority.** `HOME` is
  `~/.hermes-agent`, so direct commands do not inherit the user's Git config
  or signing socket. Commands explicitly delegated through Core run outside
  Seatbelt as k and can use the host Git signer and
  [machine SSH identity](mini-ssh-client.md). This does not give Hermes the
  root signing token or the private signing key.
- **`hermes` run from outside `~/src` starts in the workspace** (`~/.hermes-agent/workspace`), with a note
  on stderr: a working directory the sandbox can't read breaks every child.
- **The provider is OpenAI through the Codex login**, the same as nebula
  (checked there on 2026-11-09: `openai-codex`, OAuth by device code, model
  set with `/model … --global`). Run `hermes auth add openai-codex` once on
  mini and finish the device-code login in a browser. It is an OAuth session
  with a rotating refresh token, so it stays in `$HERMES_HOME/auth.json` and
  is not in sops; a rebuild leaves it alone. Don't copy nebula's `auth.json`:
  two machines sharing one refresh token log each other out.
- **The model was seeded by hand.** A fresh `HERMES_HOME` has no model, so no
  session starts (`storage_unavailable`) and `/model` has no session to run
  in. On 2026-11-09 nebula's `model:` block (`gpt-6.1-sol`, `openai-codex`,
  its `base_url` and `api_mode`) was appended to `config.yaml` and the
  gateway restarted. `/model … --global` owns it from there.
- **API keys come from sops.** The optional `hermes-env` secret holds model
  provider keys as `KEY=value` lines. sops-nix decrypts Hermes secrets into
  root-only files under `/run/secrets`.[^sops-nix] Activation copies the
  values into `$HERMES_HOME/.env` (0600, k).
- **The secret has its own file**, `modules/hosts/mini/hermes-secrets.yaml`,
  with its own `.sops.yaml` rule. `secrets.yaml` opens only with mini's host
  key (root), so adding a key there means decrypting as root. A separate
  file is written whole from 1Password with only mini's public recipient,
  from any checkout.
- **The model-provider secret is declared when its file is tracked**
  (`builtins.pathExists`). Hermes currently uses the Codex login for model
  access. Activation rewrites `.env` using the managed environment and
  secret files. Running processes pick up changed values on restart.
- **Cognee provides graph memory.** Nix installs and selects the native
  Hermes provider,[^cognee-hermes] connects it to [Cognee on mini](mini-cognee.md)
  at `https://cognee.mini.home.lan` through Caddy with mini's installed CA,
  and supplies a dedicated `hermes-mini` agent key from
  `modules/hosts/mini/hermes-cognee.yaml`. Hermes agents on mini save to
  `mini-hermes`. Automatic recall lets Cognee choose a relevant dataset
  the agent can read without changing where it saves. Share project datasets
  with `hermes-mini` for read access. Automatic capture stores prompts and
  answers; `COGNEE_CAPTURE_DENY_TOOLS=*` blocks tool-call traces. Improve can
  use the captured turns before compaction and at session end; it does not
  ingest Hermes's compaction summary. Graph extraction uses the server's
  configured model. Running processes pick up the capture policy on relaunch.
  The plugin lets `$HERMES_HOME/cognee.json` override the `COGNEE_*`
  environment (only the recall mode is exempt), and `hermes memory setup cognee`
  writes that file even though it cannot change `.env` or `config.yaml` here.
  So `hermesHomeFiles."cognee.json"` declares it: activation replaces the file
  with `improve_on_end: true` (improve the graph when a session ends) and
  nothing else, which leaves dataset, URL and recall mode to the environment.
  The earlier `hermes-pilot` dataset held the cross-session save/recall test;
  switching the default does not migrate its contents or its dashboard sharing.
  `delegation.subagent_cognee_recall` opts mini into explicit `cognee_recall`
  for same-profile children inheriting a parent's recall tool. The packaged
  patch does not enable delegated automatic recall or capture, memory-write
  tools, or cross-profile access. Cognee still enforces the active profile's
  dataset grants; child tool filtering is not a separate server ACL.
  `COGNEE_CAPTURE_DELEGATION=false` also blocks the parent's automatic
  task/result capture hook, independently of the trace filter. The parent
  verifies and explicitly saves durable findings with `cognee_remember`.
- **Herdr integration and delegation are enabled.** Status hooks support
  OSC reporting to the pane. Separately, the host allows
  `/Users/k/.local/state/herdr-core/default/default.sock` and sets `HC_SOCKET`
  for both CLI and gateway. `hc` can therefore reach the existing Core
  from inside the sandbox. Core can execute unsandboxed commands as k,
  interact with other terminals and reach configured remote machines:
  this is intentionally not an end-to-end confinement boundary. The sandbox
  also allows `/private/var/lib/cognee-admin/admin.sock`, Cognee's operator
  socket, so cognee-manager can run `cognee-admin` directly
  ([decision](../decisions/cognee-operator-socket.md)). Verified on
  2026-11-30: `cognee-admin accounts`, run in the sandbox without `hc exec`
  or sudo, exited 0 and listed every account. A read-only
  post-boot check through the actual sandbox launcher and Core successfully
  read the host's `gpg.ssh.program`. This verifies that delegation path,
  not an LLM-driven Git workflow or every status-reporting transport.
- **General vault access is not provisioned by the signing service.** The
  earlier post-boot check found no `hermes-env` file or agent
  service-account token. The
  root-only signing token can fetch its designated key, but is not exported
  to Hermes, Core or Codex. Additional assigned vaults need separately scoped
  noninteractive credentials or a broker. An existing OAuth `auth.json`
  does not establish working provider authentication after this reboot.

- **Model selection is runtime-owned and the update check is off**, for the
  reasons in nebula's doc.
- **Restart the gateway with launchd**, not `hermes gateway restart`: the
  CLI's sandbox can't signal the agent's.
  `launchctl kickstart -k gui/$(id -u)/org.nixos.hermes-agent`. A `hermes`
  started while the agent is down fails with `Gateway could not start`.
- **Verify.** `launchctl print gui/$(id -u)/org.nixos.hermes-agent`,
  `tail ~/Library/Logs/hermes-agent.err.log`, `hermes gateway status`,
  `hermes -z hi`.

The user's designated-vault boundary for Hermes remains `mini-automation`.
It currently contains the signing key only; direct read access would expose
that key, whereas the present delegated signer only answers signature
requests. Do not introduce k-readable Automation credentials for Codex
without resolving that Hermes's full Core delegation can reach them too.
The [credential review](../../docs/mini-agent-credentials.md) records verified
metadata, existing host GitHub access, and the pending authority decision.

## Turn latency and context

On 2026-11-30, a cognee-manager session that had been running for three days
spent nearly all of its turn time in model calls on `gpt-6.2-sol`:

- **Effort and fast mode.** Requests went out at `high` effort without a
  service tier. The median call took 10 s, a turn made about 10 calls, and
  each turn took 3–13 minutes. The harness measured 0.17 s from turn start to
  the first request, and tool calls took about 0.1 s.
- **Compaction.** Compaction used the main model and effort, and it blocked
  each affected turn for 4.5–6.5 minutes. A 500k window triggered it at 375k
  tokens, so earlier tool output remained in every request until then.
- **Background review.** The review ran 86 times and patched a skill in 45 of
  them. `skill_view` produced a quarter of the session's tool-result text.
  The session viewed `herdr-delegation` and its references about 155 times.
  One of those references had grown to 45k characters.

The module therefore sets `agent.reasoning_effort: medium`,
`auxiliary.compression.reasoning_effort: low` and
`auxiliary.background_review.enabled: false`. `/refine` can still run the
review. It also sets `compression.proactive_prune_tokens: 120000`, which prunes
tool results over 8,000 characters without an LLM call; each prune causes one
prompt-cache miss. `tool_output.max_bytes` is 12000. These are trial limits,
not a measured end-to-end speedup. On mini a compressed row keeps all its
archive references for retention. Only the model request replaces long lists
with a content-addressed index in `cache/pruned`; failed writes keep the list.
The TUI gives `session.mutate` compression the CLI's 660-second wait budget
without extending other requests or changing an explicit deadline.
The session kernel binds `rpc` inside its existing private temporary directory
instead of Darwin's `/tmp`, outside Seatbelt. No new socket access is required.
Use the packaged Python inside the sandbox to run `flakes/hermes-agent/nix/test-mini-runtime.py`
(outside it, set `HERMES_SANDBOX=1`).

Fast mode is the Codex `priority` tier. On a ChatGPT login, it consumes plan
limits at 2.5× the standard rate.[^codex-speed] In that session, 44% of calls
started within 60 s of a turn starting. Its `auto` mode therefore would have
put about half of the usage at the higher rate, so fast mode stays off. A
session-level `/reasoning` overrides the configured effort, so a running
session keeps its own effort until it is changed there or restarted.

`display.busy_input_mode: steer` makes a message typed during a turn take
effect after the current tool call. Without the key, the TUI uses its built-in
`queue` default and holds the message until the turn ends, unlike the gateway's
`interrupt` default. Hermes still queues input during compaction, so a
correction cannot abort the summary. `/busy` changes the mode for a running
TUI.

## LAN dashboard

Mini declares a persistent `org.nixos.hermes-backend` launchd user agent
(`RunAtLoad` and `KeepAlive`) using the gateway/CLI's existing private state
and sandbox. It binds only `127.0.0.1:9119`. This starts at user login,
not before a GUI/user session exists; the [headless login policy](headless-login.md)
remains unchanged.

mini's shared [Caddy](caddy.md) serves it as `https://hermes.mini.home.lan`,
signed by the LAN CA. (`https://mini.home.lan:9443`, its address before, was
dropped on 2026-11-29.)
`dashboard.public_url` declares that origin and **engages Hermes's
authentication gate even though the backend is loopback-bound**. Do not remove it while proxying the
backend. WebSockets pass through Caddy without a separate route.

Activation provisions credentials once under
`/Users/k/.hermes-agent/dashboard/`: `login.json` contains the generated
password for username `hermes`, and `auth.env` contains its scrypt hash.
Both are mode 0600 in a 0700 directory, owned by k. The hash is merged into
Hermes's managed runtime environment; neither file enters Git or the Nix
store. Rebuilds preserve credentials. Missing login data with an existing
hash fails closed rather than silently resetting access. These credentials
need private backup for recovery; this is local runtime provisioning, not
SOPS-backed credential recovery.

Check `launchctl print gui/$(id -u)/org.nixos.hermes-backend` and
`~/Library/Logs/hermes-backend{,.err}.log`. Verify anonymous API requests
are refused, valid login works, and authenticated WebSockets connect through
HTTPS from a LAN client; a loopback probe alone does not establish remote
reachability.

Verified 2026-11-27, generation 58: launchd reports the backend running and
the listener is loopback-only. k and nebula both fetch `/login` over normally
verified HTTPS (200); k's anonymous `/api/auth/me` returns 401. On mini,
an explicit pinned-CA HTTPS check verifies correct/incorrect passwords,
Secure/HttpOnly session cookies, authenticated identity, a ticket-authenticated
WebSocket upgrade through Caddy, and logout. Mini's default curl trust bundle
does not trust this CA, so local probes must supply the pinned public root;
do not bypass TLS validation. Authenticated model/chat execution and a cold
boot are not part of these checks.

## Bounded desktop driver package

The local signed-driver package at
[`cua-driver.nix`](../../flakes/hermes-agent/nix/cua-driver.nix) pins **0.87.0**.
Version 0.21.0 allowed `launch_app` by tool name without checking the
per-application launch grant; upstream PR #5690 adds that admission check.[^cua-launch-grants]
Releases 0.82.0 to 0.86.0 dropped many tools (`hotkey`, `move_cursor`, the
browser page tools, Computer History); the seven the Calculator manifest
allows are still there in 0.87.0. Hermes 1.1.1 is written for 0.82.1 and uses the
driver's event waits only with exactly that version, so with ours it polls,
as it did before.
The official ARM64 bundle is redistributed without binary modifications,
and the package verifies bundle identity `com.trycua.driver` and Team ID
`YCK386LBJ7`.

Build verification passed for the driver, unchanged Calculator manifest,
and control wrapper. The signed app matches the release archive byte-for-byte;
14 non-GUI control tests pass. The new CLI retains the adapter's
`mcp --embedded --socket` and reviewed `serve` flags. This is **not** live
GUI or end-to-end adapter verification: activation/start and allowed/denied
resource tests remain separate checkpoints. The earlier Calculator
observation identity failure is not yet established as resolved.

## Writing or rotating API keys

This is a manual provisioning procedure, not a boot or agent-runtime
dependency. From the repo root, with the 1Password app unlocked (the CLI
asks for approval). One `KEY=value` per line; add lines for more providers. The file
is replaced only after `sops` succeeds.

```sh
key=$(op read "op://Private/<item>/credential") && [ -n "$key" ] &&
  jq -n --arg env "ANTHROPIC_API_KEY=$key" '{"hermes-env": $env}' |
  sops encrypt --filename-override modules/hosts/mini/hermes-secrets.yaml \
    --input-type json --output-type yaml /dev/stdin > hermes-secrets.tmp &&
  mv hermes-secrets.tmp modules/hosts/mini/hermes-secrets.yaml
unset key
git add modules/hosts/mini/hermes-secrets.yaml   # nix only sees tracked files
```

Then `nrs`. The gateway reads `.env` at start, so restart it:
`launchctl kickstart -k gui/$(id -u)/org.nixos.hermes-agent`. Check with
`sudo sops decrypt modules/hosts/mini/hermes-secrets.yaml` (needs the host
key) or `hermes -z hi`.

## Source

- Module: [`modules/hosts/mini/hermes-agent.nix`](../../modules/hosts/mini/hermes-agent.nix)

[^subflake-readme]: flakes/hermes-agent/README.md
[^sops-nix]: sops-nix
[^cognee-hermes]: Cognee's native plugin exposes a Hermes memory provider and distinct remember and recall tools.

[^cua-launch-grants]: CuaDriver enforces a matching per-app launch grant before dispatching launch_app.

[^codex-speed]: Codex speed (fast mode)
