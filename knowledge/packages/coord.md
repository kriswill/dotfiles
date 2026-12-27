---
type: Nix Package
title: coord
description: 'Six coordinator command-line tools, selected explicitly from a pinned private flake on Apple silicon and x86-64 Linux.'
resource: modules/packages.nix
tags: [package, nix, coord]
generated: { by: freehand/0.2.0, at: 2026-12-26T22:50:09-08:00 }
sources:
  - id: get-flake
    resource: https://nix.dev/manual/nix/stable/language/builtins.html
    title: Nix manual — builtins.getFlake
---

From a trusted checkout with Git HTTPS access to the private repository:

```sh
nix build --no-link --print-out-paths .#coord
```

The [packages module](../modules/packages.md) selects the full revision
required by `builtins.getFlake` in pure mode.[^get-flake] This follows the
[lazy private pin](../decisions/private-mcp-client.md) used by
[mcp-client](mcp-client.md). Public host builds and lock updates do not
need access. Selecting all packages can require it.

## Install and verify

Use the reviewed output on a trusted host only: its closure includes source,
readable locally and potentially served by a [LAN cache](../decisions/lan-nix-cache.md).
The package supplies `coord`, `codemap`, `corerun`, `exactedit`,
`plan-page` and `remote-checks`. Check existing command names and the
output against the qualified build before adding it to a user profile:

```sh
nix profile list
nix profile add "$(nix build --no-link --print-out-paths .#coord)"
```

`coord` needs a host root and host file even for `self-check`. Test the
installed program without using any real coordinator settings:

```sh
(
  set -eu
  d=$(mktemp -d)
  trap 'rm -f "$d/host.conf"; rmdir "$d/root" "$d"' EXIT
  mkdir "$d/root"
  : > "$d/host.conf"
  env -i HOME="$d" PATH=/usr/bin:/bin COORD_ROOT="$d/root" \
    COORD_HOST_FILE="$d/host.conf" "$HOME/.nix-profile/bin/coord" self-check
)
```

Use explicit profile paths for other tools too when older local copies
precede the profile in `PATH`. Keep existing per-project release paths
until a separate rollout.

A profile install neither creates a coordinator home nor switches a running
release. It supplies no worker permissions. A successful self-check compares
the coordinator with its retained source and build inputs; it does not
certify worker support. Test each platform separately.

## Updating

Change only the private revision after reviewing and qualifying the new
output. A system rebuild does not advance a separately installed profile.
Record the current profile generation before changing it. To undo just this
addition, remove its entry by the name from `nix profile list`; restore the
previous pin in dotfiles if reverting the distribution decision as well.

[^get-flake]: [Nix manual — builtins.getFlake](https://nix.dev/manual/nix/stable/language/builtins.html)
