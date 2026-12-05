---
title: The UDM Pro Max runs only the UniFi Network app; Access and Protect MCPs can't connect
id: n-0adc4a0dfb
kind: reference
date: 2026-08-01
source: checks against 192.168.0.1, 2026-08-01
---

The gateway at 192.168.0.1 runs the Network application only (Access API port 12445 closed; /api/apps lists UniFi Identity). The unifi-access and unifi-protect plugin servers are disabled with `disabledMcpServers` in the project entry of `~/.claude-me/.claude.json`, while the plugins stay enabled for their skills. Credentials live in `op://Private/unifi`; the working server is a local-scope `unifi-network` run as `op run --no-masking -- uvx unifi-network-mcp==0.25.0`, so nothing secret is on disk. Re-check that pin after plugin updates.
