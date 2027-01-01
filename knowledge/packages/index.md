# packages

Custom packages, nixpkgs overlays, and the self-contained sub-flakes the root
flake consumes via relative-path inputs.

## Concepts

* [Ai Usage](ai-usage.md) - ai-usage — a Bun collector for AI account usage (Claude Ultra plan limits and extra usage, Anthropic API month-to-date cost, ChatGPT Codex limits, OpenRouter spend against its budget): a rate-limit-paced daemon plus a terminal view, drawn in herdr-app by the ai-usage mod.
* [apple-container](apple-container.md) - Apple’s native macOS container CLI, installed from the signed package with its plugin directory intact.
* [battlenet](battlenet.md) - Sub-flake that runs Blizzard's Battle.net in nixpkgs' GE-Proton without Steam or umu: a host-side `battlenet` launcher that keeps one wineserver per prefix and hands Proton to a steam.buildRuntimeEnv sandbox, installs Battle.net into a configurable prefix on first run, plus the programs.battlenet NixOS module, which can also back up WoW's settings to git on a timer; enabled on nebula.
* [btop](btop.md) - Patch overlay on btop, the terminal resource monitor: on Linux, the CPU box colours the core labels of the CPUs sharing the largest L3 (nebula's 3D V-Cache CCD) in the Cached meter's colour; darwin keeps the cached build.
* [Bun](bun.md) - Overlay moving bun, the JavaScript runtime the hosts install and run their own TypeScript tools on, ahead of the locked nixpkgs: 1.4.5 to 1.5.0 since 2026-12-18 (1.4.4 to 1.4.5 before that), with hashes checked against the release assets; a no-op once nixpkgs has that version.
* [caddy](caddy.md) - Caddy — a Go web server with automatic HTTPS — packaged here as a nix-darwin module that runs one Caddy per Mac in front of its LAN web apps, each site on its own hostname on 443, signed by a shared local CA.
* [Cbissue](cbissue.md) - cbissue — open Codeberg (Forgejo) issues from the CLI.
* [Cbissues](cbissues.md) - cbissues — browse/filter a Codeberg (Forgejo) repo's issues (fzf TUI + --plain).
* [ccglass](ccglass.md) - ccglass — local logging reverse-proxy + web dashboard for coding agents, built as a standalone binary.
* [Cognee](cognee.md) - Cognee is a graph-backed agent memory service packaged here as a locked Apple Silicon Python runtime and a Next.js dashboard.
* [coord](coord.md) - Six coordinator command-line tools, selected explicitly from a pinned private flake on Apple silicon and x86-64 Linux.
* [Direnv](direnv.md) - Nixpkgs overlay 'direnv'.
* [dotbar](dotbar.md) - Braille-dot progress bar CLI for statuslines and terminals, consumed straight from the tlehman/dotbar flake.
* [Dots Adopt](dots-adopt.md) - Custom Nix package 'dots-adopt'.
* [Dux Shell](dux-shell.md) - Patch Dux Shell so the dock shows a different icon for each edition of a Wine game (World of Warcraft's _retail_ and _forever_ share one exe name).
* [fastfetch](fastfetch.md) - fastfetch — nixpkgs' fastfetch wrapped with a build-time logo and a kitten shim that makes the kitty-icat logo draw in Herdr panes, plus one module for NixOS and nix-darwin; the root's fastfetch twins re-export the module and install its finalPackage.
* [Flatpak User](flatpak-user.md) - A drop-in `flatpak` that defaults the CLI to the per-user installation.
* [FreeHand](freehand.md) - Microsoft’s agent harness, packaged for macOS and NixOS with a terminal connection picker, OpenRouter fixes and optional Herdr status reporting.
* [ftlc](ftlc.md) - FTLC, a C23/C++23 compiler with its own C and C++ libraries, as upstream's release binary in nixpkgs' cc-wrapper, with ftlcStdenv, runCommandFtlc and writeFtlc*Bin beside it so C and C++ can be built with it the way gccStdenv builds them.
* [Gfxstream](gfxstream.md) - TEMPORARY macOS-only overlay fixing one wrong pointer type in gfxstream, which clang 23 rejects, so that Podman Desktop builds on the Macs.
* [Gh Config](gh-config.md) - Snapshot/restore gh's config.yml between ~/.config/gh (app-owned) and config/gh/ — gh's atomic-rename saves break stow symlinks, so it left the stow tree for the snapshot pattern.
* [gh-op](gh-op.md) - Linux-only gh wrapper sourcing GH_TOKEN from 1Password at runtime — via a vault-scoped service-account token when deployed, desktop-app auth otherwise — so ~/.config/gh/hosts.yml holds no plain-text token on nebula's unencrypted disk.
* [Gitlint](gitlint.md) - TEMPORARY overlay giving gitlint the pname nixpkgs' new Python metadata check expects, until the pin contains the upstream fix.
* [Hadolint](hadolint.md) - TEMPORARY overlay rebuilding hadolint with jailbroken language-docker and spdx after nixpkgs moved haskellPackages to GHC 9.12, whose boot libraries break both packages' upper bounds.
* [Helium Config](helium-config.md) - Custom Nix package 'helium-config'.
* [Herdr Nav](herdr-nav.md) _(deprecated)_ - herdr-nav — a keybinding shim that gives herdr the vim-aware pane switching tmux gets from is_vim + if-shell — forwarding ctrl+h/j/k/l to a pane running vim instead of moving pane focus.
* [herdr](herdr.md) - Umbrella sub-flake for everything herdr (the TUI fork and herdr-nav were dropped on 2026-12-05): upstream's prebuilt Herdr desktop app and herdr-core (`hc`) repackaged, a herdr-update-check package for Linux and macOS, the herdr-md markdown viewer mod with its mdh CLI, and the NixOS + nix-darwin modules (programs.herdr-cli/-core/-app/-md, services.herdr-update-check); consumed as inputs.herdr.
* [hermes-agent](hermes-agent.md) - Sub-flake that builds Nous Research's Hermes Agent (the hermes CLI and its messaging/cron gateway) from a trimmed, path-rewritten copy of upstream's nix/ against the v1.1.2 source for Linux and aarch64-darwin, plus single-owner services.hermes-agent modules for NixOS (wrapped CLI, 2750 state, Herdr integration option) and nix-darwin (launchd agent inside a Seatbelt sandbox); enabled on nebula and mini.
* [Iv](iv.md) - Terminal image viewer built for both platforms with Go 1.27 and the bundled Blitz renderer.
* [Kitten](kitten.md) - Standalone kitty helper used for fastfetch graphics on macOS and NixOS.
* [mcp-client](mcp-client.md) - A Rust client for local MCP servers over stdio, available as an explicit package from dotfiles without adding it to host closures.
* [nixploit](nixploit.md) - Sub-flake wrapping the manic-systems/nixploit vulnerability scanner for NixOS: re-exports its package and module and adds services.nixploit.report (an HTML viewer rendered after every scan, which explains why each vulnerable package is installed and what to do about it, plus the users who can read it) and services.nixploit.rescanOnSwitch; enabled on nebula.
* [Noctalia Config](noctalia-config.md) - Custom Nix package 'noctalia-config'.
* [Nrs](nrs.md) - The rebuild helper for NixOS and nix-darwin, one bash script: nom for the build tree, dix for the diff, the platform's own activation, and a state report on every exit. It replaced nh on 2026-10-24 (it was nrs2 until then).
* [okf](okf.md) - okf — CLI for maintaining OKF knowledge bundles (scaffold/index/validate/viz), consumed from its own repo via FlakeHub (kriswill/okflight).
* [Pam Reattach](pam-reattach.md) - On darwin, build pam_reattach for arm64 AND x86_64, and link it against no libpam.
* [pam-tid-gate](pam-tid-gate.md) - pam-tid-gate — Touch ID for sudo only while someone can reach this Mac's own readers.
* [Pass Xdg](pass-xdg.md) - pass-xdg — a drop-in `pass` (standard unix password manager) that defaults its store to an XDG-compliant location instead of the upstream default `~/.password-store`.
* [pi](pi.md) - Sub-flake that builds pi, Earendil's terminal coding agent (earendil-works/pi), from a copy of upstream's own nix/package.nix against the source at a pinned release tag (v1.12.0), with a patches hook for local changes, and installs it as a bun-compiled executable with no Node; follows the root nixpkgs and reaches hosts as pkgs.pi, installed on nebula, k and mini.
* [pin-watch](pin-watch.md) - Read-only checker for upstream releases, tags, commits and checksums against local pins, with a native report viewer on macOS.
* [Podman](podman.md) - Podman — the daemonless, Docker-compatible container engine; on macOS packaged from the official prebuilt darwin_arm64 remote client (nixpkgs' podman refuses to evaluate on darwin) with vfkit + gvproxy bundled in, primarily serving minikube's podman driver for work Kubernetes.
* [Python Fixes](python-fixes.md) - pkgs.pythonFixes: fixed releases of Python modules nixpkgs still ships with known vulnerabilities, as a package set to build on (`packages`) and as spot grafts (`replacements`).
* [replace-dependencies](replace-dependencies.md) - Sub-flake with a patched copy of nixpkgs' replaceDirectDependencies (the rewriter behind replaceDependencies and system.replaceDependencies) that rewrites compiler-garbled store paths, rewrites directories without unsorting their NAR, and declares package identity for vulnerability scanners; exposed as an overlay and NixOS module, with regression checks, and used by nebula's brotli graft.
* [Slack Leave Devopsinc](slack-leave-devopsinc.md) - Bash CLI (+ Spotlight app) that leaves every Slack `devopsinc-N` incident channel (N >= 1000) the PagerDuty routine auto-adds Kris to, via the Slack Web API with a Keychain-held user token.
* [System Update Report](system-update-report.md) - HTML "what changed" page after a rebuild: nvd diff of the booted (NixOS) or previous (darwin) generation vs current, plus the latest flake.lock commit parsed into a flake-input from/to table.
* [Tomato](tomato.md) - CLI to get/set TOML values preserving comments and formatting.
* [Wowup](wowup.md) - CurseForge edition of the World of Warcraft addon manager, wrapped for nebula’s Proton game directory.
