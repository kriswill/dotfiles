---
type: Sub-flake
title: caddy
description: 'Caddy — a Go web server with automatic HTTPS — packaged here as a nix-darwin module that runs one Caddy per Mac in front of its LAN web apps, each site on its own hostname on 443, signed by a shared local CA.'
resource: flakes/caddy/
tags: [sub-flake, darwin-module, https]
generated: { by: claude-code/opus-5.5, at: 2026-11-29T19:00:00-08:00 }
sources:
  - id: caddy-pki
    resource: https://caddyserver.com/docs/caddyfile/options#pki-options
    title: Caddyfile global options — pki (local CA root from files)
  - id: caddy-route
    resource: https://caddyserver.com/docs/caddyfile/directives/route
    title: Caddyfile route directive (literal directive order)
  - id: caddy-remote-ip
    resource: https://caddyserver.com/docs/caddyfile/matchers#remote-ip
    title: Caddyfile remote_ip matcher
---

A module rather than a package: it runs nixpkgs' `caddy` as `_caddy` (uid
455) and exposes `services.caddy`, where apps declare sites instead of
running proxies of their own. The [repo module](../modules/caddy.md) adds
this repo's CA and allowlist. Consumed as a relative-path input
([sub-flake extraction pattern](../patterns/subflake-extraction.md)); the
[decision](../decisions/lan-https-caddy.md) says why it exists.

What the module does that isn't visible from its options:

- **One root, from files.** `ca.rootCertificate` and `ca.rootKeyFile` become
  `pki { ca local { root { cert key } } }`; Caddy creates its own
  intermediate from that key and signs each site with `tls internal`.[^caddy-pki]
  Tested 2026-11-29 with a throwaway root: Caddy wrote only an intermediate,
  and the chain verified against the supplied root. The launcher compares
  the key's public half with the certificate's before `exec caddy`, so a
  wrong key never signs; sites assert both options, since without them
  Caddy mints a root nobody trusts.
- **Literal order.** Each site's directives sit in one `route`,[^caddy-route]
  so the `remote_ip` allowlist[^caddy-remote-ip] aborts first. In a bare site
  block Caddy sorts `abort` after `handle` and `route`, and [Cognee](../modules/cognee.md)'s
  routes would run before it.
- **Wildcard bind.** macOS lets an unprivileged process bind ports below
  1024 only on the wildcard address: as a user, `192.168.0.79:443` failed
  and `0.0.0.0:443` and `[::]:443` worked (2026-11-29). So Caddy listens on
  every interface and relies on the allowlist.
- **Build-time validation.** `caddyfile.nix` renders the Caddyfile; the
  build runs `caddy fmt` and `caddy adapt` on it, and the flake's check does
  the same for a sample.
- **Firewall.** Activation registers the current `caddy` binary with the
  application firewall, as [agent-remote](../modules/agent-remote.md) does
  for its sshd. Like agent-remote, it warns only when no allowed rule shares
  the binary's signing identifier (`caddy`), because the firewall matches
  rules by identifier, not path.

## Source

- Flake: [`flakes/caddy/`](../../flakes/caddy/)
- README: [`flakes/caddy/README.md`](../../flakes/caddy/README.md)

[^caddy-pki]: Caddyfile global options — pki
[^caddy-route]: Caddyfile route directive
[^caddy-remote-ip]: Caddyfile remote_ip matcher
