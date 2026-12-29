# Log

## 2026-12-29

- **Update**: [OpenRouter API Key](openrouter-api.md) holds a new key, from a new 1Password item: $250 a month, expires 2027-06-27. The old one had stopped working. FreeHand's own saved copy on k is replaced too.

## 2026-12-28

- **Deprecation**: the FFmpeg workarounds are gone: nebula's graft (`ffmpeg-graft`), the Macs' override (`ffmpeg-fix`) and `lib/ffmpeg-fix.nix`. The lock update brought nixpkgs' own 9.1 to every host ([decision](../decisions/ffmpeg-git-grafts.md)).
- **Update**: [Python Fixes](python-fixes.md) loses its pydantic, filelock, multidict and markdown entries, which nixpkgs now ships fixed. Left: urllib3, opentelemetry-api, grpcio, pyyaml and truststore.

- **Update**: [Devenv](devenv.md): on macOS its zig is built with one more flag for the weekly lock update (PR 65), until the nixpkgs pin has NixOS/nixpkgs#608337.

- **Update**: [Python Fixes](python-fixes.md): the httpx2 entry is retired (nixpkgs ships 2.18.1). Its `SSL_CERT_FILE` workaround moved to the truststore entry, which is what makes it necessary.

## 2026-12-27

- **Update**: [Python Fixes](python-fixes.md): urllib3 2.8.0 → 2.8.1, which fixes four more advisories (CVE-2026-141412 to -141415), httpx2 and httpcore2 2.18.1 → 2.18.3, filelock 4.3.3 → 4.7.0 and markdown 3.11.4 → 3.11.5. Hermes is offered urllib3 2.8.1 too, in place of the 2.8.0 in its lock. multidict stays on 6.x on purpose.

## 2026-12-26

- **Update**: [Packages](packages.md) now exports the opt-in `coord` toolchain for both native systems.

- **Update**: [Packages](packages.md) exposes the private MCP client without adding it to any host.

## 2026-12-25

- **Creation**: [Reading Room previews on mini](mini-reading-room-preview.md) shows finished HTML pages at `preview.mini.home.lan` to the home LAN without a sign-in, sandboxed, and served by an account of their own so that a link in the served folder cannot reach what `_caddy` reads.

## 2026-12-24

- **Creation**: [Reading Room on mini](mini-reading-room.md) serves a private library of finished pages at `docs.mini.home.lan`, for the home LAN only and behind one reader sign-in.
- **Update**: [Python Fixes](python-fixes.md) offers Hermes only pyyaml. The lock of Hermes 1.1.1 has the fixed httpx2, httpcore2, pydantic, pydantic-core, filelock and markdown.

## 2026-12-23

- **Creation**: [Cognee Advisor](cognee-advisor.md) delivers the Cognee key of `advisor@mini.home.lan` to nebula, k and mini only.

- **Creation**: [Document recovery](document-recovery.md) pairs an explicit personal-host allowlist with a matching SOPS rule.

## 2026-12-18

- **Creation**: [quiet-grafts](quiet-grafts.md) passes `verbose = false` to `replaceDependencies`, ending the 17 "does not depend on" evaluation warnings per rebuild. `lib/ffmpeg-fix.nix` marks its rename to 9.1.0 with `__intentionallyOverridingVersion`, which ends nixpkgs' version-without-src warning.

- **Update**: `ffmpeg-graft` swaps in FFmpeg 9.1 (packaged as 9.1.0) in place of 9.0.3: 44 of the 76 FFmpeg CVEs in the scan are fixed before 9.1. The build is `next` in `lib/ffmpeg-fix.nix`; the Macs' `ffmpeg-fix` stays on 9.0.3. [nebula-nixploit](nebula-nixploit.md) loses the two 9.0.3 ignore rules.

- **Update**: [nebula-nixploit](nebula-nixploit.md) ignores five cJSON findings: four in the utilities library nixpkgs does not build (guarded by an assertion), one in `cJSON_Compare`, which librist, cJSON's only user here, never calls.

- **Update**: [nebula-nixploit](nebula-nixploit.md) drops six ignore rules the scan no longer used: libmad's CVE-2018-7263 (nixpkgs ships 0.16.5) and five Samba server findings (the scan now files Samba as unmatched). The build still fails if `services.samba.enable` is set while Samba is older than their fixes.

- **Creation**: [nix-daemon](nix-daemon.md): nebula runs nixpkgs' own Nix 2.35.6 and nix-daemon in place of Determinate Nix ([decision](../decisions/nebula-nixpkgs-nix.md)). [determinate](determinate.md) is the Macs' module only now.

- **Deprecation**: the Determinate Nix sqlite and krb5 graft (`modules/hosts/nebula/determinate-nix-graft.nix`, its page and `scripts/check-grafted-nix.sh`) is removed with Determinate Nix on nebula.

- **Update**: [mini Hermes](mini-hermes-agent.md) keeps kernel IPC private and projects large archive lists out of model requests. [Cognee monitoring](mini-cognee.md) measures PostgreSQL independently of rollback files.

- **Update**: [neovim](neovim.md) is built with a switch that keeps in-band resize reports (mode 2048) off, on every host: each Herdr window showing a terminal answers that mode with its own pane's size, and nvim drew at another machine's size.

- **Update**: [python-fixes](python-fixes.md) grafts grpcio 1.85.5 for the critical CVE-2026-149818, with its `dev` output (`alsoOutputs`); the entry stays on for 1.86.0, which is affected too, and takes 1.86.1 there.

- **Update**: [python-fixes](python-fixes.md) gains filelock 4.3.3, multidict 6.9.1, pyyaml 6.0.5 and markdown 3.11.4 (all graft-only) and a `modules` view for picking single fixed modules; Hermes's offer grows to seven modules. markdown's advisory names 3.11.2 as the last affected release, but the fix is in 3.11.4. [nebula-nixploit](nebula-nixploit.md) ignores five Python findings that are another project (css-parser), another artifact (black's GitHub Action) or Windows-only (mako).

- **Update**: [python-fixes](python-fixes.md) reaches Hermes: `lib/hermes-python-fixes.nix` hands httpx2, httpcore2, pydantic and pydantic-core 2.18.1 / 2.14.4 / 2.50.5 to Hermes's own environment on nebula and mini through `services.hermes-agent.newerPythonPackages`, in place of the older releases in its lock.

## 2026-12-17

- **Creation**: `ffmpeg-fix` gives yazi, herdr-md and Hermes's ffprobe FFmpeg 9.0.3 on the Macs by overriding their `ffmpeg-headless`; the fixed build moved to `lib/ffmpeg-fix.nix`, shared with nebula's graft.

- **Update**: after an outside review, [git-graft](git-graft.md) hands the replacement git to `programs.git` (five links in the system profile dangled) and no longer takes IO-Socket-SSL past 2.099 for a fix; `ffmpeg-graft` judges each build by its own version; [python-fixes](python-fixes.md) grafts an entry whole or not at all and states its reach (Hermes's own modules are outside it). nebula's flake check is the system before its grafts.

- **Creation**: [python-fixes](python-fixes.md): one table of fixed Python module releases (`lib/python-fixes.nix`: urllib3 2.8.0, httpx2/httpcore2 2.18.1, pydantic 2.14.4 with pydantic-core 2.50.5, opentelemetry-api 1.46.2, truststore without its bogus dependencies), grafted into prebuilt programs on NixOS and offered as `pkgs.pythonFixes.packages` for packages we build. Each fix switches off and names itself for deletion when nixpkgs catches up.

- **Creation**: determinate-nix-graft swaps sqlite 3.54.1 and krb5 1.22.3, built with Determinate's toolchain, into Determinate Nix; `scripts/check-grafted-nix.sh` tests the rewritten nix before a switch.

- **Creation**: `ffmpeg-graft` swaps FFmpeg 9.0.3 into nebula for CVE-2026-135736 and CVE-2026-135743; [git-graft](git-graft.md) swaps in a git without Perl, which drops CGI, IO-Socket-SSL and Mozilla-CA.

- **Update**: [nixploit (nebula)](nebula-nixploit.md) ignores seven busybox 1.37.0 findings as not compiled in: Nix's sandbox shell is busybox built with ash only. It also ignores cyrus-sasl's SRP bypass (plugin not built) and the two FFmpeg criticals for 9.0.3, where they are fixed.

- **Update**: [nixploit (nebula)](nebula-nixploit.md) ignores eight krb5 and Samba server findings, and the build now fails if a KDC, a Kerberos configuration or a Samba server is enabled while those rules stand.

- **Update**: [Hermes Agent (nebula)](nebula-hermes-agent.md) runs with the system's git and ffmpeg in place of the release's pinned git and prebuilt ffmpeg 9.0.1.

- **Update**: [devenv](devenv.md) uses Cachix 1.15.0 with the host package set on both platforms.

- **Update**: [Hermes Agent](hermes-agent.md) tracks 1.0.6 and [mini](mini-hermes-agent.md) uses the signed CuaDriver 0.76.7 bundle.

## 2026-12-15

- **Update**: [pin-watch](pin-watch.md) opens the report and routes new notifications through the native viewer.
- **Creation**: [pin-watch](pin-watch.md) schedules a shared check for all platforms on one Mac.

## 2026-12-12

- **Update**: [Battle.net](battlenet.md) gains `programs.battlenet.confineWhile`, and [nebula](nebula-battlenet.md) sets it to `[ "Wow.exe" ]`: `app.slice` and `nix-daemon.service` are now held to 6-11,18-23 only while the game runs, not whenever the launcher is up. Kris keeps the launcher open for chat without playing, and that held every session and build to 12 cores. The session's scope upholds a new `battlenet-gate@` unit, which polls `battlenet.slice` for the named process and keeps `battlenet-playing@` started while it runs; that unit upholds the unchanged `battlenet-confine@`. Checked on nebula with a stand-in process named `Wow.exe` and a throwaway slice: confined within seconds of its start, released within seconds of its exit, twice, and the gate stopped with the session. Not checked with the real game. A session started before the switch stays confined until Battle.net is restarted. Details: flakes/battlenet/README.md.
- **New**: [Coord Machine Watcher](coord-machine-watcher.md), a systemd user service for the coordinator launcher's `coord machine watch`, asked for by the coordinator-improvements session. It runs outside any sandbox, reads /proc and publishes which cores and job count builds may use, so builds stop being pinned to the slow cores while the game is off. Options `services.coord-machine-watcher.{enable,user,command,root,hostFile}`; `Restart=always` from 5 s growing to 1 min, exit 69 not retried; no hardening that hides processes; nothing created under `$XDG_RUNTIME_DIR/coord-machine`. [nebula's settings](nebula-coord-machine-watcher.md) enable it, from release R-d897751 on (the first with the watcher). Checked: the rendered unit passes `systemd-analyze --user verify`; it starts at nebula's next switch.
## 2026-12-06

- **Update**: [Helium](helium.md) on nebula moves from 0.20.1.1 to 0.22.7.1 (Chromium 158.0.8127.107). The package lives in the kriswill/snowglobe-factory fork (`fe755ad1`), and `flake.lock` follows it; both tarball hashes equal the release's published digests. The lock update also brings the fork's other new commits (an nsxiv module, a snowglobe-updater reboot-cookie check) and its unfollowed `disko` and `nixpkgs-stable`.
- **Update**: [pi](pi.md) and [pi (nebula)](nebula-pi.md) render the aidc provider's key from `modules/hosts/pi-aidc.yaml` (sops, k/mini/nebula) at `/run/secrets/pi-aidc-api-key`, which the now-stowed `home/pi/.pi/agent/models.json` reads with `"apiKey": "!cat …"`, so nebula and mini get the provider too. The provider is renamed from `basalt` to `aidc` (settings.json, the `q4`/`q4h` aliases, `docs/pi.html`) ([decision](../decisions/pi-aidc-key-in-sops.md)).

## 2026-12-05

- **Update**: [Dotfiles Cognee](dotfiles-cognee.md): both twins install `pkgs.python3`, which the cognee-memory plugin's hooks run from PATH. Removing the herdr TUI's module dropped the Python that had been on the system PATH. On mini every hook then fell through to macOS's `/usr/bin/python3` stub, which fails inside a Nix dev shell ("tool 'python3' not found").

- **Update**: [Hermes Agent](hermes-agent.md), [Hermes on nebula](nebula-hermes-agent.md): `herdr.enable` is for the Herdr app only; the TUI session report is gone.
- **Update**: [Herdr](herdr.md): the TUI is gone from both class modules, and the darwin one enables herdr-md on every Mac ([decision](../decisions/drop-herdr-tui.md)). [Herdr on nebula](nebula-herdr.md) follows.
- **Creation**: [dotbar](dotbar.md): its own module twin for the Claude Code statuslines, out of the user-package lists.

## 2026-12-04

- **Update**: [pi (nebula)](nebula-pi.md): the stowed default is now `openai-codex/gpt-6.2-sol` at `medium` (was Neon on Vertex, whose first token often took tens of seconds in the shared pool); `scripts/pi-bench.ts` measures model speed through pi, around it, and through Codex and agy.
- **Update**: [pi](pi.md) and [pi (nebula)](nebula-pi.md) render the `pi-vertex` service-account key from sops and the wrapper names it in `GOOGLE_APPLICATION_CREDENTIALS`; no host needs a gcloud login ([decision](../decisions/pi-vertex-service-account.md)).
- **Creation**: [pi](pi.md): a host-selective darwin module (`programs.pi.enable`, on k) installing the Vertex-wrapped pi that nebula runs. The wrapper moved to `lib/pi-vertex.nix` for both OSes, and the nebula doc is now [pi (nebula)](nebula-pi.md) (was `pi.md`).
- **Update**: [pi](pi.md): verified on k after the ADC login; Neon answers through the wrapper, and the doc gains the no-terminal `nix shell` form of the login.
- **Update**: [dotfiles-stow](dotfiles-stow.md): the darwin skip list drops `pi` on a Mac with `programs.pi.enable`, so `home/pi` is stowed there.

## 2026-12-03

- **Update**: [Dotfiles Cognee](dotfiles-cognee.md): document the Bun launcher, local hook approvals and end-to-end recall check for project Codex sessions.
- **Creation**: [pi (nebula)](nebula-pi.md): nebula installs pi wrapped with Vertex AI project/location defaults (agy's project, `us`) for Gemini 4 Neon with gcloud ADC; the stowed `home/pi` settings pick the default model, and [dotfiles-stow](dotfiles-stow.md) skip-lists it on macOS.

## 2026-12-02

- **Update**: [Dotfiles Cognee](dotfiles-cognee.md): the store is notes only again; the gotcha about the OKF mirror sharing it is replaced.
- **Deprecation**: [OKF Cognee Sync](okf-cognee-sync.md): the job and its module are removed, and Kris took the docs and OKF bundle out of the `dotfiles` store, which holds agent notes only; notes cite docs by path. [Cognee on mini](mini-cognee.md) describes the dataset that way.
- **Creation**: [Work Machine SSH Client](soc-ssh-client.md): SOC-Kris-Williams gets its own sops-held Ed25519 machine key (generated and encrypted on work), joins `lib/ssh-machines.nix`, so its `hc` link to k can use agent-remote on port 2122 instead of the 1Password agent.
- **Update**: [Core](core.md): its `sudo_local` `pam_reattach` now comes from [`overlays/pam-reattach.nix`](../../overlays/pam-reattach.nix), built for arm64 and x86_64 and linked to no libpam, so an Intel process's `sudo` no longer fails `pam_start` ([decision](../decisions/universal-sudo-pam-modules.md)).
- **Update**: [OKF Cognee Sync](okf-cognee-sync.md) mirrors every `knowledge/` doc and `docs/` manual as titled sections of about 1 KB through batched `remember` requests, leaving dated run logs out; it was the 21-doc whole-file pilot. [Dotfiles Cognee](dotfiles-cognee.md) gains the once-a-session note nudge (`Stop` hook).
- **Update**: [Dotfiles Cognee](dotfiles-cognee.md): the plugin is the cognee-local fork at `custom.8` with capture off and chunk recall over the `memory/notes/` notes ([decision](../decisions/dotfiles-agent-memory-notes.md)).
- **Update**: macOS [Agent Remote](agent-remote.md) no longer warns on SOC-Kris-Williams after an OpenSSH update. The application firewall matches rules by code-signing identifier (`sshd` for every Nix build), so the rule approved for 10.6p1 kept allowing 10.6p2. Activation now warns only when no allowed `--listapps` entry is a Nix `bin/sshd`. The MDM-managed firewall there refuses `--add` from root as well.

## 2026-12-01

- **Update**: mini's `dotfiles-knowledge` dataset is renamed `dotfiles` (operator socket `rename`; id `60eccd45…`, its 84 items and its grants unchanged). Everything that writes or reads it goes by that id: [Dotfiles Cognee](dotfiles-cognee.md)'s plugin settings, [OKF Cognee Sync](okf-cognee-sync.md)'s id file (still `dotfiles-knowledge.id`) and [Cognee Cognee](cognee-cognee.md)'s read list, so nothing else changed.
- **Update**: [Cognee Agents](cognee-agents.md): coord workers switched; `coord-worker`/`coord-reader` revoked on `coordinator`, `a2a-worker` on `herdr`, and the old `coordinator-worker`/`coordinator-reader` key paths and keys retired.
- **Update**: [Cognee Agents](cognee-agents.md): accounts renamed by role (`coordinator`, `coord-worker`, `coord-reader`), the `coord` store and its grants, and nebula keys `cognee-keys/coord-worker`, `cognee-key-coord-reader` and `cognee-worker-coord.env` beside the old paths.
- **Update**: [Cognee on mini](mini-cognee.md): `POOL_ARGS` 10 + 30 connections per engine with a 60 s wait (was 4 + 4, 360 s) after the pool jammed on PostgreSQL at 17:21 UTC; [Shared PostgreSQL](postgres.md) defaults to 200 connections (was 100).
- **Update**: [PostgreSQL Client for mini](postgres-client.md) links `~/.pg_service.conf` and `~/.pgpass` instead of setting `PGSERVICEFILE`/`PGPASSFILE`, which NixOS shells in a running session never saw.
- **Update**: [Cognee on mini](mini-cognee.md) runs its main database and session cache on the [shared PostgreSQL](mini-postgres.md); 96,615 rows copied from SQLite and verified.
- **Update**: [Shared PostgreSQL](postgres.md) adds TLS (a certificate from the LAN CA, issued and renewed at activation), `hostssl` password logins from `allowedNetworks`, and superuser roles; [PostgreSQL on mini](mini-postgres.md) serves the home LAN at `pg.mini.home.lan` with a k role. **Creation**: [PostgreSQL Client for mini](postgres-client.md) gives k and nebula `psql service=mini`.
- **Update**: [Cognee](cognee.md): `services.cognee.database.url` points the main database and session cache at an external PostgreSQL; the module's own private cluster is removed. [Shared PostgreSQL](postgres.md) roles may get `CREATEDB` (`createDatabases`), which Cognee's has for dlt.
- **Creation**: [Shared PostgreSQL](postgres.md) and [PostgreSQL on mini](mini-postgres.md): one PostgreSQL 18 server under launchd as `_postgres`, with declared roles, databases and extensions and peer logins over a Unix socket; [Cognee on mini](mini-cognee.md) declares its `cognee` role and database.
- **Update**: [Cognee Agents](cognee-agents.md): reader keys denied per group in worker sandboxes, and `COGNEE_CAPTURE=off` (cognee-memory custom.7) for workers and coordinators.
- **Update**: [Cognee Agents](cognee-agents.md): the 13 old `example.org` accounts are deleted after every nebula client switched; the two dataset owners stay, keyless.
- **Update**: [Hermes on mini](mini-hermes-agent.md) uses Cognee's Caddy HTTPS origin and the installed LAN CA instead of connecting directly to port 8000.
- **Update**: [Hermes on mini](mini-hermes-agent.md) captures prompts and answers in `mini-hermes` for Improve at compaction and session end, while blocking raw tool-call traces.

## 2026-11-30

- **Update**: [Cognee on mini](mini-cognee.md) adds read-only `cognee-admin status` for live process counters and the timestamped capacity snapshot, without exposing raw state or broadening socket access.

- **Update**: [Cognee Agents](cognee-agents.md) renders six raw keys for the coordinator's launcher and recall clients from `cognee-keys/` (`/run/secrets/cognee-key-NAME`), replacing the `example.org` accounts with merged `@mini.home.lan` ones; the a2a plugin key moves to `a2a-worker@mini.home.lan`.

- **Update**: [Cognee on mini](mini-cognee.md) makes k a Cognee operator, with sops recipients for nebula, k, mini and soc; [Hermes on mini](mini-hermes-agent.md) allows the operator socket in its sandbox.

- **Creation**: [Cognee Project Memory Key](cognee-cognee.md): darwin and NixOS twins render the key of `cognee@mini.home.lan`, which owns mini's new `cognee` dataset and reads `dotfiles-knowledge`, for the sessions that maintain the Cognee forks; on mini, k and nebula.

- **Update** [Hermes Agent on mini](mini-hermes-agent.md): opt same-profile delegated children into native, read-only Cognee recall and disable automatic parent-side capture of task/results; the parent explicitly saves verified findings.

- **Update**: [Cognee Agents](cognee-agents.md): the coordinators' key now writes the coordinator group's single store `fed0cb1b…`, with delete and share, after Kris moved to one dataset per product group. The worker rows are marked as the provisioned layout.
- **Update**: [Hermes on mini](mini-hermes-agent.md) sets medium agent effort and low compaction effort, disables the post-turn background review, and prunes large old tool results at 150k tokens. Measurements from a slow cognee-manager session justify each setting.
- **Update**: [Hermes on mini](mini-hermes-agent.md) sets `display.busy_input_mode: steer`, so a message typed during a turn steers it instead of waiting in the TUI's default queue.

## 2026-11-29

- **Update**: [Hermes on mini](mini-hermes-agent.md) drops its `https://mini.home.lan:9443` alias as well; the dashboard is `https://hermes.mini.home.lan` only, and `~/.hermes-agent/dashboard/login.json` on mini records that URL.

- **Creation**: [Cognee Agents](cognee-agents.md): nebula renders three Cognee keys from sops for the coordinating agents and their workers (`cognee-coordinators.env`, `cognee-worker-wowdps.env`, `cognee-worker-a2a.env`), provisioned by mini's cognee-manager to Kris's three-key layout.

- **Update**: [Cognee on mini](mini-cognee.md) drops its `https://mini.home.lan:8443` alias; clients use `https://cognee.mini.home.lan` only. k's Codex pilot `~/.cognee/.env` was moved first; Hermes's `:9443` alias stays.

- **Creation**: [Caddy](caddy.md): imports flakes/caddy with this repo's defaults, the LAN CA (root `lib/cognee-root.crt`, key in sops `modules/hosts/caddy-ca.yaml` for mini and k) and an allowlist of loopback, the home LAN and the work VLAN.

- **Creation**: [UniFi API Key](unifi-api.md): darwin and NixOS twins that decrypt the gateway's API key to `/run/secrets/unifi-api-key` for the project-scoped unifi-network plugin and direct API calls; nebula gets `uv` for the plugin.

- **Update**: [Nix Cache](nix-cache.md): harmonia moved from plain HTTP on port 5050 to a Unix socket behind each server's Caddy, at `https://cache.mini.home.lan` and `https://cache.k.home.lan`.

- **Update**: [Cognee on mini](mini-cognee.md) and [Hermes on mini](mini-hermes-agent.md) are sites on mini's shared Caddy, at `cognee.mini.home.lan` and `hermes.mini.home.lan`, with their old `:8443`/`:9443` addresses kept as aliases; [Cognee](cognee.md), [Dotfiles Cognee](dotfiles-cognee.md) and [agent-remote](agent-remote.md) say so.

- **Update**: [Nix Cache](nix-cache.md): macOS's Local Network privacy blocks a Nix client started from a terminal app from reaching another Mac's cache (nix-daemon and launchd jobs are unaffected); the checking commands now use `/usr/bin/curl` and ssh. Verified end to end: mini's pre-build copied k's system paths from k's cache.

- **Creation**: [Nix Cache](nix-cache.md): harmonia serves mini's and k's stores on port 5050 as `_nix-cache`, every Mac with `services.nix-cache.enable` substitutes from the others (registry `lib/nix-cache-peers.nix`), and mini pre-builds every Mac's system from `main`.

- **Update**: [Determinate](determinate.md) is now a Dual Module: the Macs import Determinate's nix-darwin module, which writes `nix.custom.conf` (installer stub named in `knownSha256Hashes`), and restarts nix-daemon when it changes (a hash stamp; determinate-nixd's watcher misses changes made through `/etc/static`).

- **Update**: [agent-remote](agent-remote.md) notes that nix-cache reuses its application-firewall registration.

- **Update**: [Dotfiles Cognee](dotfiles-cognee.md) gains a gotcha: the first session on a host, the one in which Claude Code installs the plugin, skips the plugin's SessionStart hook and is never registered on mini. Recall, capture and a clean exit's `improve` still work; the unclean-exit fallback doesn't. Running the hook by hand registers the session.

- **Update**: [Dotfiles Cognee](dotfiles-cognee.md) stops capturing tool calls (`COGNEE_CAPTURE_DENY_TOOLS="*"`); session memory keeps prompts and answers only, after captured command output crowded real content out of recall.

- **Creation**: [Dotfiles Cognee](dotfiles-cognee.md): the cognee-memory Claude Code plugin, enabled for this repo only in `.claude/settings.json`, writing session memory into `dotfiles-knowledge` as `dotfiles-claude@mini.home.lan` (read/write). Its API key is rendered from `modules/hosts/cognee-dotfiles.yaml` to `/run/secrets/rendered/cognee-dotfiles.env` on nebula, k, mini and SOC-Kris-Williams.

- **Update**: [OKF Cognee Sync](okf-cognee-sync.md) manages only the items it uploaded (`source: knowledge/…` metadata, or an id in its state). It used to delete every item in `dotfiles-knowledge` that didn't match a committed doc, which would have erased the Claude Code sessions' memory. It also pages the dataset listing; the API returns 100 items by default.

- **Update**: [Cognee on mini](mini-cognee.md) notes that `dotfiles-knowledge` now also holds the dotfiles Claude Code sessions' memory.

- **Creation**: [OKF Cognee Sync](okf-cognee-sync.md) gets its own doc for `modules/hosts/mini/okf-cognee-sync.nix` (what a run does, flags, key/state/log paths); [Cognee on mini](mini-cognee.md) and [mini](../hosts/mini.md) link to it.

## 2026-11-28

- **Update**: [Cognee on mini](mini-cognee.md) splits Cognee storage by
  component with the installed engine versions in each hourly sample, shows a
  180-day component table with version changes on `/capacity`, and serves the
  series at `/capacity/storage.json`.

## 2026-11-27

- **Update**: [Cognee on mini](mini-cognee.md) adds `okf-cognee-sync` (`modules/hosts/mini/okf-cognee-sync.{nix,ts}`) as a 30-minute user LaunchAgent mirroring committed `knowledge/` OKF pilot docs into the shared read-only `dotfiles-knowledge` Cognee dataset.

- **Update**: [Cognee on mini](mini-cognee.md) adds GitHub notes for the
  running version and a top-bar link to the latest stable release when newer.

- **Update**: [Hermes on mini](mini-hermes-agent.md) declares a persistent
  loopback dashboard behind the [Cognee Caddy proxy](cognee.md) on HTTPS
  port 9443, with an explicit public-origin auth gate and private generated
  runtime credentials. Activated in generation 58; k/nebula trusted-TLS login
  rendering and on-mini authenticated HTTPS/WebSocket checks passed.

- **Update**: [Nrs](nrs.md) wraps `darwin-rebuild activate` in `/bin/launchctl asuser <uid>` when invoked outside an `Aqua` session (e.g. SSH) and `gui/<uid>` is logged in, avoiding SIP exit 150 from nix-darwin's bare `launchctl setenv`.

- **Update**: [Cognee on mini](mini-cognee.md) puts warnings and disk runway
  first on `/capacity`, with storage and latency charts above raw readings.

- **Update**: [Cognee on mini](mini-cognee.md) documents hourly capacity history, growth forecasts, aggregate service usage and alert thresholds.

## 2026-11-26

- **Update**: [Hermes on mini](mini-hermes-agent.md) defaults writes to
  `mini-hermes` and allows recall from relevant readable datasets.

- **Update** — [Hermes on mini](mini-hermes-agent.md) uses Cognee's native
  memory plugin with a dedicated agent key and an explicit-save pilot
  dataset. The Cognee dashboard can generate keys in its Hermes setup dialog.

- **Update**: [Cognee](cognee.md) connects the self-hosted dashboard's
  API Keys page and harness setup dialogs to its authenticated key API.

- **Update**: [Cognee](cognee.md) exports opt-in client trust modules for
  macOS and NixOS, including System Keychain and managed Chromium support.

- **Update**: [Cognee](cognee.md) adds an optional native dashboard job
  and serves it alongside the API on the existing Caddy HTTPS origin.

- **Update**: [Cognee](cognee.md) writes launchd output in service-owned state directories so the jobs can create their log files on first startup.

- **Update**: [Cognee](cognee.md) restarts after activation installs changed runtime credentials and marks login cookies `Secure` in HTTPS mode.

- **Creation**: [Cognee](cognee.md) adds an opt-in native API and optional PostgreSQL and HTTPS launchd jobs.

- **Update**: [sudo-1password](sudo-1password.md): `sudo-agent-gate`, a 2-second signing probe (`pam_exec`) before `pam_ssh_agent_auth`, skips the agent step when 1Password can't sign in time, so sudo reaches the password (the herdr-askpass dialog for an agent) in about 2 s instead of 60 s.

- **Update**: [nebula-herdr](nebula-herdr.md): `programs.herdr-core.askpass.enable` installs herdr-askpass on nebula, the `SUDO_ASKPASS` of Claude Code's env there (with the session's own `DISPLAY=:0`); sudo still tries 1Password's ssh agent first.

## 2026-11-21

- **Update**: [fastfetch](fastfetch.md)'s twins re-export the
  [fastfetch sub-flake](../packages/fastfetch.md)'s module and install its
  `finalPackage`; the options and the wrapper left `modules/` and `lib/`.
  The wrapper puts a `kitten` shim first on fastfetch's PATH, so the logo
  draws in [Herdr](herdr.md) app panes, where it had fallen back to ASCII
  (or to an empty box inside `devenv shell`); see
  [the decision](../decisions/fastfetch-kitten-shim.md).

## 2026-11-20

- **Deprecation**: [chatgpt-broken-deps](chatgpt-broken-deps.md): deleted.
  nixpkgs' tectonic and codex build again since the 2026-11-16 lock update,
  so the workaround had switched itself off and was warning on every
  evaluation. nebula's system derivation is unchanged by the removal.

- **Update**: [nebula-battlenet](nebula-battlenet.md) enables `wowBackup` for
  the `_retail_` and `_forever_` clients, replacing a hand-made timer that
  had failed since the prefix moved on 2026-10-25.

- **Update**: [nebula-herdr](nebula-herdr.md) enables `programs.herdr-md`, and
  [herdr](herdr.md) lists the option; see
  [the decision](../decisions/herdr-md-store-build.md).

## 2026-11-19

- **Creation**: [pam-tid-gate](pam-tid-gate.md) imports the sub-flake's
  darwin module (`security.pam-tid-gate`) and, on hosts that enable it,
  replaces [core](core.md)'s `sudo_local` with `pam_reattach ignore_ssh`
  followed by the gate. Other Macs keep core's file unchanged.

- **Update**: macOS [Agent Remote](agent-remote.md) adds its `sshd` store
  path to the application firewall in `preActivation`, before launchd
  restarts the daemon, and warns when the firewall refuses (an MDM-managed
  firewall, as on [SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md)).
  Without a rule the firewall queued every connection to port 2122 behind an
  unanswered desktop prompt for about three days.

## 2026-11-16

- **Update**: [Git signing](git-signing-agent.md) is enabled on
  [SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md), the fourth host and
  the third reading the key from sops. `modules/hosts/git-signing.yaml` was
  re-encrypted on k with `sops updatekeys` to add that host's age recipient;
  the secret is unchanged, and the recipient matches the work Mac's public
  host key. Takes effect at that Mac's next `nrs`.

- **Update**: macOS [Agent Remote](agent-remote.md) now runs nixpkgs OpenSSH
  with a dedicated Nix-store config requiring public-key authentication.
  It keeps the existing host and authorized keys, uses internal SFTP, and
  no longer depends on Apple's SSH config or PAM Remote Login ACL. Missing
  host keys are supplied by nix-darwin activation. Deployment requires `nrs`.

- **Update**: the NixOS [Agent Remote](agent-remote.md) twin takes the
  darwin module's options (`services.agent-remote.enable`, `.port`), off by
  default. **Creation**: [nebula-agent-remote](nebula-agent-remote.md)
  enables it on [nebula](../hosts/nebula.md). The built system is unchanged.

- **Update**: [Agent Remote](agent-remote.md) gains a NixOS twin, so
  [nebula](../hosts/nebula.md) also answers on port 2122. It is a systemd
  unit beside `sshd.service` with the same binary, config, host keys and
  authorized keys, and it opens the port in the firewall. Not yet
  activated on nebula when written.

- **Creation**: [Agent Remote](agent-remote.md), a host-selective module
  enabled on [k](../hosts/k.md), [mini](../hosts/mini.md) and
  [SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md). It runs a second sshd as its own launchd
  daemon on `services.agent-remote.port` (default 2122), public keys only,
  sharing port 22's host keys and authorized keys and unaffected by the
  Remote Login switch.

- **Creation**: [Remote Login](remote-login.md), a host-selective module
  enabled on [SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md). Each
  activation turns the built-in sshd back on and adds `k` to the
  `com.apple.access_ssh` service ACL group when macOS restricts logins to
  it. `work` (the UniFi DNS name for that Mac) joins the machine-key host
  list in `lib/ssh-machines.nix`, which changes
  [k's](ssh-client.md) and [nebula's](nebula-ssh-client.md) generated
  `00-machine-key` at their next rebuild.

## 2026-11-14

- **Update**: [Git signing](git-signing-agent.md) reconciles the pending Mini local-secret wait with both upstream Darwin key sources. Seven disposable-key tests pass, including delayed key-file publication and wrong-key rejection. [Boot activation](boot-activation.md) clarifies shared instrumentation versus host-only policy; no new vault grants.

- **Update**: [Git signing](git-signing-agent.md) is live on
  [k](../hosts/k.md) too (generation 291), so the sops key source is
  verified on darwin as well as on nixos.
- **Update**: [Git signing](git-signing-agent.md) becomes a cross-OS twin.
  It gains a key source that loads the private key straight from a sops
  secret (used whenever `opItem` is unset) and a NixOS twin built on a
  systemd unit. The signer and `host.inc` text move to
  `lib/git-signing.nix`. [k](../hosts/k.md) and [nebula](../hosts/nebula.md)
  enable it with the key mini uses. Tested with throwaway keys: 21 loader
  checks covering both sources, a 12-subtest NixOS VM test with real
  sops-nix, and nebula's full system build. nebula then activated it with
  the real key (generation 236) and a test commit verified as `G`; k has
  not activated it yet. [git](git.md) and [sops](sops.md) record the new
  hosts and the shared key file.
- **Creation**: [nebula-git-signing-agent](nebula-git-signing-agent.md):
  the host file that enables the agent on nebula, guarded on the key file
  being tracked.
- **Update**: [codebase-memory-mcp](codebase-memory-mcp.md) records successful removal on k generation 290; other hosts still require deployment. No overall boot-time saving is assumed from the removed concurrent launch interval.

## 2026-11-13

- **Update**: [codebase-memory-mcp](codebase-memory-mcp.md) is disabled fleet-wide; [core](core.md) drops its macOS CLI installation and the repository MCP launch entry is removed. Flake inputs, exports, optional modules and existing indexes remain. Activation is separate; boot savings are not yet measured.

- **Creation**: [Mini credential startup](credential-startup.md) keeps the
  protected RAM filesystem, removes unused RSA-to-GPG import and timestamps
  the native SOPS boot job. Source/log inspection places substantial cold
  delay in hdiutil RAM-disk setup, not activation ordering.
- **Update**: [Headless login](headless-login.md) clears the obsolete
  1Password launcher-disable override; [signing](git-signing-agent.md)
  separates one-second local publication checks from remote-error backoff;
  [boot activation](boot-activation.md) gains builtin phase timestamps.
  Generation 29 activated successfully with warm signing, fresh peer SSH
  and Hermes-to-Core checks passing. Five disposable-key loader tests and
  all Darwin evaluations passed; cold gains remain unmeasured.
- **Update**: [Mini Hermes](mini-hermes-agent.md) links the credential review:
  its intended mini-automation scope and broad Core delegation are distinct;
  no new vault credential or grant has been deployed.

- **Update**: [Mini Hermes](mini-hermes-agent.md) distinguishes direct
  sandbox restrictions from explicit Core delegation into user k's host
  authority; the live delegation check succeeded. Clarify that the root
  signing token does not provision general agent vault access, and correct
  the optional environment-file lifecycle. [Git signing](git-signing-agent.md)
  records generation-28 cold readiness at about +30 s and a verified
  post-boot signature; Hermes initialized at +28.413 s. [Headless login](headless-login.md)
  records successful restoration suppression and ServiceManagement's
  re-enabling of 1Password. Normal 1Password launch is required; the initial
  launcher-disable action awaits a separate configuration correction.

- **Update**: [Mini Hermes](mini-hermes-agent.md) and
  [Git signing](git-signing-agent.md) declare mini-only `Standard` scheduling;
  signing gains startup-phase timestamps. The scheduling dry build and
  lint checks pass. Generation 27 is active: signing loaded in two seconds
  during the warm restart and a temporary signed commit verified; Hermes
  reached its initialization marker in about three seconds and reports running.
- **Creation**: [Headless login](headless-login.md) separates GUI session
  restoration from 1Password's login launcher. It preserves manual app
  use and desktop login. The combined dry build, lint and host-isolation
  evaluations pass. `nrs` activated generation 28 successfully; live
  defaults and the launchd disable override match the policy, while Hermes,
  signing and existing GUI apps remain healthy. The macOS-specific
  restoration preference still needs a cold-login check.

- **Creation**: [Boot activation](boot-activation.md) skips full-rebuild
  probes at boot while retaining upstream `/etc` overwrite checks, and logs
  its result and duration. [Zsh](zsh.md) moves the persistent system-profile
  PATH fallback into noninteractive startup. Mini's dry build, all Darwin
  host evaluations, and denied-write/conflicting-file/PATH fixture checks
  passed. `nrs` activated mini generation 26; the boot job ran once during
  the switch with exit 0 and logged `elapsed=0s` (whole-second precision).
  Live PATH, login-shell, and all 24 managed `/etc` link checks passed;
  the subsequent cold reboot completed activation at +10.2 s
  (`elapsed=1s`, exit 0), with hc active at +16.4 s versus +47.1 s before.

- **Update**: [Git signing agent](git-signing-agent.md) starts through
  Apple's shell and waits for its Nix-store loader before executing it.
  On [mini](../hosts/mini.md), launchd tried the direct store path before
  it existed at boot and left the job at `EX_CONFIG` despite `KeepAlive`.
  [nrs](nrs.md) activated generation 25 and reloaded the failed job;
  the expected key loaded and a temporary signed Git commit verified with
  status `G`. Build, lint, and native bootstrap checks passed. The subsequent
  reboot confirmed automatic startup and signing: socket at boot +64 s,
  expected key at +68 s, and another verified temporary commit.

- **Update**: [Zsh](zsh.md) documents the macOS upgrade failure on
  [mini](../hosts/mini.md): replaced `/etc/zshrc` and `/etc/zprofile` links
  bypass completion initialization, plugins, and the managed history path.
  [nrs](nrs.md) restored generation 24; fresh login and non-login shells
  verified completions, both plugins, the history path, and tool hooks.

- **Creation**: [k SSH client](ssh-client.md) and [nebula SSH client](nebula-ssh-client.md): distinct sops-managed client identities for managed destinations, shared public-key trust, and preserved personal authentication elsewhere. `nrs` activated k generation 287 and nebula generation 235; all six fresh Herdr SSH handshakes among k, nebula, and mini passed. Moved the existing mini entry to [mini-ssh-client](mini-ssh-client.md).

- **Creation**: [mini-ssh-client](mini-ssh-client.md): mini-only sops-managed SSH identity, an early client-config include disabling 1Password/agent forwarding, and public-key trust through [core](core.md) and [users-k](users-k.md). Fresh connections to k and nebula verified.
  Post-activation verification confirmed the sops symlink, owner/mode,
  matching public key, and fresh SSH logins; `nrs --status` reports a
  consistent generation 22. Deployment instructions use [nrs](nrs.md).

- **Update**: [mini-hermes-agent](mini-hermes-agent.md): pin the official signed
  CuaDriver 0.47.24 bundle containing per-app launch authorization. Driver,
  policy, and control builds passed; signature and archive identity checked;
  14 non-GUI tests passed. No activation, driver start, or live GUI testing.

## 2026-11-10

- **Creation**: [chatgpt-broken-deps](chatgpt-broken-deps.md): temporary
  fix for nixpkgs' tectonic (missing aws-lc input) and a switch to the
  ChatGPT app's bundled codex, until nixpkgs' packages build again.
- **Deprecation**: [gajim-pillow](../decisions/gajim-pillow-13.md) and
  [brotli-graft](../decisions/brotli-graft.md): nixpkgs ships Pillow 13.0.0 and brotli
  1.2.1, so both files and their module docs are deleted.
- **Update**: [users-k-dux-shell](users-k-dux-shell.md): the 2.1.0 version
  override is gone; nixpkgs ships 2.1.1 and the tray-menu patch still applies.

## 2026-11-09

- **Creation**: [mini-hermes-agent](mini-hermes-agent.md): Hermes Agent on
  mini, sandboxed, with no extra paths granted; provider keys come from a
  `hermes-env` sops secret in its own file.
- **Update**: [hermes-agent](hermes-agent.md): now a dual module; the
  nix-darwin twin runs the gateway under launchd inside a Seatbelt sandbox
  ([decision](../decisions/hermes-agent-macos-seatbelt-sandbox.md)).

## 2026-11-08

- **Creation**: [chatgpt](chatgpt.md): nebula installs OpenAI's ChatGPT
  desktop app (ChatGPT and Codex, Linux preview) from nixpkgs' `chatgpt`.
  The package's user-tmpfiles rule is linked into
  `/etc/xdg/user-tmpfiles.d/` to prune its per-version plugin cache, and
  `mimeapps.list` pins the Office/CSV types its desktop entry claims to
  LibreOffice. Without that, .docx and .pptx would open in ChatGPT.

## 2026-11-05

- **Creation**: [git-signing-agent](git-signing-agent.md): a root launchd
  daemon reads a host-only SSH signing key from 1Password, through a
  service-account token (sops, root 0400), into an ssh-agent running as k.
  git reaches it through `/etc/git/host.inc`
  ([decision](../decisions/headless-git-signing-agent.md)).
- **Update**: [git](git.md): the shared config ends with the
  `/etc/git/host.inc` per-host include.
- **Update**: [sops](sops.md): mini is now a recipient, for
  git-signing-agent's token.

## 2026-11-04

- **Update**: [hyprland](hyprland.md), [users-k-dux-shell](users-k-dux-shell.md):
  the monitor layout comes from Dux's Displays page over `monitors.lua`'s
  baseline rules and OLED guards
  ([decision](../decisions/dux-owns-monitor-layout.md)).
- **Update**: [users-k-dux-shell](users-k-dux-shell.md): Dux Shell 2.1.0
  through an `overrideAttrs` on nixpkgs' 2.0.0 (version/src/vendorHash only;
  `lib.warnIf` flags it once nixpkgs catches up) for video wallpapers;
  Wallpaper Sets tiles show their poster frames.
- **Update**: [users-k-dux-shell](users-k-dux-shell.md): the `wallpaperSets`
  plugin (stow package `home/dux-shell/`) saves and applies wallpaper
  combinations across displays
  ([decision](../decisions/dux-wallpaper-sets-plugin.md)).

- **Update**: [zsh](zsh.md): default Hermes to its resize-aware TUI in Herdr
  panes through `HERMES_TUI=1`, preserving explicit values and `--cli`.
- **Update**: [nebula-herdr](nebula-herdr.md): Herdr is back on its default
  font (JetBrains Mono). The MesloLGS Nerd Font override is gone because
  app 0.1.12 and later draw braille as sprites; zoom is 1.2 and terminal
  ligatures are explicitly disabled.
- **Update**: [zsh](zsh.md): `session-env.zsh` re-syncs the graphical-session
  variables from the systemd user manager when they are stale, for herdr panes
  ([decision](../decisions/herdr-pane-session-env.md)).
- **Update**: [nebula-herdr](nebula-herdr.md): panes inherit the core's
  frozen environment; links the zsh fix.

## 2026-11-03

- **Creation**: [users-k-dux-shell](users-k-dux-shell.md): Dux Shell (ex-DankMaterialShell)
  from nixpkgs' `programs.dux-shell` becomes nebula's only desktop shell,
  started by `dms.service`, with its own polkit agent replacing hyprpolkitagent
  ([decision](../decisions/dux-shell-replaces-noctalia.md)).
- **Creation**: [users-k-desktop-shell](users-k-desktop-shell.md): the
  shell-agnostic plumbing (upower/ppd/bluetooth, swaync off, bare-name PAM
  `login`, DDC/CI) split out of users-k-noctalia so either shell gets it.
- **Update**: [users-k-noctalia](users-k-noctalia.md): disabled in place behind
  `enable = false`; stale `disabledModules` note corrected (dropped in
  `51db6bf`). Cross-links in [hyprland](hyprland.md), [users-k](users-k.md),
  [ghostty](ghostty.md) and [nebula](../hosts/nebula.md) follow the move.

## 2026-11-01

- **Update**: [nebula-hermes-agent](nebula-hermes-agent.md): leave the full
  model mapping runtime-owned to prevent mixed-provider activation merges;
  supply ffmpeg/nixd to gateway and terminal tools and pin the Nix LSP command.
  The [package](../packages/hermes-agent.md) repairs writable skill copies
  and dependency accounting; config activation removes only the retired
  Herdr plugin's enabled entry, preserving unrelated plugins.

- **Update**: [user-packages](user-packages.md): install bubblewrap on
  NixOS so Codex's Linux sandbox finds `bwrap` on PATH instead of warning
  and falling back to its bundled binary; restart the Codex daemon after
  applying the configuration to refresh its prerequisite check.

- **Update** — [ai-usage](ai-usage.md): enabled on k (`services.ai-usage.enable`),
  the first mac; a hand run of the collector read the Claude login from the
  keychain and wrote `~/.cache/ai-usage/usage.json`, which Herdr's ai-usage
  panel watches.

- **Creation**: [ai-usage](ai-usage.md): the ai-usage daemon as a
  graphical-session user service on nebula and an opt-in launchd agent on
  the macs ([decision](../decisions/ai-usage-collector-daemon.md)).
- **Update** — [herdr](herdr.md): the darwin twin now enables
  `programs.herdr-app`, `programs.herdr-core.users = [ "k" ]` and
  `services.herdr-update-check` on every mac; the app's telemetry, core pin
  and settings are merged into settings.json at activation there.

- **Update**: [herdr](herdr.md): the `pkgs.herdr` overlay is gone. Its last
  consumer, hermes-agent's `herdr.package`, went with the TypeScript
  integration. No host's system drv changed.
- **Update**: [nebula-hermes-agent](nebula-hermes-agent.md): Hermes' update
  check is off. Without a git origin, a Nix build compares its tag with
  `main`'s tip and always reports an update.
- **Update**: [hermes-agent](hermes-agent.md) and
  [nebula-hermes-agent](nebula-hermes-agent.md): `herdr.enable` is now the
  TypeScript CLI wrapper and gateway shell hook, which report to both the
  herdr TUI and the Herdr app; `herdr.package` is gone
  ([decision](../decisions/hermes-herdr-integration-shell-hook.md)).
  [herdr](herdr.md) notes that `pkgs.herdr` has no consumer left.
- **Update**: [nebula-herdr](nebula-herdr.md): Herdr's font is now the
  non-Mono MesloLGS Nerd Font, at size 17 and zoom 1.1, with a dark
  appearance. Both Meslo variants carry braille.
- **Update**: [herdr](herdr.md): `programs.herdr-app` pins Herdr's hc
  lookup to `programs.herdr-core.package`'s bin, which fixed `sudo` in Herdr
  panes ([decision](../decisions/herdr-app-pin-core-dir.md)).
- **Update**: [nebula-herdr](nebula-herdr.md): the home/herdr-app stow
  package now carries keys.json, the kanagawa theme, the `personal` layout
  and the vim-nav and pane-rotate mods, ported from the herdr TUI's config.
  It also notes that Herdr's live reload ignores edits to the repo copy.
- **Update**: [nebula-herdr](nebula-herdr.md): the terminal font is now
  MesloLGS Nerd Font Mono. JetBrains Mono has no braille glyphs, and Herdr
  0.1.11, unlike Ghostty, doesn't draw braille itself.
- **Update**: [herdr](herdr.md) re-exports the herdr sub-flake's NixOS and
  nix-darwin modules (programs.herdr-cli/-core/-app,
  services.herdr-update-check), enabling programs.herdr-cli everywhere. The
  TUI's drv is unchanged on both OSes.
- **Creation**: [nebula-herdr](nebula-herdr.md) enables the Herdr app and hc
  for k, with linger declared, telemetry off, and the daily
  herdr-update-check. Config files are left to the new `home/herdr-core` and
  `home/herdr-app` stow packages, which are darwin-skipped
  ([decision](../decisions/herdr-app-config-via-stow.md)).
- **Deprecation**: [herdr-update-check](herdr-update-check.md), nebula's
  fork-only unit, is folded into the sub-flake's check under the same unit
  name.

## 2026-10-31

- **Update**: [configuration](configuration.md) turns off snowglobe's
  `hacker-mode` profile. It was running a Tor client daemon (SOCKS on
  `127.0.0.1:9050`) that nothing used and that never bootstrapped. It also
  installed metasploit, ghidra, wireshark, john, zenmap, lynx, arp-scan,
  fping, hping and binutils. traceroute, tcpdump, nmap and dnsutils are now
  set directly in the host config. The `programs.tor-browser.enable = false`
  override went with the profile, since nothing else enables Tor Browser.
  The closure drops from 31.42 to 28.79 GiB (openjdk 572 MiB, ghidra 858 MiB,
  metasploit and its 204 ruby gems, wireshark-qt 188 MiB). The
  [git](git.md) doc and module comment had said ripgrep and jq came partly
  from hacker-mode; they come only from [user-packages](user-packages.md).

- **Update**: [nrs](nrs.md)'s state report (and `--status`, `nrb`, `--plan`)
  now warns when the NVIDIA userspace in the system (`nvidia-x11` in its
  closure) differs from the loaded kernel module
  (`/sys/module/nvidia/version`): reboot before starting GPU programs. After
  the 595.104.02 → 595.112.07 bump, every GPU program started between the
  switch and the reboot hit `NVRM: API mismatch` and rendered on llvmpipe;
  the existing kernel-setup warning listed the module change but not that
  consequence (`docs/nrs-pipeline.md` §8).

- **Deprecation**: atuin-desktop. Removed `modules/nixos/atuin-desktop.nix`
  and its catalog doc. Upstream archived the app on 2026-09-30 and nixpkgs
  replaced `pkgs.atuin-desktop` with a throwing alias (added 2026-10-24), so
  nebula's toplevel failed to evaluate after the nixpkgs bump. The app's
  state under `~/.config/sh.atuin.app/` and `~/Documents/Atuin Runbooks/`
  is left in place (`docs/atuin.md`). [gnome-keyring](gnome-keyring.md)
  stays: gh, Helium and Noctalia keep their keys in it now, and its doc and
  module comment say so.

## 2026-10-29

- **Update**: [hermes-agent](hermes-agent.md) re-exports the
  [hermes-agent sub-flake](../packages/hermes-agent.md)'s module instead of
  upstream's: single-owner (`user` required, no `createUser`, member-less
  `group`), `2750` state, a working `addToSystemPackages` (the
  `HERMES_HOME` wrapper), a new `herdr.enable`, list-concatenating
  `settings`, and no container mode.
  [nebula-hermes-agent](nebula-hermes-agent.md) drops its wrapper,
  `chmod g-w` snippet and herdr plumbing for those options
  ([decision](../decisions/hermes-agent-vendored-nix.md)).

- **Update**: [nebula-hermes-agent](nebula-hermes-agent.md) ships herdr's
  Hermes integration declaratively: a `herdr-agent-state` plugin generated by
  the pinned herdr (`herdr integration install hermes` into a build-time
  `HERMES_HOME`), linked at herdr's own `plugins/herdr-agent-state` path by
  activation and enabled via `settings.plugins.enabled`. A herdr-side
  install then fails on the read-only store path instead of duplicating it.

- **Update**: [nebula-hermes-agent](nebula-hermes-agent.md) replaces
  `addToSystemPackages` with a `hermes-agent-cli` wrapper that defaults
  `HERMES_HOME`, because shells under a running session never see
  `environment.variables` and fell into a stray `~/.hermes`. It also adds a
  `hermes-agent-home-mode` activation snippet (`chmod g-w` on
  `HERMES_HOME`), which the CLI's `unsafe_control_permissions` check requires.

- **Update**: [nebula-hermes-agent](nebula-hermes-agent.md) runs the service
  as k (`createUser = false`, member-less `hermes` group) instead of the
  module's `hermes` user. Hermes is single-owner, and the shared-group cut
  failed with `storage_unavailable`
  ([decision](../decisions/hermes-agent-system-service.md)).

- **Creation**: [hermes-agent](hermes-agent.md) re-exports the upstream
  NousResearch/hermes-agent NixOS module (`services.hermes-agent`), tag-pinned
  to `v0.22.5`, without a nixpkgs follow, and with its home-manager input cut.
  [nebula-hermes-agent](nebula-hermes-agent.md) enables it on nebula in native
  mode: shared `HERMES_HOME` via `addToSystemPackages`, k in the `hermes`
  group, Anthropic `claude-opus-5-5` with the key from the new `hermes-env`
  sops secret ([decision](../decisions/hermes-agent-system-service.md)).

## 2026-10-28

- **Update**: [battlenet](battlenet.md): `cpus` takes CPUs and ranges
  only (no strides). The module refuses a `confineSlices` slice or a
  `nix-daemon.service` that sets `AllowedCPUs` itself, because the
  confinement's release would clear it until reboot.
  `battlenet-confine-nix@.service` takes only the CPUs outside `cpus`.

## 2026-10-27

- **Update**: [battlenet](battlenet.md) gains `confineNixDaemon` (a polkit
  rule for `battlenet-confine-nix@.service`), installs the confinement units
  through `systemd.packages`, builds the launcher with
  `config.systemd.package`, and tightens `cpus` (non-empty) and
  `confineSlices` (`*.slice`, neither `battlenet.slice` nor `-.slice`). [nebula-battlenet](nebula-battlenet.md) turns
  `confineNixDaemon` on ([decision](../decisions/battlenet-cpu-confinement.md)).

## 2026-10-26

- **Update**: [battlenet](battlenet.md) gains
  `programs.battlenet.confineSlices` (`BATTLENET_CONFINE` per run): user
  slices held off `cpus` while a session runs. A non-empty list adds
  `cpuset` to `user@.service`'s `Delegate=` and asserts `cpus`.
  [nebula-battlenet](nebula-battlenet.md) confines `app.slice` to
  `6-11,18-23` ([decision](../decisions/battlenet-cpu-confinement.md)).

- **Update**: [brotli-graft](../decisions/brotli-graft.md) takes its patched rewriter from
  the new [replace-dependencies](../packages/replace-dependencies.md)
  sub-flake (`overlays.default`, still version-guarded) instead of
  `_replace-direct-dependencies.nix`. nebula's system output path is
  unchanged.

- **Creation**: [brotli-graft](../decisions/brotli-graft.md) swaps brotli 1.2.1
  (CVE-2026-111497) into nebula's built system with
  `system.replaceDependencies`, through a patched rewriter from nixpkgs PR
  #579409, until nixpkgs ships 1.2.1
  ([decision](../decisions/brotli-graft.md)).

- **Creation**: [gajim-pillow](../decisions/gajim-pillow-13.md) takes over the Gajim Pillow 13
  override from [configuration](configuration.md). Like brotli-graft, it now
  switches itself off with a warning once nixpkgs catches up, instead of
  failing evaluation.

- **Update**: [configuration](configuration.md) turns off snowglobe's CUPS
  bundle (and with it hplip and Avahi) and Thunderbird, and builds Gajim
  against Pillow 13.0.0 ([decision](../decisions/gajim-pillow-13.md)).

- **Update**: [nebula-nixploit](nebula-nixploit.md) gains
  `settings.ignore`, starting with libmad's CVE-2018-7263
  ([decision](../decisions/libmad-cve-2018-7263-ignore.md)).

- **Update**: [oled-resume-bump](oled-resume-bump.md) calls `hl.dsp.dpms` with
  the table form (`{ action = …, monitor = "DP-3" }`). The 2026-10-24
  Hyprland 0.56 build rejected the old positional arguments, so DP-3 stayed
  black after resume. The doc's stale `env`-export description is also fixed.

## 2026-10-25

- **Update**: [battlenet](battlenet.md) gains `programs.battlenet.cpus`, a
  `taskset -c` list the whole session inherits (`BATTLENET_CPUS` per run).
  [nebula-battlenet](nebula-battlenet.md) pins it to the 9900X3D's V-Cache CCD,
  `0-5,12-17`.

- **Update**: [nebula-battlenet](nebula-battlenet.md) runs Battle.net and WoW on
  Wine's Wayland driver (`PROTON_ENABLE_WAYLAND`, `PROTON_WAYLAND_MONITOR=DP-3`).
  The Hyprland `wow-fullscreen` rule ignores WoW's own fullscreen requests.

- **Update**: [nebula-battlenet](nebula-battlenet.md) moved the Battle.net/WoW
  prefix out of Steam's `compatdata/3082075026` to the module's new default,
  `~/.local/share/battlenet`. It is now in Proton's layout, and its 30 links into
  Steam's Proton 11.0 are replaced or removed. [battlenet](battlenet.md)'s
  `prefix` defaults to `$XDG_DATA_HOME/battlenet`.

- **Creation**: [ntsync](ntsync.md) loads the kernel's ntsync driver on nebula
  (`boot.kernelModules`). GE-Proton uses `/dev/ntsync` instead of fsync
  whenever it exists, and a logged WoW session showed it missing. Verified
  on generation 184: `ntsync: up and running.`, with WoW on it.

- **Update**: [configuration](configuration.md) drops `umu-launcher`, and the
  stowed "Battle.net (umu)" entry is removed.
  [nebula-battlenet](nebula-battlenet.md)'s GE-Proton launcher is now the only
  Battle.net entry, on the same prefix. The doc also records WoW's stack on
  nebula from a logged session: vkd3d-proton on NVIDIA 595.104.02, PipeWire
  audio, and fsync because ntsync isn't loaded.

- **Creation**: [battlenet](battlenet.md) re-exports the
  [battlenet sub-flake](../packages/battlenet.md)'s `programs.battlenet`
  module. [nebula-battlenet](nebula-battlenet.md) enables it on the umu
  entry's prefix, so a second "Battle.net" entry runs GE-Proton directly
  ([decision](../decisions/battlenet-runtime-install.md)). The stowed umu
  entry is now named "Battle.net (umu)".

- **Update**: [nebula-nixploit](nebula-nixploit.md) sets
  `rescanOnSwitch = true`, so the report follows each `nrs` that changes the
  packages ([decision](../decisions/nixploit-rescan-on-switch.md)).
  [nixploit](nixploit.md) notes when a switch restarts the timer.

- **Update**: [nixploit](nixploit.md) and
  [nebula-nixploit](nebula-nixploit.md). The scanner and the report step moved
  into the [nixploit sub-flake](../packages/nixploit.md), whose module adds
  `services.nixploit.report.{enable,readers}`. The nebula host file is now
  settings only. The renderer binary is `nixploit-report` (it was
  `nixploit-report-html`). Upstream is still pinned at 845724a, so nebula's
  scanner build and job config are byte-identical.
- **Update**: [nebula-nixploit](nebula-nixploit.md): the report viewer
  explains each finding. `nixploit-report-graph` embeds the system's
  reference graph and generation membership, and the page shows:
  - who pulls each vulnerable path in;
  - which package owns it (dominator or hub);
  - the shortest route;
  - whether a fixed copy is already installed;
  - which generations keep it.

  It also adds rule-based "What to do" and "When it runs" advice, a Causes
  view, and a "via" line in the tables.
- **Update**: [nebula-nixploit](nebula-nixploit.md) adds a standalone HTML
  viewer for the scan report (`modules/hosts/nebula/nixploit-report.html`).
  After each run, `nixploit-report-html` renders it with the report embedded
  to `/var/lib/nixploit/report.html`, which opens straight from `file://`.

## 2026-10-24

- **Update**: [nebula-nixploit](nebula-nixploit.md) adds k to the `nixploit`
  group and appends a post-run `chmod g+r` on the report, since upstream
  creates it with mode 0600.
- **Creation**: [nixploit](nixploit.md) and
  [nebula-nixploit](nebula-nixploit.md). The new `nixploit` input
  (manic-systems/nixploit, follows nixpkgs) provides a NixOS module that runs
  a daily NVD and OSV scan of nebula's running closure, with the Kbuild
  filter for the running kernel and the upstream-history check that OSV's
  GIT dump turns on. The module enables node_exporter, so the host file
  binds it to 127.0.0.1.
- **Update**: P11 and P13 measured ([determinate](determinate.md),
  [store-optimise](store-optimise.md)). A cached miss expired at t=303 s with
  300, while 3600 still hid the path at t=343 s. Deduplicating a
  texliveMedium download took 2.8 s on top of its 8.2 s, now moved to the
  weekly job.
- **Update**: nh removed and nrs2 renamed [nrs](nrs.md). The nh twins
  (`modules/{darwin,nixos}/nh.nix`) and their card are deleted. `nrb` is now
  `nrs --dry`, `nrt` is `nrs --test`, and both are installed by the nrs
  twins. The transient unit is `nrs-switch-to-configuration`. Earlier entries
  below keep the name nrs2, which was the tool's name when they were
  written.
- **Creation**: [store-optimise](store-optimise.md) (report P13).
  `auto-optimise-store` is off, replaced by a weekly persistent
  `nix-store --optimise` at Sun 04:00.
- **Update**: `nrt` is `nrs2 --test` on both OSes, moved from nh to
  [nrs2](nrs.md). nrs2's darwin `--test` runs activate's check mode
  directly, because `darwin-rebuild check` performs a full activation on
  macOS ([decision](../decisions/nrs-darwin-check-mode.md)). Confirmed on
  `k`: the old `sudo nrt` activated the new build, while the new one printed
  `ok` and changed nothing. [nrs2](nrs.md) now refuses to run under sudo.
- **Creation**: [generations](generations.md) (report P15). `nix-gc` becomes
  collect-only behind a prune step. The system profile keeps:
  - the current boot and the two before it (from the journal);
  - the last boot on another kernel semver;
  - the boot default and the running system;
  - the previous good switch.

  Other profiles keep 7 days. Every bootloader install GC-roots what the
  GRUB menu lists ([decision](../decisions/generation-retention.md)).
- **Update**: [generations](generations.md), refined. The kernel fallback
  compares `MAJOR.MINOR.PATCH` only, ignoring rebuilds and suffixes. "The
  generation before the default" became "the previous good switch", the
  newest other system stc logged `finished switching` for, with
  numbered-before-default only as the no-record fallback.
- **Update**: [nrs2](nrs.md) gains `--plan` (report P10) and `--status`
  (P17). `--plan` is dry-activate plus stc-ng's user pass run dry as the
  user, because dry-activate exits before that pass. It flags units the
  switch would restart while they are mid-run
  ([decision](../decisions/nrs-plan-user-pass.md)). `--status` is a no-root,
  no-build consistency check that exits 1 when something needs attention.
  `--dry` and `--plan` now compare the kernel and PAM against the new build.
  The sops output collapses the two runs' four key-import lines into one
  colored line, marks secret changes with `+`, `~` and `−`, and shows errors
  in red. Tested live in a herdr pane with `nix run .#nrs2 -- --plan`.
- **Creation**: [user-oneshot-check](user-oneshot-check.md), an evaluation
  warning for user oneshots that a switch could block on (report P7). It
  is silent on nebula today, and it flagged an injected hazard.
- **Update**: the capture oneshots in
  [users-k-helium](users-k-helium.md), [users-k-noctalia](users-k-noctalia.md)
  and [git](git.md) set `TimeoutStartSec = "2min"` (P8).
  [determinate](determinate.md) sets `narinfo-cache-negative-ttl = 300` (P11).
  nh's `NH_NO_CHECKS` rationale is corrected (P5). The report is
  `docs/nrs-pipeline.html`.
- **Update**: [dotfiles-stow](dotfiles-stow.md) restow speed, corrected. The
  previous entry blamed a per-package `sudo`; measured, that is 0.03 s. The
  cost was the self-heal's per-file subshells (~10 ms per file on macOS).
  Batched link resolution takes the Mac from 2.55 s to 0.80 s for 21
  packages.
- **Update**: [dotfiles-stow](dotfiles-stow.md) runs the whole restow once as
  the user, not one `sudo -u k` per package (Mac: 2.76 s for 20 packages).
  It gains a `fold` list; darwin folds `karabiner`, so `~/.config/karabiner`
  is a directory link as Karabiner requires. [macos-defaults](macos-defaults.md)
  stops nix-darwin's unconditional `killall Dock`, and its stub card is
  written up. [nrs2](nrs.md) collapses Homebrew's `Using` lines and dims the
  sops lines.
- **Update**: [nrs2](nrs.md) changes after a code review. Its boot-step skip
  now reads `grub.cfg` under its existing sudo instead of trusting a
  user-local record, so it also repairs the menu after a manual GC or a
  rollback. The [configuration](configuration.md) `nix-gc` `ExecStartPost`
  hook is removed. `--dry --test` is an error instead of activating;
  `--boot` warns where it does nothing; generation numbers prefer the
  profile's selection and compare as numbers
  ([decision](../decisions/nrs-boot-menu-check.md)).
- **Update**: [nrs2](nrs.md) skips the profile and boot steps when the boot
  default already is the new build and its own record says it wrote that
  boot entry (`--boot` forces them). To compensate,
  [configuration](configuration.md) adds a GRUB-refresh `ExecStartPost` to
  `nix-gc.service`, so the menu never lists collected generations.
- **Update**: [dotfiles-stow](dotfiles-stow.md) reports as an NDJSON event
  stream, and [nrs2](nrs.md) renders it, plus switch-to-configuration's plan
  lines, as a live progress line and a colored summary
  ([decision](../decisions/stow-ndjson-activity.md)). The card's stale
  `runuser` claim is corrected to `setpriv`.
- **Update**: [configuration](configuration.md). `useOSProber` is off and
  Windows is a static GRUB chainload entry (`extraEntries`, `mkBefore`, ESP
  UUID `B658-8653`). This removes os-prober's per-rebuild rescan of the
  Windows disk and its `lsblk: /dev/mapper/no*[0-9]` noise. [nrs2](nrs.md)'s
  `boot` step now passes `NIXOS_NO_CHECK=1`: its `test` step already ran the
  pre-switch checks, and for `boot` they only print "Not checking switch
  inhibitors".
- **Creation**: [nrs2](nrs.md) is a pair of twin modules (NixOS and
  darwin) installing a prototype nh-free `nrs` beside the real one for
  comparison. It uses `nom build` and `dix`, then each OS's own activation,
  streams the output, and ends every exit with a state report. On NixOS,
  `switch-to-configuration test` runs as a transient systemd unit (Ctrl-C
  detaches), with a stall watchdog and a notice when an earlier plan replays.
  On darwin it does what nh does: profile, then `darwin-rebuild activate`.
- **Update** — [herdr-update-check](herdr-update-check.md): retargeted from
  "nixos-unstable ≥ 0.8.2, drop the pin" (stale since the fork; it nagged
  daily) to "upstream herdrdev/herdr `releases/latest` newer than our
  `vX.Y.Z-custom` base (`pkgs.herdr.version`), rebase the fork". The check
  moved to a standalone `herdr-update-check.sh` under `writeShellApplication`,
  and the unit is now `Type=exec` + `restartIfChanged = false`
  ([decision](../decisions/user-oneshots-skip-switch-restart.md)).
- **Update** — [users-k-helium](users-k-helium.md),
  [users-k-noctalia](users-k-noctalia.md), [git](git.md): capture oneshots
  set `restartIfChanged = false`; same decision.
- **Update** — [herdr](herdr.md): fork tag is `v0.9.5-custom`; nixpkgs'
  herdr no longer figures in the pin.

## 2026-10-14

- **Update** — [core](core.md): `nixpkgs.config` gains an
  `allowUnfreePredicate` list with its first entry, `p4v`
  ([decision](../decisions/p4v-nix-apps-dont-strip.md)).

## 2026-10-11

- **Update** — [configuration](configuration.md), [neovim](neovim.md):
  snowglobe-factory's debloat (eb2429a1) deleted the `nix-tools` profile
  (b0a0d97b), which broke `nrs` with "option
  `snowglobe-factory.profiles.nix-tools` does not exist". Its package payload
  is now inlined into nebula's `environment.systemPackages`, beside the
  `hardware-tools` inline from 2026-09. The same debloat (dd10b7e0) stopped
  force-enabling neovim and defaults `programs.vim.enable = true` instead, so
  the NixOS neovim module pins `programs.vim.enable = false` to keep the
  `vim` → `nvim` alias collision-free.

- **Creation** — [user-packages](user-packages.md) gains a NixOS twin
  (`modules/nixos/user-packages.nix`): the same debloat (1f9de238) flipped
  snowglobe's default-on bat, lazygit, ripgrep, yazi, jq, zip, brightnessctl
  and nix-index-database/comma to off, which the `nvd diff` exposed as nine
  binaries the stow zsh/git/nvim/Hyprland configs call by name. The module
  re-enables them (nixpkgs modules for bat/lazygit, snowglobe's program
  modules for the rest) and imports the new `nix-index-database` flake input
  for the prebuilt command-not-found db and comma-with-db.

## 2026-10-09

- **Update** — [helium-chrome-shim](helium-chrome-shim.md): new host-selective
  option `programs.helium-chrome-shim.purgeGoogleChrome` (enabled on
  [k](../hosts/k.md)) that boots out and deletes Google's system updater
  (GoogleUpdater/Keystone) and any real `Google Chrome.app` before planting
  the shim. Google's stale Chrome ticket had been reinstalling real Chrome
  over the version-less shim since 2026-08-27 (see the
  [decision record](../decisions/helium-chrome-shim.md), amended).

## 2026-10-02

- **Creation** — [astro-mixamp](astro-mixamp.md): WirePlumber rule raising the
  ASTRO MixAmp Pro's `priority.session` to 3000, so a suspend/resume that
  renames it (`…-00.2`) no longer drops the default to the motherboard USB audio.

- **Update** — [users-k-noctalia](users-k-noctalia.md), [hyprland](hyprland.md):
  `programs.swaync.enable = false`. Noctalia owns the notification bus name, so
  snowglobe's swaync crash-looped (5k+ restarts).

- **Update** — [users-k-noctalia](users-k-noctalia.md), nh: bare
  linux-pam module names in `/etc/pam.d/login`, so the lock screen survives
  glibc bumps; `nrs`/`nrt` warn when PAM's glibc differs from the booted
  system's.

- **Creation** — [slack-leave-devopsinc](slack-leave-devopsinc.md): universal
  darwin module installing the package via `environment.systemPackages`
  (not user packages) so nix-darwin copies its app into
  `/Applications/Nix Apps` for Spotlight.

## 2026-09-30

- **Deprecation** — rtk: removed the cross-OS twin (`modules/darwin/rtk.nix`
  / `modules/nixos/rtk.nix`) and its catalog doc, including the darwin
  `postActivation` bridge that symlinked `~/Library/Application Support/rtk/`
  to the stowed config. [claude-account-selector](claude-account-selector.md)
  no longer uses rtk as its per-profile hook example.

## 2026-09-27

- **Update** — [configuration](configuration.md), [hyprland](hyprland.md):
  snowglobe-factory bump — `mkNixosHost` dropped `nixImplementation` (no lix
  default left to opt out of), `desktop.installWaylandDeps` → `installWaylandTools`,
  `profiles.hardware-tools` removed (payload inlined), vesktop re-added via its
  own `programs.vesktop` key, pnpm-10.29.2 whitelist dropped.

- **Update** — [herdr](herdr.md): fork `custom` rebased onto upstream
  `v0.9.1` and tagged `v0.9.1-custom`; the `herdr` input now pins that tag
  instead of tracking the branch.

## 2026-09-13

- **Creation** — [iv](iv.md): `pkgs/iv.nix` had been a flake output only
  (`nix run .#iv`), never installed; added the `iv` overlay plus ungated
  darwin/nixos twins so `iv` lands on PATH everywhere.

## 2026-08-30

- **Update** — [herdr](herdr.md): tab-bar indicator description moved off
  the retired `{ type = "token" }` patch to the fork's [ANSI command
  entries](../decisions/herdr-ansi-tab-bar-entries.md) (`dotbar-usage`
  renderer, build-identity stamp in `herdr --version`), and the pin story
  corrected — dropping the fork now requires upstreaming the tab-bar change
  first, not just nixpkgs ≥ 0.8.2.

- **Update** — [herdr](herdr.md): input swapped to the kriswill/herdr
  staging fork's `custom` branch; the overlay is a plain re-export again and
  `overlays/herdr-tab-bar-token.patch` is retired.

- **Update** — [herdr](herdr.md): both class modules now consume overlaid
  `pkgs.herdr` (input package + `overlays/herdr-tab-bar-token.patch`); see
  the [token-bar patch decision](../decisions/herdr-token-bar-patch.md).

- **Update** — [herdr](herdr.md): config.toml gained a `ui.tab_bar_right`
  command entry rendering the Claude weekly-usage indicator; linked the
  [herdr-usage-tab-indicator decision](../decisions/herdr-usage-tab-indicator.md).

## 2026-08-22

- **Update** — [Herdr](herdr.md): upstream-flake pin bumped `v0.8.0` →
  `v0.8.2`; [herdr-update-check](herdr-update-check.md)'s pinned version and
  the docs/fastfetch.md notes updated to match. Nixpkgs still ships 0.7.5.

## 2026-08-19

- **Update** — [Yazi](yazi.md): yazi 26.8.15 version skew fixed — vendored
  faster-piper patched for the `Url.spec.is_search` API, and new
  `overlays/git-yazi.nix` (TEMPORARY) bumps `yaziPlugins.git` past the
  stale nixpkgs pin whose pre-rewrite fetcher left "git" background tasks
  pending until quit.

## 2026-08-06

- **Update** — [macos-defaults](macos-defaults.md): fn/🌐 key tap set to
  "Do Nothing" (`system.defaults.hitoolbox.AppleFnUsageType`), disabling the
  emoji-picker popup on a bare fn press; fn+e (or ctrl+cmd+space) still opens
  it on demand.

## 2026-08-03

- **Update** — [fastfetch](fastfetch.md): promoted from a darwin-only wrapper
  to a Dual Module. Both classes now declare `programs.fastfetch.logo` +
  `logoPaddingTop` and build the wrapped binary through the new shared
  `lib/fastfetch-logo-wrapper.nix`; each host picks its image beside its
  registration (`hexley-nix.png` on the Macs, `Nebula.png` on nebula). The
  stowed config.jsonc lost its logo `source` — the option is now the single
  place a logo is chosen. On nixos the wrapper rides in via snowglobe-factory's
  own `programs.fastfetch.package` option instead of a colliding
  systemPackages copy.

- **Update** — [herdr](herdr.md): pin moved from preview tag
  `preview-2026-07-29-44b3adb12552` to stable `v0.8.0`, released upstream
  today with the #835 pixel-size fix (nixpkgs still ships 0.7.5, so the pin
  stays). The binary now reports "0.8.0" (the preview still said "0.7.5").
  [herdr-update-check](herdr-update-check.md) retargeted: fires when
  nixos-unstable ships >= 0.8.0 (equality included), and its notification
  now names both class modules.

- **Update** — [fastfetch](fastfetch.md): darwin now wraps the package
  (symlinkJoin + wrapProgram) to pass `--logo` with `hexley-nix.png`
  (Hexley on the Nix snowflake, new in the stow tree; the old Apple
  `logo.png` renamed to `dark-apple.png`), overriding the shared
  config.jsonc's `Nebula.png` source on macOS only — the config stays
  untouched per `docs/fastfetch.md`'s don't-swap-the-source warning.

- **Update** — [dotfiles-stow](dotfiles-stow.md): the shared restow script
  now passes `--ignore='\.cache' --ignore='\.DS_Store'` to stow, after a
  root-owned `.cache/` dropped inside `home/fastfetch` made user-level stow
  error and silently skip that package on every restow (full post-mortem in
  `docs/fastfetch.md`). `.gitignore`'s root-only `/.cache` entry broadened
  to `**/.cache/` for the same reason.

- **Update** — [herdr](herdr.md): darwin joins the upstream preview-flake pin.
  New `modules/darwin/herdr.nix` twin (installs the `herdr` input's package +
  `herdr-nav` on `environment.systemPackages`, mirroring the NixOS module);
  the nixpkgs-stable `herdr`/`herdr-nav` entries leave
  [user-packages](user-packages.md). Doc promoted NixOS Module → Dual Module.
  Dropping the pin (see [herdr-update-check](herdr-update-check.md)) now
  reverts both OSes.

## 2026-08-02

- **Creation** — [xdg-open-journal](xdg-open-journal.md): universal NixOS
  module shadowing `xdg-open` in `$PATH` (`lib.hiPrio` writeShellScriptBin);
  on a tty it diverts stdout — the `(objectpath …)` reply tuple gdbus prints
  because snowglobe sets `xdg.portal.xdgOpenUsePortal` — to
  `systemd-cat -t xdg-open` along with the invocation, so
  `journalctl -t xdg-open` shows what was opened; non-tty stdout passes
  through. The [zsh](zsh.md) `open()` `/dev/null` redirect was dropped in the
  same change (it would defeat the tty check).
- **Change** — [herdr](herdr.md): NixOS install now pinned to upstream preview
  tag `preview-2026-07-29-44b3adb12552` via a new `herdr` flake input (upstream
  ships its own flake; built from source) for the pixel-size fix
  (herdrdev/herdr#835) stable 0.7.5 lacks; `experimental.kitty_graphics = true`
  added to the stow `config.toml`. Together these enable in-pane image
  rendering (fastfetch/yazi) — see `docs/fastfetch.md`. Darwin stays on
  nixpkgs stable.

- **Update** — [devenv](devenv.md): gains a "Per-project use" section — the
  flake-explorer pairing convention (devenv.nix twins the flake devShell,
  devenv.lock derived from flake.lock) linking the new
  [devenv-lock-derived-from-flake-lock](../decisions/devenv-lock-derived-from-flake-lock.md)
  decision.
- **Update** — [users-k-noctalia](users-k-noctalia.md): gains
  `disabledModules = [ "programs/wayland/noctalia.nix" ]` — nixos-unstable's
  new `programs.noctalia` module collided with the upstream noctalia-shell
  flake module snowglobe-factory imports, breaking nebula's eval. The flake
  module wins; see the
  [decision record](../decisions/noctalia-flake-module-over-nixpkgs.md).

## 2026-08-01

- **Creation** — [devenv](devenv.md): new cross-OS twin modules install
  `pkgs.devenv` on both classes; cd auto-activation via devenv 2.1's native
  `devenv hook zsh` in the stowed `integrations.zsh` (nested-shell
  mechanism), deliberately not via [direnv](direnv.md)'s
  `~/.config/direnv/lib` idiom — see the
  [decision record](../decisions/devenv-native-hook-over-direnv.md).
  direnv.md gained the backlink.

## 2026-07-28

- **Update** — [herdr](herdr.md): ships
  [herdr-nav](../packages/herdr-nav.md) alongside herdr on both OSes, and its
  `config.toml` now routes `ctrl+h/j/k/l` through it instead of binding
  `focus_pane_*` directly, so nvim keeps those keys inside its own splits.
  [tmux](tmux.md) gained a backlink to the shared nvim side. See the
  [decision record](../decisions/vim-aware-pane-navigation.md).

## 2026-07-27

- **Creation** — [herdr](herdr.md): terminal agent multiplexer from nixpkgs,
  installed everywhere — a NixOS module plus a darwin
  [user-packages](user-packages.md) entry (deliberately not a twin pair).

## 2026-07-25

- **Update** — [claude-account-selector](claude-account-selector.md): note
  that profile isolation also shapes user-level skill deployment, linking the
  new [split stow packages decision](../decisions/claude-skills-split-stow-packages.md).

## 2026-07-22

- **Update** — [yazi](yazi.md): stub upgraded; the markdown-preview plugin
  `faster-piper` moved from a flake-input store symlink to a vendored fork
  in the stow tree with interruption-safe, atomic cache generation (see
  [vendor-faster-piper-fork](../decisions/vendor-faster-piper-fork.md));
  the activation script now links only `git` + `types.yazi` + the flavor.

## 2026-07-20

- **Update** — rtk /
  [claude-account-selector](claude-account-selector.md): the darwin rtk twin
  now bridges rtk's macOS config path — rtk reads user-global
  config/filters from `dirs::config_dir()` = `~/Library/Application
  Support/rtk` (XDG ignored on macOS), so the stowed `~/.config/rtk/`
  files were silently unread on darwin; a `postActivation` script (order
  1600) symlinks `{config,filters}.toml` across, per-file because rtk
  keeps mutable state (`history.db`) in the same dir. Also registered
  rtk's Claude Code hook on `k` — `rtk init -g --auto-patch` once per
  claude-account-selector profile (`CLAUDE_CONFIG_DIR=~/.claude-me` and
  `~/.claude-work`), patching each profile's `settings.json` with the
  `PreToolUse`/`Bash` → `rtk hook claude` rewrite hook and dropping
  `RTK.md` + the `@RTK.md` CLAUDE.md reference.

## 2026-07-19

- **Creation** — [gnome-keyring](gnome-keyring.md): `services.gnome.gnome-keyring.enable
  = true;`, added because atuin-desktop's Hub-connect "Accept" button was
  permanently stuck — its `confirm()` handler has no try/catch around the
  keyring-save Tauri call, so with no Secret Service running it fails and
  the dialog can never dismiss (root-caused by reading `DesktopConnect.tsx`
  and `auth.ts` upstream). Traced with `busctl --user status
  org.freedesktop.secrets` → no owner, no gnome-keyring/kwallet process.
  First attempt at this module had **zero effect**: `mkForce false` was
  already set in [sudo-1password.nix](../hosts/nebula.md) from the earlier
  1Password sudo-ssh-agent work, which always wins over a plain `= true`.
  That force went further than its own comment's stated intent
  ("keyring secrets/pkcs11 stay enabled") — the actual SSH_AUTH_SOCK
  conflict is fully isolated one line above by
  `services.gnome.gcr-ssh-agent.enable = false;` alone — so the `mkForce`
  was removed rather than fought with a second `mkForce`. Verified both
  ways post-fix: `gnome-keyring.enable` → `true`, `gcr-ssh-agent.enable`
  stays `false`, full nebula closure builds.
- **Update** — [zsh](zsh.md): atuin CLI sync enabled and verified working
  (`auto_sync = true`, `docs/atuin.md` Sync section). Two findings worth
  keeping straight: (1) atuin 18.x defaults to Hub-native sync — `atuin
  login -u <user>` saves a `hub_session` row in `meta.db`, never a
  `~/.local/share/atuin/session` file (that's a legacy-login-only artifact,
  doesn't exist here) — so `atuin account link` correctly errors "No CLI
  session found" on this account type, it's not applicable, not broken; (2)
  `atuin login`'s password/key prompts open `/dev/tty` directly and panic
  (ENXIO) when run through Claude Code's `!` relay — needs a real terminal.
  Confirmed sync works by running `atuin sync` directly (uploaded records,
  "Sync complete!"), not by trusting `atuin status`'s `Last sync` field,
  which didn't visibly update in testing.
- **Creation** — atuin-desktop: `pkgs.atuin-desktop` (Tauri
  GUI runbook editor, same upstream project as the [atuin](zsh.md) CLI)
  installed nebula-only. Single-file module — the derivation ships its own
  `.desktop` entry/icons, so `environment.systemPackages` is the whole thing,
  no `desktop-entries` stow work needed. Universal within the nixos class
  (single host today); retrofit a `programs.atuin-desktop.enable` gate if a
  second, non-desktop NixOS host appears. Playbook: `docs/atuin.md`. First
  real-machine launch hit "Failed to create welcome workspace — Permission
  denied (os error 13)"; traced to upstream source (`workspaces.rs`,
  `copy_welcome_workspace`) — it copies its bundled example workspace out of
  the Nix store with `fs::copy` (preserves the store's `444` perms) then
  immediately rewrites the copy, EACCES every time on any Nix install.
  Verified live: the copied `atuin.toml` really is `444`. No nix-side fix
  possible; documented as a known upstream bug with a workaround ("Create
  new workspace" instead of the auto-offered one).
- **Update** — [zsh](zsh.md): the CLI's stow-managed `home/atuin/.config/atuin/config.toml`
  never actually got symlinked on nebula's first `nrs` after this module
  landed — something (most likely atuin-desktop's own "is the CLI
  installed?" first-run check) ran the `atuin` binary and auto-wrote a full
  default config to that path *before* the rebuild's stow activation ran,
  so stow found a real file already there and silently skipped the whole
  package. `history_filter`/`auto_sync`/`update_check` were dead the whole
  time. Fixed by hand (`rm` the stray file, `stow --restow atuin`);
  full gotcha in `docs/atuin.md` Learned behaviours.

- **Creation** — rtk: cross-OS twin (`modules/darwin/rtk.nix` /
  `modules/nixos/rtk.nix`) mounting the rtk package onto
  `environment.systemPackages`. Registering `pkgs.rtk` under
  `perSystem.packages` alone (as first done) only creates a flake output
  (`nix build .#rtk`) — it never reaches a host's own `pkgs`, so `nrs`/nixos-
  rebuild installed nothing until the [overlay](overlays.md) plus these
  module twins were added (see the [add-package playbook](../playbooks/add-package.md)
  step 3, easy to skip for a package that also happens to build standalone).

- **Update** — rtk: cross-linked the
  [nix/direnv custom filters decision](../decisions/rtk-nix-direnv-filters.md).

## 2026-07-18

- **Update** — [zsh](zsh.md): swapped `hstr` for `atuin` as the Ctrl-R
  history picker (both class twins' package lists, `home/zsh/`'s
  `integrations.zsh`/`.zshrc` comments). `atuin init zsh` also claims
  Up-arrow, unlike hstr. New stow package `home/atuin/.config/atuin/config.toml`
  (mirrors [starship](../modules/zsh.md)'s pattern — a plain config file, no
  nix module needed since it embeds no store paths) sets `auto_sync = false`
  / `update_check = false`: no sync account is configured on any host, so
  both would otherwise be dead network calls on every shell start. Playbook:
  `docs/atuin.md`.
- **Update** — [gtk-dark](gtk-dark.md) now declares
  `programs.dconf.profiles.user.databases` with
  `org/gnome/desktop/interface.color-scheme = "prefer-dark"`, instead of
  relying on whatever value happened to already be sitting in nebula's live
  dconf database. Trigger: Nautilus warned
  `gtk-application-prefer-dark-theme … is unsupported` — that legacy key
  (removed from `home/gtk`'s `gtk-4.0/settings.ini`, kept in `gtk-3.0`) was
  the only thing actually giving libadwaita apps a dark theme, since the
  portal had no declared `color-scheme` to broadcast.
- **Creation** — [localsearch](localsearch.md): enables
  `services.gnome.localsearch` (nixpkgs's rename of `tracker-miners`) so
  `org.freedesktop.Tracker3.Miner.Files` is D-Bus-activatable — Nautilus
  was warning "the name is not activatable" for it. Both fixes and the
  still-unfixable third Nautilus warning (Mutter `ServiceChannel`, GNOME
  Shell-only) are covered in the
  [decision record](../decisions/nautilus-dbus-warnings.md).

## 2026-07-16

- **Creation** — [gui-path](gui-path.md): GUI apps get the nix PATH.
  Two-pronged: `launchd.user.envVariables.PATH` (user-domain `launchctl
  setenv` at activation — Dock/Finder-launched apps otherwise inherit the
  bare `/usr/bin:/bin:/usr/sbin:/sbin`) plus a `home/zsh/.zshrc` shim for
  apps that parse `~/.zshrc` to recover PATH instead of trusting their
  environment (Claude Code desktop's documented probe). The shim is inert
  for real shells: [zsh](zsh.md)'s ZDOTDIR points zsh at
  `~/.config/zsh/.zshrc` on both OSes, which is precisely why the probe
  found nothing before. Trigger: Claude Code desktop's CI monitoring
  reporting "gh not installed" while gh (nix profile only) worked in every
  terminal.

## 2026-07-15

- **Creation** — [oled-resume-bump](oled-resume-bump.md) /
  `modules/hosts/nebula/oled-resume-bump.nix` / docs/hyprland.md: the DP-3
  OLED (PG34WCDM) sometimes stays black after resume while Hyprland reports
  the output live; a per-output DPMS bounce wakes it, so
  `powerManagement.resumeCommands` now runs one on every resume
  (root → `runuser -u k`, hyprctl from `config.programs.hyprland.package`).
  Same day, live recovery of both panels used the escalation path: the
  two-step *mode* bounce (docs/hyprland.md Learned behaviours), which forces a
  real DP link retrain when DPMS cycling isn't enough. Also recorded in
  docs/hyprland.md: `hyprctl dispatch '<lua expr>'` shorthand works
  (`hl.dsp.dpms("off", "DP-3")`) and is simpler than
  `hyprctl eval 'hl.dispatch(...)'`.

## 2026-07-11

- **Creation** — [ssh-private-hosts dual module](ssh-private-hosts.md):
  the k-only sops ssh hosts setup generalised across machines. The sops file
  moved `modules/hosts/k/ssh-hosts.yaml` → shared
  `modules/hosts/ssh-hosts.yaml`, re-encrypted with nebula as a second
  recipient (fresh encryption from k's deployed `/run/secrets` plaintext read
  over ssh — public recipients only, no host-key decryption); twin modules
  deploy it to `~/.ssh/config.d/private-hosts` per OS (darwin gated
  `programs.ssh-private-hosts.enable`, on for k; nixos universal + tmpfiles
  for the k-owned `~/.ssh/config.d`). `home/ssh` is now cross-platform
  (relative `Include config.d/*`, per-OS 1Password `IdentityAgent` via
  `Match exec uname`) and left the nixos stow skip list. Verified: nebula
  age key (1Password) decrypts to byte-identical content; nebula toplevel
  builds; darwin k/mini cross-eval with the gate true/false.

## 2026-07-10

- **Update** — [claude-account-selector](claude-account-selector.md) /
  [claude-profile-isolation](../decisions/claude-profile-isolation.md): new
  `fallbackProfile` option symlinks `~/.claude` → `~/.claude-<profile>` at
  activation (order 1601), closing the env-loss hole where a desktop launch
  that misses the LaunchAgent's `CLAUDE_CONFIG_DIR` (login race / var-less
  relaunch chain, seen 2026-06-28 and 2026-07-10) silently grows a stray
  config tree in `~/.claude`. Activation never deletes a real `~/.claude`
  directory — it warns and waits for a hand migration. Host `k` sets
  `fallbackProfile = "me"`. Trade-off recorded: env-loss is now silent, and
  a work session that misses the env var lands in the personal profile.

- **Creation** — [helium-chrome-shim](helium-chrome-shim.md) /
  [decision](../decisions/helium-chrome-shim.md): dropped the chromium cask from
  [homebrew](homebrew.md) (Helium is the browser now), which broke
  chrome-devtools-mcp on the Macs — Puppeteer probes the literal
  `/Applications/Google Chrome.app/…` path for channel `stable`
  (existence-only, no env override) and the Claude Code plugin passes no
  browser flag (plugin MCP args aren't user-overridable). Fix (Kris' idea): a
  nix-darwin activation script plants a 2-line `exec` wrapper at that exact
  path → Helium; `exec` keeps the PID so launch/close semantics are
  unchanged. Verified the full matrix (headful/headless × isolated/persistent
  × SIGTERM/stdin-EOF close × `--browserUrl` attach) — all pass, no orphaned
  processes; live plugin tools drove Helium without a session restart.
  Guarded: no-op/self-clean without Helium.app, never touches a real Chrome
  (Mach-O vs `#!`). Also documented in `docs/helium.md`; homebrew.md stub
  upgraded (zap-cleanup gotcha).

## 2026-07-05

- **Update** — [codebase-memory-mcp](codebase-memory-mcp.md) is now a
  Dual Module: the fork (`1d99463`) gained
  `nixosModules.codebase-memory-mcp` — a systemd user service twin of the
  launchd agent, same `cbm-daemon` FIFO wrapper — and cross-platform
  `cbm-tools` (cbm-ctl grew a compile-time `systemctl --user`/`journalctl`
  backend; the server build needed `patchShebangs` because the Linux sandbox
  lacks `/usr/bin/env`). Re-exported by `modules/nixos/codebase-memory-mcp.nix`
  and enabled on [nebula](../hosts/nebula.md) via
  [nebula-codebase-memory-mcp](nebula-codebase-memory-mcp.md);
  verified live (unit active, UI on :9749, cbm-ctl status/restart).

## 2026-07-04

- **Update** — [dnsmasq](dnsmasq.md): filled in the previously
  stub description with what dnsmasq actually is (lightweight DNS
  forwarder/cache + DHCP/router-advertisement/network-boot infra) and how
  this repo uses it (loopback-bound local resolver for `localhost`/`p4c`,
  not a network-facing server); added `## Citations` linking the upstream
  docs, man page, and the nix-darwin `services.dnsmasq` option reference.

## 2026-07-03

- **Creation** — nebula's Nix implementation swapped from Lix to Determinate
  Nix via the new [determinate](determinate.md) nixos-class module
  (imports the determinate flake input's NixOS module; snowglobe-factory unforked —
  its `setDefault`/1337 `nix.package = lix` loses to the module's plain
  assignment). Motive: Lix lacks Nix ≥2.26 relative-path input locking
  (lix#641, Flakes frozen), so the `./flakes/*` sub-flake inputs re-locked to
  machine-local store paths on every rebuild, churning `flake.lock` twice per
  `nrs` plus every direnv reload. The lock's sub-flake nodes are now stable
  relative paths with a `parent` field; lazy trees also stop the dirty-tree
  store copies. Full rationale:
  [Replace Lix With Determinate Nix](../decisions/lix-to-determinate.md).

- **Update** — nrs/nrt became real executables and gained a sibling: the
  nh module now ships `writeShellScriptBin` helpers `nrs`
  (nh darwin switch), `nrb` (nh darwin build — no root, safe for agent
  harnesses), and `nrt` (darwin-rebuild check; both `nh darwin test` and
  `darwin-rebuild test` have been removed upstream, so the old nrt alias was
  silently broken). The `environment.shellAliases` block left core.nix —
  aliases only exist in interactive zsh, which is why `nrs` was unavailable
  from non-interactive shells.
- 2026-12-13: freehand: new module twins `modules/{nixos,darwin}/freehand.nix` re-export the sub-flake's one `programs.freehand` module (`flakes/freehand/module.nix`: `enable`, `package`, `herdrStatus.enable`, read-only `finalPackage`); `modules/hosts/nebula/freehand.nix` enables it with the Herdr status patch, replacing `pkgs.freehand` in nebula's package list. Checked: nebula's toplevel evaluates with the patched build in `systemPackages`; `darwinConfigurations.k` evaluates with the module off, and on through `extendModules`. Docs: modules/freehand.md, modules/nebula-freehand.md, packages/freehand.md.
- 2026-12-13: nebula-freehand: `/etc/freehand/plain` links to FreeHand built without the Herdr status patch, for the coordinator's sandboxed workers (their cleared environment hides the launch mark from the patched build, which would then report beside the supervisor). Checked: the link's target evaluates to the unpatched build (no OSC 7501 in its `ui.py`), a different store path from `finalPackage`; nebula's toplevel evaluates. Not checked: the link on the running system (needs `nrs`), a worker run against it.
