# Declares `configurations.nixos.<name>` and realises each into a
# `nixosConfigurations.<name>` flake output (plus a toplevel build check),
# building through snowglobe-factory's `mkNixosHost` so all the
# `snowglobe-factory.profiles.*` / `snowglobe-factory.desktop.*` machinery and the
# hardware wiring are still applied. Adapted from main's `modules/darwin.nix`.
{
  lib,
  config,
  inputs,
  ...
}:
let
  slib = inputs.snowglobe-factory.lib;
in
{
  options.configurations.nixos = lib.mkOption {
    type = lib.types.lazyAttrsOf (
      lib.types.submodule {
        options = {
          hostname = lib.mkOption { type = lib.types.str; };
          system = lib.mkOption {
            type = lib.types.str;
            default = "x86_64-linux";
          };
          cpu-vendor = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
          };
          gpu-vendors = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
          };
          firmware = lib.mkOption {
            type = lib.types.str;
            default = "UEFI";
          };
          isVM = lib.mkOption {
            type = lib.types.bool;
            default = false;
          };
          stateVersion = lib.mkOption { type = lib.types.str; };
          module = lib.mkOption { type = lib.types.deferredModule; };
        };
      }
    );
    default = { };
    description = "NixOS configurations, keyed by hostname.";
  };

  config.flake.nixosConfigurations = lib.mapAttrs (
    _name: cfg:
    slib.mkNixosHost {
      inherit (cfg)
        hostname
        system
        cpu-vendor
        gpu-vendors
        firmware
        isVM
        stateVersion
        ;
      # mkNixosHost does not inject these; our host modules expect `inputs`.
      specialArgs = { inherit inputs; };
      modules = [ cfg.module ];
    }
  ) config.configurations.nixos;

  # The check is the system before its grafts (system.replaceDependencies):
  # the same configuration with the rewrite made a no-op, so it is the very
  # input of the rewrite that nrs and CI build. A grafted system evaluates
  # by building, so only its own platform can evaluate it; this one
  # evaluates on a Mac too. The graft list is left alone, because modules
  # read it (Hermes picks its git and ffmpeg from it).
  config.flake.checks = lib.mkMerge (
    lib.mapAttrsToList (name: cfg: {
      ${cfg.config.nixpkgs.hostPlatform.system}."configurations:nixos:${name}" =
        (cfg.extendModules {
          modules = [
            {
              nixpkgs.overlays = [
                (_final: _prev: {
                  replaceDependencies = lib.makeOverridable (_: { drv, ... }: drv) { };
                })
              ];
            }
          ];
        }).config.system.build.toplevel;
    }) config.flake.nixosConfigurations
  );
}
