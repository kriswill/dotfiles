# Log

## 2026-12-30

- **Update**: the [claude wrapper](modules/claude-account-selector.md)'s `work` profile runs through OpenRouter, with `claude or` as an alias; `claude-or` delegates to it where the wrapper exists. The former `~/.claude-openrouter` is now `~/.claude-work`, and the shared `claude-work` statusline shows the OpenRouter badge when `ANTHROPIC_BASE_URL` points there.

## 2026-12-27

- **Update**: discord-phoenix 2.0.101989 → 2.0.102204 on nebula, Discord's current stable build, through the overlay in `modules/overlays.nix`. The hash is the one in Discord's manifest. The nixpkgs PR it comes from (NixOS/nixpkgs#600743) is merged, so the input and the overlay can go once nixos-unstable carries it.

## 2026-12-18

- **Update**: discord-phoenix 2.0.101652 → 2.0.101989 on nebula. The nixpkgs PR (NixOS/nixpkgs#600743) is repinned to its head `dd662757`, but its `sources.json` still has stable 2.0.101652 and the client nagged to update, so the overlay in `modules/overlays.nix` now carries Discord's current stable build (version, URL and hash from Discord's update manifest) and applies it only while it is newer than the PR's own.

- **Update**: Pinned [OKFlight 0.7.0](https://github.com/kriswill/okflight/releases/tag/v0.7.0) for the local and published viewers. On phones, use the bottom tabs to switch between Explore, Cards, 3D and Read. The reader’s Back arrow retraces linked documents before returning to the original view.

- **Update**: [mini](hosts/mini.md) enables [FreeHand](modules/freehand.md), built with the Herdr status patch as on k. The OpenRouter key stays off there.

- **Update**: [mini Hermes](modules/mini-hermes-agent.md) reduces context overhead and fixes sandbox kernel sockets; [mini Cognee](modules/mini-cognee.md) publishes live PostgreSQL aggregates and numeric timing diagnostics.

- **Update**: every pin [pin-watch](packages/pin-watch.md) reported outdated is bumped. [Hermes Agent](packages/hermes-agent.md) 1.0.6 → 1.0.7: upstream's `nix/` changed only its pnpm hash and its `flake.lock` not at all, so our inputs stay; the macOS `pnpmDeps` hash is recomputed, and `writable-skill-copies.patch` is re-cut because 1.0.7's `_replace_skill_dir` now keeps local reference files (our `_copy_dir` takes its `dirs_exist_ok`). Its tool lock moves only Node (26.12.1 → 26.15.1); ffmpeg is still the 9.0.1 that nebula grafts. [mini](modules/mini-hermes-agent.md)'s signed CuaDriver 0.76.7 → 0.76.8. [Cognee](packages/cognee.md)'s dashboard 1.6.15 → 1.6.17 (three upstream files, no lockfile change; all 138 feature tests pass) and its Hermes plugin's source to cognee-integrations 03503b6, with no change under `integrations/hermes-agent`.

## 2026-12-17

- **Update**: [wowup](packages/wowup.md) builds again at 2.26.0. The AppImage no longer has a 512 px icon, which the package resized for the dock; its icons are now all true to size and are copied unchanged.

- **Update**: [git-signing-agent](modules/git-signing-agent.md) on NixOS counts ssh-agent’s exit status 2 as a clean stop (`SuccessExitStatus = 2`). Every switch or shutdown that stopped the unit logged `Failed with result 'exit-code'`, because ssh-agent exits 2 on SIGTERM.

- **Update**: [pi manual](../docs/pi.html) distinguishes the 1.10.0 package check from the earlier live installation.

## 2026-12-16

- **Update**: Pinned [OKFlight 0.6.3](https://github.com/kriswill/okflight/releases/tag/v0.6.3) for the local and published viewers. Press `/` to search the whole bundle, including Markdown and embedded files. Use **Explore** and **Read** to hide the sidebars, or press `F` to maximize the cards or graph.

- **Update**: Pinned [OKFlight 0.6.2](https://github.com/kriswill/okflight/releases/tag/v0.6.2) for the local and published viewers. Card navigation and filtering are faster, linked columns stop at their own edges, and native scrollbars follow the viewer theme.

- **Update**: Migrated the [knowledge bundle](index.md) from OKF v0.2 to v0.3 with OKFlight 0.6.1. Only the root version marker needed migration. The [profile](okf-profile.md) still permits links to source files elsewhere in this repository.

- **Update**: [ai-usage](packages/ai-usage.md) stops tracking the `claude-enterprise` account (the Perforce Claude Enterprise seat under `~/.claude-work`), which ends in December 2026; the herdr-app `ai-usage` panel drops its row on the daemon's next pass. `~/.claude-work` itself and its statusline refresher are unchanged.

- **Update**: [ai-usage](packages/ai-usage.md) gains an `openrouter` provider and an OpenRouter card (P4 Cloud, on k and SOC-Kris-Williams) in the herdr-app panel. The daemon reads the sops key file and polls `GET /api/v1/key`: this month's spend against the member's $500 budget, and today. A per-model split needs a management key, so the card links to openrouter.ai/activity instead.

- **Update**: the OpenRouter card's logo is now OpenRouter's own glyph in Volt green (#C8FF00, from openrouter.ai/brand), drawn in color, and its bars use the same green; Simple Icons' older mark is gone.

## 2026-12-15

- **Creation**: [Project knowledge and FreeHand](../docs/project-knowledge.html) documents today’s knowledge sources and proposes read-only discovery, scoped retrieval and a way to evaluate them.

## 2026-12-13

- **Update**: Helium 0.22.7.1 → 0.23.1.1 (Chromium 159.0.8154.58) on nebula, bumped in kriswill/snowglobe-factory@95cb98d6; both tarball hashes equal the release's asset digests and the built `bin/helium --version` reports the new version. The lock update also takes the fork's upstream merges since fe755ad1 (snowglobe-rebuild/updater/install tweaks, FreeTube 0.26.1, a `techo` package) and moves its `disko` and `nixpkgs-stable` inputs. Docs: docs/helium.md.

- **Update**: the [bun](packages/bun.md) overlay is switched off, not deleted. nixpkgs reached its pinned 1.4.5, so its line in `modules/overlays.nix` is commented out; Kris kept `overlays/bun.nix` to move bun ahead of nixpkgs again later.

- **Update**: `discord-phoenix` gets its own launcher icon, `overlays/discord-phoenix.png`: Discord's mark on an orange-to-red gradient (a first blurple-to-violet version was too close to the original in the dock), to tell it from the Electron client. The x86_64 package ships no icon, so the overlay points the desktop entry at this file.

## 2026-12-11

- **Update**: nebula gains Dux Files (`programs.dux-files`, launched as `dfiles`) as its graphical file manager; yazi stays the default directory handler. gvfs is on for network locations and, through udisks2, removable drives. Both are started with the session, since Dux Files reports them as not running instead of activating them over D-Bus.

- **Update**: nebula installs `discord-phoenix` 2.0.101321, Discord's native client, beside the Electron `discord`. It is built by our nixpkgs from the package files of the open PR [NixOS/nixpkgs#600743](https://github.com/NixOS/nixpkgs/pull/600743), pinned at its head commit as the `nixpkgs-discord-phoenix` input and surfaced by an overlay in `modules/overlays.nix`. Drop the input and overlay once nixos-unstable carries the package.

## 2026-12-05

- **Update**: the [html-doc skill](../home/agents/.agents/skills/html-doc/SKILL.md) gains a contents rail for long and reference documents: `assets/toc.html` (a collapsible left rail headed by the page title, current-section tracking, and a "you are here" pin and beam on every jump) and rules for when a document gets one. `scripts/verify.ts` replaces the inline verifier and also checks that fragments are copied verbatim and that the rail's skeleton is wired. `theme.html`'s palette adds `--panel` and `--shadow`; [system-update-report](packages/system-update-report.md) still parses it unchanged. `docs/pi.html` is the first document built on the rail.

- **Update**: the [nrs manual](../docs/nrs-pipeline.html) moves from its in-flow contents box to the html-doc contents rail, with the stages and modes as subsections; its diagrams re-export byte-identical. The rail's landing beam now covers an `h2`'s whole section and stays while the reader moves between its subsections, and its pin sits inside a heading's top rule and padding. The skill's new `scripts/sync.ts` re-copies changed fragments into the documents built on them (`--add-rail` inserts the rail's).

## 2026-12-04

- **Update**: the scaffolder's hosts pass keeps an existing `modules/` doc that names a host file in `resource:`, so `okf scaffold` no longer writes a stray `k-ssh-client.md` beside [`ssh-client.md`](modules/ssh-client.md) ([scaffold split](decisions/okf-scaffold-split.md)).

## 2026-11-30

- **Update**: [Cognee on mini](modules/mini-cognee.md) documents the profile-local Hermes memory report and the hourly watch's canonical HTTPS probe. A healthy watch stays silent.

## 2026-11-27

- **Update**: [Cognee on mini](modules/mini-cognee.md) separates service growth from host capacity and documents the disk-runway alerts.

- The packaged [Cognee dashboard](packages/cognee.md) opens text in a formatted reader from both the main Datasets screen’s Documents column and the dataset detail page.

## 2026-11-21

- **Update**: The [fastfetch manual](../docs/fastfetch.md#inside-herdr-herdr-core-hc-and-the-herdr-app) covers Herdr app panes: the two ways the logo failed there, the kitten shim that fixes them, the upstream issues that would retire it, and a test harness built on `hc` and `herdr-app shot`. Its version block is re-checked (fastfetch 2.70.0, kitten 0.48.2, Ghostty 1.4.0).

## 2026-11-14

- **Update**: The [startup manual](../docs/shell-startup-performance.md) and [Mini credential review](../docs/mini-agent-credentials.md) reconcile the pending work with origin `85e3e8e4`, retaining k's newer evidence and separately approved SOPS signing setup. Mini remains on generation 30; the credential proposal stays unimplemented.

- **Update**: The [startup manual](../docs/shell-startup-performance.md) separates newly activated generation 291 and SOPS-backed Git signing from the historical generation 288–290 boot captures. Existing measurements and unresolved 1Password-prompt attribution remain unchanged.

- **Update**: The [startup manual](../docs/shell-startup-performance.md#server-side-diagnostic-result-2026-11-14) records the completed packet/stack test: client banners acknowledged on both interfaces, late handler/banner evidence, capture drops and omitted auth-child samples. The ordinary 1Password unlock observation is distinguished from unproven SSH-agent involvement. The observer is stopped; exact blocking remains unresolved.

- **Update**: The [startup manual](../docs/shell-startup-performance.md#server-side-diagnostic-result-2026-11-14) records the validated one-boot SSH diagnostic: native packet/process/stack capture, source-port-correlated external probes, explicit expiry and cleanup, and measurement limits. This temporary instrumentation leaves generation 290 and SSH/network policy unchanged.

- **Update**: The [startup manual](../docs/shell-startup-performance.md#k-fresh-ssh-follow-up-2026-11-14) records the staged cold test: fast TCP but ten-second banner stalls on both addresses, an early command success followed by failures, and later sampled recovery. The observer is stopped; server connection dispatch remains unresolved and no network reordering was applied.

- **Update**: The [startup manual](../docs/shell-startup-performance.md#k-fresh-ssh-follow-up-2026-11-14) records fresh SSH stage diagnosis, healthy warm wired/Wi-Fi-address probes and the lack of evidence for network reordering. A prepared observer separates handshake stages and deadline policies; no startup configuration changed.

- **Update**: The [startup manual](../docs/shell-startup-performance.md#k-follow-up-comparison-generation-290-2026-11-14) records generation 290 after codebase-memory removal, including actual external commands, longer unlock interaction, concurrent work and persistent SSH/NAS/installer-hook issues. The detailed private report preserves event sources and causal limits.

Root-bundle log: entries here cover bundle-level events only — new bundle
types or directories, root-level concept docs, `docs/` manuals, bundle-wide
sweeps, and workspace tooling conventions. Changes scoped to one bundle log
in that bundle's own `log.md` (e.g. [modules/log.md](modules/log.md)).

## 2026-11-13

- **Update**: The [startup manual](../docs/shell-startup-performance.md#k-follow-up-comparison-generation-289-2026-11-13) records k's generation-289 scheduling comparison and the first reboot actually covered by an external observer. It distinguishes the shorter ai-usage launch interval, scheduled provider refreshes and independently successful SSH/Core commands; the generation-288 baseline and its missing observer remain unchanged.

- **Update**: [Shell/startup manual](../docs/shell-startup-performance.md) records k generation 288's FileVault cold boot, verified activation/shell behavior, concurrent service timeline and ownership distinctions. No external observer covered reboot and the October 24 baseline is incomplete; no speedup or earliest remote readiness is claimed. Detailed private evidence, provenance inventory and a standalone HTML replay remain in k's gitignored validation directory named in the manual. Documentation only; no post-boot startup changes.

- **Update**: The [startup manual](../docs/shell-startup-performance.md)
  records the signed/pushed checkpoint, generation-29 warm activation,
  SOPS RAM-disk evidence, fleet impact and external command-readiness probe.
  The observer passed actual SSH/Core checks from nebula to Mini and has a
  persistent launch/log-collection procedure for either Mini or k reboot.
- **Creation**: [Mini agent credential review](../docs/mini-agent-credentials.md)
  maps intended vaults, direct/delegated operations and verified versus
  proposed access. Authorized metadata inspection found the signing key in
  mini-automation and GitHub/nebula credentials in Automation. Preserve
  signature-only access and resolve Hermes's Core authority before adding
  broader credentials; no grants, tokens or vault contents changed.

- **Update**: The [startup manual](../docs/shell-startup-performance.md#mini-cold-boot-and-credential-readiness-2026-11-13-generation-28)
  records the completed generation-28 cold boot with exact time origins,
  comparison against generation 26 and separate warm-restart results. It
  distinguishes local Core startup from the external observation's outage
  upper bound, verifies restoration suppression and unattended signing/SSH,
  and documents credential authority, unconfigured agent vault access and
  the limits of password-prompt evidence. The read-only analysis preserves
  normal 1Password launch as the requirement and proposes targeted future
  measurements without changing configuration or permissions.

- **Update**: The [shell startup manual](../docs/shell-startup-performance.md)
  adds the machine-verified diagnosis and recovery procedure for `compdef`
  errors after macOS replaced nix-darwin's startup files on mini. It also
  records that `nrs --status` does not detect overwritten `/etc` files.
  The generation-25 reboot timeline confirms signing recovery and records
  strong evidence for hc's roughly 47-second boot-to-core delay: an early
  noninteractive PATH gap followed by reconnect backoff. Boot activation
  separately exited on an App Management denial while probing Herdr.app.
  The manual now records the noninteractive PATH and boot-probe fixes,
  passing pre-activation tests, and new boot logging. Generation 26
  activated successfully and its boot job exited 0 during the switch;
  the cold reboot completed activation at +10.2 s and brought hc up at
  +16.4 s, versus +47.1 s before. It records the remaining signing delay,
  Hermes sandbox-denial noise, and an app-data notice caused by the
  diagnostic log search rather than boot-time SSH.
  Follow-up inspection adds unapplied boot optimization candidates: test
  normal scheduling for the two Background jobs, reduce optional GUI app
  launches, and keep the one-second boot activation early. It distinguishes
  idle launchd jobs from actual startup work and records the limits of the
  available timing and login-item evidence.
  The startup-tuning record adds the prepared mini-only scheduling and
  GUI-startup changes, passing dry builds, and Hermes's existing +72.6 s
  initialization marker. Generation 27 now runs the scheduling changes;
  warm signing and Hermes initialization pass, including a verified signed
  commit. `nrs` subsequently activated generation 28; the GUI-startup
  defaults and launcher override are verified live. Cold-boot behavior
  and timing remain to be measured.

- **Update**: [`AGENTS.md`](../AGENTS.md) makes [nrs](modules/nrs.md) the
  standard rebuild, switch, and activation command on every managed machine.
  Run it as the normal user; it handles sudo internally. This corrects the
  workspace guidance that previously presented direct OS rebuild commands
  as the primary workflow.

## 2026-11-03

- **Creation**: [`docs/dux-shell.md`](../docs/dux-shell.md) manual for nebula's
  new desktop shell; [`docs/noctalia.md`](../docs/noctalia.md) marked disabled.
  Listed in [manuals](manuals.md).

## 2026-11-01

- **Update**: Project skills now live in `.agents/skills/`, with
  `.claude/skills -> ../.agents/skills` for Claude discovery. Moved all three
  skills and their resources, updated script/documentation paths, and added
  the canonical location to [`AGENTS.md`](../AGENTS.md). This applies the
  [vendor-neutral skills convention](decisions/agents-skills-vendor-neutral-package.md)
  to repository skills as well as user-level skills.

- **Update**: AI usage collection and Herdr display verified on host k;
  implementation findings and changes are recorded in the
  [package log](packages/log.md) and [decision log](decisions/log.md).

## 2026-10-25

- **Creation** — `docs/chromium-nvidia.md`, listed in
  [manuals](manuals.md). It covers Chromium/Electron hardware video decode on
  nebula's NVIDIA card. The source-verified chain (snowglobe's
  nvidia-vaapi-driver, libva's `nvidia-drm` auto-mapping, Wayland's
  `--render-node-override` skipping `kVaapiOnNvidiaGPUs`) explains why
  Discord used NVDEC. nvidia-vaapi-driver 0.0.18's missing-`vaSyncSurface`
  stale-frame race is why Discord and Vesktop now decode on the CPU. Also
  records the upstream status and when to drop the flags. `docs/hyprland.md`
  now notes that `LIBVA_DRIVER_NAME` is unneeded and that
  `NIXOS_OZONE_WL` has this side effect.

## 2026-10-24

- **Update** — `docs/nrs-pipeline.html` is now the manual for nrs, `nrb` and
  `nrt`, listed in [manuals](manuals.md). It used to be the analysis that
  led to nrs; that version is `git show b95c62b:docs/nrs-pipeline.html`.
  Its finding and proposal numbers are kept in the manual's §10.
  `docs/nrs-pipeline.md` carries the same manual for GitHub, with diagrams
  exported from the HTML as theme-aware SVGs by
  `docs/nrs-pipeline/export-svgs.ts` (bun).

## 2026-08-02

- **Creation** — [runtimes/](runtimes/index.md): new `Runtime` bundle type,
  the execution layer under `languages/` — [bun](runtimes/bun.md) moves in
  from the root (superseding the "stays at the root" call below), and a new
  [nix](runtimes/nix.md) concept covers Nix's executable half (Determinate
  evaluator/store/daemon), twinned with [Nix Language](languages/nix.md);
  registered in the [OKF Profile](okf-profile.md) type registry and
  `okflight.toml`'s taxonomy and dir-groups.

- **Creation** — [languages/](languages/index.md): new `Language` bundle type;
  the six root-level `*-language.md` docs moved into it as
  [bash](languages/bash.md), [lua](languages/lua.md),
  [markdown](languages/markdown.md), [nix](languages/nix.md),
  [svelte](languages/svelte.md), [typescript](languages/typescript.md)
  (`type: Reference` → `Language`; registered in the
  [OKF Profile](okf-profile.md) type registry and `okflight.toml`'s taxonomy
  and dir-groups). [Bun runtime](runtimes/bun.md) stays at the root — it's a
  runtime, not a language.

## 2026-08-01

- **Update** — scaffold tooling: `_okflight/scripts/lib.ts`'s `exists`/`stat`
  now swallow `ENOTDIR` (`statSync`'s `throwIfNoEntry` only covers `ENOENT`),
  fixing the `okf scaffold` crash introduced when `flakes/` gained a plain
  `AGENTS.md` file — the sub-flake pass stats `flakes/<entry>/flake.nix` for
  every entry and hit `flakes/AGENTS.md/flake.nix`.

- **Update** — `pkgs/`, `overlays/`, and `flakes/` each gained their own
  `AGENTS.md` (+ `CLAUDE.md` companion) documenting that dir's local
  conventions — pkgs: companion-`.sh` `writeShellApplication` tools, unpinned
  `op`, flake-input sources; overlays: thin re-export vs commented
  patch/wrapper shapes, TEMPORARY flagging; flakes: per-sub-flake
  `flake.lock` + `README.md`, inline-overlay wiring. The three cross-link
  each other and defer wiring walkthroughs to `modules/AGENTS.md`, whose
  intro (and the root's Nested Agent Docs section) now points at them.

- **Update** — the Nix layer's guidance moved from the root `AGENTS.md` into a
  nested `modules/AGENTS.md` (+ `CLAUDE.md` companion): Code Style - Nix, the
  module/package/sub-flake patterns, `lib/` access, and sops secrets. The
  nested doc also governs the sibling dirs modules/ wires up (`pkgs/`,
  `overlays/`, `flakes/`, `lib/`), and its intro absorbs the import-tree
  auto-discovery + git-add-before-build steps. The root keeps overview,
  commands, shell style, naming, file organization, and the `home/`/`config/`
  deployment patterns.

- **Update** — Neovim guidance moved out of the root `AGENTS.md` into a
  nested `home/nvim/.config/nvim/AGENTS.md` (+ `CLAUDE.md` companion),
  correcting a stale claim en route (plugin specs feed native `vim.pack`
  via the `lua/config/pack.lua` dispatcher, not lazy.nvim). The root file
  gained a "Nested Agent Docs" section directing agents to the nearest
  `AGENTS.md` above any file they touch; the nested doc points back to
  [knowledge/nvim](nvim/index.md) and `docs/neovim-testing.md` for depth.

## 2026-07-16

- **Update** — logs are now **bundle-scoped**: the root `log.md` (85 entries,
  everything since bundle creation) was split into per-bundle logs —
  [decisions](decisions/log.md) 27, [packages](packages/log.md) 30,
  [modules](modules/log.md) 8, [nvim](nvim/log.md) 2,
  [hosts](hosts/log.md) 1, [patterns](patterns/log.md) 1 — with entry links
  re-based to each file's depth; 16 root-level entries (docs/ manuals,
  root Reference docs, bundle-wide sweeps, workspace tooling, bundle
  creation) remain here. Rationale: isolate type-specific alterations so
  change auditing scopes to a bundle — and this is the spec's own model:
  [OKF SPEC §7](https://github.com/GoogleCloudPlatform/knowledge-catalog/blob/main/okf/SPEC.md)
  says a `log.md` "MAY appear at any level of the hierarchy to record the
  history of changes to that scope". Convention recorded in
  [okf-profile](okf-profile.md) and the `knowledge-bundle` skill, which now
  warns before root-log writes. `log.md` is a reserved basename at any
  depth, so the new files are invisible to index/validate/viz walks by
  construction.

## 2026-07-09

- **Creation** — New manual `docs/unifi-dream-machine.md`: verified LAN DNS
  architecture (UDM dnsmasq `home.lan` vs the NAS's own mDNS/Bonjour identity
  — macOS SMB mounts ride Bonjour, not DNS), the three headless control paths
  into the UDM (official `integration/v1` API with `X-API-KEY`, legacy
  controller API, SSH read-only), and the OSS ecosystem survey (unifi-mcp,
  DNSControl UniFi provider, terraform forks) with a plan of record for
  agent-driven audit/control.

- **Update** — [unifi-dream-machine](../docs/unifi-dream-machine.md): installed
  and verified sirkirby/unifi-mcp end-to-end against the real UDM (Pro Max,
  Network 10.4.57). Found the NAS's original `home.lan` name is derived from
  the client's raw reported hostname, not a static DNS record —
  `unifi_list_dns_records` returned zero entries. Recorded a gotcha: a
  local-admin password with shell-special characters breaks naive
  `set-env.sh` quoting and surfaces as a 403 on `/api/auth/login`,
  indistinguishable at first glance from a bad-account-type or 2FA-blocked
  login.

- **Update** — [unifi-dream-machine](../docs/unifi-dream-machine.md): documented
  that UNAS Pro 4 / UniFi Drive has its own separate local API on the NAS
  host, unpublished by Ubiquiti and unsupported by sirkirby/unifi-mcp
  (confirmed via the plugin repo's actual file tree — no drive/UNAS package).
  Pulled real endpoint paths and the auth model (session-cookie + CSRF, or
  `X-API-Key`) directly from the reverse-engineered
  [memphi2/ha-unifi-drive](https://github.com/memphi2/ha-unifi-drive) source,
  then confirmed them live against `192.168.0.82`. Noted `GET /api/system` on
  the NAS is unauthenticated and leaks minor device-identity metadata.

- **Update** — [unifi-dream-machine](../docs/unifi-dream-machine.md): added a
  static `nas.home.lan → 192.168.0.82` name via the client's "Local DNS
  Record" field (`unifi_set_client_ip_settings`) after a direct static A
  record was rejected (`StaticDnsOverlapsWithDeviceLocalDns`). Surfaced a
  safety-contract bug in sirkirby/unifi-mcp: `unifi_create_dns_record`
  reported `success: false` on that conflict but had already mutated the
  client's `local_dns_record` field server-side before rejecting — a "failed"
  mutation was not actually a no-op. Documented that a client can carry two
  independent `home.lan` names at once (hostname-derived + Local DNS Record),
  and resolved it by re-running the correct tool explicitly with
  `confirm=true` for a clean record of intent.

## 2026-07-05

- **Update** — okflight's rebrand adopted repo-side: `okf.toml` renamed to
  `okflight.toml` (upstream okf discovers both; new name wins) and the
  scaffold passes moved `knowledge/_okf-scaffold/` →
  `knowledge/_okflight/scripts/`, matching the layout `okf setup` now
  scaffolds everywhere. The vendored type surface refreshed from okflight's
  published template as `scaffold-api.d.ts` (types `ctx.vcs` as a minimal
  `ScaffoldVcs` instead of `unknown`). Current-state docs updated
  ([okf-profile](okf-profile.md), [okf](packages/okf.md), the
  knowledge-bundle skill); decision records keep their historical prose,
  with Where-links repointed at the new paths. The `okf` input advanced
  past the rename (okflight now also on npm as `@kriswill/okflight`).

## 2026-07-04

- **Creation** — [svelte-language](languages/svelte.md),
  [markdown-language](languages/markdown.md): the last two language
  References. Svelte: the viz-app is the one Svelte codebase (Svelte 5
  runes, Bun.build-bundled, svelte-check + bun test), with the
  `docs/svelt/` manual's "always write runes, translate Svelte-4 content"
  ground rule surfaced; backlinked from [nvim LSP](nvim/lsp.md),
  [typescript-language](languages/typescript.md), [okf](packages/okf.md),
  and [manuals](manuals.md). Markdown: the documentation language —
  OKF-profile dialect rules (H2 bodies, file-relative links for GitHub),
  rumdl via efm with the load-bearing MD013-disabled rationale from
  `rumdl.toml`, glow + viz-app rendering paths.

- **Creation** — [typescript-language](languages/typescript.md),
  [lua-language](languages/lua.md), [bash-language](languages/bash.md):
  the language-Reference series continues from
  [nix-language](languages/nix.md). TypeScript: default tooling language,
  bun-executed with no tsc step, vtsls/svelte-server file ownership split,
  biome formatting. Lua: exclusively the Neovim config (LuaJIT / 5.1
  dialect), stylua + lua-ls/lazydev. Bash: the glue layer bounded by zsh
  (interactive) and bun+TS (new tooling), strict mode + shellcheck both
  in-editor and at build time inside `writeShellApplication`. Backlinked
  from [nvim LSP](nvim/lsp.md) (per-server bullets),
  [nvim architecture](nvim/architecture.md), and
  [bun-runtime](runtimes/bun.md).

- **Creation** — [bun-runtime](runtimes/bun.md): root-level Reference
  concept for Bun — the repo's default script runtime (house rule: bun + TS
  over bash/python for tooling), per-OS provisioning
  ([user-packages](modules/user-packages.md) on darwin,
  [node-runtime](modules/node-runtime.md) on NixOS), and the three
  consumption modes: run-from-source ([okf](packages/okf.md)),
  compile-to-binary ([ccglass](packages/ccglass.md)), and outside-nix
  ([qmd-sqlite](modules/qmd-sqlite.md)'s qmd). Backlinked from all six of
  those plus [dev](modules/dev.md); [user-packages](modules/user-packages.md)
  upgraded from scaffold stub in passing (boy-scout rule), and
  [ccglass](packages/ccglass.md) gained its bun-compile provenance and a
  [bump-ccglass](playbooks/bump-ccglass.md) link.

- **Creation** — [nix-language](languages/nix.md): root-level Reference
  concept for the Nix language itself — evaluator choice (Determinate Nix,
  for ≥ 2.26 path-input locking), laziness as the mechanism behind the
  shared-overlay rule, dendritic idioms, and the deadnix/statix/nixfmt +
  nil_ls toolchain. First concept authored against the new quality bar;
  backlinked from [dev](modules/dev.md).

- **Update** — [okf-profile](okf-profile.md): added a **Quality bar**
  section codifying what a finished concept doc looks like — two-half
  descriptions (what it is + how this repo uses it), bodies that say what
  the source can't, verified citations to upstream docs / option
  references / in-repo manuals, and cross-linking expectations (≥2
  doc-specific edges, backlinks for load-bearing relationships). The
  `knowledge-bundle` skill gained the matching pre-commit checklist and
  now treats scaffolded stubs as placeholders to upgrade on touch.
  Exemplars: [dnsmasq](modules/dnsmasq.md),
  [gitsigns.nvim](nvim/plugins/gitsigns.md).

- **Update** — `okf-viz.toml`'s `platform` facet values renamed
  `darwin`/`nixos` → `macos`/`linux` (`[facet.platform]` `values`, and the
  RHS of `.types`/`.ids`/`.nix-packages.guards`) for canonical platform
  naming — `nixos` is one specific Linux configuration and `darwin` is the
  macOS kernel name, not a name a non-engineer would use for the OS. Guard
  **keys** (`darwin`/`linux`, the `optionalAttrs` predicate substrings
  matched against `modules/packages.nix`) are unchanged, as are the concept
  *type* taxonomy (`Darwin Module`/`NixOS Module`/`Dual Module`) and tags
  (`darwin-module`/`nixos-module`) — those name the Nix module class, not
  the platform, and were kept as-is by design. No `knowledge/*.md`
  front-matter changed: the facet resolves per concept at viz build time
  and was never hand-authored. Old deep links (`?platform=darwin|nixos`,
  legacy `?os=darwin|nixos`) now silently clamp to `all` on decode — accepted,
  since `knowledge/viz.html` is gitignored and locally regenerated. Verified
  by the full 232-test `scripts/okf` suite, `okf viz`, and `okf validate`.

## 2026-07-03

- **Update** — applied all fifteen xhigh code-review findings on the
  reorientation pass. `okf scaffold` hardened: per-class gating is no longer
  flattened across a twin's two implementations (a gated darwin module with
  an ungated nixos twin now gets per-class mount clauses), host class is
  detected from the comment-stripped registration instead of a raw substring
  (with loud warnings replacing the silent darwin fallback), twin timestamps
  take the newer of the two files' commit dates (`resource:` stays on the
  darwin file — convention recorded in the [profile](okf-profile.md)),
  dangling symlinks in host dirs are skipped instead of crashing the walk,
  and NixOS host docs now say "host-specific files" rather than claiming
  opt-in features. Content fixes: node-runtime's false "no module provides
  bun on macOS" claim corrected (user-packages carries bun + nodejs_24),
  cbissue's nonexistent "my-packages overlay" replaced with the real
  per-package overlays (source comment fixed in place too), the stale
  home-manager header comment in the nixos tmux twin fixed at source, the
  mkOrder-1600/tmpfiles link mechanics deduped to the authoritative
  [store-path configs pattern](patterns/store-path-configs.md), the
  users-k-helium/noctalia docs now link
  [snapshot-synced configs](patterns/snapshot-synced-configs.md) instead of
  restating it, and helium's capture list was corrected everywhere to include
  Cookies/Login Data — age-encrypted credentials in the repo, not
  "secrets never enter the repo". Version pins were dropped from
  [manuals.md](manuals.md) (versions live in the manuals, which lead with
  verified state).

- **Update** — bundle-wide dual-OS reorientation pass (the merge's knowledge
  debt): `okf scaffold` now scans `modules/nixos/` alongside `modules/darwin/`
  (types `NixOS Module` / `Dual Module` added to the
  [profile registry](okf-profile.md)), detects each host's class instead of
  assuming darwin, and recurses into nested host files
  (`nebula/users/k/*.nix`). That surfaced nine uncatalogued components; all
  were scaffolded and enriched. The 11 cross-OS twins (git, tmux, zsh, nh, …)
  were retyped `Dual Module` with both sources and their per-OS differences
  documented; nebula's 12 host-file docs were retyped from the erroneous
  `Darwin Module` and enriched from source; hosts/nebula.md lost its "imports
  every darwin module" claim. Three new patterns:
  [cross-OS module twins](patterns/cross-os-module-twins.md),
  [snapshot-synced configs](patterns/snapshot-synced-configs.md), and
  [host registry & realisers](patterns/host-registry-realisers.md); the four
  existing patterns now speak for both classes. Playbooks gained nixos
  variants (rebuild/rollback, add-module, add-package, adopt-dotfile); five
  pre-merge decisions got dated amendments. New
  [manuals reference](manuals.md) makes the `docs/` layer reachable from the
  knowledge graph, and module docs now link their manuals. Everything
  adversarially verified against source (three factual defects found and
  fixed, incl. AGENTS.md's stale claim that `home/diffnav` deploys
  everywhere — it is skip-listed on darwin).

## 2026-07-02

- **Creation** — Svelte manual under `docs/svelt/`: `manual.md` hub (cheat
  sheets, tooling, maintenance protocol) plus topic docs `runes.md`,
  `sveltekit.md`, `migration-svelte4-to-5.md`, and an append-only
  `learnings.md` gotcha log. Verified against svelte.dev llms.txt dumps and
  npm registry (svelte 5.56 / kit 2.69). Establishes the `docs/<tool>/`
  manual convention; noted gap: nvim has the svelte treesitter grammar but
  no Svelte LSP config.

- **Update** — Normalized all 30 `<https://…>` autolinks (24 files, mostly
  `Upstream:` lines in `nvim/plugins/`) to explicit inline markdown links.
  The viz markdown renderer also learned pipe tables and autolink syntax,
  and the embedded source-file view now renders `https://` URLs as links.

- **Creation** — Bundle created as an OKF v0.1 proof of concept. Seeded with 5
  pattern docs, 6 decision records, 6 playbooks, and 45 scaffolded catalog
  stubs (modules, hosts, packages, sub-flakes). Tooling lives in
  `scripts/okf/` (`scaffold` / `index` / `validate` / `viz`); conventions in
  [okf-profile.md](okf-profile.md).

- 2026-11-03: ai-usage: the $200/mo Claude plan is now sold as "Claude Ultra" (the $100/mo 5x tier keeps "Claude Max"); config title, live tier label reduced to the multiplier (max_20x → "20x") and docs renamed.
- 2026-11-03: ai-usage: second claude account for the work enterprise seat (~/.claude-work). Enterprise payloads carry no plan limits, only `spend`, which the daemon now labels "Credit spend" when it is the only meter.
- 2026-11-03: herdr: core 0.1.17 + app 0.1.12 pinned. macOS core now starts via a one-shot launchd job (argv `--hc-launchd`), matched by herdr-update-check; fixed its stale-window version capture. App 0.1.12 draws braille as sprites, so nebula's MesloLGS `font` override can go once verified live.
- 2026-11-03: herdr-updates: tab-bar update icon + hover card + herdr-changelog pane in the personal Herdr layout, fed by the new `herdr-update-check --json`; the PATH copy is now `services.herdr-update-check.finalPackage` (configured versions baked in). Decision: decisions/herdr-updates-mod.md.
- 2026-11-03: herdr-updates: verified on the mac (k): hover card by hand, changelog pane, and the launchd core (`hc --hc-launchd …`) after `hc server restart` is matched by the stale check. The card now links each current product's notes ("What's new in ‹installed›"); a from-less herdr-changelog pane shows just that version.
- 2026-11-04: ai-usage: an expired Claude login no longer leaves the card stale until Claude Code is opened. The daemon reads it through `claude -p --safe-mode` and the SDK `get_usage` control request, which renews the token under Claude Code's lock and returns the api/oauth/usage body (no model call). `claudeMeters` parses both paths. Docs: packages/ai-usage.md#claude-login-renewal.
- 2026-11-04: herdr: core 0.1.18 + app 0.1.13 pinned. The macOS core tarball now ships a signed `Herdr Core.app`, which macOS credits for terminal programs' local-network/mic access: the package installs it whole under `libexec/` with `bin/` linking in, and herdr-update-check matches the in-bundle executable. keys.json binds the app's new `terminal.search` (cmd-f / ctrl-shift-f). Decision: decisions/herdr-core-darwin-bundle.md.
- 2026-11-04: zsh: `session-env.zsh` re-syncs WAYLAND_DISPLAY/DISPLAY/HYPRLAND_INSTANCE_SIGNATURE/XDG_SESSION_TYPE/XDG_CURRENT_DESKTOP from the systemd user manager before each command when stale. herdr panes inherit hc's lingering core's frozen environment, which this boot predated Hyprland, so Claude Code's Ctrl+V image paste (wl-paste) found no clipboard. Decision: decisions/herdr-pane-session-env.md.
- 2026-11-04: herdr-app: settings.json split per OS into the stow packages `home/herdr-app-darwin` and `home/herdr-app-linux`, each skip-listed on the other OS. A shared file had the zoom keys on k (5K, 1.0) and nebula (3440x1440 OLED, 1.2) overwriting each other in git, and leaked the darwin-only `core` pin to nebula. Decision updated: decisions/herdr-app-config-via-stow.md.
- 2026-11-04: herdr-app: everything but settings.json is shared, and the per-OS settings.json files are independent on purpose. `home/herdr-app/.stow-local-ignore` keeps the shared package from ever owning `.config/herdr-app/settings.json`, so a stray copy (Herdr writes through a dangling link when a pull moves the file under it) no longer makes the restow skip the whole shared package; sandbox-tested both ways. Nebula's pull-under-running-Herdr damage repaired (package restored, stock `keys.json` replaced by the link). Decision updated: decisions/herdr-app-config-via-stow.md.
- 2026-11-06: git-signing-agent: setup playbook step 3 made safe to re-run, with a guard that stops when `.sops.yaml` has no mini rule yet. Its first real run on k came before the module commit was pulled: sops failed with `no matching creation rules found` and the old redirect left `secrets.yaml` empty. Playbook: playbooks/git-signing-agent-setup.md.
- 2026-11-07: jellyfin-desktop: nebula gets the official Jellyfin client (formerly Jellyfin Media Player) from a new host file, modules/hosts/nebula/jellyfin-desktop.nix, patched with upstream jellyfin/jellyfin-desktop#1267. Without it, a manual first-launch server connect left Qt WebEngine painting opaque white over the mpv video (audio and controls worked). The patch is tied to nixpkgs' 2cb4a445 pin and warns once nixpkgs moves. Its mpv uses ffmpeg 9.0.2, already in the closure. Doc: modules/jellyfin-desktop.md.
- 2026-11-08: wowup: bumped WowUp-CF 2.23.1 → 2.25.4 for WoW: Forever support (added upstream in 2.24.0). Forever is its own client type (`_forever_`, CurseForge flavor `wow-forever`). An install picked by hand as `_forever_/Wow.exe` before 2.24 was saved as Retail; the new version migrates it to Forever on launch, so Forever-only CurseForge addons such as Forever Loot Sparkles become searchable. Since 2.25.3 the app code lives in a signed `resources/bundle/`, not in `app.asar`: grep `bundle/main.js` to check a feature ships. Package: packages/wowup.md.
- 2026-11-09: herdr: core 0.1.19 + app 0.1.14 pinned (`update.ts`; no packaging changes, darwin bundles still verify). Core: programs detached with `nohup`/`setsid` or as daemons now outlive their pane, and `hc server restart` keeps the environment the core started with, so only a stop+start refreshes it (the zsh re-sync in decisions/herdr-pane-session-env.md still covers panes). App: a mod file's top level now runs once, shared by all its copies; our five mods keep only constants and pure helpers there, so none needed changes.
- 2026-11-09: herdr-app ai-usage mod: a compact view. Clicking the "AI usage" heading folds the cards into one line per account (logo, name, a slim bar per limit, the fullest limit's %) and `layout.resize`s the mod's block to fit, restoring the dragged size on expand; the choice lives in the mod's localStorage and the sizes in the layout's click state, so `layouts/personal.json` stays untouched. Pointing at a line or rail chip floats the account's card to the right through a `Popup` the mod opens itself; base's `HoverCard` can't be told to close when the pointer leaves the list.
- 2026-11-09: herdr-app: a visible handle on the Spaces/Agents boundary in the `personal` layout. The borderless theme hides the layout divider, and a divider is only ever a full-width line, so a new draw-only mod, `list-grip`, paints a small pill. A mod can't draw outside its block, so the pill is two halves: Spaces and Agents are each wrapped in a non-resizable column (`spaces-column`, `agents-column`) that ends/starts with a 5px `list-grip` block (`half: top` / `bottom`), putting Herdr's own drag boundary through the pill's middle. Dragged sizes now live on the column ids in the layout's click state.
- 2026-11-10: dux-shell: new overlay overlays/dux-shell.nix patches SystemTrayBar.qml so a tray icon without a D-Bus menu (Battle.net under Wine's Wayland driver) gets its context menu at the cursor, not at the top of the monitor, with the bar on the bottom or right edge. The bar sent ContextMenu(x, y) from mapToGlobal(), which treats a layer-shell window as sitting at its screen's origin. Applied in postPatch because the package builds from core/ and the QML is in ../quickshell. Cut against 2.1.0. Manual: docs/dux-shell.md.
- 2026-11-10: weekly flake.lock update repaired, three breaks from the nixpkgs bump. (1) nebula's vtsls override named `nodejs-slim_22`, which nixpkgs renamed to `_26`: it now matches any `nodejs-slim_*` argument and points it at the system node. (2) devenv's bundled Nix 2.35.2 fails `-Werror` under darwin's newer clang (discarded `nodiscard` `future::get()` in the S3 store): the fork's `custom` branch carries upstream's bump to Nix 2.35.3. (3) nixpkgs' tectonic and codex (ChatGPT app dependencies) panic in aws-lc-sys with no system aws-lc. New host file modules/hosts/nebula/chatgpt-broken-deps.nix gives tectonic the input as upstream did (NixOS/nixpkgs 743696b7) and, until nixpkgs has a fixed codex, runs the app on its bundled codex (`codex = null`): fixing codex the same way builds on nebula, but nothing caches it and compiling it takes down the CI runner. The file warns to delete itself once both build again.
- 2026-11-10: herdr: core 0.1.20 + app 0.1.15 pinned (`update.ts`; no packaging changes, darwin bundles still verify, the Linux app's DT_NEEDED is unchanged). Core: `hc server restart --fresh` takes the calling shell's environment for new terminals without ending running programs, so a stop+start is no longer the only way to refresh it; on macOS the core starts apart from the app also right after login or a reboot, and quitting an app started from a terminal no longer leaves a "running in background" entry that ends every terminal; every terminal gets `TERM=xterm-256color`. App: terminal rows are sized from the font (about 15% tighter, as in Ghostty), a layout can name its notification mod (`"toast"`), and files and screenshots drag into a terminal on macOS. Terminals opened under a pre-0.1.20 core on the macs need reopening once to be safe from an app quit.
- 2026-11-10: three self-retiring overrides removed after the lock update: modules/hosts/nebula/gajim-pillow.nix (nixpkgs has Pillow 13.0.0), modules/hosts/nebula/brotli-graft.nix (brotli 1.2.1; the `replace-dependencies` input stays, unused, for the next graft) and the dux-shell 2.1.0 version override (nixpkgs has 2.1.1; the tray-menu patch in overlays/dux-shell.nix still applies). Their module docs are deleted and their decision records marked deprecated.
- 2026-11-11: battlenet: the sub-flake bundles its icons (flakes/battlenet/icons: the launcher logo from Battle.net.exe, the Midnight app icon with its background cut out, the WoW: Forever icon from its Wow.exe), sets StartupWMClass=battle.net.exe on its entry, and adds a hidden "World of Warcraft" entry (StartupWMClass=wow.exe) so the DMS dock shows real icons. Every WoW edition runs as Wow.exe with one class, so overlays/dux-shell-dock-wine-editions.patch has the dock read the edition from the window's process and ask for "wow-<edition>.exe" first; a hidden "World of Warcraft: Forever" entry answers that. Manual: docs/dux-shell.md. nebula no longer points `icon` at ~/Downloads.
- 2026-11-11: hermes-agent on mini: the sandbox is granted `/Users/k/src` read and write (`sandbox.readWritePaths`), so the agent can work on the checkouts there instead of only `~/.hermes-agent/workspace`. The rest of the home stays unreadable. This repo is under `~/src`, and `nrs` activates it as root, so the agent's changes here need review before a rebuild. Doc: modules/mini-hermes-agent.md.
- 2026-11-15: herdr: core 0.1.21 + app 0.1.16 pinned (`update.ts`; no packaging changes). Checked from nebula: the Linux packages build and report their versions, the Linux app's DT_NEEDED is unchanged, the macOS tarballs match the manifest hashes and keep their layout, Info.plist versions and Developer ID signatures (`rcodesign print-signature-info`: dev.herdr.core and dev.herdr.app, team 2W9652Q7QR; the packages' own `codesign --verify` runs at the macs' next rebuild), and all six mods pass `herdr-app check` under 0.1.16. keys.json gains the two macOS defaults an edited file doesn't get: `cmd-a` → `terminal.select_all` and `cmd-m` → `window.minimize` (the app has a macOS menu bar now, which shows keys.json's shortcuts). Core: `hc machine add` and `hc server status` warn when a remote Linux machine would stop its programs at logout (nebula declares linger), a failed SSH login backs off (2, 5, then every 10 minutes) instead of retrying every few seconds, cores started over SSH get the login profile's environment, `hc attach --observe` no longer resizes the terminal, and `restore_screen = true` in config.toml (off by default) shows a kept terminal's last screen after a reboot. App: pane navigation works while a pane is zoomed (the zoom follows), middle-click on Linux pastes the last selection, a self-named tab follows its agent's session title, zooming no longer drops unknown keys from settings.json, the mod engine survives hundreds of reloads, Settings says "Managed by nix: update it there" with the newer core version, and new settings exist (`font_weight`, `terminal_line_height`, `terminal_cell_width`, `terminal_scroll_speed`, `copy_on_select`, `worktrees.directory`; `window_blur` in a layout). `herdr-app check` now warns when a mod starts a helper during the check (ai-usage and herdr-updates do; `checking()` lets a mod skip it), and `herdr-app shot` is said to return the current frame even when the window isn't drawn (#1047; not re-tested here).
- 2026-11-22: herdr: core 0.1.22 pinned (`update.ts`; app 0.1.16 unchanged; no packaging changes). Checked from nebula: the x86_64-linux package builds and reports `hc 0.1.22`; the aarch64-darwin and aarch64-linux tarballs match the manifest hashes, and the macOS one keeps its `Herdr Core.app` layout with Info.plist at 0.1.22. Core: `hc events --doc <name>` (repeatable, `*` prefix) subscribes to named documents only, a failed registry save (full disk) is retried instead of leaving terminals unstartable, large pastes to remote terminals travel in pieces, a second core leaves a running core's socket alone, and remote terminals keep their last window size across a reconnect.
- 2026-11-22: nebula: on-demand SMB mount `/mnt/nas/wowdps-journal` (modules/hosts/nebula/nas-mount.nix) of the UNAS-PRO personal drive's `backups/wowdps-journal`, for the wowdps-suite coordinator's daily journal snapshots. Owner-only (k, 0600/0700), systemd automount with nofail and a 10 min idle unmount, so a NAS that is down never stalls boot or a login. Credentials are the `nas-smb-credentials` sops key (a cifs credentials file) in nebula's secrets.yaml, written from 1Password in memory.
- 2026-11-23: nebula: `journal-backup` user timer + service (modules/hosts/nebula/wowdps-journal-backup.nix), a declarative copy of the wowdps-suite's tools/journal-backup.{service,timer}: hourly with 10 min jitter, runs `devenv shell -- suite journal backup --if-due` in ~/src/wowdps-suite at low CPU/IO priority, mirroring to the NAS mount from nas-mount.nix. ConditionUser=k (the units point at k's checkout) and restartIfChanged = false (trigger-started oneshot).
- 2026-11-25: nebula: the `journal-backup` user unit now runs from the coordinator's private checkout: WorkingDirectory `%h/.config/coordinator/wowdps-suite`, ExecStart `%h/.config/coordinator/wowdps-suite/bin/journal backup --if-due` (no dev shell; bun and sqlite3 come from the system profile). Same store and saved backup plan.
- 2026-11-26: herdr: app 0.1.18 pinned (`update.ts`; core 0.1.22 unchanged; no packaging changes). Checked from nebula: the x86_64-linux package builds, all eight live mods (ours plus herdr-md) pass `herdr-app check` under 0.1.18, and the aarch64-darwin tarball matches the manifest hash and keeps its `Herdr.app` layout with Info.plist at 0.1.18. 0.1.17/0.1.18 add no new default keys. App: mods can handle Ctrl/Cmd-clicks on terminal links (`link_handlers`), `pane.resize` and `pane.rename`, shift+click extends a selection, `veil` fades unfocused panes, `font_weight_bold`, `agent.select`, AGENTS.local.md, much more mod API (palette entries, pickFiles, window visibility), Files/Changes share one throttled git scan, Remove worktree stops the space's programs first, and dotted mod/layout names no longer crash. Upstream also keeps NixOS wrappers ahead of the core on PATH (#686); `HERDR_CORE_DIRS` stays, since it also keeps `/run/current-system/sw/bin` out.
- 2026-11-27: hermes-agent on mini: `hermesHomeFiles."cognee.json"` now declares the Cognee plugin's file config (`improve_on_end: true` only). The plugin lets that file override the `COGNEE_*` environment, and `hermes memory setup cognee` writes it even on the managed install, so activation replaces it and the Nix environment stays authoritative. Doc: modules/mini-hermes-agent.md.
- 2026-11-29: lock update repaired, three breaks from nixpkgs `f684076`. (1) haskellPackages moved to GHC 9.12, and hadolint's dependencies language-docker 16.0.0 (`time <1.14`) and spdx 1.1.0.1 (`Cabal-syntax` excluding 3.14) fail at configure, breaking nebula's rebuild. New TEMPORARY overlay overlays/hadolint.nix jailbreaks both in a private package set used only for hadolint, which then builds and passes its test suite. Delete it once nixpkgs' hadolint builds again. (2) devenv's own `cachix` input (`cachix/cachix/latest`, still locked at 98093e8 from 2026-08-31) failed to compile cachix-api: nixpkgs' crypton 1.1.5 moved from `memory` to `ram`, so `Digest SHA256` no longer has the `Data.ByteArray` instance cachix-api imports. Upstream fixed it in cachix#746 (v1.13.0); `nix flake update devenv/cachix` moves the pin to v1.15.0 (8231a10), which builds. devenv still compiles its bundled Nix 2.35.3 and nixd from source after every nixpkgs bump, since it follows our nixpkgs and devenv.cachix.org builds against its own. (3) iv: Go 1.27.4 rejects the LLVM bitcode in xo/resvg's bundled `libresvg.a` (`disallowed LTO section ".llvmbc" in #cgo LDFLAGS`); pkgs/iv.nix strips the bitcode sections with llvm-objcopy in postConfigure (see knowledge/packages/iv.md).
- 2026-11-29: knowledge: modules/hosts/mini/okf-cognee-sync.nix (added 2026-11-27) gets its own catalog doc, knowledge/modules/okf-cognee-sync.md, so `okf scaffold` stops stubbing it. It covers what a run does, the flags, and the key, state and log paths; mini-cognee.md and hosts/mini.md link to it.
- 2026-11-29: dev shell: the shellHook now unsets the stdenv attributes mkShell exports under generic names (`out`, `outputs`, `name`, `builder`, `shell`, `system`, `phases`, `patches`, `stdenv`). An agent's `out=$(journalctl …)` had put 140 KB into the already-exported `out`, and every later exec failed with E2BIG ("argument list too long", Linux's 128 KiB per-string cap). `.envrc` now runs `watch_file modules/dev.nix` before `use flake`, because nix-direnv kept serving its cached shell after dev.nix changed. boot-triage: the SSH-login-during-shutdown logind refusal ("Resource deadlock avoided") joins the noise catalogue, and SKILL.md lists the shutdown-time nvidia-drm flip timeout as a known finding (left unfiltered, since at runtime it means a display hang).
- 2026-11-29: boot-triage: uwsm's shutdown line `PID <n> exited with RC 143` joins the noise catalogue. uwsm forks `systemctl start --wait` on the Hyprland unit at login; on reboot uwsm gets SIGTERM and logs that child's exit at err (143 = 128 + SIGTERM). Only RC 143 is filtered, so any other exit code still flags a session failure. The post-reboot triage of gen 258 was otherwise clean, and the adjtime, ESP and CIFS fixes held.
- 2026-11-30: cognee: the dashboard's Overview panels, which upstream ships as "Cognee Cloud feature" notices, are now built from the server's own records (`flakes/cognee/dashboard/overview/`). They are a memory map of datasets, server and agents; LLM spend by work type; memory health per dataset; and an activity log. A new read-only route, `GET /api/v1/local-overview/usage` (`backend/local_overview.py`, `checks.cognee-local-overview`), sums the activity table on the server, since the feed returns at most 500 rows. The panels show measured spend priced at the configured model's list rate, not Cloud's 7x "savings" estimate. Decision: decisions/cognee-local-overview.md.
- 2026-11-30: cognee: new `services.cognee.logs.readers` option. The listed accounts join a `cognee-logs` group (GID 456). ACLs let that group read each job's log and pass through, but not list, the 0700 state directories, so `k` on mini can tail the API, dashboard and database logs without sudo. The `_cognee` group was not used: it would expose the database, datasets and key hashes to every agent running as `k`. Activation reapplies the ACLs.
- 2026-11-30: cognee: backend pin `fba781b` → `294342d` on kriswill/cognee `fix/ladybug-writer-ownership-1.6.11`. The new commit fixes improve, which had failed on every run against `dotfiles-knowledge` since 00:40 UTC with "N index row(s) … have no vector in GlobalContextSummary_text". A Ladybug buffer-pool failure had stopped a global-context-index build between writing summary nodes and embedding them. Later builds compared text only, so they never rewrote those nodes, and the routing mirror, which copies their vectors, failed each time (13 rows by then). Each failed improve also discarded its watermarks, so the next one repeated about $0.10–0.19 of LLM work. `build_document_index` now also rewrites every summary with current text that has no vector row, edges included. Fork tests: 281 pass across memify, routing, improve and delete. Docs: packages/cognee.md, flakes/cognee/README.md.
- 2026-11-30: cognee: the dashboard's `/activity` page, a Cognee Cloud notice upstream, is now the full activity log (`flakes/cognee/dashboard/overview/`, `ActivityPage.tsx`, one seam on the stub's default export). Upstream's own links into it work: `?via=Claude%20Code` from an agent's dialog and `?session=<id>` from Connections. It also filters by work, failures, dataset and account, all kept in the query string; expands an operation into the pipeline runs it launched; and loads older records 500 at a time, letting the feed filter by session and dataset itself. The Overview's activity panel gained its "Open the full log" link. Decision: decisions/cognee-local-overview.md.
- 2026-11-30: cognee: the Overview's LLM spend panel breaks out what failed operations spent. `GET /api/v1/local-overview/usage` adds `failed_tokens_in/out`, `failed_embedding_tokens` and `failed_cost_usd` to every total and `failed_tokens`/`failed_cost_usd` to each bar's operations. The panel shows the failed amount and share under the headline, a red end on each work type's bar with its own Failed column, and the failed part of each chart segment in red. A failed operation's tokens were still paid for: in the feed's newest 920 records, the 16 failed improves had sent 2.07M input and 664K output tokens, against 330K and 109K for the improves that succeeded.
- 2026-11-30: cognee: backend pin `294342d` → `57ab737` on kriswill/cognee `fix/ladybug-writer-ownership-1.6.11`. The improves still failing on `dotfiles-knowledge` after the index-vector fix (five on 2026-11-30, 19:01–19:29 UTC, all of one session, no error class) failed in the session summary stage: the first summary is added as a document, every later one replaces it with `update()`, and `update()` demanded "delete" on the dataset, which the `dotfiles-claude` key lacks. The stage is non-fatal, but any errored stage records the improve as failed. Replacing a document now takes "write" plus "delete" or ownership of the row (`Data.owner_id`), on both of update()'s paths; deleting still takes "delete". The earlier failures were Ladybug's buffer pool (00:45–00:48, fixed by the 1 GiB pool) and the missing index vectors it left (01:10–08:34, fixed by `294342d`). Docs: packages/cognee.md, flakes/cognee/README.md.
- 2026-11-30: cognee: backend pin `57ab737` → `652803c`: improve tickets. Improves on one dataset take turns on its lock, so the plugin's blocking submit timed out, counted a failure and asked again, paying for the same improve twice (both of 2026-11-29's 23:15/23:22 improves). Every improve now answers with its run's `operation_id`; `GET /api/v1/improve/{operation_id}` answers queued, running, or finished with an outcome, to the requester or a superuser, from an in-process register (a run's activity row is written only when it finishes) and then from that row; an unknown ticket, such as one lost in a restart, is 404. The plugin's uploader uses it from `1.8.14+custom.2` (kriswill/cognee-integrations `custom`). Docs: packages/cognee.md, flakes/cognee/README.md.
- 2026-11-30: cognee: Retry on the dashboard's Activity page. A failed operation whose input the server still holds gets a Retry button (superusers only): `POST /api/v1/local-overview/retryable` says which can run again and why not, and `POST /api/v1/local-overview/retry/{operation_id}` runs one again in the background as the account it ran as (a session's turns are cached under its own user). An improve needs its session still in the cache and answers with its ticket, which the button follows to "Retried ✓" or "Failed again"; a failed remember reruns cognify over its dataset. Recalls and deletes are not retried. `checks.cognee-local-overview` covers both routes. Decision: decisions/cognee-local-overview.md.
- 2026-11-30: cognee: the activity views name accounts by their email without the domain (`dotfiles-claude`), instead of "Account 47b94d7b" for any account the viewer does not own. An agent's address drops its `+<parent id>` too. Table columns shorten a name from the middle to 14 characters (`coordi…-wowdps`), keeping both ends readable, with the whole email on hover. A superuser's page reads every account's email from Manage Users (`GET /api/v1/admin/users`); anyone else sees only their own agents' names. Docs: packages/cognee.md.
- 2026-12-01: herdr: core 0.1.23 pinned (`update.ts`; app 0.1.18 unchanged; no packaging changes). Checked from nebula: the x86_64-linux package builds and reports `hc 0.1.23`, and the aarch64-darwin and aarch64-linux tarballs match the manifest hashes. Core: a core that the app or any `hc` command starts now takes a non-interactive login shell's environment (`$SHELL -l`, 5 s limit), on top of the user manager's. It keeps only the caller's graphical-session/SSH variables and appends the caller's PATH folders that the login PATH lacks, so a core started from Claude Code no longer passes `CLAUDE_CODE_*` to every terminal (`hc server start` / `restart --fresh` still take the calling shell's whole environment). A scratch core (`HC_SESSION=hc0123test`, started from this Claude session, then stopped and its state removed) gave terminals the same variables as the live 0.1.22 core: `BROWSER`, `SSH_AUTH_SOCK`, `WAYLAND_DISPLAY`, `HYPRLAND_INSTANCE_SIGNATURE`, no `CLAUDE_*`, and a PATH that starts with `/run/wrappers/bin`. The one value change: the profile lists (`NIX_PROFILES`, `XDG_DATA_DIRS`, …) lose a bogus `/nix/profile` for a duplicate `~/.local/state/nix/profile`. So `HERDR_CORE_DIRS` no longer guards `sudo` in panes but still chooses which hc the app runs (README, packages/herdr, modules/herdr and decisions/herdr-app-pin-core-dir updated). Also new: kept terminals restart programs that announce how to resume (OSC 7577), `hc ls --format table`, core.log names a holder that went away, and `hc send` no longer stalls 60 s on a reply it mistook for typing. The macs' login-shell capture (`.zprofile`) is untested until their next rebuild.
- 2026-12-01: battlenet: dock icons back for Battle.net, WoW and WoW: Forever. The 2026-11-29 lock update moved `proton-ge-bin` from GE-Proton11-12 to 11-14, whose Wayland driver names windows `steam_app_<SteamAppId>` unless the value is empty, `0` or `default` (`waylanddrv_unix_init` in `winewayland.so`; 11-12 always used the exe name). `battlenet-proton` exported `SteamAppId=battlenet` (umu derives the same value from `UMU_ID`), so every window was `steam_app_battlenet`: no desktop entry's `StartupWMClass` matched, and dux-shell's edition lookup (only for `.exe` app ids) never ran. It now exports `SteamAppId=0`; `SteamGameId=battlenet` stays (it names Proton's log). protonfixes reads `UMU_ID` first, and Proton and Wine compare `SteamAppId` only with numeric Steam ids. Docs: flakes/battlenet/README.md, docs/dux-shell.md, modules/nebula-battlenet.md.
- 2026-12-01: wowup: dock icon. The AppImage's desktop entry says `StartupWMClass=WowUp-CF`, but its native-Wayland Electron window has the app id `wowupcf`, so dux-shell's dock (`DesktopEntries.heuristicLookup(appId)`) matched no entry. `pkgs/wowup.nix` now rewrites the entry to `StartupWMClass=wowupcf`. The icon then showed blurry: the AppImage's `hicolor/128x128/apps/wowup-cf.png` is a 16x16 image, which the dock scaled up, so the package renders 64, 128 and 256 from the 512 with ImageMagick. Docs: packages/wowup.md.
- 2026-12-02: lazygit: a classic commit graph in herdr terminals. herdr's terminals run on libghostty-vt and answer XTVERSION with `ghostty 1.3.2-dev` (checked from a fresh `hc run` terminal), so lazygit 0.66's `gui.commitGraphStyle: auto` drew the graph with kitty's branch drawing symbols (U+F5D0–U+F60D), which herdr's renderer shows as boxes; real Ghostty draws them. New stow package `home/lazygit` holds `~/.config/lazygit/herdr.yml` (`commitGraphStyle: classic`), and `integrations.zsh` puts it in `LG_CONFIG_FILE` (after lazygit's own `config.yml` when that exists, since every listed file must exist) when `HC_TERMINAL_ID` is set; `TERM_PROGRAM=ghostty` is set in both and can't tell them apart. snacks.nvim keeps `LG_CONFIG_FILE` and appends its theme. Checked in herdr terminals: without the overlay the graph is U+F5F7/U+F5FB/U+F604…, with it `○ ◎ ─╮ │`. Docs: flakes/herdr/README.md (Apps that detect Ghostty); memory note n-a50c0f2af0.
- 2026-12-03: herdr: app 0.1.19 pinned (`update.ts`; core 0.1.23 unchanged; no packaging changes). Checked from k: `nrb` changes only `herdr-app-unwrapped` (+355 KiB); the bundle keeps its `Herdr.app` layout, Info.plist says 0.1.19 and `codesign --verify --deep --strict` passes (team 2W9652Q7QR); the Linux tarballs match the manifest hashes; all 29 mods in `~/.config/herdr-app/mods` (ours plus upstream's defaults) pass `herdr-app check` under 0.1.19, with the same stranded-timer warnings as 0.1.18. `defaults/keys.json` is unchanged, so keys.json needs nothing. App: upstream's default layout is redesigned (tab, header and program on one surface, the status row gone, new `sheet-*` mods); our `personal.json` layout is our own, so it doesn't change. Also new: space marks as dots or letters, Settings › Look sets pane gaps and the sidebar button, `terminal_rtl`, agent tabs follow the running program, and kitty images honour placement offsets. The mod API only grows: `terminal.select` takes `to`, plus `terminal.send_key` (none of our mods calls either).
- 2026-12-03: herdr: the `personal` layout takes app 0.1.19's layout options (Settings › Look: pane gaps, sidebar button, space marks, helpers). Upstream implements three of them only in its new `sheet-side` and `sheet-tabs` mods, and a hidden sidebar comes back only through `sheet-tabs`' "Show sidebar" button. So, at Kris's choice, the sidebar's top, spaces, agents and footer blocks became `sheet-side` parts, the tab bar became `sheet-tabs` (the `topbar` row keeps `herdr-updates`), and the work column took upstream's sheet: `sheet-left-margin` (shown while the sidebar is hidden), `sheet` (rounded, `chrome` outside), the right and bottom margins, and bare Files/Changes panels. The root background went from `canvas` to `chrome` to match the sheet's corners. Kept: node ids (so saved sizes still apply), the list grips, ai-usage, the `pane` header mod, terminal padding and the floating mods. `options` is upstream's, except pane gaps default to 8, the spacing the layout already had (and with the borderless kanagawa theme, "off" leaves panes with no visible divider). Checked on k by switching the window to `personal`: no layout errors; letters, 1 px gaps and a hidden sidebar with its margin and restore button all work; then everything was put back and the window returned to `main`. Option choices land in the stowed `settings.json` under `layouts.personal`. A window doesn't see an edit made to a stowed file's repo target until the link changes (`touch -h`; README "Config files and stow"). nebula's `personal` needs app 0.1.19 for the sheet mods.
- 2026-12-03: jellyfin-desktop: nixpkgs moved to 2.1.0-pre1-unstable-2026-11-07 (3fa72e5d), which already contains the white-video fix jellyfin/jellyfin-desktop#1267 (e520e122, 41 commits behind it). Its patch module, modules/hosts/nebula/jellyfin-desktop.nix, is deleted with its doc, and pkgs.jellyfin-desktop is back in nebula's configuration.nix. nvtop: nixpkgs replaced nvtopPackages.nvidia with a single nvtop for every GPU family; nebula uses pkgs.nvtop.
- 2026-12-10: hermes-agent: `v0.23.4` → `v1.0.0` (the Olympus release). Upstream's `nix/` diff was small and its `flake.lock` unchanged: `extraPythonPackages` now join the sealed uv2nix venv as `nixpkgs-extra-<pname>` members (no `PYTHONPATH` suffix on the wrappers; the install stamp gains `pythonPath`), the `dingtalk` dependency group and the `optional-mcps` catalog are gone, Linux adds `matrix-e2ee`. Three of our four source patches needed rebasing: the TUI breadcrumbs (context only), the external CUA socket (the startup path now holds `sandbox_inv`), and subagent Cognee recall (the delegation runtime moved from `tools/delegate_tool.py` to `agent/subagents/spawn.py`; the `initialize_all` hunk had to be placed after `_agent_context` is set, where `patch` fuzz put it before). Checked on mini: the package builds and reports `Hermes Agent v1.0.0`, the TUI breadcrumb tests pass in the build, `darwinConfigurations.mini.system` builds, `nix/test-subagent-cognee-recall.py` passes against the system's venv, and `hermes plugins list` shows cognee 1.4.3 as an entrypoint plugin. mini was switched the same day (`nrs`, gen 113): the gateway and dashboard agents restarted on 1.0.0. Their first start logged `post-update step migrate_config failed: migration did not advance config version to 57 (still 54)`, because launchd restarts the agents before the activation script (order 2000) writes the new stamped `config.yaml`, and Hermes cannot write a managed config; the file was restored and then replaced by the stamped one, and steps 55 to 57 (Labs platforms, the MoA Codex advisor, `delegation.max_iterations`) touch nothing mini sets. On that first start 1.0 also fetched and enabled its four default plugins in the home (`google`, `hermes-mobile-app-connector`, `qqbot`, `weixin`; `logs/default-plugins.log`, `plugins.enabled` and `_default_plugins_installed` in `config.yaml`): code from outside the Nix closure. Kris kept `google` and had `qqbot` and `weixin` disabled: `hermes plugins disable` on mini (it works in managed mode and the running gateway unloads them), and `settings.plugins.disabled` on both hosts, so nebula never fetches the two (a default listed as disabled is recorded without installing). nebula evaluates; it is not built or switched yet. Our `cua-driver` stays at 0.47.24 (upstream's lock was already at 0.52.0 under v0.23.4). Upstream moved Feishu/Lark, Weixin, QQ Bot, DingTalk, WeCom, Yuanbao, ByteRover and RetainDB out of core to plugins; neither host uses them. Docs: packages/hermes-agent.md, flakes/hermes-agent/README.md.
- 2026-12-12: herdr: program registration is stowed. `home/herdr-app` now holds `~/.config/herdr-app/programs.json` and `my-icons/freehand.{png,svg}`, so FreeHand (not in the app's built-in program table) shows with its name and icon on every host; the entry matches `freehand-tui`, `freehand-launch` and `freehand-launch-nebula`, and has `run: ["freehand"]` for the start menu. With the Nix package (`pkgs/freehand.nix`) the process is Python running a script named `freehand`; the app showed it as a generic program until `"interpreters": ["python3.14"]` was added, then drew the icon in a pane's tab and header. The files were made on nebula by another session and moved in unchanged. An `icon` path resolves against the app's folder, not the home folder, and a wrong one draws a blank icon with no error; `icons/` is the app's own, hence `my-icons/`. Checked on nebula: the three links exist and `herdr-app status` reports no errors. Not checked: the Mac, which gets the links at its next `nrs`. Docs: flakes/herdr/README.md (Config files and stow).
- 2026-12-14: openrouter-api: new darwin module, on for k and SOC-Kris-Williams. The OpenRouter key (1Password "OpenRouter (P4 Cloud)", Private) is encrypted in `modules/hosts/openrouter.yaml` to those two hosts, decrypted to `/run/secrets/openrouter-api-key` (k, 0400), and the stowed `.zshrc` exports it as `OPENROUTER_API_KEY` when that file is readable, so on other hosts the export does nothing. The ciphertext was written from `op read` through a pipe, never as plaintext. Docs: modules/openrouter-api.md.
- 2026-12-14: freehand: on for k and SOC-Kris-Williams (`programs.freehand.enable` in each host's default.nix), as on nebula. Both run herdr-core, so they get the build with the Herdr status patch. Checked on k (gen 340): `freehand --version` reports 0.1.5 from the system profile and the installed `freehand/ui.py` carries the OSC 7501 reporting. work evaluates to the same package; it is not switched yet. Docs: packages/freehand.md.
- 2026-12-16: Updated the `okf` FlakeHub input from 0.5.0 to 0.6.1. The patch fixes 82 false repository-link errors in 0.6.0 for paths through dot-prefixed directories such as `.config` and `.github`. On Linux, `okf validate --strict` passed all 353 files without warnings. The bundle remains on OKF v0.2.
- 2026-12-16: discord-phoenix: 2.0.101321 → 2.0.101652. The old build showed "This build expires in 7 days". The `nixpkgs-discord-phoenix` pin moved to the PR's new head, a7fd80ac (NixOS/nixpkgs#600743 is still open); its stable x86_64-linux source matches Discord's latest manifest. The package builds on nebula and the desktop entry still points at our icon. Not switched yet.
- 2026-12-16: herdr-app: `settings.json` (both per-OS packages) goes through a git clean filter, `normalize-herdr-settings` (`.gitattributes`; defined in the stowed `home/git/.config/git/config`): `jq -S` with numbers rounded to three places. The app writes `1.0`, f32 zoom values and its own key order; the jq settings merge writes `1` and appends keys; each rewrite showed as a change on nebula with no value changed. Both stored files were renormalized. Checked on nebula: the app's format and a reordered integer format hash to the same blob. A real value change (zoom) still shows. Docs: flakes/herdr/README.md.
- 2026-12-30: homebrew: the `zerotier-one` cask is gone from the shared list, at Kris's request ("do not keep it on ANY computer"). It was installed on k, mini and SOC-Kris-Williams; nebula never had it. Only k had joined a network (`1c33c1ced0b9fe7c`), and no connection, SSH host or config used its address. The cask's uninstall stops the daemon and removes the package's files, but leaves the `/usr/local/bin/zerotier-{cli,idtool}` links and `/Library/Application Support/ZeroTier` (identity, tokens, networks), which need a separate root delete on each Mac. Doc: modules/homebrew.md.
