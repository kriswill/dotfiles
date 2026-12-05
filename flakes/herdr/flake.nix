{
  description = "herdr — everything herdr in one flake: Herdr's desktop app (Linux and macOS) and herdr-core (hc), helper tools, the herdr-md markdown viewer mod, an update check, and NixOS + nix-darwin modules";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      # Everything builds everywhere: the core and the app from upstream's
      # release builds (Herdr.app on the macs).
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      perSystem =
        { pkgs, config, ... }:
        {
          packages = {
            herdr-core = pkgs.callPackage ./pkgs/herdr-core.nix { };
            herdr-update-check = pkgs.callPackage ./pkgs/herdr-update-check.nix { };
            herdr-open = pkgs.callPackage ./pkgs/herdr-open.nix { };
            herdr-askpass = pkgs.callPackage ./pkgs/herdr-askpass.nix { };
            herdr-md = pkgs.callPackage ./pkgs/herdr-md.nix { };
            default = config.packages.herdr-app;
            herdr-app-unwrapped = pkgs.callPackage ./pkgs/herdr-app.nix { };
            # Standalone: telemetry off, and this core on PATH (after any other
            # hc) so `nix run` finds one. The modules wrap their own. On macOS
            # the wrapper only reaches a shell launch (`nix run`, the CLI); a
            # Finder launch of the bundle reads settings.json instead.
            herdr-app = pkgs.callPackage ./pkgs/herdr-app-wrap.nix {
              package = config.packages.herdr-app-unwrapped;
              core = config.packages.herdr-core;
            };
          };
        };

      flake = {
        nixosModules = rec {
          herdr = import ./modules/nixos.nix;
          default = herdr;
        };
        darwinModules = rec {
          herdr = import ./modules/darwin.nix;
          default = herdr;
        };
      };
    };
}
