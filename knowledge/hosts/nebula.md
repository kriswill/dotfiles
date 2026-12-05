---
type: Host
title: nebula
description: 'nebula — AMD CPU, NVIDIA GPU, UEFI desktop.'
resource: modules/hosts/nebula/default.nix
tags: [host]
generated: { by: claude-code/fable-5.2, at: 2026-11-14T13:40:00-08:00 }
---

nebula — AMD CPU, NVIDIA GPU, UEFI desktop. Registers into the `configurations.nixos` registry (realised by `modules/nixos.nix` through snowglobe-factory's `mkNixosHost`). This file carries the host metadata and the shared baseline of its `module`; the host-specific pieces live as their own first-class dendritic files under `nebula/`, each a flake-parts module that merges into `configurations.nixos.nebula.module` (the realizer's `deferredModule` option), so there is no import-tree exclusion and no hand-maintained imports list. Non-`.nix` files (secrets.yaml, *.pub) sit in `nebula/` too — import-tree only picks up `.nix`, so they are ignored by the scan and referenced by path.

Imports every [nixos module](../modules/index.md) (`builtins.attrValues
config.flake.modules.nixos` — the nixos class is almost all-universal; the
enable-gated features are
[codebase-memory-mcp](../modules/codebase-memory-mcp.md),
[git-signing-agent](../modules/git-signing-agent.md),
[hermes-agent](../modules/hermes-agent.md) and
[nixploit](../modules/nixploit.md). Codebase-memory is disabled by
[nebula-codebase-memory-mcp](../modules/nebula-codebase-memory-mcp.md);
[nebula-git-signing-agent](../modules/nebula-git-signing-agent.md),
[nebula-hermes-agent](../modules/nebula-hermes-agent.md) and
[nebula-nixploit](../modules/nebula-nixploit.md) enable the other three. The
other entries below are host-specific *files* merged in per the
[host-mounted modules pattern](../patterns/host-mounted-modules.md), not
opt-in feature flags). Beyond the imports, the registry entry does two
non-obvious things: it re-applies the full `flake.overlays` set
(`nixpkgs.overlays`, so e.g. wowup resolves through our overlays; hyprland no
longer does — it comes straight from `inputs.hyprland.packages`, see the
[hyprland unfollow decision](../decisions/hyprland-unfollow-cachix.md)) and
explicitly points `sops.defaultSopsFile` at `./nebula/secrets.yaml`, because
`mkNixosHost` only sets it when given a `configDir` we don't pass. Further
host files under `nebula/users/k/` configure the user and the desktop shell:
[users-k](../modules/users-k.md),
[users-k-helium](../modules/users-k-helium.md),
[users-k-dux-shell](../modules/users-k-dux-shell.md) (the shell since 2026-11-03),
[users-k-desktop-shell](../modules/users-k-desktop-shell.md) (shell-agnostic plumbing), and
[users-k-noctalia](../modules/users-k-noctalia.md) (disabled).

Machine-verified manuals for this host live in `docs/`:
[docs/suspend.md](../../docs/suspend.md) — S3/`deep` suspend, whose single
load-bearing fix is the MSI BIOS setting `Wake Up Event By = OS` (a
non-declarative host fact invisible to the flake and lost on a CMOS reset);
[docs/bootloader-issues-jun-06.md](../../docs/bootloader-issues-jun-06.md) —
the June-2026 unbootable-generations incident and the deliberate return to
GRUB for the Windows dual-boot (os-prober, replaced by a static chainload
entry on 2026-10-24); and
[docs/hdr-hyprland-june-2026.md](../../docs/hdr-hyprland-june-2026.md) — the
verified HDR state on the OLED under Hyprland/NVIDIA, superseding the
historical niri-era
[docs/hdr-niri-june-2026.md](../../docs/hdr-niri-june-2026.md).

## Firmware quirks (MSI MAG X870E Tomahawk WiFi)

Non-declarative BIOS facts, invisible to the flake:

- **`Wake Up Event By = OS`** — required for S3 suspend to hold (see
  [docs/suspend.md](../../docs/suspend.md)); lost on CMOS reset **and on any
  BIOS flash**, so re-set it after either.
- **Warm-reboot DRAM-training hang** (observed 2026-07-03 on BIOS `2.A02`):
  `reboot` stalls at debug code 44 with the yellow DRAM EZ-Debug LED. The
  journal proved userspace shutdown completed cleanly in ~1s through
  systemd-shutdown's final sync — the hang is the firmware re-training DDR5
  (64GB) after the warm reset, a known AM5/AGESA quirk. A cold power cycle
  clears it. Note `reboot` is a warm reset: fans/LEDs staying on is normal;
  the stuck code is the anomaly. If it recurs, update the BIOS past `2.A02`
  (newest at the time: `2.AC3`, 2026-06-26, AGESA 1.3.0.1b Patch A — the
  intervening releases carry EXPO and memory-compatibility fixes) and/or
  enable **Memory Context Restore** in the DRAM settings to skip retraining
  on reboot. systemd also arms the SP5100 hardware watchdog (10-min timeout)
  at shutdown, so a genuinely kernel-hung reboot self-resets within 10
  minutes.

## Host-selective features

- [Cognee client trust](../modules/cognee.md) adds [mini](mini.md)'s CA to
  the system PEM bundle and configures Helium trust for `mini.home.lan`.
- [nebula-battlenet](../modules/nebula-battlenet.md) (enable-gate for the GE-Proton Battle.net launcher, and the twice-daily git backup of WoW's settings)
- [ntsync](../modules/ntsync.md) (host-specific file)
- [nebula-codebase-memory-mcp](../modules/nebula-codebase-memory-mcp.md) (code-graph daemon disabled)
- [nebula-agent-remote](../modules/nebula-agent-remote.md) (enable-gate for [agent-remote](../modules/agent-remote.md): a second, key-only sshd on port 2122, the port [Herdr](../modules/herdr.md) uses for every managed machine)
- [nebula-git-signing-agent](../modules/nebula-git-signing-agent.md) (enable-gate for prompt-free commit signing with the key mini uses, loaded from the shared sops file)
- [nebula-herdr](../modules/nebula-herdr.md) (enable-gate for the Herdr desktop app + hc, linger, the herdr-md viewer mod and the daily herdr-update-check; config via stow)
- [nebula-hermes-agent](../modules/nebula-hermes-agent.md) (enable-gate for the Hermes Agent gateway, run as k, + shared CLI state)
- [pi](../modules/nebula-pi.md) (the pi coding agent, wrapped with Vertex AI defaults for Gemini 4 Neon)
- [nebula-nixploit](../modules/nebula-nixploit.md) (enable-gate for the daily vulnerability scan)
- [astro-mixamp](../modules/astro-mixamp.md) (host-specific file)
- [configuration](../modules/configuration.md) (host-specific file)
- [console-quiet](../modules/console-quiet.md) (host-specific file)
- [disko](../modules/disko.md) (host-specific file)
- [flatpak-repo-user](../modules/flatpak-repo-user.md) (host-specific file)
- [hardware-configuration](../modules/hardware-configuration.md) (host-specific file)
- [hyprland](../modules/hyprland.md) (host-specific file)
- [ly](../modules/ly.md) (host-specific file)
- [nebula-ssh-client](../modules/nebula-ssh-client.md) (sops-managed user key for unattended Herdr connections)
- [sudo-1password](../modules/sudo-1password.md) (host-specific file)
- [windows-mount](../modules/windows-mount.md) (host-specific file)

## Source

- Host module: [`modules/hosts/nebula/default.nix`](../../modules/hosts/nebula/default.nix)
