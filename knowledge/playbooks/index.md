# playbooks

Operational how-tos for recurring tasks — rebuilds, adopting dotfiles,
adding modules and packages, and keeping tooling up to date.

## Concepts

* [Add a Feature Module](add-module.md) - Create a new darwin or NixOS feature module — universal (ungated) or host-selective (behind a programs./services. enable); registration is automatic.
* [Add a Custom Package](add-package.md) - Add a package under pkgs/ (or as a sub-flake), expose it via perSystem.packages and an overlay, and handle unfree licensing.
* [Adopt a Dotfile Into the Stow Tree](adopt-dotfile.md) - Capture an existing $HOME config into home/, or pull live edits of a tracked file back into the repo.
* [Bump ccglass](bump-ccglass.md) - Update the ccglass sub-flake for a new upstream release via the patch-ccglass skill.
* [Set Up, Rotate, and Revoke Prompt-Free Git Signing](git-signing-agent-setup.md) - How the automation signing key was created for mini (1Password vault and service account), how it is put in sops for the hosts that load it from there (k, nebula), and how to verify, rotate, and revoke it.
* [Triage a Boot or Switch on nebula](post-boot-triage.md) - Check nebula after a reboot or an nrs switch with the boot-triage skill: journald, kernel, coredumps, clock, boot timing, Hyprland, with known-benign noise filtered.
* [Rebuild and Rollback](rebuild-and-rollback.md) - Apply, test-build, inspect, and roll back system generations on both OSes.
* [Refresh the Codebase-memory Index](refresh-codebase-memory.md) - Bootstrap or refresh the code-graph index the codebase-memory MCP server keeps for this repo.
* [Rotate the nebula-gh Service-Account Token](rotate-op-sa-token.md) - ~90-day rotation of the 1Password service-account token behind the gh wrapper's prompt-free op read — web-UI rotate, re-bank, sops re-set, rebuild, verify.
