---
type: Host
title: k
description: 'k - my personal macbook pro M1 max, 64GB RAM.'
resource: modules/hosts/k/default.nix
tags: [host]
generated: { by: openai/codex, at: 2026-12-15T23:49:00+00:00 }
---

k - my personal macbook pro M1 max, 64GB RAM.

Imports every [darwin-class module](../modules/index.md); host-selective features
are opted into below per the
[host-mounted modules pattern](../patterns/host-mounted-modules.md).

## Host-selective features

- [agent-remote](../modules/agent-remote.md): a second, key-only sshd on
  port 2122, independent of Remote Login.
- [caddy](../modules/caddy.md): the LAN HTTPS front for this Mac's Nix
  cache, signed with the shared LAN CA.
- [nix-cache](../modules/nix-cache.md): serves this store at `https://cache.k.home.lan`
  (priority 20, signing key in `nix-cache.yaml`) and pulls from
  [mini](mini.md) first ([decision](../decisions/lan-nix-cache.md)).
- [apple-container](../modules/apple-container.md)
- [ai-usage](../modules/ai-usage.md)
- [claude-account-selector](../modules/claude-account-selector.md)
- [Cognee client trust](../modules/cognee.md) adds [mini](mini.md)'s CA to
  the system PEM bundle and the macOS System Keychain.
- [Cognee Project Memory Key](../modules/cognee-cognee.md): renders the key
  of `cognee@mini.home.lan` for the sessions that maintain the Cognee forks.
- The Cognee Codex pilot uses an agent credential in `~/.cognee/.env` and
  forwards explicit memory writes and recalls to [mini](mini.md). The
  pilot dataset is shared back to the dashboard account for viewing.
- [git-signing-agent](../modules/git-signing-agent.md): commits sign through a
  root-loaded ssh-agent with no 1Password prompt, so AI harnesses can commit
  unattended. The key is the one [mini](mini.md) uses, loaded from the
  shared sops file `modules/hosts/git-signing.yaml` and on only while that
  file is tracked
  ([decision](../decisions/git-signing-key-in-sops.md),
  [setup](../playbooks/git-signing-agent-setup.md)). It signs every commit
  made on k, not only the harnesses'.
- [pin-watch](../modules/pin-watch.md): daily user-level checks of pinned
  packages in the live checkout, including Linux-only ones.
- [pi](../modules/pi.md): the pi coding agent on Gemini 4 Neon through
  Vertex AI, with its settings stowed from `home/pi` and its credentials a
  service-account key from sops
  ([decision](../decisions/pi-vertex-service-account.md)).
- [podman-desktop](../modules/podman-desktop.md)

Codebase-memory is now [disabled fleet-wide](../modules/codebase-memory-mcp.md)
in configuration; the recorded generation-289 comparison predates that removal.
K activated this removal in generation 290; post-boot job, executable and
process checks confirm absence. Other hosts require their next normal NRS
activation. The [startup manual](../../docs/shell-startup-performance.md)
records mixed timing results rather than a claimed whole-boot speedup.

## Apps

The 2026-11-13 boot comparison sets only ai-usage's launchd `ProcessType`
to `Standard` on k. Generation 289's xpcproxy-to-launchd-spawn interval was
0.492 seconds versus generation 288's 62.303 seconds. The unchanged
Background codebase-memory job also improved, from 66.660 to 40.656 seconds,
so this single paired boot supports Standard without isolating all effects
of scheduling and launch validation. Scheduled provider refreshes succeeded
after cached poll deadlines expired. Desktop restoration and 1Password
policy remain unchanged. The [startup manual](../../docs/shell-startup-performance.md)
records the comparison and independently observed remote commands.

Installs P4V, P4Admin and P4Merge 2026.3 into `/Applications/Nix Apps`
through `environment.systemPackages`, built with `dontStrip` so Perforce's
signature survives ([decision](../decisions/p4v-nix-apps-dont-strip.md)).

## Secrets

Consumes [sops](../modules/sops.md) secrets: `sops-smoke-test` (end-to-end
decryption proof), plus the shared private ssh hosts file via the gated
[ssh-private-hosts module](../modules/ssh-private-hosts.md)
([decision](../decisions/ssh-private-hosts.md)). A separate
[machine SSH identity](../modules/ssh-client.md) authenticates Herdr to
managed hosts; GitHub and other destinations retain personal authentication.
The commit-signing key is a third secret, `git-signing-key` from the shared
`modules/hosts/git-signing.yaml` (recipients: k and
[nebula](nebula.md)). Unlike the SSH identity it stays root-only: only the
[signing agent](../modules/git-signing-agent.md)'s loader reads it.

## Source

- Host module: [`modules/hosts/k/default.nix`](../../modules/hosts/k/default.nix)
