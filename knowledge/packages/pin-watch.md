---
type: Nix Package
title: pin-watch
description: 'Read-only checker for upstream releases, tags, commits and checksums against local pins, with a native report viewer on macOS.'
resource: pkgs/pin-watch/package.nix
tags: [package, overlay, updates]
generated: { by: openai/codex, at: 2026-12-16T00:26:00+00:00 }
sources:
  - id: releases
    resource: https://docs.github.com/en/rest/releases/releases#get-the-latest-release
    title: GitHub REST API — Get the latest release
  - id: refs
    resource: https://git-scm.com/docs/git-ls-remote
    title: git-ls-remote
  - id: semver
    resource: https://bun.com/docs/runtime/semver
    title: Bun Semver
---

## Check pins

```sh
nix run .#pin-watch -- --list    # one line per pin: local → upstream, linked project
pin-watch --list --json          # offline inventory, including rules and source lines
nix run .#pin-watch              # fresh check, show changes and errors
pin-watch iv herdr-md            # after installation: check just these pins
pin-watch --cached               # last scheduled report, no network
pin-watch --window               # macOS: open the cached report without sending an alert
pin-watch --json                 # full hashes, comparison URLs, unchanged pins too
```

`--list` shows all pins, including unchanged ones. Cmd-click the repository
or hostname in an OSC 8 terminal to open the upstream release, tag, commit,
comparison or checksum file. In a terminal, updates are yellow → green, a
failed lookup is red, and what is up to date is dimmed; `NO_COLOR` turns that
off. Piped output is plain text. Matching successful
checks from the last 24 hours come from the scheduled report. Missing,
changed, failed or older pins are checked live without writing the cache.
`unavailable` means the live lookup failed; run `pin-watch NAME` for details.

The [darwin agent](../modules/pin-watch.md) installs the CLI through its
[overlay](../../overlays/pin-watch.nix); the [package](../../pkgs/pin-watch/package.nix)
also runs on Linux. Default checkout: `$DOTFILES` or `~/src/dotfiles`;
pass `--repo .` for a different worktree. A run checks at most four sources
at once. An upstream failure marks **that check** as an error, not current;
the process exits 1 for errors, 0 for a successful check even with updates.
Only `--notify` writes the report.

A failed Git lookup shows Git's `fatal:` line, or `git ls-remote timed out
after 90 s`. The limit is that long because GitHub sometimes holds the first
request for the [Hermes](hermes-agent.md) repository (`GET …/info/refs`) for
about 35 seconds before it answers; measured 2026-12-25, and not seen on two
other repositories. Tag lookups pass `--tags`, which doesn't prevent that
wait but shrinks the listing after it: 349 refs for Hermes instead of about
173,000, because Git applies a ref pattern only after the server has sent
its refs.

## Inspect a report on macOS

Open **Pin Watch** from Spotlight, run `pin-watch --window`, or preview with
`nix run .#pin-watch -- --window`. The [SwiftUI window](../../pkgs/pin-watch/PinWatch.swift)
shows changes and failed checks by default. **All pins** includes unchanged
ones. Newly detected updates sort first and have a blue dot.
Filter by name, repository or source path. The arrow at right opens the
release, tag, commit comparison or checksum list. Right-click a row to copy
its Nix file and line, or an unabridged value. These actions don't rerun a
check or change any pins.

## Add a rule

Place one `# pin-watch:` line immediately before the corresponding literal
in a Git-tracked `.nix` file. Use a unique lowercase name. No separate
registration or rebuild is needed. Examples from separate derivations:

```nix
# pin-watch: kitten release kovidgoyal/kitty v*
version = "0.48.2";

# pin-watch: cua-driver tags trycua/cua cua-driver-rs-v*
version = "0.47.24";

# pin-watch: hermes-agent tags NousResearch/hermes-agent v* 1.x
url = "github:NousResearch/hermes-agent/v1.0.0";

# pin-watch: herdr-md ref ryanthedev/herdr-md heads/main
rev = "0feca76171782c4499f76b31b600e56282af275d";
```

- `release OWNER/REPO PREFIX*`: GitHub's designated latest stable release,
  useful for binaries. `*` means no prefix. This is not a check that every
  platform's assets have been published.[^releases]
- `tags OWNER/REPO PREFIX* [N.x]`: highest stable `X.Y.Z` with that exact
  prefix, optionally limited to one series, `1.x` or `1.86.x`. Numeric SemVer comparison
  ignores prereleases and never recommends downgrades.[^semver] The `1.x`
  on [Hermes](hermes-agent.md) excludes its historical `v2026.*` tags;
  revisit the constraint on a major upgrade. A `-unstable-YYYY-MM-DD`
  suffix on the local version is stripped for this comparison.
- `ref OWNER/REPO heads/BRANCH`, `tags/TAG` or `HEAD`: compare the full
  pinned `rev` with the remote commit, peeling annotated tags.[^refs]
  Any difference counts, including a force-push. [ccglass](ccglass.md)
  watches both main and the next tag; remove the main rule with `rev` when
  [switching back to a release](../playbooks/bump-ccglass.md).
- `sha256sums`: before the literal `url` and `hash` lines of the
  [Perforce DMG](../../modules/hosts/k/default.nix). Compare its flat SRI
  with the matching `SHA256SUMS` entry, not the entire download. This is
  specific to `cdist2.perforce.com`, not unpacked `fetchzip` hashes. It sees
  a reissued build of the pinned release, not the next release.
- `perforce FILE`: before a `version` such as `2026.4`. Finds the newest
  release line in Perforce's index whose universal macOS folder has that file.
  The index lists lines before a product is in them (26.5 to 26.8 had no P4V
  on 2026-12-29), so the file decides, not the folder. P4V has this rule and
  `sha256sums`.
- `json URL FIELD`: compares the version at a dotted field of an https JSON
  manifest. A list of numbers reads as a version, which is how
  [discord-phoenix](../../modules/overlays.nix) publishes its own.

Two optional words end a rule:

- `./FILE#FIELD` (or `../`): the pinned value is at that field of a JSON file,
  relative to the Nix file, instead of on the next line. For files that can't
  hold a comment: [Herdr](herdr.md)'s `sources.json`, and the `flake.lock` that
  alone holds [nixploit](nixploit.md)'s rev.
- `quiet`: listed and reported, but never alerts. For Herdr, whose own
  `herdr-update-check` already does.

Validate with `pin-watch --list` then `pin-watch NAME`. A malformed rule
or duplicate name stops discovery. Run `bun test pkgs/pin-watch` for the
[offline checks](../../pkgs/pin-watch/main.test.ts). Before bumping, review
patches, URLs and all target/dependency hashes and build the affected
package. No pins are rewritten ([decision](../decisions/pin-watch.md)).

[^releases]: GitHub's latest release endpoint.
[^refs]: Git reference and peeled-tag output.
[^semver]: Bun's version ordering and range checks.
