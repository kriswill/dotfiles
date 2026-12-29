# Log

## 2026-12-29

- **Update**: [Update rules beside the pins](pin-watch.md): every pinned version has a rule now, Herdr's too, without a second alert.

## 2026-12-28

- **Update**: [CI](ci-github-actions.md) evaluates all four hosts on Linux and builds none. GitHub hands out Mac runners unreliably, and the hosts are built on k. A green check no longer means a host builds.

## 2026-12-27

- **Update**: [Install P4V from nixpkgs](p4v-nix-apps-dont-strip.md) is at 2026.4. pin-watch only sees a reissued build of the pinned line, so a new line has to be looked for by hand.

- **Update**: [nebula Runs nixpkgs' Nix](nebula-nixpkgs-nix.md): why direnv stopped with a narHash mismatch after a new commit, and the line in `.envrc` that avoids it.

## 2026-12-26

- **Update**: [Herdr Askpass](herdr-askpass-sudo-where-you-are.md) applies to the FreeHand Bash child, without changing the process-wide or system environment.

- **Creation**: [Keep the private MCP client out of public lock updates](private-mcp-client.md) preserves credential-free host builds.

- **Update**: [Report FreeHand activity](freehand-herdr-status.md): a question the model waits on is reported as blocked, new in FreeHand 0.2.0.

## 2026-12-18

- **Update**: [Graft FFmpeg and a Perl-Free git](ffmpeg-git-grafts.md): nebula's FFmpeg graft moves from 9.0.3 to 9.1, a minor release under programs built against 9.0, on the strength of unchanged sonames and a symbol check of the built system.

- **Deprecation**: [Ignore libmad CVE-2018-7263 Instead of Upgrading](libmad-cve-2018-7263-ignore.md) is retired: with libmad 0.16.5 the finding is gone and the rule was removed.

- **Creation**: [nebula Runs nixpkgs' Nix](nebula-nixpkgs-nix.md): nebula leaves Determinate Nix (closed determinate-nixd, its own lagging library copies, 31 wasmtime findings with nothing to swap in) and gives up FlakeHub Cache, lazy trees and parallel evaluation. The Macs stay. [Replace Lix With Determinate Nix](lix-to-determinate.md) is marked replaced on nebula.

- **Update**: [pi as a bun-compiled binary](pi-bun-compiled-binary.md) gains one compile flag that is not upstream's, bun 1.5's `--trim`: 82 MiB instead of 147 MiB, at the cost of the executable no longer running as bun.

## 2026-12-17

- **Update**: [ffmpeg and git grafts](ffmpeg-git-grafts.md) records the Macs: a nix-darwin graft was built, reviewed by an outside model and dropped; the Macs get FFmpeg 9.0.3 directly and keep nixpkgs' git.

- **Update**: [ffmpeg and git grafts](ffmpeg-git-grafts.md) gains the Python modules section: a shared table of fixes used as spot grafts and as a build set, and why the default Python set is not replaced.

- **Creation**: [Graft FFmpeg 9.0.3 and a Perl-free git](ffmpeg-git-grafts.md), and give nebula's Hermes the system's builds, to clear 15 of the 17 critical CVEs in the 2026-12-17 scan without recompiling their dependents.

- **Creation**: [Pin Cachix inside devenv](devenv-cachix.md) so refreshing the fork cannot restore the incompatible 1.12.1 lock.

## 2026-12-15

- **Creation**: [Keep update rules beside their pins](pin-watch.md) instead of maintaining a second registry.

## 2026-12-12

- **Creation**: [Report FreeHand activity from the interactive turn loop](freehand-herdr-status.md) explains why icon registration and user hooks are insufficient.

## 2026-12-06

- **Creation**: [Stow pi's models.json and Read the aidc Key from sops](pi-aidc-key-in-sops.md): the untracked per-machine `models.json`, which held the key in plain text, becomes a stowed file whose `apiKey` is `!cat /run/secrets/pi-aidc-api-key`. Before the change, `git log --all --reflog -S<key>` found the key in no commit.

## 2026-12-05

- **Creation**: [Write Memory Notes with YAML Front Matter](memory-notes-front-matter.md): the notes in `memory/notes/` move their `id`, `kind`, `date` and `source` into front matter above the title. Cognee stores the file as written and takes nothing from it; the recall hook shows only a session's first `---`. The whole store re-syncs.
- **Creation**: [Add herdr-md View Types as Source Files Behind a Hooks Patch](herdr-md-view-registry.md): our additions to the viewer live in `flakes/herdr/pkgs/herdr-md-views/` and a small generic patch dispatches to them, so a new block type costs no new patch hunks; YAML front matter is the first view.
- **Update**: [hermes-herdr-integration-shell-hook](hermes-herdr-integration-shell-hook.md): the hook and wrapper drop their herdr TUI half (the `report-agent-session` call, the marker's `herdr` field); the Herdr-app status path is unchanged ([drop-herdr-tui](drop-herdr-tui.md)).
- **Creation**: [Drop the herdr TUI and Keep Only the Herdr App and hc](drop-herdr-tui.md): upstream stopped maintaining the TUI, so the fork input, `programs.herdr-cli`, herdr-nav and `home/herdr` are removed; herdr-md goes to the Macs and dotbar gets its own module. **Deprecation**: [vim-aware-pane-navigation](vim-aware-pane-navigation.md) (its herdr half), [herdr-ansi-tab-bar-entries](herdr-ansi-tab-bar-entries.md), [herdr-token-bar-patch](herdr-token-bar-patch.md), [herdr-usage-tab-indicator](herdr-usage-tab-indicator.md).

## 2026-12-04

- **Creation**: [Install pi as a Bun-Compiled Executable, Not the npm Bundle on Node](pi-bun-compiled-binary.md): Kris chose the compiled executable over Node 22 and over bun running the JavaScript (0.2 s startup against 0.5 s); `flakes/pi/nix/binary.nix` builds it from upstream's workspace build, and Node leaves the systems that install pi.
- **Creation**: [Give pi a Vertex-Only Service Account Key in sops](pi-vertex-service-account.md): the `pi-vertex` account (Vertex AI User only) with its key in `modules/hosts/pi-vertex.json` for k, mini and nebula replaces the per-machine gcloud login, whose lifetime the Google Cloud organization controls; [pi-upstream-nix-on-vertex](pi-upstream-nix-on-vertex.md) points at it.
- **Update**: [Curate the Dotfiles Agent Memory as Notes in Git](dotfiles-agent-memory-notes.md): the eval questions moved to `memory/questions.jsonl` with `merge=union`, after two hosts each appended `n30`/`n31` and the merge conflicted. New questions take `q-<hash>` ids from `notes.ts ids`; `notes.ts check` flags the duplicate id a union of two same-line edits leaves.

## 2026-12-03

- **Update**: [Project-Scoped Cognee Memory](dotfiles-cognee-project-memory.md): Claude Code and opt-in Codex sessions use the same notes dataset, with per-harness release pins.
- **Creation**: [Build pi from Upstream's nix/ and Run Gemini 4 Neon on Vertex with ADC](pi-upstream-nix-on-vertex.md): upstream's `importNpmLock` packaging over nixpkgs' `buildNpmPackage` (no deps hash per bump, room for patches); Vertex on agy's project; ADC chosen by Kris over an op-read API key; gcloud by comma, not installed (about 1 GiB).

## 2026-12-02

- **Update**: [Curate the Dotfiles Agent Memory as Notes in Git](dotfiles-agent-memory-notes.md): notes only. The docs sections left the store (recreated under the same id) and okf-cognee-sync was retired, after its load held the dataset lock for over an hour; notes cite docs by path and follow a refine/supersede/verify practice with `notes.ts stale` as backstop.
- **Deprecation**: [Mirror OKF Bundle into a Read-Only Cognee Dataset](okf-cognee-read-only-mirror.md): the mirror is retired; see [Curate the Dotfiles Agent Memory as Notes in Git](dotfiles-agent-memory-notes.md).
- **Creation**: [Build sudo_local's PAM Modules Universal, Linked to No libpam](universal-sudo-pam-modules.md): an x86_64 (Rosetta) `sudo` couldn't load the arm64-only Nix PAM modules, so Lansweeper's agent crash-looped every ~10 s and ReportCrash spent ~0.9 cores on its crashes. `pam_reattach` (overlay) and `pam_tid_gate` are now arm64 + x86_64, and `pam_reattach` binds to sudo's own libpam through `-U`.
- **Update**: [Gate sudo's Touch ID](sudo-touchid-gate.md) links the new record.
- **Update**: [Curate the Dotfiles Agent Memory as Notes in Git](dotfiles-agent-memory-notes.md): one store after the scratch-store test (notes recalled 15/15 when filtered to `dotfiles_notes`); docs as `okf` sections searched on demand; house rules as a recalled note plus a `Stop` hook nudge.
- **Creation**: [Curate the Dotfiles Agent Memory as Notes in Git](dotfiles-agent-memory-notes.md): the `dotfiles` store holds only notes from `memory/notes/`, synced from git by the `dotfiles-memory` skill; capture off; the cognee-local fork everywhere; chunk recall filtered to `dotfiles_notes`. Supersedes the capture and dataset parts of [Project-Scoped Cognee Memory](dotfiles-cognee-project-memory.md).

## 2026-12-01

- **Creation**: [Release the Cognee Server Fork from a custom Branch, by Tag](cognee-fork-releases.md): `main` mirrors upstream, `custom` carries the fork on upstream's latest release, releases are `v<upstream>+custom.<n>` tags with a GitHub release; mini pins the tag. First: `v1.6.11+custom.1`.
- **Update**: [One Shared PostgreSQL on mini](shared-postgres-on-mini.md): corrected. The pool outages were Cognee holding two connections per signed-in request, not SQLite's write lock; the same jam hit PostgreSQL at 17:21 UTC. Fixed in the fork, with a wider pool meanwhile.
- **Update**: [Native Cognee on Darwin](native-cognee-on-darwin.md): the module's private PostgreSQL cluster is replaced by an external database URL ([One Shared PostgreSQL on mini](shared-postgres-on-mini.md)).
- **Creation**: [One Shared PostgreSQL on mini](shared-postgres-on-mini.md): services on mini share one PostgreSQL server reached by peer login; Cognee's main database and session cache move there from SQLite, whose single write lock starved its pool.
- **Update**: [OKF Cognee Read-Only Mirror](okf-cognee-read-only-mirror.md) and [Project-Scoped Cognee Memory](dotfiles-cognee-project-memory.md): Antigravity's own principal, dataset and MCP server are gone; it stays a manually run harness without Cognee memory.

## 2026-11-30

- **Creation**: [Administer Cognee Through an Operator Socket, Not a Manager Superuser](cognee-operator-socket.md): the Cognee process serves bounded administration on a socket only `cognee-admins` (k) can open, so cognee-manager needs no superuser account, password or browser sign-in.

## 2026-11-29

- **Creation**: [Serve LAN Web Apps Through One Caddy per Mac](lan-https-caddy.md): Caddy out of the Cognee flake into its own, hostnames per app on 443, wildcard bind with an allowlist, and the LAN CA's root key shared with k through sops.

- **Update**: [Share the Macs' Nix Stores Over the LAN](lan-nix-cache.md) notes the move from plain HTTP to HTTPS behind Caddy.

- **Creation**: [Share the Macs' Nix Stores Over the LAN](lan-nix-cache.md): harmonia on mini and k, a registry rather than a hub, SOC-Kris-Williams client only, mini pre-building every Mac's system, and the Macs adopting Determinate's nix-darwin module to declare the settings.

- **Update**: [Replace Lix With Determinate Nix](lix-to-determinate.md) notes that the Macs now import Determinate's nix-darwin module too.

- **Creation**: [Project-Scoped Cognee Memory for the Dotfiles Checkout](dotfiles-cognee-project-memory.md): project-scope plugin instead of the dashboard's user install, writing into `dotfiles-knowledge` as `dotfiles-claude@mini.home.lan` with read/write (1.6.11 can't transfer ownership), the dataset by UUID, and the key from sops per host.

- **Update**: [Mirror OKF Bundle into a Read-Only Cognee Dataset](okf-cognee-read-only-mirror.md): the mirror is no longer read-only for every principal; the dotfiles Claude Code principal writes into it, and the sync now manages only its own items.

## 2026-11-27

- **Update**: [Ship Cognee Dashboard Features as Source Overlays](cognee-dashboard-source-overlays.md): the API-keys, document-reader and release-notes patches are now overlays too. Records the five kinds of seam, one `upstream.ts` per module directory, no edits to upstream tests, and why the sign-in form and the narrow top bar stay patches.

- **Creation**: [Ship Cognee Dashboard Features as Source Overlays](cognee-dashboard-source-overlays.md): Manage Users is real source under `flakes/cognee/dashboard/manage-users/`, copied over the upstream tree with a collision check, with one `substituteInPlace` seam. Records why not a patch and why not an npm package.

- **Creation**: [Mirror OKF Bundle into a Read-Only Cognee Dataset](okf-cognee-read-only-mirror.md): records the one-way `knowledge/` → `dotfiles-knowledge` sync (`okf-cognee-sync.ts` under a `k` user LaunchAgent, 21-doc pilot, fleet-wide read-only ACLs, and anti-duplication guardrails).

## 2026-11-26

- **Update**: [Run Cognee as native macOS services](native-cognee-on-darwin.md)
  records how Caddy shares one HTTPS origin across the dashboard and API.

- **Creation**: [Run Cognee as native macOS services](native-cognee-on-darwin.md) records the boot, storage, and resource choices for a shared LAN endpoint.

- **Creation**: [sudo-agent-gate](sudo-agent-gate.md): nebula's sudo probes
  1Password's agent with a real 2-second signature before `pam_ssh_agent_auth`
  and skips it on failure, because the agent holds a locked or unapproved
  request for 60 s and `ssh-add -l` answers even while locked.

- **Update**: [herdr-askpass-sudo-where-you-are](herdr-askpass-sudo-where-you-are.md):
  `SUDO_ASKPASS` is no longer exported system-wide (Homebrew adds `-A` to
  every sudo when it's set, so casks in ordinary shells failed); it lives in
  the agent's env with `DISPLAY`. Records the code-review fixes: echo off for
  the whole prompt, a prompt that ends when its askpass is SIGKILLed, the
  command line out of argv, control characters stripped, and the mod's
  per-window dialog heartbeat.

- **Creation**: [herdr-askpass-sudo-where-you-are](herdr-askpass-sudo-where-you-are.md):
  `SUDO_ASKPASS=herdr-askpass` puts sudo's password prompt in a labelled hc
  terminal that the herdr-askpass mod opens as a dialog in every Herdr window
  showing that machine, so an agent on headless mini can sudo. Records why
  not a password-manager askpass, a native field in the mod, or the asking
  terminal, and that sudo needs `DISPLAY` set to use an askpass unprompted.

## 2026-11-21

- **Creation**: [fastfetch-kitten-shim](fastfetch-kitten-shim.md): in a
  herdr-core terminal the pty reports no pixel size and Herdr refuses the
  file handoff kitten picks, and fastfetch's kitten arguments are fixed. A
  shim on fastfetch's PATH alone asks the terminal for its size and streams
  the image. Records why not a system-wide kitten wrapper or setting the
  pty size from the shell.

## 2026-11-20

- **Creation**: [wow-settings-backup-from-prefix](wow-settings-backup-from-prefix.md):
  WoW's settings are committed to one git repository per client by a
  declared user timer, and the client folders are found from the launcher's
  prefix on every run. A path kept only in the repository went stale when
  the prefix moved, and backups failed for 27 days.

- **Creation**: [herdr-md-store-build](herdr-md-store-build.md): herdr-md is
  two pinned fetches built by bun into one `main.js` (Herdr refuses imports
  that resolve outside a mod's folder) and one `render.js` run by bun (no
  `node_modules`, no Node), linked file by file into a real mod folder.
  Records why not copies, a compiled executable or a `bun install` fetch.

## 2026-11-19

- **Creation**: [sudo-touchid-gate](sudo-touchid-gate.md): on the work
  MacBook, sudo uses Touch ID only while someone can reach its readers. Records
  why a PAM module (OpenPAM has no conditional skip, macOS no `pam_exec`), why
  lock or idle alone miss Universal Control, and what could only be tested
  through real `sudo` (`authd` grants `com.apple.security.sudo` to entitled
  clients only).

## 2026-11-18

- **Creation**: [herdr-open-links-where-you-are](herdr-open-links-where-you-are.md):
  `BROWSER=herdr-open` puts a link opened in an hc terminal on that terminal
  as a label, and the herdr-open mod in whichever Herdr window is in front
  opens it there. Records why a label and not an escape sequence, how
  windows decide (front, focus, macOS idle time), and the Linux idle gap.

## 2026-11-14

- **Update**: [Managed SSH access](headless-machine-ssh.md) also enrolls
  the iPad's Herdr mobile public key through the common authorized-key list.
  Its private key stays on the iPad; each managed host gains access after
  rebuilding. Record the malformed-copy diagnosis and nebula's Nix-managed
  authorized-key location.

- **Creation**: [git-signing-key-in-sops](git-signing-key-in-sops.md): k
  and nebula sign with mini's key, stored as a shared sops secret and
  loaded into a root-loaded ssh-agent, host-wide. Records why the key
  itself is in sops here, what a public ciphertext rests on, and the three
  alternatives turned down.
- **Update**: [headless-git-signing-agent](headless-git-signing-agent.md)
  links forward: the key is no longer mini's alone, and the "key straight
  in sops" option it turned down was taken for k and nebula.

## 2026-11-13

- **Update**: [Codebase-memory fork](codebase-memory-fork.md) records fleet installation removal while retaining the input and package/module exports; no overall boot-time saving is assumed.

- **Update**: [Mini startup](mini-headless-startup.md) records generation
  29 implementing the previously documented 1Password-launch correction,
  following signed/pushed checkpoint `2d34d982`. Desktop login and
  restoration suppression remain intact; no reboot was performed.

- **Update**: [Darwin SOPS](sops-darwin-ssh-host-keys.md) preserves the
  original rollout context while documenting Mini's current recipient,
  service-account signing and separate machine SSH key. Link the existing
  headless decisions and distinguish nebula's retained age identity.
  [Hermes sandboxing](hermes-agent-macos-seatbelt-sandbox.md) records Mini's
  subsequent Core delegation exception. [Mini startup](mini-headless-startup.md)
  records the cold-boot results and supersedes only the mistaken decision
  to disable normal 1Password launch; implementation is unchanged here.

- **Creation**: [Mini headless startup](mini-headless-startup.md) prioritizes
  Hermes and signing with host-only scheduling overrides, records their
  readiness evidence, and reduces automatic GUI launches. It documents the
  unmeasured boot benefit, macOS preference dependency and explicit rollback.

- **Creation**: [darwin-early-boot](darwin-early-boot.md): make SSH tool
  discovery independent of the volatile runtime profile, scope boot probes
  to the files boot actually changes, and retain full checks on rebuilds.
  Cold reboot verified successful activation at +10.2 s and hc at +16.4 s;
  the prior measured hc startup was +47.1 s.

- **Creation**: [hc-terminal-coordination](hc-terminal-coordination.md): migrate shared terminal/coordinator helpers to hc, verify command capture and protected message delivery, and preserve tmux support.
- **Deprecation**: [herdr-usage-tab-indicator](herdr-usage-tab-indicator.md): retire per-pane watchers and statusline spawn hooks in favor of the [ai-usage collector](ai-usage-collector-daemon.md).

- **Update**: [headless-machine-ssh](headless-machine-ssh.md): extend to k and nebula with managed-destination scope; distinguish client keys from the SSH server key and retain nebula's existing sops recipient.

- **Creation**: [headless-machine-ssh](headless-machine-ssh.md): separate mini SSH authentication from Git signing, encrypt the private key with sops, and authorize its public key across the managed hosts.

## 2026-11-10

- **Deprecation**: [gajim-pillow-13](gajim-pillow-13.md) and
  [brotli-graft](brotli-graft.md): nixpkgs caught up (Pillow 13.0.0, brotli
  1.2.1), so the override and the graft are removed.

## 2026-11-09

- **Creation**: [hermes-agent-macos-seatbelt-sandbox](hermes-agent-macos-seatbelt-sandbox.md):
  on the macs Hermes runs inside a deny-by-default Seatbelt profile (one
  writable state directory, no real home, allow-listed sockets and
  environment, open network).

## 2026-11-05

- **Creation**: [headless-git-signing-agent](headless-git-signing-agent.md):
  headless mini signs commits with its own key, loaded by a root daemon
  from 1Password through a vault-scoped service account. The session can
  sign but can't read the key or the token. This adapts the apple-machine
  VM's pattern.
- **Update**: [op-service-account-token](op-service-account-token.md):
  links the mini reuse.

## 2026-11-04

- **Creation**: [dux-owns-monitor-layout](dux-owns-monitor-layout.md):
  Dux's Displays page owns the monitor layout. `monitors.lua` loads
  `dms/outputs.lua` over baseline rules, takes only `desc:` rules, and guards
  the OLED against `cm "auto"` and DSC-only refresh rates.
- **Creation**: [dux-wallpaper-sets-plugin](dux-wallpaper-sets-plugin.md):
  named wallpaper sets for Dux, as a composite user plugin (Dash tab plus a
  `dms ipc call wallpaperSets` daemon) on the supported plugin API, rather
  than a QML patch. It is deployed from the stow tree so edits are live.

- **Update**: [hermes-herdr-integration-shell-hook](hermes-herdr-integration-shell-hook.md):
  fix Ink TUI session-to-pane routing by writing terminal breadcrumbs from
  committed session state, with Nix-build regression tests and a live Herdr
  working/idle/exit verification.
- **Creation**: [herdr-pane-session-env](herdr-pane-session-env.md): herdr
  panes inherit the lingering core's frozen environment (no
  `WAYLAND_DISPLAY` when it predates Hyprland), so zsh re-syncs the session
  variables from the systemd user manager before each command when they are
  stale. Fixes Claude Code's image paste, `hyprctl` and `wl-copy` in panes.

## 2026-11-03

- **Creation**: [dux-shell-replaces-noctalia](dux-shell-replaces-noctalia.md):
  Dux Shell replaces Noctalia as the only shell, from nixpkgs' module,
  colors-only Hyprland fragment, Noctalia kept disabled for a cheap switch back.

## 2026-11-01

- **Update**: [ai-usage-collector-daemon](ai-usage-collector-daemon.md):
  delegate expired Codex login renewal to its app-server and keep local
  API-equivalent estimates distinct from account billing.
- **Creation**: [ai-usage-collector-daemon](ai-usage-collector-daemon.md):
  a Bun daemon owns credentials and rate-limit pacing; the herdr-app mod
  only draws its snapshot. Also records that Herdr won't load symlinked
  (stowed) mod images, and that `touch -h` reloads a stowed mod.
- **Creation** — [herdr-app-darwin-bundle](herdr-app-darwin-bundle.md):
  Herdr on the macs as upstream's signed bundle, with telemetry and the
  core pin written to settings.json and the updater defeated by ownership.
  Supersedes the darwin scope of
  [herdr-umbrella-subflake](herdr-umbrella-subflake.md); extends
  [herdr-app-pin-core-dir](herdr-app-pin-core-dir.md) with the darwin pin.

- **Update**: [herdr-umbrella-subflake](herdr-umbrella-subflake.md) and
  [hermes-herdr-integration-shell-hook](hermes-herdr-integration-shell-hook.md)
  record the `pkgs.herdr` overlay's removal.
- **Creation**: [hermes-herdr-integration-shell-hook](hermes-herdr-integration-shell-hook.md):
  `herdr.enable` is a `hermes` CLI wrapper plus a consented gateway shell
  hook, both TypeScript on bun, instead of herdr's generated Python plugin.
  That plugin read the pane from the gateway's environment and never fired.
  It now reports to the herdr TUI and to the Herdr app (OSC 7501).
- **Update**: [hermes-agent-vendored-nix](hermes-agent-vendored-nix.md) and
  [herdr-umbrella-subflake](herdr-umbrella-subflake.md) point to it; the
  latter notes that the `pkgs.herdr` overlay lost its last consumer.
- **Creation**: [herdr-app-pin-core-dir](herdr-app-pin-core-dir.md): the
  herdr-app wrapper sets `HERDR_CORE_DIRS` to herdr-core's own bin. Herdr
  leads every pane's PATH with the folder it found hc in, and finding it in
  the system profile put the plain `sudo` ahead of `/run/wrappers/bin`'s
  setuid one.
- **Creation**: [herdr-app-keys-via-hosted-mods](herdr-app-keys-via-hosted-mods.md):
  the herdr TUI's keys and theme moved to Herdr. Vim-aware ctrl+h/j/k/l and
  prefix+r rotate became the vim-nav and pane-rotate mods, hosted as empty
  floats in a `personal` clone of `main`, because keys.json can't run
  programs and key commands only reach a mod copy that's on screen.
- **Update**: [vim-aware-pane-navigation](vim-aware-pane-navigation.md)
  points to Herdr's equivalent (herdr-app backend + vim-nav mod).
- **Creation**: [herdr-umbrella-subflake](herdr-umbrella-subflake.md):
  `flakes/herdr` gathers the TUI fork, herdr-nav, herdr-core, Herdr and one
  update check. It exposes programs.herdr-cli/-core/-app and
  services.herdr-update-check through NixOS and nix-darwin modules, with drv
  parity for the TUI.
- **Creation**: [herdr-app-release-repack](herdr-app-release-repack.md):
  repackage Herdr's release tarballs rather than build from source or use
  nixpkgs#581031 or numtide's cache. A repack compiles nothing, so there is
  nothing to cache, and it tracks daily releases and keeps hc's copyable
  static binary.
- **Creation**: [herdr-app-config-via-stow](herdr-app-config-via-stow.md):
  stow owns Herdr's config files and the module's file options default to
  null. Herdr's saves write through symlinks, so stow links capture in-app
  edits.

## 2026-10-31

- **Update**: [devenv-fork-deterministic-openssl](devenv-fork-deterministic-openssl.md)
  gains an aws-lc follow-up. The nixpkgs bump to `1c89083` switched
  aws-lc-sys >= 0.42 to the shared system aws-lc, whose `libcrypto.so`
  shadowed openssl's on devenv's link line. Fork commit `b2b4a31` keeps
  aws-lc vendored, and the `devenv` input is bumped to it.

## 2026-10-29

- **Creation**: [hermes-agent-vendored-nix](hermes-agent-vendored-nix.md).
  Hermes Agent's package and module are built from a trimmed copy of
  upstream's `nix/` in `flakes/hermes-agent`, against the v0.22.5 source as
  a `flake = false` input. The package is drv-identical to upstream's at
  `version = "0.0.0"`, and bumps become manual ports.
  [hermes-agent-system-service](hermes-agent-system-service.md) now points
  there for the mechanisms it describes.

- **Update**: [hermes-agent-system-service](hermes-agent-system-service.md).
  The CLI is wrapped with `--set-default HERMES_HOME` instead of relying on
  `environment.variables`, and `HERMES_HOME` loses group-write after each
  activation. Also corrects the record: the `storage_unavailable` k saw came
  from a stray unmanaged `~/.hermes`, not from the two-uid problem.

- **Update**: [hermes-agent-system-service](hermes-agent-system-service.md).
  The service runs as k, not a `hermes` system user. A rootless two-uid bench
  showed hermes forcing `0700`/`0600` and same-uid checks on its home, so a
  group can't share it; patching was rejected as rewriting its security
  model.

- **Creation**: [hermes-agent-system-service](hermes-agent-system-service.md).
  Hermes Agent runs on nebula as the upstream NixOS system service in native
  mode, not a CLI-only install; home-manager stays out, even as a transitive
  lock entry. The input is pinned to the `v0.22.5` tag and does not follow our
  nixpkgs, whose patchelf 0.19.2 corrupts the prebuilt node the package
  autopatchelfs (NixOS/patchelf#674).

## 2026-10-28

- **Update**: [battlenet-cpu-confinement](battlenet-cpu-confinement.md).
  Session scopes now uphold the confinement unit rather than want it, so a
  session started while the previous one's unit is still stopping gets
  confined once the stop is done. The root helper for `nix-daemon.service`
  takes only `none` or the online CPUs outside `cpus`. Also records that
  the per-user counting is meant for one player, the 2026-10-28 tests, and
  that a release's empty runtime `AllowedCPUs=` overrides a configured one.

## 2026-10-27

- **Update**: [battlenet-cpu-confinement](battlenet-cpu-confinement.md).
  systemd, not a bash EXIT trap, now decides when the confinement ends:
  session scopes want a `StopWhenUnneeded=` unit per target, whose start
  and stop combine every running session's CPUs, so a killed launcher, two
  concurrent sessions and `battlenet kill` no longer leave it wrong.
  `nix-daemon.service` joins it through a polkit-gated root oneshot. The
  switch's user-manager re-exec was seen to hand over the cpuset delegation,
  so the "log in again" claim is gone.

## 2026-10-26

- **Creation**: [battlenet-cpu-confinement](battlenet-cpu-confinement.md).
  While a Battle.net session runs, the launcher holds the listed user slices
  (nebula: `app.slice`) to the CPUs outside the game's with a cgroup cpuset,
  and runs the game in its own `battlenet.slice` scope. Affinity couldn't
  reach the sccache server's compilers. Records why only `app.slice`, why
  the game gets a scope, why restoring clears `AllowedCPUs`, and why the
  `cpuset` delegation can wait for the next login.

- **Update**: [brotli-graft](brotli-graft.md). Rewrite steps now declare the
  `pname`, `version` and Python's PyPI marker that their names imply under
  nixpkgs' naming. nixploit reads these from a path's deriver, and without
  them 479 rewritten packages went unversioned and 22,724 advisories landed
  in "unknown". Diffed against the swap turned off, both systems now have 66
  unversioned packages. Patch lists, source URLs and 22 apps' crates.io, Go,
  npm or PyPI-application markers stay lost until the swap retires.

- **Creation**: [brotli-graft](brotli-graft.md). nebula swaps brotli 1.2.1
  into its built system with `system.replaceDependencies` instead of
  recompiling the 633 store paths above brotli. A patched rewriter (nixpkgs
  PR #579409) also catches store paths whose names the compiler garbled
  (gimptool), and rewrites directories on the filesystem so renamed entries
  can't unsort a NAR. It switches off with a warning once nixpkgs ships
  1.2.1.

- **Update**: [gajim-pillow-13](gajim-pillow-13.md). The override moved to its
  own file and now warns instead of failing evaluation once nixpkgs catches
  up, so the weekly flake.lock PR isn't blocked over a cleanup.

- **Creation**: [gajim-pillow-13](gajim-pillow-13.md). nebula builds only
  Gajim against Pillow 13.0.0 (39 advisories in 12.3.0, fixed only in 13.0.0,
  which nixpkgs has on staging). Dropping CUPS (hplip) and Thunderbird left
  Gajim as the only runtime user, so 3 rebuilt derivations replace a global
  overlay's 52. Evaluation throws once nixpkgs catches up.

- **Creation**: [libmad-cve-2018-7263-ignore](libmad-cve-2018-7263-ignore.md).
  nebula's nixploit ignores libmad's critical CVE-2018-7263 with a
  fingerprinted rule. The double free was traced to mpg321 (not installed),
  sox and VLC never call `mad_decoder_run`, and Tenacity's libmad 0.16.5
  leaves `decoder.c` unchanged, so upgrading would only hide the version match.

## 2026-10-25

- **Creation**: [battlenet-one-wineserver](battlenet-one-wineserver.md). The
  battlenet sandbox shares the host's `/tmp`, and the launcher checks for the
  prefix's wineserver from the host before starting Wine. It joins the
  server with `runinprefix`, or refuses one in another sandbox. Separate
  invocations had started two wineservers on one prefix.

- **Creation**: [battlenet-runtime-install](battlenet-runtime-install.md).
  Nix owns only the runtime: Battle.net installs into a user-owned prefix on
  first run, from Blizzard's unpinned installer URL, and Proton runs directly
  in `steam.buildRuntimeEnv` instead of through umu.

- **Creation**: [nixploit-rescan-on-switch](nixploit-rescan-on-switch.md).
  `services.nixploit.rescanOnSwitch` keys `nixploit.timer` to a hash of the
  installed packages (`X-Packages`), so a switch that changes them restarts
  the timer and rescans after `OnActiveSec`. The activation restart list
  (deprecated) and a path unit on `/run/current-system` were rejected.

## 2026-10-24

- **Update**: the three nrs2 decisions are renamed with the tool:
  [nrs-boot-menu-check](nrs-boot-menu-check.md),
  [nrs-plan-user-pass](nrs-plan-user-pass.md) and
  [nrs-darwin-check-mode](nrs-darwin-check-mode.md). Their text now says nrs.
- **Creation**: [nrs-darwin-check-mode](nrs-darwin-check-mode.md). On
  macOS `darwin-rebuild check` performs a full activation, because the
  activate shebang's `env -i` wipes `checkActivation`. `nrs2 --test`, and
  `nrt` with it, runs activate's check mode directly and refuses a script
  without one.
- **Creation**: [generation-retention](generation-retention.md). The system
  profile is retained by boot history read from the journal; other profiles
  keep 7 days. GRUB's menu is GC-rooted at each bootloader install, which
  replaces the rejected GC-hook refresh. nh clean was not used, because it can
  delete a rolled-back profile's current generation.
- **Update**: [nrs-boot-menu-check](nrs-boot-menu-check.md): its open gap
  (stale menu between a GC and the next switch) is closed by the menu roots.
- **Creation**: [nrs-plan-user-pass](nrs-plan-user-pass.md). dry-activate
  exits before switch-to-configuration-ng's per-user pass, so `nrs2 --plan`
  runs that pass itself, dry and as the user, through stc-ng's internal
  spawn interface, and flags units the switch would restart while mid-run.
- **Update**: [user-oneshots-skip-switch-restart](user-oneshots-skip-switch-restart.md)
  records the capture units' 2 min `TimeoutStartSec` and the
  user-oneshot-check warning that now enforces the rule.
- **Creation**: [nrs-boot-menu-check](nrs-boot-menu-check.md). nrs2 skips
  the boot step only when `grub.cfg`, read under sudo, already boots the
  build and lists no collected generation. A user-local record plus a GC hook
  was tried first and rejected after review.
- **Creation**: [stow-ndjson-activity](stow-ndjson-activity.md). The
  restow emits NDJSON events instead of prose because it never has a
  terminal (a systemd unit, darwin-rebuild, boot; not launchd on macOS), and
  nrs2 renders them.
- **Creation** — [user-oneshots-skip-switch-restart](user-oneshots-skip-switch-restart.md):
  `nrs` hung at "Activating configuration" because switch-to-configuration-ng
  now restarts changed user units and blocks on them before restarting the
  system units it stopped; `herdr-update-check` (oneshot waiting on a
  notification click) becomes `Type=exec`, and it plus the helium/noctalia/gh
  capture oneshots set `restartIfChanged = false`.

## 2026-10-14

- **Creation** — [p4v-nix-apps-dont-strip](p4v-nix-apps-dont-strip.md):
  P4V comes from nixpkgs `p4v` bumped to 2026.3 with `dontStrip`, because
  stdenv's strip of `Applications/` breaks Perforce's notarized signature;
  `p4v` becomes the first `allowUnfreePredicate` entry.

## 2026-10-02

- **Creation** — [slack-leave-devopsinc-api](slack-leave-devopsinc-api.md):
  leave the PagerDuty-created `devopsinc-N` Slack channels through the Web
  API (Keychain user token) launched from a Spotlight app, instead of the
  keystroke-driven AppleScript.

## 2026-09-30

- **Deprecation** — [rtk-nix-direnv-filters](rtk-nix-direnv-filters.md):
  rtk was removed from the repo, taking with it the `home/rtk` stow package
  (`config.toml` + the nix/direnv `filters.toml`), the `AGENTS.md` `rtk <cmd>`
  wrapper instructions, and the `rtk-work`/`rtkw` zsh aliases. The record is
  kept with `status: deprecated`.

## 2026-09-28

- **Creation** — [claude-desktop-pointer-marketplace](claude-desktop-pointer-marketplace.md):
  the repo root gains `.claude-plugin/marketplace.json`, a pointer marketplace
  whose single entry references `typesafe-ai/skills` as a `github` source —
  because Claude Desktop's account-synced reader rejects root-layout (`"./"`)
  plugin marketplaces that the CLI accepts. Nothing vendored; syncs track
  upstream.

## 2026-09-27

- **Update** — [vesktop-pnpm-whitelist](vesktop-pnpm-whitelist.md): superseded;
  nixpkgs vesktop 1.6.7 no longer needs insecure pnpm, whitelist removed.

## 2026-09-16

- **Creation** — [devenv-fork-deterministic-openssl](devenv-fork-deterministic-openssl.md):
  the devenv fork pins `OPENSSL_LIB_DIR`/`OPENSSL_INCLUDE_DIR` for
  openssl-sys and gives `devenv-proxy` the openssl override, because the
  build script's Homebrew-first probe on darwin made the proxy derivation
  link on a clean Mac but fail (`-lssl` not found) on GitHub macOS runners
  after every nixpkgs bump.

## 2026-08-30

- **Creation** — [herdr-ansi-tab-bar-entries](herdr-ansi-tab-bar-entries.md):
  the fork's bespoke token renderer was replaced by generalized ANSI tab-bar
  command entries (`argv`/`ansi` fields; `HERDR_TOKEN_*` env injection with
  reactive re-runs), moving bar rendering into the userland `dotbar-usage`
  script. [herdr-token-bar-patch](herdr-token-bar-patch.md) marked
  superseded; [herdr-usage-tab-indicator](herdr-usage-tab-indicator.md)'s
  supersession chain extended. Also fixed stale `~/.claude/` path comments
  (canonical deployed path is `~/.claude-me/`; on macs `~/.claude` is only
  the account-selector symlink) in config.toml, dotbar-usage, and the
  watcher.

- **Update** — [herdr-token-bar-patch](herdr-token-bar-patch.md): the patch
  moved from an in-repo `.patch` + overrideAttrs overlay to commit
  `ec833adc` on the kriswill/herdr staging fork's `custom` branch (upstream
  tag + patches, rebased per release — the codebase-memory-mcp model),
  consumed directly as the herdr flake input.

- **Update** — [herdr-token-bar-patch](herdr-token-bar-patch.md): researched
  herdr's plugin v1 surface as a patch alternative — plugins get no
  non-terminal UI, so the tab-bar renderer cannot be a plugin; only the
  watcher half could (event hooks on tab.focused). Patch/upstreaming stays
  required for rendering.

- **Update** — [herdr-token-bar-patch](herdr-token-bar-patch.md) went live
  (patched binary via nrs + server restart): config.toml now uses the
  token/bar entries and the watcher is token-only.
  [herdr-usage-tab-indicator](herdr-usage-tab-indicator.md) marked
  superseded as a render channel (watcher/data-flow parts stay active).

- **Creation** — [herdr-token-bar-patch](herdr-token-bar-patch.md): the
  pinned herdr input now carries a source patch adding a
  `{ type = "token", bar = true }` ui.tab_bar_right entry that renders
  focused-workspace metadata tokens as full-color braille bars (ANSI can't
  be smuggled — the tab bar strips control chars and hard-codes styles).
  Watcher dual-publishes tokens; config swap staged as comments pending a
  rebuild + server restart. Updated
  [herdr-usage-tab-indicator](herdr-usage-tab-indicator.md) accordingly.

- **Update** — [herdr-usage-tab-indicator](herdr-usage-tab-indicator.md):
  watcher + statusline mirrored into the `claude` stow package for nebula
  (repo-internal symlinks); the spawn gate now counts the `default` profile
  as personal, and the Fable fetch degrades to wk-only without macOS
  `security`.

- **Creation** — [herdr-usage-tab-indicator](herdr-usage-tab-indicator.md):
  Claude weekly-usage indicator in herdr's tab bar renders through a
  `ui.tab_bar_right` command entry polling a /tmp state file kept by a
  statusline-spawned watcher (pushed `tab.focused` socket events, ~35 ms);
  weekly-all comes free from the statusline JSON, only the Fable-scoped %
  hits the 429-prone OAuth usage endpoint (30-min shared cache). Linked from
  [modules/herdr](../modules/herdr.md) and [packages/dotbar](../packages/dotbar.md).

## 2026-08-02

- **Creation** — [devenv-lock-derived-from-flake-lock](devenv-lock-derived-from-flake-lock.md):
  devenv-paired flake projects derive devenv.lock from flake.lock — a bun
  sync script pins devenv.yaml's shared inputs to the locked revs, CI gates
  parity plus an enterTest contract, and the weekly update PR is opened with
  a repo-scoped GitHub App token (GITHUB_TOKEN PRs never trigger CI; PATs
  expire). Reference implementation: kriswill/flake-explorer PRs #129/#131.
- **Creation** — [noctalia-flake-module-over-nixpkgs](noctalia-flake-module-over-nixpkgs.md):
  nixpkgs' new `programs.noctalia` module is disabled on nebula
  (`disabledModules`) so the upstream noctalia-shell flake module — imported
  by snowglobe-factory's `mkNixosHost`, pinned in lockstep with the installed
  binary — keeps sole ownership of the `programs.noctalia` namespace.
  Linked from [modules/users-k-noctalia](../modules/users-k-noctalia.md).

## 2026-08-01

- **Creation** — [devenv-native-hook-over-direnv](devenv-native-hook-over-direnv.md):
  devenv cd-activation uses the native 2.1 `precmd` hook instead of a
  direnvrc in `~/.config/direnv/lib`, because devenv's direnvrc redefines
  three nix-direnv helpers with different bodies and the lib dir's
  sort-order sourcing would silently corrupt one side. Linked from
  [modules/devenv](../modules/devenv.md) and
  [modules/direnv](../modules/direnv.md).

## 2026-07-28

- **Creation** — [claude-skill-lessons-to-scripts](claude-skill-lessons-to-scripts.md):
  the session-coordinator skill's mechanical mission lessons (debounced
  monitoring, self-stamped time/SHA status lines, SHA-armed CI watching and
  merge refusal, canonical heavy.lock, spawn preflight, inbox mirroring,
  stand-down gate) are now enforced by six new + two upgraded self-tested
  scripts instead of prose; judgment-call lessons deliberately remain prose.
  Extended same-day with a user-feedback-driven integration-policy gate
  (mission-policy file + spawn/merge refusals) after a mission opened PRs
  and merged to main against an explicit "no PRs".
  Backlinked from
  [claude-skills-split-stow-packages](claude-skills-split-stow-packages.md)'s
  LESSONS.md paragraph. Commits `5e6871f`, `024351a`.

- **Update** — [vim-aware-pane-navigation](vim-aware-pane-navigation.md):
  consequences corrected after review. "A config reload before a system rebuild
  leaves the keys no-ops" is no longer true — each bind chains to plain
  directional focus. Records the deliberate mode trade the design implies:
  forwarding the chord into nvim means nvim owns `<C-h/j/k/l>` in insert and
  terminal mode too, so insert-mode backspace/line-break/digraph give way to
  pane navigation whenever a multiplexer is present.

- **Creation** — [vim-aware-pane-navigation](vim-aware-pane-navigation.md):
  keep one set of `<C-h/j/k/l>` keys across tmux and herdr. nvim's side became
  a local backend-table module; herdr, which has no conditional bindings, got
  the `is_vim` escape hatch rebuilt out of its own CLI
  ([herdr-nav](../packages/herdr-nav.md)) rather than conceding the keys.

## 2026-07-27

- **Update** — [claude-skills-split-stow-packages](claude-skills-split-stow-packages.md):
  the skill was renamed `tmux-session-coordinator` → `session-coordinator`
  after gaining multiplexer auto-detection (spawns/messages teammates via the
  herdr CLI when inside herdr, tmux otherwise); record's paths updated.

## 2026-07-25

- **Creation** — [claude-skills-split-stow-packages](claude-skills-split-stow-packages.md):
  user-level Claude skills (first: `tmux-session-coordinator`) ship as two
  mirrored stow packages — `home/claude/` (nixos, plain `~/.claude`) and
  `home/claude-me/` (macs, real profile dir) sharing one copy via a
  repo-internal symlink — because stow refuses to traverse the account
  selector's unowned `~/.claude -> ~/.claude-me` fallback symlink. Work
  profile deliberately unwired. Skill retrospectives append to its
  `LESSONS.md` *inside the repo*, so skill evolution is ordinary git history.
  Backlink added to [claude-account-selector](../modules/claude-account-selector.md).

## 2026-07-22

- **Creation** — [vendor-faster-piper-fork](vendor-faster-piper-fork.md):
  faster-piper.yazi is now a vendored fork in the stow tree — upstream wrote
  glow output in place at the final cache path and held the lock from Lua,
  so rapid-scroll interruptions cached blank/corrupt markdown previews and
  leaked the lock for 60s; the fork renders in a detached daemon (survives
  peek cancellation) with atomic mv install, shell-owned lock + EXIT-trap
  release, and a `.failed` stderr marker. The `faster-piper-yazi` flake
  input is gone.

## 2026-07-20

- **Update** — [rtk-nix-direnv-filters](rtk-nix-direnv-filters.md): dated
  correction to the "deploys to every host" claim — rtk never read
  `~/.config/rtk/` on macOS (`dirs::config_dir()` returns
  `~/Library/Application Support`, XDG ignored), so the custom nix/direnv
  filters only ever fired on Linux. Now bridged by per-file symlinks in the
  rtk darwin module; `rtk config` printing
  "(default config, file not created)" is the diagnostic tell for a broken
  bridge.

## 2026-07-19

- **Creation** — [rtk-nix-direnv-filters](rtk-nix-direnv-filters.md) /
  rtk / rtk module / `AGENTS.md`:
  added user-global rtk TOML filters stripping `nix run/shell/develop/build/
  flake check` store-fetch noise and `direnv exec` loading noise, sourced
  from real usage data (`rtk discover -a -s 90`). `filter_stderr = true` is
  required for both — nix's fetch/copy lines and direnv's loading/using
  lines are stderr, and a filter can match without it firing, silently.
  Confirmed empirically (`RTK_TOML_DEBUG=1`, real uncached-package runs)
  that custom filters are never consulted by rtk's Claude Code auto-rewrite
  hook, so `AGENTS.md` now documents the six `rtk <cmd>` forms to type by
  hand. `nix eval` (the largest single miss in the scan) was left
  unfiltered — TOML filters strip noise lines, they don't reformat JSON.

- **Update** — [rtk-nix-direnv-filters](rtk-nix-direnv-filters.md):
  `dots-adopt rtk .config/rtk/{config,filters}.toml` captured rtk's config
  into a new `home/rtk` [stow package](../patterns/stow-tree.md), correcting
  the record's earlier "not git-tracked, re-apply per host" claim — the
  filters now propagate via the normal stow restow like any other dotfile.

## 2026-07-18

- **Creation** — [op-service-account-token](op-service-account-token.md) /
  [gh-op](../packages/gh-op.md) / `modules/hosts/nebula/configuration.nix` /
  `modules/hosts/nebula/secrets.yaml`: the gh wrapper's `op read` now prefers
  a 1Password service-account token (`nebula-gh`, read-only on a new
  Automation vault holding only the gh token, 90-day expiry) delivered via
  sops to `/run/secrets/op-sa-token` — ending the per-tty desktop-app
  authorization prompts (10-min idle / 12-h caps, non-configurable). At rest
  it's equivalent to the pre-wrapper plaintext hosts.yml (unencrypted disk),
  but adds audit, one-click revocation, central rotation, and expiry; the
  Private vault and sudo/SSH signing stay biometric-gated.

- **Creation** — [nautilus-dbus-warnings](nautilus-dbus-warnings.md) /
  [gtk-dark](../modules/gtk-dark.md) / [localsearch](../modules/localsearch.md):
  root-caused two of Nautilus's three Hyprland startup warnings. The
  `gtk-application-prefer-dark-theme` deprecation warning traced back to the
  [prior GTK_THEME decision](gtk-theme-env-var-removal.md)'s `busctl`-verified
  portal broadcast actually reading an undeclared, incidental dconf value —
  now declared via `programs.dconf.profiles`. The Tracker
  "name is not activatable" warning was `localsearch` (nixpkgs's rename of
  `tracker-miners`) never being installed/registered. The third warning
  (Mutter `ServiceChannel`) is GNOME Shell-only and has no NixOS-side fix.
  Verified live: `nrs` rebuild + `nautilus .` re-run, warnings 1 and 2 gone.

## 2026-07-16

- **Creation** — [cache-brew-shellenv](cache-brew-shellenv.md) /
  [zsh](../modules/zsh.md) / `home/zsh/.config/zsh/darwin.zsh` / `.gitignore` /
  `docs/shell-startup-performance.md`: profiled why a new tmux pane felt slow
  (timestamped `zsh -x` traces, per-subprocess timing, `STARSHIP_LOG=trace`).
  Cached `brew shellenv`'s output the same way `determinate-nixd`'s
  completion script already was (~30ms/shell saved, warm `zsh -i -c exit`
  ~150-190ms → ~120ms). Removed a stray root-owned `.cache/` in the repo
  root that was making every `git status` here print a permission-denied
  warning, and gitignored `/.cache` against a recurrence. The dominant
  per-pane cost — starship rendering the prompt twice per line, each
  recomputing git status (~130-150ms) — was left alone as a UX tradeoff, not
  a bug; full breakdown in the manual.

## 2026-07-13

- **Update** — [okflight-extraction](okflight-extraction.md) /
  `flake.nix` / [okf](../packages/okf.md) / okf-profile / AGENTS.md /
  [subflake-extraction](../patterns/subflake-extraction.md): the okf input
  moved from `github:kriswill/okflight` (main HEAD) to okflight's FlakeHub
  releases — `https://flakehub.com/f/kriswill/okflight/0`, a semver
  constraint tracking the 0.x series (same style as the `determinate`
  input). Same source revision at swap time (0.2.0 = `2ee7fda`), so no
  closure change; the pin now only advances on published releases via
  `nix flake update okf`.

## 2026-07-12

- **Creation** — [hyprland-unfollow-cachix](hyprland-unfollow-cachix.md)
  / `flake.nix` / [hyprland](../modules/hyprland.md) / `modules/overlays.nix` /
  [dotfiles-stow](../modules/dotfiles-stow.md) / ci.yml: the hyprland input
  stopped following our nixpkgs; nebula consumes `inputs.hyprland.packages`
  directly (overlays dropped) and hyprland.cachix.org is wired as a
  substituter on nebula's daemon, the CI nebula job (`extra-conf`), and the
  flake's nixConfig. Hits are drv-equivalence with upstream's lock (verified
  across a 1,570-commit nixpkgs gap), not a guarantee — `nix flake lock`
  resolves the un-followed dep fresh from unstable HEAD, not upstream's lock.
  hyprpolkitagent de-taints to Hydra-cached nixpkgs drvs, and the
  hyprutils-outpaces-nixpkgs breakage class documented in docs/hyprland.md is
  closed. Stale overlay claims corrected in docs/hyprland.md,
  [cross-os-module-twins](../patterns/cross-os-module-twins.md),
  [nebula](../hosts/nebula.md), and the ci-github-actions accepted-cost bullet.

## 2026-07-11

- **Update** — [ci-github-actions](ci-github-actions.md) /
  `.github/workflows/ci.yml`: gated the long host-closure builds twice
  over. Both triggers now carry a `paths:` allow-list (flake.nix,
  flake.lock, modules/, pkgs/, overlays/, lib/, flakes/, ci.yml itself) —
  docs/knowledge/home/config/scripts changes never alter the closures, so
  they no longer spin runners. And a new `gate` job skips the main-push
  builds when `HEAD^{tree}` equals `HEAD^2^{tree}`: a merge whose tree the
  PR head already carried was built and cache-pushed by that PR's CI run,
  so rebuilding on main is pure rerun. Direct pushes, divergent merges,
  squashes, and `workflow_dispatch` still build.

- **Update** — [ci-github-actions](ci-github-actions.md) /
  [okflight-extraction](okflight-extraction.md) / `.github/workflows/ci.yml`
  / AGENTS.md / README.md / [okf](../packages/okf.md) / okf-profile: stale-claim
  sweep after two input moves. snowglobe-factory now comes from the
  `github:kriswill/snowglobe-factory` fork (`16207cf`) — the Codeberg-5xx retry
  step left ci.yml (its reason to exist is gone; every input is GitHub or
  FlakeHub) and the snowglobe links point at the fork. okflight's
  public-since-2026-07 status corrected everywhere that still described the
  private git+ssh/1Password fetch as current (append-only log entries and
  the extraction record's Decision body stay as history; the record got a
  dated status note instead).

- **Update** — [ci-github-actions](ci-github-actions.md) /
  `flake.nix` / all three workflows: okf turned out to be PUBLIC (flipped
  with the okflight rebrand), so its input became `github:kriswill/okflight`
  and the deploy-key machinery (`OKFLIGHT_DEPLOY_KEY`, ssh-agent,
  known_hosts) left ci.yml, update-flake-lock.yml, and pages.yml — CI now
  holds zero build credentials (FLAKE_UPDATE_PAT for bump PRs is the sole
  secret; retire the deploy key + secret after merge). Added the reusable
  `nix-build-cache.yml` (`workflow_call`): one-job callers give any
  kriswill/* repo Determinate Nix + FlakeHub-cached CI (account-scoped
  OIDC, no per-repo setup); flake-explorer and okflight wired the same day.

- **Update** — [ci-github-actions](ci-github-actions.md) /
  `.github/workflows/ci.yml`: both CI jobs now push the closures they build
  to the private FlakeHub Cache via
  `DeterminateSystems/flakehub-cache-action` (replaces the darwin job's
  `magic-nix-cache-action` GHA backend). Auth is the workflow's OIDC JWT
  (`id-token: write`) — FlakeHub forbids ad-hoc push, so CI is the cache's
  only writer and no cache credential exists; `OKFLIGHT_DEPLOY_KEY` remains
  CI's sole secret. Hosts pull with a one-time `determinate-nixd login`
  (already done + verified on `k`; pending on `mini`, `SOC-Kris-Williams`,
  `nebula` — Determinate Nix writes substituter/netrc/keys itself, zero nix
  config changes).

- **Creation** — [ssh-private-hosts decision](ssh-private-hosts.md):
  private ssh `Host` entries (nephew's homelab `earthlab`, `k-mini`) moved
  out of the public stow config into a dedicated sops file
  (`modules/hosts/k/ssh-hosts.yaml`, key `ssh-private-hosts`) deployed to
  `~/.ssh/config.d/private-hosts` (owner `k`), which the stow config's
  existing `Include ~/.ssh/config.d/*` glob picks up. Dedicated file rather
  than `secrets.yaml`: creating a *new* sops file needs only the public
  recipients (no sudo for the host key), and it can gain `mini`/`SOC`
  recipients later independently of `k`'s own secrets.
  [sops](../modules/sops.md) stub upgraded in the same change (launchd install
  daemon, per-secret `path`, build-time validation gotcha; removed the wrong
  "enable option" scaffold boilerplate);
  [stow-tree](../patterns/stow-tree.md) now lists secret material as the third
  kind of file the tree can't hold; [host k](../hosts/k.md) gained a Secrets
  section.

## 2026-07-10

- **Creation** — [ci-github-actions](ci-github-actions.md) +
  `.github/workflows/{ci,update-flake-lock}.yml`: GitHub Actions now builds
  both deployed closures on every PR — `darwinConfigurations.k.system` on
  the free arm64 macOS runner, nebula's toplevel on ubuntu behind a
  disk-reclaim step — plus a weekly `update-flake-lock@v28` bump PR opened
  with a fine-grained PAT (GITHUB_TOKEN-created events never trigger
  workflows). Load-bearing property: builds never decrypt sops secrets, so
  CI's only credential is the read-only okflight deploy key — no signing
  key, no age key, ever. Chosen over Dependabot's native nix support
  (April 2026) because Dependabot can't bump the private git+ssh okf input.

## 2026-07-05

- **Update** — [python-keyring-op-backend](python-keyring-op-backend.md):
  root-caused the recurring "keystore not working" to a **stale/missing `op` CLI
  session**. Without a cached session each `op item get` does a fresh handshake
  to the 1Password app over `/run/user/1000/1Password-BrowserSupport.sock`, which
  intermittently `connection reset`s; Gajim fetches once per connect with no
  retry, so one failure → offline + password dialog. The user's tell: `op
  signin` by hand fixes it — it caches a session in `~/.config/op/config` that
  separate processes reuse. Fix: `~/.local/bin/gajim-op-launch` (new Linux-only
  stow pkg `home/local-bin`) runs `op signin` to prime, then `exec gajim`; a
  `home/desktop-entries/org.gajim.Gajim.desktop` override calls it. Two launcher
  gotchas: the `Exec` needs the **absolute path** (systemd-`--user`/Noctalia
  PATH lacks `~/.local/bin` → bare name silently no-ops), and Noctalia caches
  desktop entries and won't re-read a changed stow *symlink* (recreate it / it
  rescans; fuzzel rescans every open). Backend also flock-serializes `op`.
  Verified working from both fuzzel and Noctalia. Wrong turns, all corrected:
  (1) lock-state framing (failures happen unlocked); (2) blocking retry in
  `get_password` froze Gajim into "not responding" (GLib main loop); (3)
  `op whoami`/`op account get`/launch-race framings — the real fix is priming a
  reusable session, and my own diagnostic `op` loops caused much of the thrash.

- **Decision** — [python-keyring-op-backend](python-keyring-op-backend.md):
  Gajim's password store is 1Password, not a keyring daemon. New Linux-only
  stow package `home/python-keyring/` vendors a ~60-line python-keyring
  backend shelling out to `op` (items titled
  `python-keyring/<service>/<username>`), selected via `keyringrc.cfg`'s
  `default-keyring`/`keyring-path` — no gnome-keyring, no new nix package,
  secrets stay behind 1Password's lock state. Verified end-to-end
  (CLI round-trip + Gajim saving its XMPP password).

- **Decision** — [gtk-theme-env-var-removal](gtk-theme-env-var-removal.md):
  `gtk-dark.nix` no longer forces `GTK_THEME=Adwaita:dark` — the env var made
  libadwaita apps (Gajim) discard their own stylesheet, collapsing padding.
  The Hyprland portal already broadcasts `prefer-dark` +
  `gtk-theme=adw-gtk3-dark`; the module now just installs `adw-gtk3` so that
  name resolves for GTK3 apps (LibreOffice stays dark).
  [gtk-dark](../modules/gtk-dark.md) and `docs/libreoffice.md` updated.

- **Decision** — [okflight-extraction](okflight-extraction.md):
  okf promoted out of `flakes/okf/` into its own private repository,
  [kriswill/okflight](https://github.com/kriswill/okflight), via
  `git subtree split` (18 commits preserved); the `okf` input URL swapped to
  `github:kriswill/okflight` with `follows` and all consumers untouched —
  the [sub-flake extraction pattern](../patterns/subflake-extraction.md)'s
  promised one-liner, done for real. Dev-shell `okf` is now the nix-built
  package (live hacking moved to a checkout); pages CI checks out okflight
  at the flake.lock-pinned rev via a read-only deploy key; the
  `_okf-scaffold` passes' type-only import is satisfied by a vendored
  `okf-scaffold-api.d.ts`. Private-repo fetches ride `git+ssh` through the
  1Password SSH agent (the signing key re-registered on GitHub as an
  **Authentication** key; no token at rest; nebula auth: pending).

- **Decision** — [okf-scaffold-split](okf-scaffold-split.md): the
  repo scaffolder left `scripts/` for bundle-adjacent
  `knowledge/_okf-scaffold/`, split from one 520-line monolith into a
  `main.ts` entry plus one pass file per scaffolded type (`modules.ts`,
  `hosts.ts`, `packages.ts`, `nvim.ts`) over a shared `lib.ts`. The `_`
  prefix keeps the directory out of walkMd/index-gen, so the bundle stays
  pure markdown — OKF v0.1 conformance only governs `.md` files.
  Parity-verified with a capture-emit harness (100 docs byte-identical old
  vs new); live `okf scaffold`: 0 written, 100 skipped.

## 2026-07-04

- **Update** — [okf-vcs-provider](okf-vcs-provider.md): the git
  provider's batched date pass adds `--diff-merges=c` — files introduced
  during merge conflict resolution (11 in this repo, e.g. `pkgs/cbissue.nix`
  from the `76a05ff` evil merge) had no `lastModified` and fell back to
  `nowISO()`, making `scaffold --force` nondeterministic. Combined diff
  dates them with the merge that created them while clean merges list
  nothing (`first-parent` rejected: it would restamp entire PRs with the
  merge date). Evil-merge fixture test added; two scaffold runs verified
  byte-identical.

- **Decision** — [okf-generalization](okf-generalization.md):
  the okf generalization arc is **complete** — extraction-readiness sweep
  (flake source free of dotfiles assumptions, test fixtures neutralized,
  okf-viz.toml fallback removed, generic README with a no-Nix adoption
  section) verified by a three-way second-repo smoke: a fresh non-Nix
  Python repo through git provider, no-VCS provider, and a standalone
  bun-installed okf copy — init/scaffold/index/validate/viz all green in
  each. Splitting okf to its own repository remains a one-line input swap.

- **Decision** — [okf-scaffold-hook](okf-scaffold-hook.md):
  `okf scaffold` is now a generic driver; the dotfiles metadata pass moved
  out of the flake to `scripts/okf-scaffold.ts` (mechanical port,
  parity-diffed byte-identical), invoked via `okf.toml [scaffold] script`
  with an injected `ScaffoldContext` API (emit/timestamp/leadingComment/…;
  type-only imports, so vendored or store okf both work). Simple repos can
  use declarative `[[scaffold.collect]]` glob+template entries instead;
  `command` is the non-JS escape hatch.

- **Decision** — [okf-facet-classify](okf-facet-classify.md):
  the facet build-side source generalizes from `nix-packages` to
  `[facet.<n>.classify]` with `provider = "nix-optional-attrs"` (existing
  parser, still built-in) or `provider = "command"` (any argv printing a
  JSON name→value map — non-Nix repos can classify by anything). Legacy
  spelling still accepted; plus `key = "basename"|"id"`. Platform map
  verified byte-identical to baseline (5 entries).

- **Update** — [okf-vcs-provider](okf-vcs-provider.md): okf now
  runs **without version control**: `[vcs] provider = "auto"|"git"|"none"`
  (auto = git only at a git toplevel), the `none` provider walks the
  filesystem (junk names + `[vcs] ignore` globs skipped, mtime timestamps,
  no commit links), and the workspace root is discovered config-first —
  nearest `okf.toml` at or above cwd, else the git toplevel. Verified with
  git removed from PATH.

- **Decision** — [okf-vcs-provider](okf-vcs-provider.md): all
  version-control access now sits behind a `VcsProvider` interface
  (`flakes/okf/vcs/`); git is the first provider (batched implementations
  moved verbatim from lib.ts, which is now pure text helpers). Outbound
  revision links are forge-agnostic: `[vcs] commit-url-template`
  (`"{url}/commit/{hash}"` default, GitLab `"{url}/-/commit/{hash}"`),
  remote detection accepts any https/scp/ssh origin, and the viewer fills
  `{hash}` without knowing what GitHub is. `[repo]` remains as a
  deprecated alias of `[vcs]`.

- **Decision** —
  [okf-toml-unified-config](okf-toml-unified-config.md):
  `okf-viz.toml` renamed to **`okf.toml`** — no longer viz settings but the
  okf workspace config, read by every command (legacy name still loads with
  a deprecation warning; pages CI trigger updated in the same commit).
  First step of the okf generalization arc: upcoming sections `[profile]`,
  `[vcs]`, `[scaffold]`, `[index]` and facet `classify` providers will all
  live here.

- **Creation** — [okf-subflake](okf-subflake.md): okf moved
  `scripts/okf/` → `flakes/okf/` (`git mv`, history preserved) and became a
  real sub-flake: `packages.<system>.okf` ships sources + vendored
  `node_modules` (fixed-output `bun install`, one hash for all systems) under
  a `bun run --no-install` wrapper; `checks.<system>.test` runs the 238
  viewer tests offline. `lib.ts` `repoRoot()` is now cwd-based
  (`git rev-parse --show-toplevel`) so the store binary operates on the
  caller's repo — the only generalization taken now. Dev shell keeps the
  impure working-tree wrapper (fast iteration unchanged); the Pages workflow
  stays bun-native with paths repointed. Root wiring per the house pattern
  (relative-path input + follows, packages.nix re-exports incl.
  aarch64-linux; no overlay). New [okf](../packages/okf.md) catalog concept;
  `scripts/okf` references swept across AGENTS.md/README/skills/knowledge
  (log history left as-is).

- **Creation** — [viz-config-toml](viz-config-toml.md): every
  repo-specific string and setting in the viz moved out of the code into an
  optional repo-root `okf-viz.toml` (exhaustive scope — display strings, 0..n
  `[facet.<name>]` filter lenses (dogfooded here as a single darwin/nixos
  `platform` facet, incl. the `modules/packages.nix` guard parse and a
  host-id override), the type/legend taxonomy, embed cap, bundle dir, output
  name, repo-URL override) — the first step toward other projects consuming
  the viewer for their own OKF bundles. One shared module
  (`viz-app/config.ts`) normalizes strictly at build (`Bun.TOML.parse`,
  unknown keys/dangling refs fail with their key path) and leniently in the
  app off the `#data` blob; without okf-viz.toml the viewer builds generic (no
  facet controls, alphabetical types with generated colors, flat legend,
  "OKF bundle" header). Each facet resolves per concept — an id override,
  then an opt-in nix-packages guard map, then a frontmatter key, then a type
  table, else **unresolved** (always visible) — replacing the `both`/
  `neutral` sentinels an earlier pass of this same config had used; a legacy
  `os=` hash param still decodes for a facet literally named `platform`.
  `TYPE_ORDER`/`GROUP_OF_DIR`/`GROUP_ORDER`/`NIXOS_HOSTS` deleted from
  `data.ts`; `markdown.ts` lost its hardcoded `knowledge/` prefix +
  `slice(10)` offsets; pages CI now also triggers on `okf-viz.toml`. Verified
  by 232 bun tests (incl. a config suite, a generic-mode suite, and a
  multi-facet AND-visibility suite), `okf viz --check` clean, parity build
  with the checked-in okf-viz.toml (per-node resolution diffed against the
  pre-facets baseline), a generic build with it moved aside, and a
  headless-Chrome `--perf` boot of the built page.

## 2026-07-03

- **Creation** — recorded the
  [vesktop pnpm whitelist decision](vesktop-pnpm-whitelist.md):
  nixpkgs' vesktop deliberately pins the CVE-flagged pnpm-10.29.2 (newer pnpm
  crashes its electron-builder), so nebula tolerates a scoped
  `permittedInsecurePackages` entry for now; the whitelist-free exit (AppImage
  repack à la wowup + `programs.discord.package`) is written down for when
  it's needed.

- **Milestone** — merged the orphan `nebula-snowglobe` branch into one dual-OS
  flake ([decision](nixos-darwin-unification.md)): three darwin
  hosts + the `nebula` NixOS desktop build from a single flake on one
  `nixos-unstable` nixpkgs. `home/` is now shared with per-OS skip lists in
  the stow modules ([decision](stow-os-skip-lists.md)); shared git
  config unified (aliases + difftastic + delta + codeberg helper); ghostty
  split into shared config + generated per-OS `os.conf`; nvim tree
  reconciled on main's (newer) copy. NixOS twins added for nh, git, direnv,
  direnv-nom, ghostty (nebula's direnv had been transitive-only); nebula's
  `packages/` dissolved into `pkgs/` + overlays. sops-nix now runs on darwin
  too, with host age identities derived from SSH host keys
  ([decision](sops-darwin-ssh-host-keys.md)), and gpg-agent/pass
  are class-wide on both OSes. AGENTS.md/README rewritten for dual-OS.

- **Update** — xhigh code-review pass over the de-gating branch fixed seven
  findings: direnv-nom's diff enum was accidentally removed (restored as
  `programs.direnv-nom.diff` — a behavior setting on a universal module);
  override-prone scalars in dnsmasq/homebrew/macos-defaults/neovim/oksh/zsh
  regained `lib.mkDefault` (with the `lib.mkForce` escape hatch documented in
  the [pattern](../patterns/host-mounted-modules.md)); nrs/nrb share an `mkNhHelper`;
  and three `okf scaffold` gaps closed — sub-flake re-exports are no longer
  stamped "mounted ungated" (options detected via the backticked comment
  hint, with a generic gated fallback for re-exports), attrset-form
  `programs.<name> = { enable = true; … }` host enables are now detected, and
  same-basename host-specific files get host-qualified doc names instead of
  silently colliding.

- **Update** — removed all `options.kriswill.*` module gating: universal
  features are plain ungated deferred modules in `flake.modules.darwin.*`;
  host-selective features (podman-desktop, claude-account-selector, and the
  apple-container / codebase-memory-mcp sub-flake re-exports) stay under
  `modules/darwin/` behind idiomatic `programs.<name>.*` / `services.<name>.*`
  enables that hosts flip. Hosts became folders —
  `modules/hosts/<hostname>/default.nix` (darwin now, nixos after the
  `nebula-snowglobe` merge) with truly host-specific files beside them
  (`SOC-Kris-Williams/alias-en0.nix`). An intermediate iteration that mounted
  selective features as naked `modules/hosts/*.nix` files was rejected in
  review the same day. The [module option pattern](../patterns/host-mounted-modules.md)
  doc was rewritten as the host-mounted modules pattern; decision recorded in
  [remove-option-gating](remove-option-gating.md). `modules/lib.nix`
  (`kriswill.lib`) and `mkProgramOption` are gone (kanagawa is merged onto
  lib inline by the darwin realiser); the apple-container sub-flake's options
  renamed to `services.apple-container.*`. Deleted the toggle-only `ssh` and
  `neovide` module stubs (and their catalog docs) plus the `lib` plumbing doc;
  `okf scaffold` understands the host-folder layout and stubs host-specific
  sibling files as darwin-module docs. Parity-verified: empty
  `nix store diff-closures` on all three hosts.
