---
type: Reference
title: Task Manuals (docs/)
description: 'Entry point to the docs/ manuals layer — task-focused, machine-verified operational references with dated learnings, complementing knowledge/''s durable rationale and catalog.'
resource: docs
tags: [docs, manuals, reference]
generated: { by: openai/codex, at: 2026-12-16T06:21:31+00:00 }
sources:
  - id: agents-md-manuals-docs
    resource: ../AGENTS.md
    title: 'AGENTS.md — "Manuals (docs/)"'
---

The repo keeps two documentation layers with a deliberate division of labor
(per [AGENTS.md](../AGENTS.md)): **knowledge/** (this bundle) holds durable
rationale — patterns, decision records, playbooks — and the scaffolded
component catalog; **docs/** holds task-focused operational manuals, each
researched and machine-verified, leading with the verified version/state and
carrying a dated "Learned behaviours & workarounds" section. Consult the
relevant manual before working on its topic, and correct stale claims in place
rather than appending contradictions. Larger topics use a `docs/<tool>/`
subdirectory: a `manual.md` hub, topic docs, and an append-only
`learnings.md` (first instance: `docs/svelt/`). This listing is
hand-maintained — adding a manual under `docs/` means adding a bullet here;
versions live in the manuals themselves, which lead with verified state.

## Linux desktop (nebula)

- [`docs/hyprland.md`](../docs/hyprland.md) — Lua-first configuration manual
  for Hyprland: the `hl.*` API, binds/rules/monitors, legacy
  `.conf`→Lua translation map, and a large dated gotcha log (`.conf` shadows
  `.lua`, OLED 240Hz DSC failure, NVIDIA/XWayland scaling).
- [`docs/dux-shell.md`](../docs/dux-shell.md) — Dux Shell (nebula's shell since
  2026-11-03): nixpkgs-module wiring, the colors-only Hyprland fragment, IPC
  binds, first-session handover, what never to let it edit, switching back.
- [`docs/noctalia.md`](../docs/noctalia.md) — Noctalia: install wiring,
  two-layer TOML config + `noctalia-config` snapshot sync, IPC/CLI surface,
  theming templates, and DDC/CI brightness enablement. Disabled since 2026-11-03.
- [`docs/helium.md`](../docs/helium.md) — Helium browser: the
  load-bearing fact that unbranded-Chromium Helium reads stock
  `/etc/chromium/policies` paths, the declarative managed-policy module, and
  the age-encrypted `helium-config` snapshot workflow.
- [`docs/hdr-hyprland-june-2026.md`](../docs/hdr-hyprland-june-2026.md) —
  verified HDR state on nebula's OLED under Hyprland/NVIDIA:
  `cm = "auto"` desktop config, reading `hyprctl monitors`, and the full
  (failed) campaign to get WoW into HDR via Proton-Wayland and nested
  gamescope.
- [`docs/libreoffice.md`](../docs/libreoffice.md) — how two NixOS modules fix
  LibreOffice (`gtk-dark.nix` dark theming; `libreoffice-paths.nix` seeding
  modern + legacy path nodes into `registrymodifications.xcu` for XDG data
  dirs), with source-level root-cause analysis.
- [`docs/fastfetch.md`](../docs/fastfetch.md) — fastfetch under
  ghostty+Hyprland+tmux: why only `logo.type: "kitty-icat"` renders the PNG,
  the `TERM == "screen"` image guard, and a grim/ghostty screenshot test
  harness. Also Herdr panes: why the logo needs a kitten shim there (no
  pixel size in the pty, file media refused), and an `hc` + `herdr-app shot`
  harness.
- [`docs/chromium-nvidia.md`](../docs/chromium-nvidia.md) — why
  Chromium/Electron apps on Wayland decode video on NVDEC despite Chromium's
  NVIDIA VA-API default (`--render-node-override` bypass), the
  nvidia-vaapi-driver 0.0.18 stale-frame race behind Discord and Vesktop's
  `--disable-accelerated-video-decode`, upstream status, and when to drop it.
- [`docs/suspend.md`](../docs/suspend.md) — S3/`deep` suspend reference whose
  single load-bearing fact is the MSI BIOS setting `Wake Up Event By = OS`
  (non-declarative, lost on CMOS reset), plus wake-diagnosis commands.

## Cross-platform tools

- [`docs/nrs-pipeline.md`](../docs/nrs-pipeline.md) (for GitHub) and
  [`docs/nrs-pipeline.html`](../docs/nrs-pipeline.html) (styled, for local
  reading): the manual for [nrs](modules/nrs.md), `nrb` and `nrt`. The HTML
  is the source of the diagrams; `bun docs/nrs-pipeline/export-svgs.ts`
  exports them as light and dark SVGs, which the Markdown shows through
  `<picture>`. It covers:
  - each command and mode, and the stage order on NixOS and darwin;
  - what the rendered output means;
  - the guards around switching (GRUB menu roots, boot-history retention,
    the user-oneshot warning);
  - troubleshooting, and a dated learnings log.

  Its §10 maps the F1–F12 and P1–P17 numbers that code comments cite.
- [`docs/tmux.md`](../docs/tmux.md) — tmux reference covering the
  stow/Nix split (static `tmux.conf` stowed, `plugins.conf` generated per OS)
  and the load-bearing `default-terminal "tmux-256color"` +
  `allow-passthrough all` pair that makes in-pane images work.
- [`docs/neovim-testing.md`](../docs/neovim-testing.md) — recipe for
  verifying Neovim UI changes in a real Neovide GUI session via the
  computer-use MCP, with an osascript/screencapture fallback (caveat: still
  describes retired home-manager machinery — needs correction).
- [`docs/svelt/manual.md`](../docs/svelt/manual.md) —
  [Svelte](languages/svelte.md) + SvelteKit
  hub: runes and template cheat sheets, tooling table,
  this repo's nvim Svelte wiring; topic docs
  [`runes.md`](../docs/svelt/runes.md),
  [`sveltekit.md`](../docs/svelt/sveltekit.md),
  [`migration-svelte4-to-5.md`](../docs/svelt/migration-svelte4-to-5.md) and
  the dated gotcha log [`learnings.md`](../docs/svelt/learnings.md).

## Research & incident reports

- [`docs/project-knowledge.html`](../docs/project-knowledge.html) — design proposal
  for finding project knowledge across Git, OKF, notes, Cognee and external
  tools, with FreeHand context budgets and work/personal boundaries.
- [`docs/bootloader-issues-jun-06.md`](../docs/bootloader-issues-jun-06.md) —
  diagnosis of nebula's June-2026 unbootable-generations incident (an
  activation-script `exit 0` aborting boot-time activation + intermittent
  GRUB initrd reads), ending with the deliberate return to GRUB for the Windows
  dual-boot (os-prober then; a static chainload entry since 2026-10-24).
- [`docs/security-audit-cve-jun-2026.md`](../docs/security-audit-cve-jun-2026.md)
  — June-2026 CVE audit of GnuPG and Linux-PAM on nebula,
  concluding nothing is exploitable and no remediation is needed.
- [`docs/hdr-niri-june-2026.md`](../docs/hdr-niri-june-2026.md) — historical
  (niri-session-only) finding that niri has no
  `wp_color_management_v1` and hence no HDR; superseded by the Hyprland HDR
  doc, and niri has since been removed.
