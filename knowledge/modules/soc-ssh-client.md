---
type: Darwin Module
title: Work Machine SSH Client
description: 'OpenSSH client identity for SOC-Kris-Williams (work), decrypted by sops-nix so hc on work reaches the managed machines, k''s agent-remote sshd included, without the 1Password agent; other destinations keep personal authentication.'
resource: modules/hosts/SOC-Kris-Williams/ssh-client.nix
tags: [darwin-module, host-specific, ssh, secrets]
generated: { by: claude-code/opus-5.5, at: 2026-12-02T15:30:00-08:00 }
sources:
  - id: sops-nix
    resource: https://github.com/Mic92/sops-nix
    title: sops-nix secret provisioning
  - id: ssh-config
    resource: https://man.openbsd.org/ssh_config
    title: OpenSSH client configuration
---

[SOC-Kris-Williams](../hosts/SOC-Kris-Williams.md) has its own Ed25519
client key (`soc-machine-2026-12-02`), encrypted only to its age recipient
(`*soc` in `.sops.yaml`). [sops-nix](sops.md) installs it as user `k`, mode
`0400`, at `~/.ssh/id_ed25519_soc`; plaintext stays out of the repository and
Nix store.[^sops-nix] The key was generated on work itself and encrypted
there, so the private half never left it.

Activation links `~/.ssh/config.d/00-machine-key`, built from
[`lib/ssh-machines.nix`](../../lib/ssh-machines.nix) like
[k's](ssh-client.md) and [nebula's](nebula-ssh-client.md): the managed host
names and their aliases get the machine key, `IdentityAgent none`,
`IdentitiesOnly yes` and `ForwardAgent no`, and every other destination keeps
the 1Password agent.[^ssh-config] The public half joins the shared list, so
k, mini and nebula authorize it at their next rebuild, and
[agent-remote](agent-remote.md)'s sshd on port 2122 accepts it with the rest of
port 22's authorized keys.

## Why

Before this, work had no machine identity. Its `hc` link to k (`k@k.local`,
port 22) went through the 1Password agent, which nobody can approve on an
unattended Mac, so it sat at `needs_login` from about 2026-11-23 and key-only
ssh to k was refused. Port 2122 on k was reachable from work under `k`,
`k.local` and `k.home.lan`; only the key was missing. Rationale for machine
keys in general: [headless machine SSH](../decisions/headless-machine-ssh.md).

## Deploying

1. `nrs` on work installs the key and the client config.
2. `nrs` on k (and mini, nebula) authorizes the public key.
3. On work, point `hc` at k's agent-remote port:
   `hc machine rm k && hc machine add k@k:2122 --name k`.

Check with `ssh -G k | grep -E 'identityfile|identityagent'` (expect
`id_ed25519_soc` and `none`) and
`ssh -o BatchMode=yes -o ControlPath=none -p 2122 k true`.

[^sops-nix]: sops-nix secret provisioning
[^ssh-config]: OpenSSH client configuration
