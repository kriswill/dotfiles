{
  description = "pi — Earendil's pi coding agent (earendil-works/pi), built from upstream's own nix/package.nix at a pinned release tag";

  inputs = {
    # The source tree nix/package.nix builds. Pinned to a release tag; bumping
    # it means re-locking this input and porting any change upstream made to
    # its nix/package.nix since the last tag (see README.md). The package's
    # version and model-catalog pin are read from this tree.
    pi-src = {
      # pin-watch: pi tags earendil-works/pi v*
      url = "github:earendil-works/pi/v1.11.0";
      flake = false;
    };

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      # Upstream also builds x86_64-darwin (on a 26.05 nixpkgs); no host here
      # needs it.
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];

      perSystem =
        { pkgs, config, ... }:
        {
          packages = {
            # Upstream's own packaging: the npm bundle run by Node 22. Kept
            # buildable as the fallback, and as the workspace build that
            # `pi` compiles from.
            pi-node = pkgs.callPackage ./nix/package.nix {
              source = inputs.pi-src;
              # Local changes to pi's TypeScript go here as patch files
              # (`git format-patch --no-signature v<tag>..HEAD` from a pi
              # checkout); they apply to the workspace build, see README.md.
              patches = [ ./footer-colors.patch ];
            };
            # What hosts install: the standalone executable upstream ships
            # in its releases, compiled with bun (nix/binary.nix).
            pi = pkgs.callPackage ./nix/binary.nix { inherit (config.packages) pi-node; };
            default = config.packages.pi;
          };
        };
    };
}
