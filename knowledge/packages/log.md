# Log

## 2027-01-01

- **Creation**: [ftlc](ftlc.md) 0.6.2, a C/C++ compiler as a sub-flake with `ftlcStdenv` and trivial builders modelled on nixpkgs' gcc ones. Its stdenv relocates the headers that FTLC's static libraries need at link time. No host uses it yet.

## 2026-12-29

- **Update**: the five pins [pin-watch](pin-watch.md) reported outdated.
  - [ccglass](ccglass.md) 1.1.3, a security fix (session names confined to the log folder, cross-site requests refused). Back on a release tag, so its `ccglass-main` rule is gone.
  - [FreeHand](freehand.md) 0.2.0 → 0.2.1. All five patches are moved over: `openrouter-context.patch` around upstream's new catalog cache, `herdr-status.patch` onto the redesigned question card, still on F4. The status test waits for a pending question by its id, since 0.2.1 refuses to ask the same one twice. Upstream now updates itself by default; the package's `FREEHAND_NO_UPDATE_CHECK` turns that off.
  - [Hermes Agent](hermes-agent.md) 1.1.1 → 1.1.2. Upstream's lock files are unchanged, so our inputs, the `pnpmDeps` hash and the urllib3 replacement stay. One line ported to `nix/webapp.nix`.
  - CuaDriver 0.87.0 → 0.88.2 for [mini](../modules/mini-hermes-agent.md): signature check and the 14 control tests pass, and the seven allowed tools and every flag in use are still there; no live GUI run.
  - [Cognee](cognee.md)'s dashboard 1.6.19 → 1.6.21: only its npm lockfile changed.
  - The systems of k, mini and SOC-Kris-Williams build on k. nebula evaluates.

- **Update**: [pin-watch](pin-watch.md) checks ten more pins: Bun, urllib3, opentelemetry-api, grpcio, pyyaml, discord-phoenix, P4V's release lines, Herdr's core and app (`quiet`) and nixploit. New rule kinds `json` and `perforce`, a pinned value in a JSON file, and series such as `1.86.x`.

## 2026-12-28

- **Update**: [hermes-agent](hermes-agent.md): TEMPORARY `nix/microsoft-gsl.nix` lets microsoft-gsl build on macOS with clang 23. Without it mini's system did not build after the weekly lock update (PR 65); CI does not build mini.

- **Deprecation**: removed `overlays/ld64-lld.nix` and its doc. The real ld64 fix (NixOS/nixpkgs#536365) merged on 2026-07-15, and nixpkgs' own kitty, vfkit and starship are in the public cache for the Macs. The overlay only made us compile all three; starship then failed on `k` because a test's `git` call timed out under load.

- **Creation**: [Gfxstream](gfxstream.md): TEMPORARY macOS-only overlay for the weekly lock update (PR 65); clang 23 rejects a wrong pointer type in it, which stopped Podman Desktop on the Macs.

- **Update**: three more repairs for the weekly lock update (PR 65). [Dux Shell](dux-shell.md) 2.2.0 has its own fix for tray menu coordinates, so our patch is gone and the dock patch is re-cut. [FreeHand](freehand.md)'s package is named `freehand-ai`, its PyPI name, which nixpkgs' new metadata check compares.

- **Creation**: [Gitlint](gitlint.md): TEMPORARY overlay for the weekly lock update (PR 65); nixpkgs' new metadata check rejected the package's name.

- **Update**: [hermes-agent](hermes-agent.md): the patchelf patch stops at 0.19.3, the first release with the fix. nixpkgs of 2026-12-26 ships it, and the weekly lock update (PR 65) failed on the patch.

## 2026-12-27

- **Update**: every pin [pin-watch](pin-watch.md) reported outdated is bumped, and the ones it does not track: [P4V](../hosts/k.md), discord-phoenix and four [Python fixes](../modules/python-fixes.md). Bun, Herdr, FFmpeg and nixploit are current.
  - [pi](pi.md) 1.11.0 → 1.12.0: upstream's `nix/package.nix` and release script are unchanged, and `footer-colors.patch` still applies.
  - [iv](iv.md) 0.24.5 → 0.24.8: updated Go dependencies, so a new `vendorHash`.
  - [ccglass](ccglass.md) to main at `0c4dbcc`, which adds a Rapid-MLX provider. The three patches still apply and the npm lock is unchanged.
  - CuaDriver 0.86.0 → 0.87.0 for [mini](../modules/mini-hermes-agent.md): signature check and the 14 control tests pass, and the seven allowed tools are still there; no live GUI run.
  - [Hermes Agent](hermes-agent.md) and [Cognee](cognee.md)'s server run urllib3 2.8.1 in place of 2.8.0 (CVE-2026-141412 to -141415). Hermes gets nixpkgs' fixed build; Cognee's `uv.lock` is re-locked for that one package.
  - Cognee's Hermes plugin to cognee-integrations `5d31ba2`: only the Claude Code README changed upstream.
  - The systems of k, mini and SOC-Kris-Williams build on k. pi, iv and ccglass also build on aarch64 Linux. nebula evaluates.

## 2026-12-26

- **Update**: [coord](coord.md) includes a self-check with a temporary host file and no live home.

- **Creation**: [coord](coord.md) pins the six coordinator tools at `f830e22` without adding a private input to host builds.

- **Update**: [FreeHand](freehand.md) now defaults the interactive Herdr agent’s Bash tool to the installed Askpass helper. Plain and worker builds are unchanged.

- **Creation**: [mcp-client](mcp-client.md) is available explicitly via `nix run .#mcp-client` at `0c9626f`.

- **Update**: The Herdr build of [FreeHand](freehand.md) uses F4 for questions and shows it in the hint. F2 stays with Herdr for renaming tabs. The plain build is unchanged.

- **Update**: [Cognee](cognee.md)'s environment has meteorjson 3.13.0 in place of orjson 3.13.0, which clears four Dependabot alerts, one critical. The fork stays at `v1.6.18+custom.1`: its tests that touch dlt, rdflib and ontologies give the same results with either. pillow 13.0.0 (CVE-2026-137940, medium) stays until 13.1.0, planned for 2027-01-02: only `ImageMath` is affected, and nothing in the environment uses it.

- **Update**: [FreeHand](freehand.md) 0.1.6 → 0.2.0. `select-provider.patch` now uses upstream's own move between connections (310 → 211 lines) and keeps `-s`, `/provider` with its confirmation, and the check on other windows. `openrouter-context.patch` changes purpose: 0.2.0's daily catalog gives windows smaller than OpenRouter's for 181 of 493 models, so OpenRouter's own now win. `herdr-status.patch` reports `blocked` while a question waits. `openrouter-attribution.patch` only moves (#589 is still open). The wrapper turns off the new-release notice, which names a command a Nix build can't use.

## 2026-12-25

- **Update**: [pin-watch](pin-watch.md) waits up to 90 seconds for a Git lookup instead of 15. The [Hermes Agent](hermes-agent.md) check failed in six runs since 2026-12-15: GitHub sometimes holds the first request for that repository for about 35 seconds. Tag lookups now ask for tags only (349 refs for Hermes instead of about 173,000), and a failed Git lookup shows the reason instead of the command.

## 2026-12-24

- **Update**: every pin [pin-watch](pin-watch.md) reported outdated is bumped, and nixploit, which it does not track.
  - [Hermes Agent](hermes-agent.md) 1.0.7 → 1.1.1. Upstream's `flake.lock` is unchanged, so our inputs stay; the macOS `pnpmDeps` hash is recomputed. Ported from upstream's `nix/`: NixOS activation writes below `stateDir` as the service user, and `config.yaml` and `.env` are replaced by rename. Ours on top: the config merge keeps the file's owner when root runs it (nix-darwin). `external-cua-socket.patch` is re-cut around the new daemon start, and no longer asks for the sandbox fallback in external mode, which two of its tests had caught since before this bump.
  - CuaDriver 0.76.8 → 0.86.0 for [mini](../modules/mini-hermes-agent.md): signature check and the 14 control tests pass; no live GUI run.
  - [pi](pi.md) 1.10.0 → 1.11.0: `nix/package.nix` and the release script are unchanged; `footer-colors.patch` is re-cut for the footer's new billing label.
  - [iv](iv.md) 0.24.4 → 0.24.5: upstream changed only its Linux release build.
  - [Cognee](cognee.md)'s dashboard 1.6.18 → 1.6.19, with an identical source; the server stays at the fork release `v1.6.18+custom.1`. The Hermes plugin moves to cognee-integrations `619afff`, which changes only the Cognee version local mode installs; mini uses remote mode.
  - [nixploit](nixploit.md) to `bf0698f`: a switch no longer restarts a running scan.
  - k is switched. The systems of mini and SOC-Kris-Williams build on k; nebula evaluates.

## 2026-12-23

- **Update**: [Cognee](cognee.md)'s server 1.6.12 → 1.6.18, as the fork release `v1.6.18+custom.1`: the fork's commits rebuilt on upstream's tag, a merge revision that joins upstream's new memory-revision tables with the fork's ontology branch, and a fix for background remembers cancelled before they start. The dashboard moves to 1.6.18, whose source equals 1.6.17's. pypdf 6.21.4 → 7.4.2 clears its high-severity alert; orjson 3.13.0 and pillow 13.0.0 have no fixed release yet.

## 2026-12-19

- **Update**: [FreeHand](freehand.md) 0.1.5 → 0.1.6. The four patches are moved to the new tag: two applied with new line numbers; `openrouter-context.patch` follows upstream's rename of `providers.api_key` to `request_key`, and `select-provider.patch` strips reasoning from the image-snapshotted transcript `switch_api` now converts. `pillow` is a new dependency (terminal image resizing). Upstream now sends a provider's own key only to its own address; the picker's check gained an assertion that `/provider` leaves no key named after a switch to a custom address. #589 is still open, so the attribution patch stays. Checked on nebula: both packages build standalone and from the root with their checks, nebula's patched and plain builds too; in an hc terminal the patched build reports `idle`, then `error` after a turn against an unreachable address. Not switched yet; the darwin builds are not checked.

## 2026-12-18

- **Fix**: the [bun](bun.md) overlay's x86_64-linux hash was the one for `bun-linux-x64.zip`; nixpkgs fetches `bun-linux-x64-baseline.zip`, so nebula's switch failed on a hash mismatch. It now has the baseline zip's hash from the release's `SHASUMS256.txt`, and nebula builds with bun 1.5.0.

- **Update**: the [bun](bun.md) overlay is applied again, for 1.5.0, released today while the locked nixpkgs has 1.4.5. The hashes come from the release zips and equal its `SHASUMS256.txt`. [ai-usage](ai-usage.md)'s tests no longer play a stalled client with a top-level `await` that never settles, which bun 1.5 ends with exit code 13. [pi](pi.md) and ccglass, 48 MiB larger each on 1.5, are compiled with its `--trim` and end up smaller than before: 82 and 70 MiB on k.

- **Update**: [Hermes Agent](hermes-agent.md) gains `newerPythonPackages` (package argument and module option): a nixpkgs build takes a locked module's place where it is a newer release of the same major version. Used for security fixes the lock has not caught up with ([Python Fixes](../modules/python-fixes.md)).

## 2026-12-17

- **Update**: [FreeHand](freehand.md) is built on `pkgs.pythonFixes.packages` on this repo's hosts ([Python Fixes](../modules/python-fixes.md)): fixed httpx2, pydantic and opentelemetry-api, and 24 fewer paths in its closure. New overlay [python-fixes](python-fixes.md) carries the set.

- **Update**: [Hermes Agent](hermes-agent.md) is built from the root nixpkgs: the root flake makes the sub-flake follow it, and the sub-flake patches patchelf only for 0.19.x.
- **Update**: Refreshed [Apple Container](apple-container.md) 1.8.0, [Podman](podman.md) 6.2.1, [Kitten](kitten.md) 0.51.1, [WowUp](wowup.md) 2.26.0 and [iv](iv.md) 0.24.4. iv now uses the Go SVG renderer instead of resvg.
- **Update**: Bumped [pi](pi.md) to 1.10.0, [FreeHand](freehand.md)’s Anthropic SDK to 1.17.0 and [Hermes Agent](hermes-agent.md) to 1.0.6 with upstream workspace exclusions. [Cognee](cognee.md)’s dashboard moves to 1.6.15 and its Hermes integration to `a1bc3173f`; the forked backend stays on 1.6.12.

## 2026-12-15

- **Update**: [FreeHand](freehand.md) adds `/provider` for confirmed, in-place connection changes between turns and shows the active connection in `/status`.
- **Update**: [FreeHand](freehand.md) adds `-s` / `--select-provider` to pick a named connection and remember it for new sessions.
- **Update**: [FreeHand](freehand.md) caches OpenRouter context windows and fills missing limits in new and resumed terminal sessions.
- **Update**: [pin-watch](pin-watch.md) lists pinned and upstream values side by side with compact terminal links.
- **Update**: [pin-watch](pin-watch.md) adds a searchable SwiftUI window, upstream links and `--window` on macOS.
- **Creation**: [pin-watch](pin-watch.md) discovers inline monitoring rules and reports upstream changes without editing pins.

## 2026-12-12

- **Update**: [FreeHand](freehand.md) reports interactive activity to Herdr, with an offline package check.

- **Update**: [ccglass](ccglass.md): moved from the `v1.1.2` tag to upstream
  main (`aebfed3`, 2026-10-11), as `1.1.2-unstable-2026-10-11`. Upstream has
  cut no release since June, and main adds the `proxy` subcommand
  (proxy-only mode), `usage --by-timestamp`, session names in
  `usage --by-session`, a qoder provider, and full tool descriptions in the
  live tools row. `fork.patch` applies unchanged; `package.json` still says
  1.1.2, so the hardcoded `VERSION` and `npmDepsHash` stay. `package.nix`
  pins `rev`; go back to `tag` at the next release.

- **Update**: [ccglass](ccglass.md): new `request-capture.patch` after
  `fork.patch`, asked for by the coordinator-improvements session to capture
  the OpenAI-side harnesses. The proxy now decodes `gzip`, `deflate`, `br`
  and `zstd` request bodies for the log (pi on the ChatGPT sign-in sends
  zstd, which was stored as a mangled `rawBody`) and forwards the original
  bytes; Responses `instructions` are stored as `request.system` with
  `systemKey: "instructions"` so the body round-trips. Checked with the built
  binary against a local upstream: zstd, gzip, br and plain posts all store
  `system`, `tools` and `messages`, and upstream receives identical bytes.
  Not done: a bearer token from a command (not decided), and two argument
  quirks of `ccglass codex` / `run --provider codex`.

- **Update**: [ccglass](ccglass.md): new `auth-command.patch` (third, after
  `request-capture.patch`), which Kris approved the same day.
  `--auth-command CMD` makes the proxy set the upstream bearer token from a
  command (cached four minutes, re-run on 401), for clients that will not send
  their sign-in to a local address; `--client-key-env NAME` makes every proxy
  request present a key. The first refuses to start without the second, with
  `--no-redact`, or with a non-https remote upstream. Checked with the built
  binary against a local upstream: the five start-up refusals, 401 without the
  key and nothing forwarded or recorded, the token swapped in and refreshed
  after a 401, and neither token nor client key in the capture files or on
  stderr. Not checked against chatgpt.com or FreeHand. A unix-socket listener
  was not built. The coordinator session then passed the real test: FreeHand
  0.1.5 through the keyed proxy to chatgpt.com, with
  `pi auth print-bearer-token`.

- **Update**: [ccglass](ccglass.md): `request-capture.patch` also masks
  `cookie` and `set-cookie` values in stored headers (found by the
  coordinator session: chatgpt.com's signed `__oailb` cookie was stored whole
  in response headers, which upstream never masks). Checked with the built
  binary: the client receives the real cookies, the capture holds names only.

## 2026-12-10

- **Update**: [hermes-agent](hermes-agent.md): bumped `v0.23.4` → `v1.0.0`
  (ported upstream's `nix/` changes: `extraPythonPackages` sealed into the
  venv instead of `PYTHONPATH`, the `dingtalk` group and `optional-mcps`
  catalog dropped, `matrix-e2ee` added on Linux; upstream's `flake.lock` is
  unchanged, so only `hermes-agent-src` moved; new `aarch64-darwin`
  `fetchPnpmDeps` hash; rebased `tui-terminal-breadcrumbs.patch`,
  `external-cua-socket.patch` and `subagent-cognee-recall.patch`, the last
  onto `agent/subagents/spawn.py`, where `tools/delegate_tool.py` moved).

## 2026-12-08

- **Update**: [Herdr](herdr.md) pins the desktop app at 0.1.21 from upstream's release manifest (the Linux build runs and reports 0.1.21); herdr-core remains at 0.1.23.

## 2026-12-05

- **Update**: [Cognee](cognee.md): the dashboard moves to upstream 1.6.12 (same npm lockfile; both patches still apply). 1.6.12 renews an expired sign-in with the refresh cookie and signs out from a page of its own (`/local-signout`). That page calls the backend's `/api/v1/auth/logout` and then opens the login page by a relative path, so the substitution that made the old `/api/local-signout` route redirect relatively is dropped with the route. The `permission-errors` test of a 401 now queues the refused refresh explicitly. All 22 feature suites pass.
- **Update**: [Cognee](cognee.md): the backend moves to the fork release `v1.6.12+custom.1` (`50499b7af`): upstream 1.6.12 plus the fork's 28 commits, per its `FORK.md`. `uv.lock` changed only the cognee entry. On first start the server migrates its database: upstream's `dc20c253a525` adds `user_refresh_token`, and the merge revision `225e8c8eb410` joins it with the fork's `7a3c9e2f4b61` (dataset ontology). The dashboard stays on upstream 1.6.11. It doesn't use 1.6.12's refresh token, so its sign-in lasts the access token's lifetime, as before.
- **Update**: [herdr](herdr.md): herdr-md's front-matter view draws a `title:` that is the first key as the document's level-1 heading above the box, for the memory notes, whose title moved into their front matter ([decision](../decisions/memory-notes-front-matter.md)).
- **Update**: [herdr](herdr.md): herdr-md's SVG view resolves CSS variables and `light-dark()` (`herdr-md-views/svg-css.js`, which also takes over the `prefers-color-scheme` rewriting). `var(--x, fallback)` in style rules, `style` attributes and presentation attributes becomes its value, and the `--x:` declarations are stripped because the app's image loader stops reading a block at one. Variables scoped by a selector other than the root's are approximated ([decision](../decisions/herdr-md-view-registry.md)).
- **Update**: [herdr](herdr.md): herdr-md gets a second view type, theme-aware SVG (`herdr-md-views/view-svg.js`): a lone SVG image, `<img>` or `<picture>` is resolved for the dark scheme (`@media (prefers-color-scheme)` rules, `<source media>`) and drawn as a vector from the mod's cache. The hooks patch gains `claim` and `prepare` ([decision](../decisions/herdr-md-view-registry.md)).
- **Update**: [herdr](herdr.md): herdr-md's front-matter support becomes a view type. `herdr-md-views.patch` adds generic hooks to the viewer and `flakes/herdr/pkgs/herdr-md-views/` holds the registry, the front-matter view and their tests as source files ([decision](../decisions/herdr-md-view-registry.md)); `herdr-md-frontmatter.patch` is gone, and `herdr-md-headings.patch` also restores the heading colour.
- **Update**: [herdr](herdr.md): herdr-md moves from upstream `e96cc75` (2026-11-17) to `0feca76` (2026-11-21: GitHub math syntax, footnotes, inline math, a remembered line-number mode). The lock file is unchanged, so the npm dependency pin stands; both fixed-output fetches were re-run and match. The Linux patch needed its import hunk redone, and a new `herdr-md-heading-sizes.patch` sets a smaller heading scale. Upstream now draws headings through its Markdown text view, which shows inline code in a title but no longer takes the heading colour; `herdr-md-headings.patch` (the sizes patch, renamed) sets the colour on the view itself.
- **Update**: [herdr](herdr.md): herdr-md gains `herdr-md-frontmatter.patch`, which draws YAML front matter at the top of a file as a key/value table instead of an empty rule and a heading; checked in the viewer on k.
- **Update**: [herdr](herdr.md) sub-flake loses the `herdr-cli` input and the `herdr-cli` and `herdr-nav` packages; its modules no longer take `self`, and `default` is the app. **Deprecation**: [herdr-nav](herdr-nav.md). [dotbar](dotbar.md) is installed by its own module.
- **Creation**: [Bun](bun.md): a TEMPORARY overlay takes the hosts' bun from 1.4.4 to 1.4.5 with the hashes of the open NixOS/nixpkgs#592725, each checked against the release assets. The hosts' [pi](pi.md) and ccglass are compiled with it through `.override` in `modules/overlays.nix`; herdr-md and hermes-agent's CLI get it from the host's `pkgs`. Once nixpkgs has 1.4.5 it prints an evaluation warning.

## 2026-12-04

- **Update**: [pi](pi.md) shows a blue directory name, an unparenthesized green branch, and an orange model name without the provider. Token arrows stay colored, with muted counts and the stock context warning thresholds.
- **Update**: [Herdr](herdr.md) pins the desktop app at 0.1.20 from upstream's release manifest; herdr-core remains at 0.1.23.
- **Update**: [pi](pi.md) is installed as a bun-compiled executable (`nix/binary.nix`); upstream's Node packaging stays as `pi-node` ([decision](../decisions/pi-bun-compiled-binary.md)).

## 2026-12-03

- **Creation**: [pi](pi.md): the pi coding agent (earendil-works/pi 1.8.0) as a sub-flake built from a copy of upstream's `nix/package.nix` against the tagged source, with a `patches` hook, following the root nixpkgs; `pkgs.pi` through an inline overlay ([decision](../decisions/pi-upstream-nix-on-vertex.md)).

## 2026-12-02

- **Update**: [Cognee](cognee.md): the dashboard's `permission-errors` feature stops a 403 from signing the browser out. Upstream sent every 401 and 403 from the local backend to `/local-login`, so a superuser deleting a dataset it had no grant on was logged out. Now only a 401 does; a refused write shows **Not allowed** with the server's reason, and the datasets list reloads after a refused delete it had already hidden.
- **Update**: [pam-tid-gate](pam-tid-gate.md): `pam_tid_gate.so` is built for arm64 and x86_64, with per-slice install checks, so an Intel process's `sudo` can load it ([decision](../decisions/universal-sudo-pam-modules.md)).
- **Update**: [Caddy](caddy.md) warns about the application firewall only when no allowed `--listapps` entry is a store path `bin/caddy`. The firewall matches rules by code-signing identifier (`caddy` in every Nix build), so a rule approved for an earlier build still covers a new store path, as [agent-remote](../modules/agent-remote.md) found on SOC-Kris-Williams.

## 2026-12-01

- **Update**: [Cognee](cognee.md): the dashboard's `dataset-ontology` feature shows a dataset's own ontology on the server on its page's Ontology menu. **Automatic** sends no ontology, so the server uses the dataset's; the menu now names it (`cognee-glossary from dataset`) and who uploaded it, to that account or a superuser. Upstream's menu reads only the signed-in account's uploads and per-account pick, so a dataset whose ontology another account set looked like it had none.
- **Update**: [Cognee](cognee.md): the backend pins `v1.6.11+custom.2` (commit `2018bec`, was `8c81771`): a part's `importance_weight` and `node_set` over HTTP (in its `external_metadata` entry), pinned `CHUNKS`/`CHUNKS_LEXICAL` recalls that skip the skill gate and the warm-up short-circuit, and Ladybug's JSON extension shipped in the package, so the server no longer downloads it. `checks.cognee-ladybug-json` loads it from the package in an empty home.
- **Update**: [Cognee](cognee.md): the backend pins the fork's release tag `v1.6.11+custom.1` (commit `8c81771`, was `941ca40`) instead of a bare commit: one pooled connection per request at a time, `/health` without a connection, and a dataset that names its extraction ontology ([decision](../decisions/cognee-fork-releases.md)).

## 2026-11-30

- **Update**: [Cognee](cognee.md): a background remember no longer reads "Started" forever. Its activity record was written when the call returned, while the add, cognify and improve it started finished later as its children; the server now writes it when that work ends (fork `941ca40`, in `v1.6.11+custom.1`). For older launch records, the Activity views and `GET /api/v1/local-overview/usage` fold in the runs that ended after the record ([decision](../decisions/cognee-local-overview.md)).

- **Update**: [Cognee](cognee.md): the operator socket (`services.cognee.admin`, `cognee-admin`, `backend/admin_socket.py`) and the backend pin at `2994c83`, where a renamed dataset's old name can name a new dataset.

## 2026-11-29

- **Creation**: [caddy](caddy.md): a sub-flake whose nix-darwin module runs one Caddy per Mac (`_caddy`, uid 455) in front of its LAN web apps. Apps declare `services.caddy.sites`; each site gets hostnames on 443, a `remote_ip` allowlist, and certificates from a local CA whose root is loaded from files.

- **Update**: [Cognee](cognee.md)'s module no longer runs its own Caddy (`_cognee-proxy`, port 8443): it exposes `https.origin` and a read-only `https.caddyRoutes` for the host's Caddy site. `https.extraSites`, `hostName`, `listenAddress`, `port` and `uid` are gone.

- **Update**: [Cognee](cognee.md) client trust takes mini's root CA from a committed PEM (`lib/cognee-root.crt`), checked against the pinned sha256 on every evaluation, instead of a `requireFile` each machine had to seed with `nix-store --add-fixed`. SOC-Kris-Williams' first `nrs` with client trust failed on the unseeded file. The store path is unchanged.

- **Update**: [Cognee](cognee.md) raises the Ladybug buffer pool from 256 MiB to 1 GiB per graph (`KUZU_BUFFER_POOL_SIZE`). An improve of `dotfiles-knowledge` after 24 `docs/` manuals were added failed with "The buffer pool is full and no memory could be freed"; all 19 graphs then totalled 592 MB, and mini's Cognee ran at 1.4–2.0 GiB resident on 16 GiB with normal memory pressure.

- **Creation**: [Hadolint](hadolint.md): TEMPORARY overlay jailbreaking language-docker and spdx so hadolint builds against nixpkgs' GHC 9.12 package set.
- **Update**: [Iv](iv.md) strips the LLVM bitcode sections from xo/resvg's bundled `libresvg.a` (llvm-objcopy in `postConfigure`), which Go 1.27.4's cgo check otherwise rejects.
- **Update**: [Nrs](nrs.md) keeps Homebrew's own `==> ` lines (such as
  `==> Auto-updating Homebrew...`) inside the brew summary instead of reading
  them as the next activation step, which had produced a false
  "bundle ended without its completion line (0 checked)" warning.
- **Update**: [Iv](iv.md) also strips the archives in xo/blitz's per-platform
  module, which fixes the aarch64-darwin build (macos-arm64's `libblitz.a`
  carries bitcode; linux-amd64's archives do not).
- **Update**: [Cognee](cognee.md) builds its 1.6.11 backend from the pinned
  `kriswill/cognee` fork for the Ladybug graph-writer ownership fix. Frontend,
  Hermes plugin, and other Python dependency pins are unchanged.

## 2026-11-27

- **Update**: [Cognee](cognee.md) keeps the Python that runs inside the
  backend (admin router, dual listener, their tests) under
  `flakes/cognee/backend/`, apart from the flake's Nix files. The dual-listener test, which no check
  ran before, is now `checks.cognee-dual-listener`.

- **Update**: [Cognee](cognee.md) ships the dashboard's API keys, document
  reader and release notes as source overlays with their own tests, like
  Manage Users, in place of three patches. Upstream files are edited only at
  one-line `substituteInPlace` seams and no upstream test is edited. Two
  small patches remain (sign-in form, narrow top bar).

- **Update**: [Cognee](cognee.md) turns Manage Users into account
  administration (create, superuser, deactivate, passwords, API keys, dataset
  access, tenants and roles, delete) behind a superuser-session-only router
  with self and last-superuser guardrails. The dashboard half ships as a
  source overlay, not a patch.

- **Update**: [Cognee](cognee.md) adds a read-only Manage Users page with a
  superuser-only instance inventory and no credential values.

- **Update**: [Cognee](cognee.md) pins the API and dashboard to 1.6.11,
  keeping the existing FastEmbed model and downstream dashboard patches.

- **Update**: [hermes-agent](hermes-agent.md): bumped `v0.23.0` → `v0.23.4`
  (ported upstream's npm → pnpm 12 workspace build migration, registered
  PM-pinned `pnpm` 12.15.0 in the sealed tool store so `hermes pm doctor`
  passes, pinned `aarch64-darwin`'s `fetchPnpmDeps` hash in `nix/lib.nix`
  while preserving upstream's `x86_64-linux` drv, refreshed
  `tui-terminal-breadcrumbs.patch`, switched `terminalBreadcrumbs.ts` to
  root's `js-yaml` under pnpm's strict `node_modules`, and dropped unused
  `nix/node-gyp-11-4-0.nix`).

- **Update**: The [Cognee](cognee.md) dashboard opens text memories and documents from the dataset list in a read-only viewer.

## 2026-11-26

- **Update**: [Cognee](cognee.md) omits the optional GLiNER/Transformers stack. Local FastEmbed embeddings and LLM graph extraction remain available.

- **Update**: [Cognee](cognee.md) packages its matching Next.js dashboard
  with a pinned npm cache and local font assets.

- **Creation**: [Cognee](cognee.md) adds a locked Apple Silicon runtime and reusable nix-darwin module.

- **Update**: [herdr](herdr.md): `programs.herdr-core.askpass` only installs `herdr-askpass` now; `SUDO_ASKPASS` goes in the agent's env, because Homebrew adds `-A` to every sudo whenever it's set.

- **Update**: [herdr](herdr.md): added `herdr-askpass` (`programs.herdr-core.askpass`, enabled on every Mac), the `SUDO_ASKPASS` that asks in a Herdr dialog through the new `herdr-askpass` mod (hosted as a float in the `personal` layout); see [the decision](../decisions/herdr-askpass-sudo-where-you-are.md).

## 2026-11-24

- **Update**: [ai-usage](ai-usage.md): wired SOPS-backed Google Cloud BigQuery billing (`modules/hosts/ai-usage-gcp.json` encrypted to `k`, `mini`, `nebula`, and `SOC-Kris-Williams`; installed at `/run/secrets/ai-usage-gcp-{config,credentials}` owned by the collector user `0400`) into `antigravity` — shows Google-reported net charges only (no spending cap or Budgets API) and `"Waiting for Google billing data"` until the export table exists and is populated, enabled the `ai-usage` launchd agent on `mini` and `SOC-Kris-Williams`, and updated the `herdr-app` `ai-usage` mod (`gemini.svg` + dollar-only/pending rendering).

## 2026-11-21

- **Creation**: [fastfetch](fastfetch.md): the fastfetch wrapper, its
  `kitten` shim for Herdr panes and one module for both OSes, moved out of
  `lib/` and the module twins into `flakes/fastfetch`. The module wraps the
  host's own `pkgs.fastfetch` and installs nothing. With the shim text held
  the same, nebula's wrapper derivation changed by `NIX_MAIN_PROGRAM` alone.
  Its check found a hang in the shim on the first run.

## 2026-11-20

- **Update**: [battlenet](battlenet.md): new `battlenet-wow-backup` tool and
  `programs.battlenet.wowBackup` options (a `wow-backup` user timer); see
  [the decision](../decisions/wow-settings-backup-from-prefix.md).

- **Update**: [nixploit](nixploit.md): each run now waits up to 2 minutes for
  a connection before upstream's steps. The persistent timer fired at resume
  from suspend, before DNS was back, and failed the unit three days running.

- **Update**: [herdr](herdr.md): new `herdr-md` package and `programs.herdr-md`
  option: the herdr-md markdown viewer mod and `mdh`, pinned upstream plus
  our Linux patch, built by bun into one `main.js` and one `render.js`; see
  [the decision](../decisions/herdr-md-store-build.md).

## 2026-11-19

- **Creation**: [pam-tid-gate](pam-tid-gate.md), a sub-flake: a PAM module
  that sends sudo to the password under sshd, at a locked screen, with no
  console session, after 300 s without local input, or while Universal
  Control is linked, and otherwise forwards to `pam_tid`; plus a CLI that
  prints the decision. See [the decision](../decisions/sudo-touchid-gate.md).

## 2026-11-18

- **Update**: [herdr](herdr.md): new `herdr-open` package and
  `programs.herdr-core.browser` option (`BROWSER` for the core and shells on
  both OSes); see
  [the decision](../decisions/herdr-open-links-where-you-are.md).

## 2026-11-13

- **Update**: [ai-usage](ai-usage.md): remove retired Herdr watcher references; the work statusline keeps its cached spend visible inside Herdr.

## 2026-11-09

- **Update**: [hermes-agent](hermes-agent.md): bumped to v0.23.0 (webapp
  bundle, pm-pinned tools, patched patchelf), builds on aarch64-darwin, and
  exports a nix-darwin module with a Seatbelt sandbox.

## 2026-11-05

- **Update**: [herdr](herdr.md): darwin builds of herdr-core and herdr-app
  no longer run the bundle's binary (`versionCheckHook`), since that adds
  `com.apple.macl` and nix then can't register the output; the version is
  checked against the bundle's `Info.plist` instead.

## 2026-11-04

- **Update**: [hermes-agent](hermes-agent.md): patch the Ink TUI's missing
  terminal breadcrumbs, restoring Herdr status routing without a gateway
  plugin or changes to the user's model settings.
- **Update**: [herdr](herdr.md): retire nebula's Meslo `font` override now
  that Braille uses sprites; distinguish this config change from a fresh
  visual row-spacing check.

## 2026-11-03

- **Update**: [battlenet](battlenet.md): a join (`runinprefix`) now inherits
  the running session's DXVK/VKD3D-Proton/NVAPI DLL overrides, which Proton
  only adds during prefix setup; without them a joined Battle.net started WoW
  `_forever_` on wined3d + llvmpipe (software rendering, all CPU cores).

- **Update**: [herdr](herdr.md): `herdr-update-check --json`, and
  `services.herdr-update-check.finalPackage` (the check with the configured
  versions) on PATH and in both schedulers, for the new herdr-updates mod
  ([decision](../decisions/herdr-updates-mod.md)).
- **Update**: [herdr](herdr.md): core 0.1.16 → 0.1.17 and app 0.1.11 →
  0.1.12 (`update.ts`). App 0.1.12 ships the Braille sprite renderer
  (live check pending the switch). On macOS, core 0.1.17 starts through a
  one-shot launchd job and keeps `--hc-launchd` as its argv, so
  herdr-update-check's stale-core match accepts it. Fixed that check's
  stale-window version capture, which never matched.

## 2026-11-02

- **Update**: [battlenet](battlenet.md): `battlenet-threads`, a read-only
  report of a running game's threads (affinity, thread counts, sampled
  CPU and core placement next to the preferred-core ranking), on PATH with
  the launcher. Measured on nebula: no WoW thread pinned narrower than the
  process, Wine stubs `ThreadIdealProcessor`, and the scheduler favours the
  V-Cache CCD's higher-ranked cores (findings in the sub-flake README).

## 2026-11-01

- **Update**: [hermes-agent](hermes-agent.md): register PM-pinned tool artifacts
  with immutable digest-bound receipts (including node/npm), eliminating false
  missing ffmpeg/ripgrep reports without suppressing integrity checks.
- **Update**: [hermes-agent](hermes-agent.md): repair writable bundled/optional
  skill copies from immutable Nix sources, preserving custom edits and symlink
  targets; migrate the stale Herdr plugin entry without dropping other plugins.
  Local runtime fixes now intentionally diverge from upstream derivation parity.

- **Update**: [herdr](herdr.md): record Braille row gaps in app 0.1.11,
  the pending upstream cell-sized sprite renderer, and the release check
  showing app 0.1.11/core 0.1.16 still current; leave Nix pins unchanged
  until a release includes the fix, then verify it in a live pane.

- **Update**: [ai-usage](ai-usage.md): simplify the widget to usage bars,
  disable local estimates, and support daily and code-review limit windows.
- **Update**: [ai-usage](ai-usage.md): reflect the $100 Pro upgrade, use a
  plan-neutral ChatGPT title, and display the live `prolite` tier as Pro.
- **Update**: [ai-usage](ai-usage.md): Codex-managed token renewal, visible
  zero credit balances, and labeled local API-equivalent dollar estimates;
  regression tests cover cumulative counters, fork deduplication and renewal.
  Diagnosed host k's stale card as an uninstalled/non-running collector.
- **Update**: [ai-usage](ai-usage.md): a `hermes` provider (Hermes'
  session-log estimate); the Anthropic API card is off, since an individual
  Console org gets no Admin API reports (findings in the doc).
- **Creation**: [ai-usage](ai-usage.md): Bun collector for Claude Max
  limits, Anthropic API cost (Admin API) and ChatGPT's Codex limits, with a
  terminal view; drawn in herdr-app by the `ai-usage` mod
  ([decision](../decisions/ai-usage-collector-daemon.md)).
- **Update** — [herdr](herdr.md): `herdr-app-unwrapped` and `herdr-app`
  build on `aarch64-darwin` (upstream's signed `Herdr.app`, no fixup);
  `update.ts` pins the macOS app target; `herdr-update-check` resolves
  running executables with `lsof` on macOS.

- **Update**: [hermes-agent](hermes-agent.md): the module's herdr option is
  a Herdr integration in TypeScript (`nix/herdr/`), not herdr's plugin
  ([decision](../decisions/hermes-herdr-integration-shell-hook.md)).
- **Update**: [herdr](herdr.md): `herdr-app-wrap.nix` gains `pinCore`
  (`HERDR_CORE_DIRS`); the environment-leak gotcha now covers the PATH Herdr
  prepends ([decision](../decisions/herdr-app-pin-core-dir.md)).
- **Creation**: [herdr](herdr.md), the umbrella sub-flake for everything
  herdr:
  - the TUI from our fork (`herdr-cli`, formerly the root `herdr` input),
    and [herdr-nav](herdr-nav.md);
  - upstream's prebuilt herdr-core (`hc`, Linux + macOS) and Herdr desktop
    app (Linux), pinned in `sources.json` and bumped by `update.ts`;
  - `herdr-update-check` (Linux + macOS);
  - NixOS and nix-darwin modules.

  [Decisions](../decisions/herdr-umbrella-subflake.md):
  [release builds over source builds or caches](../decisions/herdr-app-release-repack.md).
- **Update**: [herdr-nav](herdr-nav.md) moved from `pkgs/` into the herdr
  sub-flake, and its `pkgs.herdr-nav` overlay is gone.

## 2026-10-31

- **Update**: [nrs](nrs.md) calls `dix diff /run/current-system "$out"`.
  The nixpkgs bump to `1c89083` brought dix 3.0.0, which needs the `diff`
  subcommand and rejected the old bare form (`unknown subcommand
  '/run/current-system'`). Because a dix failure is only a warning, every
  nrs run since switching to that system went on without a package diff.

## 2026-10-29

- **Creation**: [hermes-agent](hermes-agent.md), the sub-flake that builds
  Hermes Agent from a trimmed copy of upstream's `nix/` (package + single-owner
  NixOS module) against the pinned v0.22.5 source
  ([decision](../decisions/hermes-agent-vendored-nix.md)).

## 2026-10-28

- **Update**: [battlenet](battlenet.md): the session scope upholds its
  confinement units (`Upholds=`, not `Wants=`), and the root oneshot's
  script moves to `battlenet-confine-nix.sh`, which accepts only `none` or
  the online CPUs outside `cpus`. The launcher also survives SIGPIPE while
  stopping a session, leaves a target alone when systemd can't list the
  sessions, and checks for refusals before probing the CPU list.

## 2026-10-27

- **Update**: [battlenet](battlenet.md)'s confinement moves into systemd:
  the package ships `battlenet-confine@.service` (user, `StopWhenUnneeded=`,
  wanted by each session scope) and `battlenet-confine-nix@.service`
  (system). The launcher probes and starts scopes only for commands that
  start Wine, keeps going when the terminal closes mid-stop, and tells a
  confined shell apart from an invalid CPU list.

## 2026-10-26

- **Update**: [battlenet](battlenet.md)'s launcher can confine user slices
  to the CPUs outside the session's (`confineSlices`, `BATTLENET_CONFINE`)
  and runs every Wine-starting invocation in a `systemd-run --scope` in
  `battlenet.slice`. The README's "CPU pinning" section gains "Keeping other
  work off those CPUs".

- **Creation**: [replace-dependencies](replace-dependencies.md), a sub-flake
  with a patched copy of nixpkgs' `replaceDirectDependencies` (bare-hash
  rewrite from PR #579409, filesystem rewrite so renamed entries can't unsort
  a NAR, package identity for scanners). It exposes an overlay, a NixOS
  module and one regression check per fix. It moved out of
  `modules/hosts/nebula/` so it can be shared; nebula's system output path
  is unchanged.

## 2026-10-25

- **Creation**: [btop](btop.md), a Linux-only patch overlay. The CPU box
  colours the core labels of the CPUs sharing the largest L3 (nebula's
  V-Cache CCD, `0-5,12-17`) in the Cached meter's colour; upstream btop has
  no cache-topology display.

- **Update**: [battlenet](battlenet.md) derives `WINE_CPU_TOPOLOGY` from
  `cpus`. Affinity alone didn't hold: WoW set "all processors" (24 CPUs as
  Wine reported them), and 76 of its 99 threads left the pinned CPUs.

- **Update**: [battlenet](battlenet.md) can pin the session to a CPU list
  (`cpus` / `BATTLENET_CPUS`, via `taskset`). The README has a "CPU pinning"
  section: Wine still reports all host CPUs unless `WINE_CPU_TOPOLOGY` is set.

- **Update**: [battlenet](battlenet.md)'s `environment` values are defaults, so
  a variable set for one run wins. The README has a "Native Wayland" section.

- **Update**: [battlenet](battlenet.md) defaults its prefix to
  `$XDG_DATA_HOME/battlenet` (it was `~/Games/battlenet`). The README explains
  how to move a Steam or umu prefix out of Steam. [wowup](wowup.md) points at
  WoW in that prefix.

- **Update**: [battlenet](battlenet.md)'s README documents what WoW runs on.
  Each layer comes from a logged WoW session (vkd3d-proton, DXVK 3.1.1,
  DXVK-NVAPI 0.9.2, winepulse, winebus with SDL3, fsync), along with the
  log lines that are normal for it and how to collect the logs.

- **Update**: [battlenet](battlenet.md) adds `libvdpau`. Proton's bundled
  ffmpeg links it, and without it `winedmo` (Wine's Media Foundation decoder)
  couldn't load ffmpeg. A loader trace of a full Battle.net session found it;
  Proton's log didn't. Every bundled library's dependencies now resolve.

- **Update**: [battlenet](battlenet.md) runs a copy of the Proton tree
  without GE-Proton's bundled libxkbcommon/libxkbregistry. That copy shadowed
  nixpkgs' newer one and made nixpkgs' SDL3 fail to load ("Failed loading
  SDL3 library."), so Wine's controller driver had no SDL backend.

- **Update**: [battlenet](battlenet.md) keeps one wineserver per prefix
  ([decision](../decisions/battlenet-one-wineserver.md)). The sandbox shares
  the host's `/tmp`. A host-side `battlenet` now finds the prefix's
  wineserver in any sandbox: it joins with `runinprefix`, refuses a server it
  can't reach, and `kill` stops Wine across sandboxes. `battlenet-proton` runs
  Proton inside the FHS. The invocation that starts a session owns it, so
  Ctrl-C now stops Battle.net instead of only Proton's wrapper.

- **Update**: [battlenet](battlenet.md) adds the libraries that Steam's
  container would otherwise supply (FreeType, Fontconfig, the X11
  extensions, audio, SDL2, libgcrypt) in 32 and 64 bits. The first real
  `battlenet install` showed the 32-bit installer couldn't find FreeType.
  Xalia is now off by default.

- **Creation**: [battlenet](battlenet.md), the `flakes/battlenet/` sub-flake.
  It runs Battle.net in nixpkgs' GE-Proton inside `steam.buildRuntimeEnv`,
  without Steam or umu, and installs it into a configurable prefix on first
  run ([decision](../decisions/battlenet-runtime-install.md)).

- **Update**: [nixploit](nixploit.md) adds
  `services.nixploit.rescanOnSwitch`, an `X-Packages` hash on
  `nixploit.timer` that rescans after a switch that changes the installed
  packages ([decision](../decisions/nixploit-rescan-on-switch.md)).

- **Creation**: [nixploit](nixploit.md), the `flakes/nixploit/` sub-flake. It
  wraps manic-systems/nixploit (pinned as its `upstream` input), and carries
  the HTML report viewer and its renderer and graph collector, which moved in
  from `modules/hosts/nebula/`. It exposes `packages.<linux>.{nixploit,
  nixploit-report, nixploit-report-graph}` and `nixosModules.{nixploit,
  default}`, which add `services.nixploit.report.{enable,readers}` to
  upstream's module. The root re-exports the packages and module.

## 2026-10-24

- **Update**: [nrs](nrs.md) is the renamed nrs2 (`pkgs/nrs.{nix,sh}`,
  `overlays/nrs.nix`, `pkgs.nrs`); it replaced nh.
- **Update**: [apple-container](apple-container.md). The runtime drift check
  stays quiet unless launchd still has the old apiserver loaded (it checks the
  `user` and `gui` domains). It had fired on every activation because the
  apiserver plist outlives the runtime.
- **Deprecation**: xpad-noone. The TEMPORARY overlay `overlays/xpad-noone.nix`,
  its `flake.overlays` registration and its catalog doc are removed.
  snowglobe-factory a618d543 (2026-10-23) dropped `hardware.xone.enable` from
  the gaming profile, so nothing builds xpad-noone any more, and nebula has no
  Xbox controller to need it. nebula's toplevel `.drv` is identical with and
  without the overlay.
- **Creation**: [nrs2](nrs.md), `pkgs/nrs2.{nix,sh}`, surfaced as
  `pkgs.nrs2` by `overlays/nrs2.nix`. It is one `writeShellApplication`
  script for NixOS and nix-darwin, behind the [nrs2 modules](../modules/nrs.md).
- **Deprecation** — nix-output-monitor: removed
  `overlays/nix-output-monitor.nix`, its `flake.overlays` registration, the
  dev-shell re-import in `modules/dev.nix` (back to plain `pkgs`), and the
  catalog doc. nixpkgs now applies upstream nom commit d48ff79, which parses
  unknown activity types as `OtherType` (handled as `Unknown`) and unknown
  result types as `OtherResult` instead of failing, the same fix as the
  2026-10-01 overlay (maralorn/nix-output-monitor#309). The patch rewrote the
  `fail` lines the overlay's `--replace-fail` targeted, so the overlay broke
  the build as its header said it would.

## 2026-10-23

- **Creation** — xpad-noone (removed 2026-10-24): TEMPORARY overlay via
  `kernelPackagesExtensions` backporting NixOS/nixpkgs#576469. nixpkgs now
  signs out-of-tree kernel modules with kmodigest during `modules_install`,
  and the module aggregator expects a `<module>.ko.cer` per external module;
  xpad-noone (enabled by `hardware.xone` through snowglobe's gaming profile)
  installed its `.ko` with a plain `install`, so `linux-7.3-modules` failed on
  the missing cert. Delete once the nixos-unstable lock contains ffcd595.

## 2026-10-11

- **Deprecation** — diffnav: removed `overlays/diffnav.nix`, its
  `flake.overlays` registration, and the catalog doc. nixpkgs' diffnav 0.13.0
  restyled the diff-pane footer pill on top of a bubbletint theme
  (`ui.theme`, default `tokyo_night`), so the 2026-09-23 `postPatch` no longer
  matched (`Foreground(lipgloss.White)` is gone) and broke the nebula build.
  No patch is needed any more: `home/diffnav` now sets
  `ui.theme: kanagawabones`, and bubbletint's kanagawabones keeps ANSI 8 dark
  (`#3c3c51`), so the pill reads fine regardless of the terminal palette.

## 2026-10-02

- **Creation** — [slack-leave-devopsinc](slack-leave-devopsinc.md): bash CLI
  + "Leave devopsinc Channels.app" (binary-wrapper bundle executable) that
  leaves every Slack `devopsinc-N` (N >= 1000) incident channel via the Web
  API, token from the login Keychain. Replaces Kris' AppleScript UI driver;
  see [the decision](../decisions/slack-leave-devopsinc-api.md).

## 2026-09-30

- **Deprecation** — rtk: removed `pkgs/rtk.nix`, `overlays/rtk.nix`, the
  `packages.<system>.rtk` export, and the catalog doc.

## 2026-09-23

- **Creation** — diffnav patch overlay (removed 2026-10-11, see above): diffnav 0.12.0 hard-codes
  its diff-pane footer pill as ANSI 7 on ANSI 8, unreadable under our
  kanagawabones palette (8 lifted to `#a6a69c`); `postPatch` flips the text to
  ANSI 0. diffnav has no theme config, so a source patch is the only lever.
  Same change: the `home/diffnav` stow package (`hideHeader: true`) now also
  deploys on darwin — diffnav reads `~/.config/diffnav/config.yml` on macOS.

## 2026-09-15

- **Fix** — [podman](podman.md) 6.1.1: the fetchzip hash committed with the
  bump was wrong (upstream asset unchanged); corrected to the real hash after
  the weekly flake-update CI failed on the FOD mismatch.

## 2026-09-13

- **Removal** — git-yazi overlay retired: nixpkgs' `yaziPlugins.git` snapshot
  (0-unstable-2026-09-01) reached the upstream commit the overlay pinned, so
  `overlays/git-yazi.nix` and its `modules/overlays.nix` line are gone.

- **Update** — version bumps: rtk 0.45.0 → 0.49.0, [kitten](kitten.md)
  0.42.2 → 0.48.2, [wowup](wowup.md) 2.22.0 → 2.23.1, [podman](podman.md)
  6.0.0 → 6.1.1 (darwin remote client), [iv](iv.md) 0.7.2 → 0.17.3 — iv now
  builds with `buildGo127Module` (go.mod requires 1.27) and `proxyVendor`,
  because xo/magic and xo/blitz ship prebuilt static archives that
  `go mod vendor` strips; its decode tests need network, so `doCheck = false`.

- **Creation** — [system-update-report](system-update-report.md): cross-platform
  bun CLI rendering an HTML report of `nvd diff` (booted/previous vs current
  generation) plus the latest flake.lock commit; on the dev-shell PATH.

## 2026-08-30

- **Update** — [dotbar](dotbar.md): the herdr indicator no longer strips
  its ANSI colors — `dotbar-usage` output renders inline through the fork's
  `ansi = true` command entry ([ANSI tab-bar entries
  decision](../decisions/herdr-ansi-tab-bar-entries.md)).

- **Update** — [dotbar](dotbar.md): noted its consumers — the Claude Code
  statusline's dense context bar and the herdr tab-bar usage indicator
  ([decision](../decisions/herdr-usage-tab-indicator.md)).

- **Creation** — [dotbar](dotbar.md): braille-dot progress bar CLI from the
  tlehman/dotbar flake input (pinned to the nix-flake PR head, tlehman/dotbar#1).
  No `pkgs/` file — an inline overlay in `modules/overlays.nix` re-exports the
  input's package (ccglass pattern); installed via
  `modules/darwin/user-packages.nix` and nebula's `users/k/default.nix`.
- **Creation** — git-yazi (retired 2026-09-13): catalog entry backfilled by
  `okf scaffold` for the pre-existing TEMPORARY `overlays/git-yazi.nix`.

## 2026-08-02

- **Change** — [kitten](kitten.md): now cross-platform (adds a linux-amd64
  prebuilt source) and installed on [nebula](../hosts/nebula.md)
  (`environment.systemPackages`). Restores fastfetch's `kitty-icat` PNG logo,
  broken since `907cf90` removed the full `kitty` package that had been
  supplying `kitten`; the macOS merge `76a05ff` had also swapped the logo
  `source` to the Apple `logo.png` — both reverted. Herdr finding recorded in
  `docs/fastfetch.md`: no image logo can render inside herdr (no pixel-size
  reporting). Registration moved out of the darwin-only guard in
  `modules/packages.nix`.

- **Deprecation** — `overlays/lact-libdisplay-info.nix`: deleted per its own
  header's exit condition — the nixpkgs bump to `148bab9` (commit `25f9332`)
  carries upstream's `libdisplay-info_0_3` pin (`3ee083c2`), and lact's
  `package.nix` no longer accepts a `libdisplay-info` argument at all, so the
  override had gone from redundant to eval-breaking on
  [nebula](../hosts/nebula.md). Doc removed with the overlay.

## 2026-07-28

- **Update** — [herdr-nav](herdr-nav.md): JSON is parsed with `jq` instead of a
  greedy `sed` regex, keypresses are serialised behind an `mkdir` lock, and the
  vim test excludes `--headless`/`--embed` processes and matches on
  `argv0`/`argv[0]` basenames rather than the 15-character-truncated `name`.
  `foreground_processes` is the whole process group, so daemon children of the
  foreground job (LSP hosts, MCP servers) previously matched like an editor.
  Documents the residual gap honestly — herdr exposes no ppid — and the
  exit-status contract that lets `config.toml` chain a
  `|| … pane focus --current` fallback for the window where the stow-deployed
  binding is live but the binary has not been rebuilt yet.

- **Creation** — [herdr-nav](herdr-nav.md): `writeShellApplication` shim bound
  to `ctrl+h/j/k/l` in herdr's `config.toml`, giving herdr the vim-aware pane
  switching tmux gets from `is_vim` + `if-shell`. Inspects `herdr pane
  process-info --current` and either `send-keys` the chord to a vim-running
  pane or moves pane focus. Installed alongside herdr on both OSes; see the
  [decision record](../decisions/vim-aware-pane-navigation.md).

## 2026-07-19

- **Creation** — rtk: `rustPlatform.buildRustPackage` for
  [rtk-ai/rtk](https://github.com/rtk-ai/rtk) v0.43.0, a CLI proxy that
  filters dev command output to cut LLM token usage. Pinned via
  `fetchFromGitHub` (not a flake input — no fork, all deps from crates.io) with
  `cargoLock.lockFile` reading the crate's own `Cargo.lock` directly.
  `doCheck = false`: its integration tests shell out to git/docker/aws/etc.
  and expect a live tool-populated environment.

- **Update** — rtk: cross-linked the
  [nix/direnv custom filters decision](../decisions/rtk-nix-direnv-filters.md).

## 2026-07-18

- **Update** — [ccglass](ccglass.md): bumped 1.0.0 → 1.1.2 (`fork.patch`
  still applies cleanly; hardcoded `VERSION` literal and both hashes
  updated). Gotcha reconfirmed: bumping the tag without touching `src.hash`
  "succeeds" by silently reusing the cached old source (fixed-output
  derivation) — the first green verify was v1.0.0 code labeled 1.1.2; forcing
  `lib.fakeHash` surfaced the real hashes. All driver checks pass on true
  1.1.2 (version, MCP tools, embedded dashboard assets).

- **Update** — [gh-op](gh-op.md) /
  [op-service-account-token](../decisions/op-service-account-token.md): the
  wrapper's token read moved `op://Private/…` → `op://Automation/…` and now
  prefers `OP_SERVICE_ACCOUNT_TOKEN` from `/run/secrets/op-sa-token` (scoped
  per-read, not exported to gh), falling back to interactive desktop-app
  auth, then hosts.yml. Rotation procedure (90d) documented in the doc.

## 2026-07-11

- **Update** — [gh-config](gh-config.md): `capture`/`diff` now
  normalize the YAML through yq-go (2-space indent, comments/quoting kept)
  instead of copying/comparing verbatim. gh versions disagree on mapping
  indent when rewriting the live file, so verbatim snapshots flip-flopped
  2sp↔4sp across machines (`db80257` and `9873982` accepted opposite
  rewrites). Snapshot is now canonical-format and byte-stable across
  repeated captures; `restore` unchanged. Same day, the zsh `y` yazi
  wrapper (`727b0fb`) learned to recover real dirs from virtual
  `search://<keyword>//<dir>` cwd URLs and to never cd to a non-directory.

- **Creation** — `overlays/ld64-lld.nix` (TEMPORARY): the pinned nixpkgs'
  cctools ld64 1010.6 SIGTRAPs ("Trace/BPT trap: 5") while linking kitty
  0.47.4, vfkit 0.6.3, and starship 1.26.0 on aarch64-darwin — hydra has no
  cache entries for them, so every darwin rebuild fails. The root fix sits
  on staging (NixOS/nixpkgs#536365); master carries per-package
  `-fuse-ld=lld` workarounds (kitty `83cc719d53`, vfkit `559ebc0633`,
  starship `883e799eb2`) that have not reached nixos-unstable (HEAD
  `0bb7ec5`, 2026-07-08). The overlay replicates each workaround
  byte-identically, so kitty and vfkit hash-match hydra's builds and are
  fetched from cache instead of compiled. Inert on Linux
  (`lib.optionalAttrs isDarwin` → empty set; nebula cross-eval verified).
  DELETE the overlay and its `modules/overlays.nix` line at the first
  flake.lock bump that builds all three without it.

## 2026-07-05

- **Update** — [okf](okf.md): the nix package no longer ships the
  test suite (`test/` and `viz-app/*.test.ts` excluded from the runtime
  fileset; a separate full-tree fileset feeds `checks.test`) — bun's test
  scanner follows the `result` symlink `nix build` leaves in the flake
  root, so `bun test` ran a stale store copy of the whole suite alongside
  the local one (24 files instead of 12, doubled counts). The check
  sandbox also gains git, matching the runtime wrapper's PATH: the
  gitProvider tests (evil-merge dating, auto-selection) now run there
  instead of skipIf-skipping, and the one unguarded git-dependent test
  (explicit-git error message) no longer fails git-less.

## 2026-07-04

- **Update** — [okf](okf.md): `okf viz` now bakes a build-time
  size breakdown into the page and shows it in an About modal, opened by
  the sidebar `?` button (now right-aligned in the header and enlarged;
  it replaces the old hover pop-over — the about text lives in the modal,
  dismissed by ✕, Escape, or clicking outside). viz.ts
  measures each section as the exact UTF-8 bytes written into the output
  (concept nodes, edges, embedded files, dir listings, viewer JS/CSS) and
  embeds a `stats` blob in the `#data` JSON. `totalBytes` is
  self-referential — the blob sits inside the file it measures — so the
  page is assembled with a `0` placeholder and the real total solved by
  fixed point on its digit count, then verified against the emitted byte
  length (mismatch aborts the build). First cut compared JS string
  length; the bundle's multi-byte characters made it lie by ~9 KB —
  `Buffer.byteLength` everywhere now, and the CLI summary line reports
  true bytes too. New `AboutModal.svelte`: largest-first table with
  counts/size/share, a derived "page shell & metadata" remainder row so
  rows always sum to the total, and a `Generated` stamp honoring
  `display.date-format`; pre-stats embeds render the modal without the
  table. 7 new tests (296 total).

- **Update** — [okf](okf.md): post-review fixes on the
  generalization PR. Three bugs: collect-tier `output` templates now
  reject `{repo}`/`{description}`/`{description-sentence}` at config load
  (they were expanded before those values existed, silently emitting
  filenames like `widget-{description}.md`); `validate` now flags an empty
  array as an empty required field (arrays are truthy, so the falsy check
  passed `tags: []`); `repoNameFromUrl` drops explicit ports (a manual
  `[vcs] url` with `:8080` corrupted the header name). Plus: git-missing
  vs not-a-repo error messages distinguished again, `[vcs]` non-table
  self-validated, `isObj`/`fieldIn` and the placeholder regex now shared
  single copies, none-provider directory dates memoized, dead exports
  trimmed. Three new regression tests (289 total).

- **Update** — [okf](okf.md): new `okf init [--dir=<d>]`
  bootstraps a fresh workspace (commented starter okf.toml + bundle
  skeleton; never overwrites, no-op when initialized), and `okf help` is
  now config-aware — the bundle dir, viz output path, and the profile-doc
  pointer derive from the workspace's okf.toml via a quiet loader (a
  broken config can never break help). The repo-specific skill pointer
  left the footer.

- **Update** — [okf](okf.md) +
  [okf-profile](../okf-profile.md): validation policy moved from
  code into `okf.toml [profile]` (`required-fields` — `type` always
  enforced, `recommended-fields`, `reserved-files`, `rooted-links`,
  `repo-links`). Defaults reproduce the previous hardcoded
  `RESERVED`/`PROFILE_FIELDS` behavior exactly (this repo's okf.toml sets
  nothing); other bundles can now tune the profile without touching okf.
  New pure-normalizer tests in `flakes/okf/test/config-cli.test.ts`.

- **Update** — [okf](okf.md): all four commands now read their
  config through one shared strict loader (`flakes/okf/config-cli.ts`);
  `bundle.dir` is honored everywhere (previously `validate`/`index`/
  `scaffold` hardcoded `knowledge/` while only `viz` respected the config).
  Behavior change: a malformed config file now fails every command loudly
  instead of being ignored by the non-viz commands. First step of the okf
  generalization arc (decision record lands with the `okf.toml` rename).

- **Update** — [okf](okf.md): `okf viz` detail-panel dates are now
  human-friendly, driven by a new `display.date-format` in `okf-viz.toml`
  (`"iso"` default = as written, `"us"` "Jul 3, 2026", `"international"`
  "3 Jul 2026"; this repo sets `"us"`). Applies to date-shaped frontmatter
  values (full-match only — prose containing a date is untouched) and the
  file/dir "last commit" rows. Formatting reads the literal Y-M-D, never a
  `Date()` timezone conversion, so `2026-07-04T00:00:00-07:00` shows Jul 4
  for every viewer (helper: `flakes/okf/viz-app/dates.ts`).

- **Update** — [podman](podman.md),
  [podman-desktop](../modules/podman-desktop.md): both upgraded from stubs to
  the quality bar. New load-bearing context: the primary workload is
  **minikube's podman driver for work Kubernetes** (minikube itself is not
  nix-managed; k9s rides along per host). podman gains the packaging
  rationale summary (FOD of the official darwin_arm64 zip, dontFixup for
  the adhoc signature, bundled vfkit/gvproxy, applehv-over-libkrun
  backend), podman-desktop the thin-module explanation (`/libexec`
  pathsToLink because `os.Executable` isn't symlink-resolved) and the
  settings.json stow-with-git-filter twist (in-place rewrite, verified
  live symlink, contrasted with
  [snapshot-synced configs](../patterns/snapshot-synced-configs.md)). Both
  cite official sites + the minikube podman-driver docs and link the
  enabling hosts.

- **Update** — viz header now says what the page is: the sidebar h1 reads
  "`owner/repo` OKF viz" (derived in `buildModel` from the embedded GitHub
  `repoUrl` via `repoNameFromUrl`; falls back to "knowledge/ OKF viz" without
  an origin) with a small focusable (?) whose hover bubble explains the bundle
  and links the OKF spec, and the document `<title>` matches
  ("kriswill/dotfiles — OKF knowledge graph"). Verified by 177 bun tests
  (3 new: repoName derivation + Sidebar header/fallback mounts) and
  `okf viz --check`.

## 2026-07-03

- **Update** — viz filter UX, phase D (pinned sidebar tree), on top of phases
  A–C. Selecting a concept now pins it at the top of the sidebar list with
  its linked concepts nested beneath by hop distance — direct links one
  indent in, 2-hop isolation adds a second level, and with isolation off a
  divider separates the remaining visible concepts (flat, alphabetical) —
  replacing the flat alphabetical reshuffle that let the focused node float
  around under filter changes. The nesting is a deterministic BFS tree
  (`conceptTree`/`treeIds` in `viz-app/data.ts`): each node attaches to its
  alphabetically-first previous-layer neighbor (title then id tie-break),
  siblings sort alphabetically, filtered-out intermediates are spliced out
  with their visible descendants promoted to the nearest visible ancestor,
  and the anchor stays pinned even when it fails the active filters. Rows
  connect dot-to-dot with quarter-circle CSS elbows (border-radius
  pseudo-elements on the row wrappers, no SVG) in each child row's own type
  color, plus muted `color-mix` rails continuing to later siblings — the
  first `{#snippet}`/recursive-render use in the viewer. Anchored on
  `focusedConcept`, so the pin survives file/dir views (isolation suspends
  there and the layout falls back to direct-links + rest). `visibleSorted`
  is untouched (sidebar counter and existing tests unaffected); a new
  `listing = { tree, rest }` derived feeds `ConceptList` only. Verified by
  174 bun tests (16 new across data/state/components), `okf viz --check`,
  and a headless-Chrome drive (structural snapshots at off/1-hop/2-hop +
  light/dark close-ups of the connector geometry).

- **Creation** — [gh-op](gh-op.md) overlay: on Linux, gh is wrapped
  to source `GH_TOKEN` from 1Password at runtime (`op read` of the "GitHub gh
  CLI token" item), and the plain-text oauth token was removed from
  `~/.config/gh/hosts.yml` (`gh auth logout`) — no gh secret at rest on
  nebula's unencrypted disk. One wrapper covers both the CLI and git's
  `!gh auth git-credential` helper; darwin passes through untouched. `op` is
  called by bare name so it resolves to the NixOS setgid wrapper.

- **Creation** — gh's `config.yml` moved from the stow tree (`home/gh/`,
  deleted) to the `config/` snapshot pattern with a new
  [gh-config](gh-config.md) CLI (capture/restore/diff), because gh
  rewrites its config via atomic rename — the same save pattern as
  Helium/Noctalia — which had broken the stow link and silently skipped the
  gh package on every rebuild. First cross-platform snapshot app: the CLI
  ships via the [git](../modules/git.md) twins on both OSes; `hosts.yml` (auth)
  stays untracked. Fresh machines run `gh-config restore` once.

- **Update** — viz filter UX, phase C (platform axis), on top of phases A/B.
  A segmented `all | darwin | nixos` control below the legend filters the
  graph by which OS a concept applies to; `darwin` shows darwin + dual +
  neutral concepts (hiding nixos-only), `nixos` the mirror, `all` everything —
  composed via AND with the type/search/neighborhood filters, riding the URL
  as `?os=darwin|nixos`. The platform of each concept is **derived from repo
  structure**, not hand-authored: modules by `type` (Darwin/NixOS/Dual/
  Flake-parts), hosts by host-id (nebula = nixos, rest = darwin), nvim = both,
  knowledge = neutral, and packages by parsing the darwin/linux
  `lib.optionalAttrs` guards in `modules/packages.nix` (a brace-depth,
  depth-aware scan baked into the graph at build time by `viz.ts`). Known
  limitation: `noctalia-config`/`helium-config` build unconditionally
  (file-copy scripts) so they classify `both` despite being Linux-desktop
  tools — the direct consequence of deriving from build structure. Verified
  and reviewed through a multi-agent workflow (svelte-check + a headless-Chrome
  drive incl. a 3D-scene-dim probe, in parallel with a 3-dimension adversarial
  review); the review found no correctness bugs — the four confirmed
  low-severity findings (a stale hash header comment, an unexercised parser
  edge, a not-quite-pinned replaceState test, and `.seg`/`.hint` CSS
  duplicated across the two segmented controls) were all fixed: the parser is
  now depth-aware against nested `callPackage` args, and the shared control
  primitives were hoisted into the global stylesheet. Still deferred: a
  `platform:` frontmatter field, knowledge-doc platform lean, and a
  platform-suppressed-matches note.

- **Update** — viz filter UX, phase B (grouped legend + neighborhood
  isolation), on top of phase A. The 14-type legend clusters into 4 groups
  (Knowledge/System/Packages/Neovim) derived from each concept's bundle
  directory (a new `dirOf`/`GROUP_OF_DIR` map, zero hand-authored per-type
  taxonomy) — group headers get their own toggle-whole-cluster / alt-click-
  solo-cluster, alongside the existing per-type controls. Selecting a
  concept now shows a 1-hop/2-hop/off control that restricts the sidebar
  (and the 3D scene's dimming) to its graph neighborhood, ANDed with the
  type/search filters, sticky across concept-to-concept clicks but
  suspended while a file/dir view is open; `?isolate=1|2` joins `hide=`/`q=`
  in the URL. Implemented directly (the two commits are too interdependent
  for parallel-agent authorship) but verified and reviewed through two
  multi-agent workflow passes — one per commit, each running svelte-check +
  a real headless-Chrome interaction drive in parallel with a 3-dimension
  adversarial code review. Both passes found genuine issues before commit:
  phase's first pass caught a dormant non-deterministic bug (a type's
  legend group depended on node array order) and an undetected regression
  risk in the group-toggle logic; the second caught a misleading sidebar
  count during sticky-but-inactive isolation, a real high-severity test gap
  (no test drove opening a file view while isolated), a duplicated
  id-resolution derivation, and a component class name collision — all
  fixed, with tests pinning the corrected behavior. Deferred: the platform
  (darwin/nixos/dual) facet, collapsible legend groups, an isolation-
  suppressed-matches note parallel to phase A's type-filter one.

- **Update** — viz filter UX, phase A (quick wins). The legend gains
  all/none header links and alt-click-to-isolate (one click instead of
  N−1 toggles); the search haystack now includes frontmatter `tags` and the
  placeholder says what it filters (title/type/tag — it always also matched
  id and description); the counts line goes live ("42 of 131 concepts")
  whenever a filter is active; search hits suppressed by a hidden type
  surface as a clickable "+n hidden by type filters" note instead of
  silently vanishing; and the whole lens (hidden types + query) now rides
  the URL hash behind the selection (`c/<id>?hide=A,B&q=…`) — filter-only
  changes amend the history entry via `replaceState`, selection changes
  still push, so Back walks selections and shared links reproduce the view.
  Phase B (grouped legend matching the bundle topology, neighborhood
  isolation) is planned separately.

- **Update** — `okf viz` links commit-hash citations to GitHub. `` `abc1234` ``
  code spans (the profile's citation convention) in concept bodies and
  embedded markdown now render as outbound `github.com/…/commit/<full-oid>`
  links. Every candidate is verified against the local repo in one
  `git cat-file --batch-check` pass, so doc examples, other repos' revs
  (nixpkgs, snowglobe-factory, noctalia pins), and commits purged by the helium
  history rewrite stay plain code instead of 404ing (31 of 40 spans link
  today). No GitHub origin → everything degrades to plain code.

- **Update** — `okf viz` learned directories. Concept links and `resource:`
  paths that point at a git-tracked directory (sub-flakes like
  `flakes/ccglass/`, stow packages like `home/git/`, nvim spec trees)
  previously rendered as dead title-only anchors; they now open an in-panel
  directory listing (immediate subdirs + files with line/size metadata, every
  tracked descendant embedded and clickable, `d/<path>` deep links, back-link
  and Referenced-by intact). Trees are walked via `git ls-files`, so
  untracked junk never leaks in; the existing 200 KB/binary embed caps still
  apply — oversized files are listed as "not embedded".

## 2026-07-02

- **Update** — xhigh code-review pass over the branch fixed nine findings in
  the okf tooling: viewer URL hashes now round-trip (decoded exactly once,
  `%` escaped on encode, encoded deep links applied without rewriting the
  URL or pushing history entries; malformed sequences select nothing instead
  of throwing), `okf index` refuses to
  regenerate over a malformed root `index.md` frontmatter instead of
  silently stubbing it, panel width + camera view-shift re-clamp on window
  resize, `gitISO` batches all last-commit dates from one `git log` pass
  (viz "sources" phase 917ms → 41ms), the shell's `:root` theme blocks are
  generated from `viz-app/themes.ts` (single source of truth), HTML escaping
  and test fixtures are shared instead of duplicated, and the pages workflow
  comment names the real public URL (<https://kris.net/dotfiles/>).

- **Creation** — viz published as public documentation via GitHub Pages
  (`.github/workflows/pages.yml`): every push rebuilds `viz.html` from the
  bundle with `okf viz` and deploys it as the site's `index.html` at
  <https://kris.net/dotfiles/> — the artifact itself stays gitignored, so
  the page can never go stale relative to the committed knowledge.

- **Update** — viz palette: all 12 concept types now get distinct colors.
  `TYPE_ORDER` grew 8 → 12 curated slots (`--s1..--s12`, append-only so
  existing types keep their hue families); per-theme palettes were
  re-optimized against the dataviz six checks and pass all-pairs
  colorblind separation (Machado protan/deutan ΔE ≥ 15, target 12) on every
  stop's surface — node labels/legend/tooltips carry the documented contrast
  relief. Types beyond the registry no longer fold into one gray: a
  deterministic OKLCH generator (`viz-app/color.ts`, FNV-1a name hash →
  golden-angle hue at theme-tuned lightness/chroma) gives new types stable,
  distinct colors without repainting existing ones.

- **Update** — viz theme slider: four stops (light → medium → dark → black)
  in a footer pinned to the bottom of the sidebar. Each stop is a full CSS
  custom-property set applied inline on `:root` (`viz-app/themes.ts`), so a
  pick overrides the OS scheme and persists in localStorage; untouched, the
  slider follows `prefers-color-scheme`. The scene renders theme-aware by
  background luminance: dark stops keep the glow look (additive edge
  blending, >1.0 bloom-boosted colors, dim-to-black), light stops switch to
  ink-on-paper (normal blending, bloom nearly off, strong node-colored edges,
  de-emphasis fades toward the page instead of black) with per-stop node
  palettes — deep on paper and mid-gray, bright on dark. Overflow types get
  a per-theme `--s-other` (the old hardcoded muted gray vanished on the
  medium background).

- **Update** — viz polish: initial camera now fits the whole graph (aims at
  the layout centroid, backs off to fit the bounding sphere in both FOVs —
  no more small/off-center default view); embedded markdown files render as
  documents (raw md shipped instead of a highlighted source view, links
  resolve file-relative, doc heading styled as the panel title); and the
  detail panel gained a locked sticky header — back link or title crumb plus
  close — visible at any scroll depth on every view.

- **Update** — viz viewer rebuilt on Svelte 5 (runes) via bun-plugin-svelte
  inside the same one-shot `Bun.build` — componentized (Sidebar/Legend/
  Search/ConceptList/Stage/DetailPanel/Tooltip), a rune store with `$effect`
  bridges into the unchanged imperative `GraphScene`, all legacy contracts
  kept (`#data` blob, `window.__okf`, hash routing, panel-width
  localStorage). New: build-phase timings on every run, in-page startup
  marks (`__okf.perf`), `okf viz --perf` (headless-Chrome startup table)
  and `okf viz --check` (svelte-check), plus 52 bun tests. See
  [decision](../decisions/viz-svelte-rebuild.md).

- **Update** — viz layout: degree-adaptive forces for real clustering.
  Springs follow the d3-force recipe (strength ∝ 1/min-degree, shorter rest
  for leaf edges, pull biased onto the lower-degree endpoint) and repulsion
  is ForceAtlas2-style degree-weighted, so hubs shove apart and each keeps
  a tight star of satellites instead of one uniform ball.

- **Update** — viz camera: navigating to a node now flies to an exact
  landing (manual pan offsets no longer carry over and clip labels),
  approaches from opposite the node's neighbor centroid so its links fan
  out in view, and the idle auto-rotation is gone — the graph stays put.

- **Update** — `okf viz` rebuilt as a 3D orbit view in the style of
  codebase-memory-mcp's graph-ui: Three.js instanced glow spheres + bloom,
  frozen generation-time layout (`scripts/okf/layout3d.ts`), viewer app in
  `scripts/okf/viz-app/` bundled by bun into the single offline page.

- **Update** — `okf viz` now embeds every referenced source file
  (syntax-highlighted at generation time); `resource:` paths and repo-file
  links in the detail panel open an in-panel code preview with metadata and
  referencing concepts.

- **Update** — `okf` is now a dev-shell command (a `writeShellApplication`
  wrapper in `modules/dev.nix` that resolves the live checkout via git);
  [dev](../modules/dev.md) and the [OKF Profile](../okf-profile.md) tooling section
  updated to match.

- **Creation** — `overlays/lact-libdisplay-info.nix` (TEMPORARY): nixpkgs'
  libdisplay-info 0.4.0 bump (`3927e90c`) breaks lact 0.9.1, whose vendored
  `libdisplay-info-sys` demands `< 0.4.0`; upstream's `libdisplay-info_0_3`
  pin (`3ee083c2`) has not reached nixos-unstable and neither has the attr it
  needs, so the overlay rebuilds that 0.3.0 locally (version + hash lifted
  from upstream's `0.3.nix`) and feeds it to lact via `override`. (Doc since
  removed with the overlay — see the 2026-08-02 deprecation above.)
- 2026-12-12: freehand: new package `pkgs/freehand.nix`, Microsoft's FreeHand agent harness 0.1.5 from the upstream tag, on nebula's PATH (overlay `pkgs.freehand`). It carries its own `anthropic` 1.13.0 because FreeHand requires `<2` and nixpkgs ships 2.3.0; the real script is moved to `libexec/freehand/freehand` so the process is named `freehand`. Checked on nebula: `nix build .#freehand`, `freehand --version` and `freehand doctor` (all green except credentials, not signed in), the interactive screen starts in an hc terminal, nebula's toplevel and the aarch64-darwin package evaluate. Not checked: a model call, the Mac build. Doc: packages/freehand.md.
- 2026-12-13: freehand: moved from `pkgs/freehand.nix` to its own sub-flake, `flakes/freehand`, with one `programs.freehand` module for NixOS and nix-darwin (`enable`, `package`, `herdrStatus.enable`, read-only `finalPackage`) and two packages: `freehand` (upstream's source) and `freehand-herdr` (with the Herdr status patch). The `pkgs.freehand` overlay is gone; nebula enables the module with the patch in `modules/hosts/nebula/freehand.nix`, the Macs leave it off. The patch was reviewed before the move and changed in two places: it now also stays silent under `SUITE_LAUNCHED_BY` (the marker nebula's coordinator workers carry; the first version checked only `COORD_LAUNCHED_BY`), and it redraws every 120 ms while a turn runs, because the one-second idle interval alone slowed the working animation and clocks to one step a second. Checked on nebula: both packages build (the patch's check runs in the build), nebula's `finalPackage` is the patched build and is in `systemPackages`, nebula's toplevel evaluates; `darwinConfigurations.k` evaluates with the module off (the default) and, through `extendModules`, on with and without the patch (the darwin toplevel evaluates; nothing darwin was built). Live in an hc terminal with a scratch `FREEHAND_HOME` and an unreachable provider: `idle` after start, `hc send` delivered on the first try, `working` then `done`, turn 1 then 2. Not checked: a Mac build or run, shell-return cleanup (Astra checked it on the first version), a real model call. Docs: flakes/freehand/README.md, decisions/freehand-herdr-status.md.
- 2026-12-13: freehand: the Herdr status patch reports `error` when a turn ends on its own without a reply (provider failure, full context, busy session); a reply or a stop by the person still reports `done`. `programs.freehand.herdrStatus.enable` now defaults to `programs.herdr-core.enable` in the repo's module twins (the sub-flake's own default stays off), so nebula's host file only enables FreeHand. Checked: the patch's check covers reply, failure, failure after a queued message and a stopped turn; nebula's `finalPackage` is the patched build; k, mini and SOC-Kris-Williams evaluate with FreeHand on and get the patch; nebula with the option forced off gets the unpatched build. Live on nebula with an unreachable provider: `idle`, `working`, `error`, and `hc send` still delivers after an error (turn 2). Not checked: how the Herdr app draws `error` in its lists.
- 2026-12-14: freehand: `openrouter-attribution.patch` (TEMPORARY), upstream's open PR microsoft/FreeHand#589 with its line numbers moved to v0.1.5, in both packages. FreeHand 0.1.5 sent OpenRouter no `HTTP-Referer`, so OpenRouter listed its usage as Unknown, and it has no setting for request headers. Requests to `openrouter.ai` now carry `HTTP-Referer: https://github.com/microsoft/FreeHand`, `X-OpenRouter-Title: Freehand` and `X-OpenRouter-Categories: cli-agent`. Checked on k through a local capture proxy (`http_proxy`, plain-http `--api-base`, scratch `FREEHAND_HOME`, dummy key): an `openrouter.ai` request carried all three plus `x-session-id`, an `example.test` request none. Both packages build; the Herdr variant's own check passes. Docs: flakes/freehand/README.md, packages/freehand.md.
