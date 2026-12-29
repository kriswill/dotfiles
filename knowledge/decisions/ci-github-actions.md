---
type: Decision
title: 'CI Evaluates Every Host and Builds None — No Signing Key, No Age Key, Ever'
description: 'Since 2026-12-28 GitHub Actions only evaluates: one Linux job per host (k, mini, SOC-Kris-Williams, nebula) with import-from-derivation forbidden, on changes that can affect a host. Builds happen on k. Until then CI built k and nebula and pushed them to the private FlakeHub cache. The security property stays: every flake input a host needs is a public fetch, sops secrets are decrypted only at activation, and CI holds no signing key and no age key.'
tags: [ci, security, codesigning, cache]
generated: { by: okflight/0.4.0, at: 2026-07-10T21:30:00Z }
sources:
  - id: flakehub-cache-ci-only-push-jwt-auth-determinate
    resource: https://docs.determinate.systems/flakehub/cache/
    title: 'FlakeHub Cache: CI-only push, JWT auth, `determinate-nixd login` to pull'
  - id: determinatesystems-flakehub-cache-action
    resource: https://github.com/DeterminateSystems/flakehub-cache-action
    title: DeterminateSystems/flakehub-cache-action
  - id: github-workflows-are-not-triggered-by-github-tok
    resource: https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow#triggering-a-workflow-from-a-workflow
    title: 'GitHub: workflows are not triggered by GITHUB_TOKEN events'
  - id: determinatesystems-update-flake-lock
    resource: https://github.com/DeterminateSystems/update-flake-lock
    title: DeterminateSystems/update-flake-lock
  - id: webfactory-ssh-agent
    resource: https://github.com/webfactory/ssh-agent
    title: webfactory/ssh-agent
  - id: github-hosted-runners-standard-runners-are-free
    resource: https://docs.github.com/en/actions/reference/runners/github-hosted-runners
    title: 'GitHub-hosted runners: standard runners are free for public repositories'
---

**Status:** active. **Where:** `.github/workflows/ci.yml`,
`.github/workflows/update-flake-lock.yml`; signing context: the
nas-mount codesigning record (PR #32; re-link once it merges).

## Since 2026-12-28: evaluate, don't build

Kris: GitHub "has issues with properly issuing macs to build with", and what
builds on k "works fine on mini", so "just use CI to do the evaluations, but
not build the machines".

- **What runs:** `ci.yml` evaluates `checks.<system>."configurations:<class>:<host>"`
  for all four hosts, one Linux job each. The Macs evaluate on Linux because
  nothing has to be built for it, which `allow-import-from-derivation false`
  enforces. mini and SOC-Kris-Williams were in no CI job before.
- **What it catches:** a removed or renamed package or option, a failed
  assertion, a bad merge, a missing input. **What it can't:** anything that
  fails while building. The breaks in gitlint, gfxstream, devenv's zig,
  httpcore2 and OpenSnitch that the lock update of 2026-12-28 brought (PR 65)
  were all build failures. Build a lock bump on k before merging it:

  ```sh
  nix build --no-link --keep-going .#darwinConfigurations.{k,mini,SOC-Kris-Williams}.system
  ```

  nebula has to build its own (`nrb` there).
- **What it costs:** nothing fills the FlakeHub cache from this repo any
  more, so the Macs compile what cache.nixos.org lacks. nebula could not
  fetch from it since 2026-12-18. The reusable `nix-build-cache.yml` still
  builds and pushes for the other repositories.
- **Gone from ci.yml:** the two build jobs, the disk reclaim step, the
  Hyprland substituter, the FlakeHub push with its `id-token` permission, and
  the tree-equality gate, which saved an hour of rebuilding and would now
  save minutes. The paths filter stays.

The sections below describe CI as it was until then. The security property,
the paths filter and the weekly lock PR still hold.

## Context

Automating nas-mount's Developer ID signing (the nas-mount codesigning
record, PR #32, 2026-07-10 update) raised
the follow-on wish: auto-build the flake's deployed systems in CI so flake
input bumps arrive as reviewed, build-tested PRs. The original sketch had CI
holding the age private key as a GitHub secret "so it can sign during
builds" — investigated and rejected: sops-nix decrypts at *activation* on
the host, never at build, so a system build needs no secrets at all. That
observation removed the entire hard part.

## Decision

- **`ci.yml`** (pull_request + push to main, both gated — see the double
  gating bullet): `darwin-k` builds
  `.#darwinConfigurations.k.system` on `macos-latest` (arm64 — free and
  unlimited on public repos; the ~10× private-repo minute multiplier does
  not apply); `nixos-nebula` builds
  `.#nixosConfigurations.nebula.config.system.build.toplevel` on
  `ubuntu-latest` behind a `jlumbroso/free-disk-space` reclaim step
  (nebula's closure: gaming profile, nvidia, source-built Hyprland).
  Deliberately not `nix flake check` — that would build all three darwin
  hosts; the gate is the two machines actually deployed.
- **CI holds zero build credentials (since 2026-07-11):** okf went public,
  so its input became `github:kriswill/okflight` and the read-only deploy
  key (`OKFLIGHT_DEPLOY_KEY` + `webfactory/ssh-agent` + known_hosts steps)
  was dropped from all three workflows (ci, update-flake-lock, pages —
  retire the secret and the okflight deploy key once this merges). **No
  signing key and no age key in CI ever**: a compromised workflow,
  malicious PR, or exfiltrated secret store cannot leak what was never
  there. Fork PRs now build fine; lacking `id-token`, they only lose the
  cache push. `FLAKE_UPDATE_PAT` (bump PRs) is the sole remaining secret.
- **Double gating (2026-07-11)** — the builds are long (darwin ~40 min
  uncached; nebula longer), so ci.yml only runs them when they can matter:
  - *Paths filter* on both triggers: `flake.nix`, `flake.lock`,
    `modules/**`, `pkgs/**`, `overlays/**`, `lib/**`, `flakes/**`, and
    ci.yml itself. Everything else (docs/, knowledge/, home/, config/,
    scripts/, README) is invisible to the build — verified: home/ is stowed
    from the live checkout at activation, config/ snapshots are restored at
    runtime by the `*-config` CLIs, and no nix code embeds those trees at
    eval time. A new build-relevant top-level dir must be added to BOTH
    trigger lists.
  - *Tree-equality gate* on main pushes: a cheap `gate` job (both build
    jobs `needs` it) compares `HEAD^{tree}` to `HEAD^2^{tree}`. Drv hashes
    depend only on tree contents, so a merge commit whose tree equals the
    merged PR head's tree (main didn't move since branch-off — the normal
    case, including the weekly bump PRs) was already built and pushed to
    the cache by that PR's run; the gate skips the builds. Direct pushes,
    divergent merges, and squashes (no `HEAD^2`) still build, and
    `workflow_dispatch` always builds. Verified against history: merges
    `bec82eb`/`3411cbf` would skip, plain commits build.
- **Account-wide caching via a reusable workflow**
  (`.github/workflows/nix-build-cache.yml`, `workflow_call`): any
  kriswill/* repo gets Determinate Nix + FlakeHub cache CI with a one-job
  caller granting `id-token: write` — the cache is account-scoped, so no
  per-repo registration or secret exists. flake-explorer and okflight
  wired 2026-07-11 (okflight builds on both ubuntu and arm64 macOS because
  this flake consumes okf on x86_64-linux and aarch64-darwin).
- **`update-flake-lock.yml`** (weekly cron + dispatch):
  `DeterminateSystems/update-flake-lock@v28` opens the bump PR with a
  fine-grained PAT (`FLAKE_UPDATE_PAT`, this repo only, Contents R/W +
  Pull requests R/W) because events created with the default `GITHUB_TOKEN`
  never trigger other workflows — the PAT is what makes ci.yml run on the
  bump PR. Chosen over Dependabot's native nix support (April 2026)
  because Dependabot cannot bump the private git+ssh okf input or the
  FlakeHub `determinate` input.
- **FlakeHub Cache push (2026-07-11):** both jobs run
  `DeterminateSystems/flakehub-cache-action`, pushing every closure they
  build to the private FlakeHub cache (paid Determinate account) and
  pulling prior CI builds back. It replaced the darwin job's
  `magic-nix-cache-action` (~10 GiB GHA-cache backend). Auth is the job's
  OIDC JWT (`permissions: id-token: write`) — FlakeHub forbids ad-hoc push
  by design, so this workflow is the cache's only writer and there is no
  cache secret to leak; the no-new-credentials property above holds. Hosts
  consume with a one-time `determinate-nixd login` per machine (Determinate
  Nix auto-configures substituter, netrc, and trusted keys; pull verified
  on `k` 2026-07-11 via `nix store info --store https://cache.flakehub.com`).
  Since 2026-12-18 only the Macs consume it: nebula runs nixpkgs' Nix
  without determinate-nixd ([nebula Runs nixpkgs' Nix](nebula-nixpkgs-nix.md)),
  so its CI job is a build check whose pushed closure nebula can't fetch.
- **Accepted cost (revised 2026-07-12):** originally hyprland AND noctalia
  followed this flake's nixpkgs, so their upstream caches could never hit and
  every bump PR rebuilt them from source on the nebula job. The hyprland half
  was reversed by the [hyprland unfollow decision](hyprland-unfollow-cachix.md):
  the input un-followed, packages consumed from `inputs.hyprland.packages`,
  and hyprland.cachix.org wired into the nebula job via
  `determinate-nix-action`'s `extra-conf` (runners ignore flake nixConfig as
  untrusted) — the stack now substitutes whenever our nixpkgs is
  drv-equivalent to upstream's lock, with a once-per-miss source build served
  onward by FlakeHub. Noctalia still follows: it has no upstream cache, and
  following keeps its deps on cache.nixos.org.

## Consequences

- Flake bumps arrive as PRs whose CI proves both deployed systems still
  build — the pre-`nrs` gate runs before anything lands on a machine.
- The signing story stays host-local: CI builds ship the store bundle with
  only the build-time ad-hoc signature; the Developer ID signature is
  applied at activation on `k` alone.
- Watch: nebula job wall-clock and disk high-water on the first runs (tune
  or drop the disk-reclaim step); the PAT's expiry (~1 year) needs a
  calendar note; `timeout-minutes` may need raising on uncached
  hyprland-bump PRs.
- Watch (gating): the paths filter is an allow-list — a change that routes
  new repo paths into the build (a module reading `../../config/...`, a
  package embedding `scripts/...`) silently escapes CI until the dir is
  added to both trigger lists. The gate assumes merge commits; switching
  the repo to squash-merging would make every main push rebuild (correct,
  just redundant — the squash tree equals the PR head tree but leaves no
  `HEAD^2` to prove it).
- The `follows` rebuild cost moves off the machines: after a merged bump
  PR, nebula's `nrs` pulls source-built Hyprland/noctalia prebuilt from
  the FlakeHub cache instead of compiling locally; same for the custom
  packages on the darwin hosts (`k` — and `mini`/`SOC-Kris-Williams` for
  the store paths their closures share with `k`'s).
- First-run data (2026-07-10): `darwin-k` green in 41m8s fully uncached,
  and it DID fetch the private okf input (ssh-agent is required, not
  precautionary). `nixos-nebula` failed twice on **Codeberg 503/504
  fetching snowglobe-factory** — reproduced from a residential IP, i.e. a real
  Codeberg outage, and only the nebula eval forces that input (darwin
  never touches Codeberg). Mitigation was a retried `nix flake archive`
  step (~10 min backoff). **Resolved 2026-07-11:** the escalation happened
  — snowglobe-factory moved to the `github:kriswill/snowglobe-factory` fork
  (`16207cf`), every input is now GitHub or FlakeHub, and the retry step
  was removed.

## Citations

- Decision context: the nas-mount codesigning record and the
  `docs/darwin-codesigning.md` manual — both land with PR #32; re-link
  here once it merges.
