---
type: Sub-flake
title: apple-container
description: Apple’s native macOS container CLI, installed from the signed package with its plugin directory intact.
resource: flakes/apple-container/
tags: [sub-flake, package]
generated: { by: openai/codex, at: 2026-12-17T09:23:53-08:00 }
sources:
  - id: upstream
    resource: https://github.com/apple/container/releases/tag/1.8.0
    title: Apple Container 1.8.0 release
---

The [package](../../flakes/apple-container/package.nix) keeps the signed
executables from the upstream installer.[^upstream] The CLI locates plugins
relative to the path used to invoke it. The wrapper runs it from the store,
not the profile symlink, so the runtime can find `libexec/container/plugins`.

The [Darwin module](../modules/apple-container.md) handles an apiserver
still pointing at the previous store path after an upgrade. See the
[sub-flake README](../../flakes/apple-container/README.md#runtime) for startup.

[^upstream]: Apple Container 1.8.0 release
