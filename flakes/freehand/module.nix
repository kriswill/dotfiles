# One module for NixOS and nix-darwin: both have environment.systemPackages,
# and nothing else here differs by OS. The package is built from the host's
# own pkgs, so no overlay is needed.
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.programs.freehand;
in
{
  options.programs.freehand = {
    enable = lib.mkEnableOption "FreeHand, Microsoft's agent harness, on the system PATH";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ./package.nix { }";
      description = ''
        The FreeHand package. It must accept a `herdrStatus` override, as
        this flake's package does.
      '';
    };

    herdrStatus.enable = lib.mkEnableOption ''
      reporting interactive turns to the Herdr app (OSC 7501: idle, working,
      done), so a FreeHand terminal is listed among its agents. This builds
      FreeHand with F4 instead of F2 for questions (Herdr uses F2 to rename
      tabs). With herdr-askpass installed in the system profile, sudo in the
      interactive agent's Bash tool can ask in a Herdr dialog. Neither
      integration is enabled for a supervised worker. The patched program
      reports only inside a Herdr terminal (`HC_TERMINAL_ID` set, output a
      terminal)'';

    finalPackage = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "The package installed: `package` with the options above applied.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.freehand.finalPackage = cfg.package.override { herdrStatus = cfg.herdrStatus.enable; };
    environment.systemPackages = [ cfg.finalPackage ];
  };
}
