{
  description = "caddy — one Caddy per Mac in front of its LAN web apps, each on its own hostname on 443, signed by a shared local CA";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "aarch64-darwin" ];

      # A module rather than a package: it runs nixpkgs' caddy.
      perSystem =
        { pkgs, lib, ... }:
        {
          checks.caddyfile = import ./check.nix { inherit pkgs lib; };
        };

      flake.darwinModules = rec {
        caddy = ./darwin-module.nix;
        default = caddy;
      };
    };
}
