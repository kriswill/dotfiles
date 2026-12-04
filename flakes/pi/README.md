# pi

Packages [pi](https://pi.dev), Earendil's terminal coding agent
([`earendil-works/pi`](https://github.com/earendil-works/pi), formerly
`badlogic/pi-mono`, npm `@earendil-works/pi-coding-agent`).

Upstream ships its own flake, and its `nix/package.nix` is a better base than
nixpkgs' `pi-coding-agent`. It locks npm dependencies with `importNpmLock`, so
there is no deps hash to bump. It pins the model catalog by content hash
(`nix/model-catalog.json`), and on Linux it puts `wl-clipboard` and `xclip`
on PATH. nixpkgs trails upstream (1.6.1 when this flake started at 1.8.0) and
still carries the npm hashes. The upstream flake itself doesn't fit: it takes
no patches, and it locks its own months-old nixpkgs. So this flake copies
upstream's `nix/package.nix`, builds it against the source at a release tag,
and leaves room for local patches.

## Layout

| File | Purpose |
| --- | --- |
| [`flake.nix`](flake.nix) | flake-parts flake for `aarch64-darwin`, `aarch64-linux` and `x86_64-linux`. The `pi-src` input is upstream's source at a release tag (`flake = false`). Local patches are listed here. |
| [`nix/package.nix`](nix/package.nix) | Upstream's `nix/package.nix`, run through nixfmt. `nixfmt - < <pi-src>/nix/package.nix \| diff - nix/package.nix` shows only our changes, each marked `Ours:`. |

## Changes against upstream

- **`patches`** (new argument, default `[ ]`) applies to the workspace build,
  where pi's TypeScript compiles. Metadata (the version, both npm locks, the
  catalog pin) still reads the unpatched source, so a patch must not touch a
  `package.json` or a lock.
- **The model-catalog pin is read from the source input**
  (`source + "/nix/model-catalog.json"`), not from a copy beside the file, so a
  tag bump brings its own pin.
- **`PI_SKIP_VERSION_CHECK=1`** is a wrapper default, as in nixpkgs. A store
  path can't take `pi update`, so pi needn't ask `pi.dev` for the latest
  version on every start. Model-catalog refreshes still run, so new models
  show up without a rebuild.

## Flake outputs

- `packages.<system>.pi` (and `default`): the `pi` CLI.

The root flake consumes this through a relative-path input with
`inputs.nixpkgs.follows` and `inputs.flake-parts.follows`, re-exports it in
`modules/packages.nix`, and puts it on `pkgs.pi` with an inline overlay in
`modules/overlays.nix`. Moving it to its own repository means changing the
input URL to `github:owner/pi`.

Host configuration lives outside this flake. `lib/pi-vertex.nix` wraps it
with Vertex AI defaults (project, location, and a service-account key that
sops-nix renders from `modules/hosts/pi-vertex.json`); nebula installs that through
`modules/hosts/nebula/pi.nix` and a Mac through `programs.pi.enable`
(`modules/darwin/pi.nix`, on k). The stowed
`home/pi/.pi/agent/settings.json` picks the default provider, model and
thinking level.

## Customizing

Write the change in a pi checkout at the pinned tag, export it with
`git format-patch --no-signature v<tag>..HEAD`, drop the file beside
`flake.nix` and list it in `patches`. Drop each patch once upstream has the
change.

## Bumping

1. Change the tag in `flake.nix`'s `pi-src` URL, run
   `nix flake update pi-src --flake ./flakes/pi`, then `nix flake update pi`
   in the root: the root's `flake.lock` carries its own copy of the `pi-src`
   node.
2. Diff upstream's packaging at the new tag against ours, and port whatever
   isn't an `Ours:` change:

   ```sh
   src=$(nix flake prefetch --json github:earendil-works/pi/v<tag> | jq -r .storePath)
   nixfmt - < "$src/nix/package.nix" | diff - flakes/pi/nix/package.nix
   ```
3. Rebase or drop each patch, then `nix build ./flakes/pi#pi` and
   `./result/bin/pi --version`. The install check already asserts the version
   and loads the native TUI and photon modules.
