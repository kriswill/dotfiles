---
type: NixOS Module
title: Perl-Free git Graft (nebula)
description: 'Swaps a git built with perlSupport = false into nebula''s built system in place of nixpkgs'' git with system.replaceDependencies, which takes the Perl modules CGI, IO-Socket-SSL and Mozilla-CA (six open critical CVEs) out of every closure that holds git; switches itself off with a warning once nixpkgs ships all three fixed.'
resource: modules/hosts/nebula/git-graft.nix
tags: [nixos-module, host-specific, cve, git, replace-dependencies]
generated: { by: claude-code/fable-5.2, at: 2026-12-17T21:35:00-08:00 }
---

A temporary security graft on [nebula](../hosts/nebula.md), merged into the
host per the [host-mounted modules pattern](../patterns/host-mounted-modules.md).
Why a graft, and what was rejected:
[the ffmpeg and git grafts decision](../decisions/ffmpeg-git-grafts.md).

- **What goes:** gitweb, `git send-email`, `git instaweb`, the cvs and arch
  importers, git-credential-netrc and git-jump. The scripts of some remain
  in `libexec/git-core` but have no Perl to run with. `git add -p` is
  unaffected (checked with the swapped build).
- **Why a swap works:** the Perl-free build keeps the name `git-2.56.1`, so
  the rewrite reaches every dependent (cbissues, dots-adopt, pass,
  nix-prefetch-git, nixpkgs-review, nix-update, the battlenet backup, the
  Hermes gateway unit) without an overlay on `git`, which would rebuild
  every package that uses git at build time.
- **Who else reads the list:** [Hermes Agent (nebula)](nebula-hermes-agent.md)
  and `programs.git` (`modules/nixos/git.nix`) look their git up in
  `system.replaceDependencies.replacements`, through `lib/grafted.nix`.
- **The profile gets the replacement directly.** The system profile is
  assembled before the rewrite and links every file of the git it was
  given. Built on the full git, it kept links to files the replacement
  lacks: `git-jump`, `git-credential-netrc` and three Perl library entries
  dangled in `/run/current-system/sw` until 2026-12-17. Given the
  replacement, it has none.
- **nebula only.** On a Mac the same change as an overlay rebuilds 33
  derivations (nix, gh, buf, nil, nix-index among them), and the findings
  are in features nobody uses there. The Macs keep nixpkgs' git.
- **Retirement:** when CGI is 5.00 or later, Mozilla-CA 20261020 or later
  and IO-Socket-SSL past 2.099, the list goes empty and a warning says to
  delete the file. IO-Socket-SSL had no fixed release when this was
  written, so 2.099 is the end of the affected range, not a known fix: the
  warning asks for that check first, and another one appears as soon as
  nixpkgs moves the module off 2.083. It uses the patched
  [replace-dependencies](../packages/replace-dependencies.md) rewriter, as
  its twin for FFmpeg did until that retired on 2026-12-28.

## Source

- Module: [`modules/hosts/nebula/git-graft.nix`](../../modules/hosts/nebula/git-graft.nix)
