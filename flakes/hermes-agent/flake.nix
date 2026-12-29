{
  description = "hermes-agent — Nous Research's Hermes Agent (CLI + gateway) and single-owner NixOS and nix-darwin modules, from a trimmed copy of upstream's nix/";

  inputs = {
    # The source tree the copied nix/ builds. Pinned to a release tag:
    # upstream rates Nix "Tier 2", so main may break at any commit. Bumping
    # the tag means porting upstream's nix/ changes since the last one and
    # re-locking the inputs below to that tag's flake.lock (see README.md).
    # Keep `version` in nix/packages.nix in step with the tag.
    hermes-agent-src = {
      # pin-watch: hermes-agent tags NousResearch/hermes-agent v* 1.x
      url = "github:NousResearch/hermes-agent/v1.1.1";
      flake = false;
    };

    # Locked to the revs in the tag's own flake.lock, so built standalone the
    # package is the derivation upstream tested. The dotfiles root makes
    # nixpkgs follow its own (2026-12-17; see README.md), which works because
    # nix/pm-packages.nix patches patchelf only where NixOS/patchelf#674
    # exists (0.19.x before 0.19.3).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    pyproject-nix = {
      url = "github:pyproject-nix/pyproject.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    uv2nix = {
      url = "github:pyproject-nix/uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pyproject-nix.follows = "pyproject-nix";
    };
    pyproject-build-systems = {
      url = "github:pyproject-nix/build-system-pkgs";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pyproject-nix.follows = "pyproject-nix";
      inputs.uv2nix.follows = "uv2nix";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      # Upstream's own systems. nebula consumes the NixOS module, the macs
      # the nix-darwin one.
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      imports = [
        ./nix/microsoft-gsl.nix
        ./nix/packages.nix
        ./nix/nixosModules.nix
        ./nix/darwinModules.nix
      ];
    };
}
