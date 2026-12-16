{
  description = "freehand — Microsoft's FreeHand agent harness, with an optional Herdr status patch and a module for NixOS and nix-darwin";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];

      perSystem =
        { pkgs, config, ... }:
        {
          packages = {
            # Upstream with the OpenRouter fixes and provider picker.
            freehand = pkgs.callPackage ./package.nix { };
            # With ./herdr-status.patch; its check runs in the build.
            freehand-herdr = config.packages.freehand.override { herdrStatus = true; };
            default = config.packages.freehand;
          };
          checks = { inherit (config.packages) freehand freehand-herdr; };
        };

      # The same file for both OSes (./module.nix says why).
      flake.nixosModules = rec {
        freehand = ./module.nix;
        default = freehand;
      };
      flake.darwinModules = rec {
        freehand = ./module.nix;
        default = freehand;
      };
    };
}
