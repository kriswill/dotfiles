# Log

## 2026-12-26

- **Creation**: [Architecture reviews](../../home/agents/.agents/skills/improve-codebase-architecture/SKILL.md)
  adapt Matt Pocock’s review method to [html-doc](../../home/agents/.agents/skills/html-doc/SKILL.md)
  with offline before/after diagrams. [Preview publishing](../../home/agents/.agents/skills/preview-publish/SKILL.md)
  is a separate, explicit MCP workflow. Both follow the [shared Stow tree](../patterns/stow-tree.md).

## 2026-12-15

- **Update**: [Add a custom package](add-package.md) includes the upstream monitoring step.

## 2026-11-29

- **Creation**: [Triage a Boot or Switch on nebula](post-boot-triage.md) runs the new
  `boot-triage` skill: a read-only post-boot sweep with a catalogue of known-benign
  journal noise, and a switch review that reads the journal by cursor, because
  boots with an RTC localtime shift break `journalctl --since/--until`.

## 2026-11-14

- **Update**: [git-signing-agent-setup](git-signing-agent-setup.md) covers
  all three hosts. A new section puts the key in sops for k and nebula
  with a block that changes nothing unless every step succeeds (run
  against a stand-in `op`: success, a dismissed prompt, a different key, a
  missing rule). Adds nebula's verify commands, rotation and revocation
  across hosts, and the public key's new path.

## 2026-11-13

- **Update**: [Codebase-memory refresh](refresh-codebase-memory.md) now requires explicit optional installation/client setup because fleet installation and the repository MCP entry are disabled. Existing indexes remain intact.

## 2026-11-06

- **Update**: [git-signing-agent-setup](git-signing-agent-setup.md): step 3
  is safe to re-run. It stops if `.sops.yaml` has no mini rule yet (run on
  k before the module commit was pulled, `sops` failed with `no matching
  creation rules found` and the old `> secrets.yaml` redirect left the file
  empty). It adds the allowed_signers line only once, and replaces
  `secrets.yaml` only after `sops` succeeds. The enable commit names its
  paths instead of `git commit -am`.

## 2026-11-05

- **Creation**: [git-signing-agent-setup](git-signing-agent-setup.md): the
  one-time 1Password, GitHub, and repo steps that enable
  [git-signing-agent](../modules/git-signing-agent.md) on mini, plus
  verify, rotate, revoke, and troubleshooting.

## 2026-07-18

- **Creation** — [rotate-op-sa-token](rotate-op-sa-token.md) /
  [gh-op](../packages/gh-op.md) /
  [op-service-account-token](../decisions/op-service-account-token.md): the
  ~90-day rotation procedure for the `nebula-gh` 1Password service-account
  token (web-UI rotate → re-bank with the copy button → in-memory `sops set`
  → rebuild → SA-path verification), extracted from the gh-op doc so the
  concept docs link to it instead of carrying the steps inline. Current
  token expires 2026-10-18.
