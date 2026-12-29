# freehand

[FreeHand](https://github.com/microsoft/FreeHand), Microsoft's agent harness
(`freehand-ai` on PyPI, MIT), built from the upstream tag. The flake has the
package, a connection picker, fixes for OpenRouter attribution and
context windows, optional status reporting to the [Herdr](https://herdr.dev)
desktop app, and one module for NixOS and nix-darwin.

## Outputs

| Output | What |
|---|---|
| `packages.<system>.freehand` (`default`) | upstream with the provider picker and both OpenRouter patches |
| `packages.<system>.freehand-herdr` | the same with `herdr-status.patch` and `herdr-askpass.patch`; both checks run in the build |
| `checks.<system>.*` | both packages |
| `nixosModules.freehand`, `darwinModules.freehand` (`default`) | `programs.freehand`, the same file for both |

Systems: `aarch64-darwin`, `aarch64-linux`, `x86_64-linux`.

## The module

```nix
programs.freehand = {
  enable = true;              # FreeHand on the system PATH
  herdrStatus.enable = true;  # build with the Herdr status patch (default: false;
                              # a consumer can tie it to its Herdr option)
  # package = …;              # default: ./package.nix built from the host's pkgs
};
```

`programs.freehand.finalPackage` (read-only) is what gets installed:
`package.override { herdrStatus = …; }`. A replacement `package` must accept
that override. The module sets nothing else. FreeHand keeps its state and
sign-in in `~/.freehand` (`freehand login`).

## Choose a provider at startup

```sh
freehand -s                 # or --select-provider
freehand -s "review this"   # choose before sending the first message
freehand                    # start with the last choice, no picker
```

Type to filter by connection name or model. The current connection starts
highlighted. Enter starts a session and remembers the choice; Esc exits
without changing the default or starting a conversation.

Set up or rename **Personal** and **Work** with `freehand web` → **Settings
→ Models**. Give each connection a default model. They can use the same
provider and model; use separate credential settings for different accounts.
The picker lists saved connections, not every service supported by `login`.

The default is shared across projects under `FREEHAND_HOME`. Changing it
doesn’t move open conversations. Use `-c` or `--resume` without `-s` to
return to a session on its saved connection. The startup picker rejects
headless tasks, subcommands and explicit endpoint overrides.

## Switch a running conversation

FreeHand 0.2.0's own `/model` can move a conversation to a model of another
saved connection. `/provider` picks the connection by name instead, asks
before the history goes there, and makes it the default for new sessions.

Between turns, enter `/provider`. The picker marks the session’s **current**
connection and, if different, the **default** for new sessions. Choose a
connection, then move from **Stay** to **Switch** and press Enter. Esc or
Stay cancels. `/status` shows the connection alongside the model and API.

**Your next request will include the conversation history, including tool
results and images, on the selected connection.** To keep the two accounts’
conversations separate, start a fresh `freehand -s` instead.

`select-provider.patch` shares the picker with `-s` and leaves the move to
upstream's code (`connections.move_session`), which keeps the session and its
permissions and converts the transcript when the API changes. When it
doesn't, earlier reasoning stays, and FreeHand removes it if the new service
rejects it. Before the first message there is no history to confirm: the
session starts over on the connection. If another window had this session
open, resume there before continuing: the patch stops it from sending to the
old connection, which upstream doesn't. Both builds run
`select-provider-test.py` against a temporary home.

## Packaging notes

- FreeHand requires `anthropic>=1.13,<2` and nixpkgs ships 2.x, so
  `package.nix` builds its own `anthropic` 1.17.0: nixpkgs' derivation with
  the version and source swapped and the tests off. It is in this package's
  closure only. Drop it once upstream accepts 2.x.
- Since 0.1.6 the terminal resizes attached images that are over the
  sending budget, with `pillow>=13` on Python 3.11+. It comes from the
  Python set (nixpkgs has 13.0.0).
- Since 0.1.6 FreeHand sends `OPENAI_API_KEY` or `ANTHROPIC_API_KEY` only
  to that provider's own address. A connection with another `api_base`
  must name its key (`--api-key-env`, or `api_key_env` in the config).
  `/provider` keeps to that: `select-provider-test.py` checks that a
  switch to such a connection leaves no key named.
- `package.nix` takes its Python set as `python3Packages`. A consumer can
  pass a patched set: the dotfiles repo passes `pkgs.pythonFixes.packages`
  (its `lib/python-fixes.nix`).
- `postFixup` moves the real script to `libexec/freehand/freehand`, so the
  process is called `freehand` and not `.freehand-wrapped`.
- `freehand update` can't change this build, so the wrapper sets
  `FREEHAND_NO_UPDATE_CHECK=1` and 0.2.0's "newer release" notice stays away.
  Set it empty to see the notice.

## The OpenRouter attribution patch

OpenRouter credits a request to an app only when it carries an
`HTTP-Referer` header; `X-OpenRouter-Title` names the app. FreeHand 0.2.0
sends neither, so OpenRouter lists its usage as Unknown, and it has no
setting for request headers (`--header` is for MCP servers, `request_extra`
for body fields). `openrouter-attribution.patch` is upstream's open PR
[#589](https://github.com/microsoft/FreeHand/pull/589): requests to
`openrouter.ai` get `HTTP-Referer: https://github.com/microsoft/FreeHand`,
`X-OpenRouter-Title: Freehand` and `X-OpenRouter-Categories: cli-agent`.
Other hosts get nothing new. Both packages carry it.

To check a build without reaching OpenRouter, run a local HTTP proxy that
logs request headers and answers with a chat completion, then run
`freehand -p "reply ok" --provider openai-chat --api-base
http://openrouter.ai/api/v1 --model test/model --api-key-env DUMMY_KEY` with
`http_proxy` pointing at it, `DUMMY_KEY` set to anything and
`FREEHAND_HOME` at a scratch folder. Plain `http` keeps the request
readable, and FreeHand's opener honours the proxy variables. The headers
above should arrive; with `--api-base http://example.test/v1` they should
not. Checked on k on 2026-12-14.

## The OpenRouter context patch

Since 0.2.0 FreeHand reads context windows once a day from the
[models.dev](https://models.dev) catalog. That catalog has hundreds of
resellers, and FreeHand keeps the smallest window any of them lists for a
model. On 2026-12-26 that was less than OpenRouter serves for 181 of its 493
models: `anthropic/claude-sonnet-4.6` got 200,000 tokens instead of
1,000,000, so the meter fills five times too fast. OpenRouter's own list has
its limits, but FreeHand takes only the names from it.

`openrouter-context.patch` fetches that list with FreeHand's existing
metadata-aware function for `openrouter.ai`, as the Chat Completions endpoint
or a gateway. The limits go into `~/.freehand/models.json` by exact model ID,
and the daily catalog sync leaves them alone. When the list arrives, the
running session takes the current model's limit and the meter is redrawn. A
limit configured for the connection or the model still wins. The list is
fetched for a connection with a saved picker list too, whose names stay as
saved. A headless run uses what is cached: run `freehand models` first on a
new machine.

Both builds run `openrouter-context-test.py` in a temporary FreeHand home
with fake lists. Drop the patch when upstream keeps a service's own limits
over the catalog's.

## Answer a question in Herdr

In `freehand-herdr`, press **F4** to answer. Pick with ↑/↓ or type your own
answer, then press Enter. With several questions, ←/→ or Tab moves between
them. F4 again or Esc backs out without answering; F3 skips them all. Herdr keeps F2 for tab rename. The plain `freehand` build
still uses F2. This is a build-time choice, not a runtime setting.

## Approve sudo in the connected Herdr window

Run `freehand-herdr` in a Herdr terminal on the machine where the command
will run. With [`herdr-askpass`](../herdr/README.md#sudo-asks-where-you-are-herdr-askpass)
installed there, the agent's Bash tool can run an authorized `sudo` or `nrs`
directly. If sudo needs a password, check the machine and command in the
Herdr dialog, then answer there or cancel. Never send a password in chat.
Allow time for the person to respond when choosing a command timeout.

`herdr-askpass.patch` supplies `/run/current-system/sw/bin/herdr-askpass`
as `SUDO_ASKPASS` and defaults a missing `DISPLAY` to `x` only for that
child environment. A real display and an existing Askpass setting win;
`shell_environment_policy` still applies. No defaults for headless runs,
coordinator workers or a missing helper. The plain package, ordinary shells,
hooks and MCP server launches get no new settings. Restart and resume old
sessions after upgrading.

A separate `hc run` with a TTY gets a terminal prompt instead. SSH and
`hc exec` don't automatically carry the target's `HC_TERMINAL_ID`. Run the
agent on the target for its local dialog; never copy a terminal ID between
machines. `herdr-askpass-test.py` checks the agent's actual Bash subprocess
without invoking sudo, opening a dialog or using a password.

## The Herdr status patch

Herdr lists a terminal as an agent only when its program reports a status
with OSC 7501. FreeHand 0.2.0 reports none, and its user hooks have no
turn-start event. `herdr-status.patch` adds the reports to the interactive
screen (`src/freehand/ui.py`):

- `idle` when the screen starts and `working` when a turn starts. When the
  busy interval ends: `done` if the model replied or the person stopped the
  turn, `error` if the turn ended on its own without a reply (the provider
  failed, the context is full, another FreeHand holds the session). The
  reason is on the screen. A later turn replaces the state.
- `blocked` while the model waits for an answer (0.2.0's questions, answered
  with F4 in this build), then `working` again. A question it works on past doesn't count.
  `hc send` refuses to type into a blocked terminal.
- It reports only when `HC_TERMINAL_ID` is set and standard output is a
  terminal, and never when `COORD_LAUNCHED_BY` or `SUITE_LAUNCHED_BY` is set:
  a coordinator's supervisor reports for its own workers.
- The status carries the state and `app=freehand`, nothing from the
  conversation.
- On a reporting terminal the periodic redraw goes from 120 ms to 1 s,
  because the faster one kept `hc send` from seeing settled output and
  delivering a message. FreeHand draws its working dot, the light along the
  line and the clocks from the time of each redraw, so while a turn runs the
  patch redraws every 120 ms itself.

`herdr-status-test.py` runs in the patched build with a scripted turn (no
provider, model or account): what is written and when, the cases that must
stay silent, a waiting question, and that the 120 ms redraw runs during a turn and stops after.

## Updating

1. Set `version` in `package.nix` to the new tag and the hash to
   `lib.fakeHash`; build and paste the hash nix prints.
2. `nix build .#freehand-herdr`. If a patch no longer applies, apply it by
   hand in a checkout of the new tag and replace the file with `git diff`.
   Drop `openrouter-attribution.patch` instead once the tag includes
   upstream's #589.
   To look for breakage our tests miss, run upstream's own suite on the
   patched checkout and on the plain tag, and compare. With 0.2.0 one test
   fails only when patched: `/provider` isn't in upstream's `docs/usage.md`.
3. In a Herdr terminal run the patched build with `FREEHAND_HOME` pointing
   at a scratch folder. `hc get <terminal> --json` should show
   `{"app":"freehand","state":"idle"}`; after `hc send <terminal> "hi"` it
   shows `working`, then `done`, and `turn` goes up by one. With
   `--api-base http://127.0.0.1:9/v1` the turn fails without a network
   call and ends in `error` (no key is needed: that address is sent none
   unless `--api-key-env` names one). Slash commands need `hc keys`: `hc send`
   wraps its text in a tag, so they arrive as messages. Checked on mini with
   0.2.0 on 2026-12-26.
4. Retire the status changes when upstream reports to the terminal itself.
   Keep the F4 binding and hint until the question key can be configured.

## Using it from another flake

```nix
inputs.freehand = {
  url = "./flakes/freehand"; # or the repository it moves to
  inputs.nixpkgs.follows = "nixpkgs";
  inputs.flake-parts.follows = "flake-parts";
};
```

Import `inputs.freehand.nixosModules.freehand` or
`inputs.freehand.darwinModules.freehand` and set `programs.freehand.enable`.
