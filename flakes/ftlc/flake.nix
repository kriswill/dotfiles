{
  description = "ftlc — the FTLC C23/C++23 compiler with a nixpkgs cc-wrapper, a stdenv and trivial builders, the way nixpkgs packages gcc";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      # The systems upstream releases a compiler for.
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      # pkgs.ftlc, pkgs.ftlcStdenv, … beside pkgs.gcc and pkgs.gccStdenv.
      flake.overlays.default = final: _prev: {
        inherit (import ./default.nix { pkgs = final; })
          ftlc-unwrapped
          ftlc
          ftlcStdenv
          runCommandFtlc
          writeFtlcCBin
          writeFtlcCxxBin
          ;
      };

      perSystem =
        { pkgs, config, ... }:
        let
          ftlcPackages = import ./default.nix { inherit pkgs; };
        in
        {
          # Functions aren't packages, so the whole set is here, like nixpkgs'.
          legacyPackages = ftlcPackages;

          packages = {
            inherit (ftlcPackages) ftlc ftlc-unwrapped;
            default = config.packages.ftlc;
          };

          checks = import ./tests { inherit pkgs ftlcPackages; };
        };
    };
}
