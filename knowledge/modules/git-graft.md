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
  looks its git up in `system.replaceDependencies.replacements`.
- **Retirement:** when CGI is 5.00 or later, Mozilla-CA 20261020 or later
  and IO-Socket-SSL past 2.099, the list goes empty and a warning says to
  delete the file. Its twin is [ffmpeg-graft](ffmpeg-graft.md); both use the
  patched [replace-dependencies](../packages/replace-dependencies.md)
  rewriter.

## Source

- Module: [`modules/hosts/nebula/git-graft.nix`](../../modules/hosts/nebula/git-graft.nix)
