---
type: Nix Package
title: mcp-client
description: 'A Rust client for local MCP servers over stdio, available as an explicit package from dotfiles without adding it to host closures.'
resource: modules/packages.nix
tags: [package, mcp, nix]
generated: { by: freehand/0.2.0, at: 2026-12-26T19:34:24-08:00 }
sources:
  - id: get-flake
    resource: https://nix.dev/manual/nix/stable/language/builtins.html
    title: Nix manual — builtins.getFlake
---

From a trusted dotfiles checkout with Git HTTPS access to the private
repository, use the existing credential helper, not a token in the URL:

```sh
nix build --no-link --print-out-paths .#mcp-client
nix run .#mcp-client -- --version
```

This selects a CLI, not a service. It does not register a server, install
anything on a host or grant access to one. Fetching a private flake puts
source in the Nix store. Use trusted machines only: local users can read
it, and [LAN caches](../decisions/lan-nix-cache.md) can serve store paths.

## Pin and rollback

The [packages module](../modules/packages.md) passes a full Git revision to
`builtins.getFlake`, which requires a locked reference in pure mode.[^get-flake]
The client's own lock selects its toolchain. To upgrade, change only the
revision to an approved product commit, test the commands above on Linux
and macOS, and check the package against the standalone output. Restore the
prior revision to roll back. Updating the dotfiles lock does not advance it.

See [why the private pin is lazy](../decisions/private-mcp-client.md) for
which commands require access.

[^get-flake]: [Nix manual — builtins.getFlake](https://nix.dev/manual/nix/stable/language/builtins.html)
