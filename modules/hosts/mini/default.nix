# mini - my personal mac mini M1, 16GB RAM
{
  config,
  inputs,
  lib,
  ...
}:
{
  configurations.darwin.mini.module = {
    imports = (builtins.attrValues config.flake.modules.darwin) ++ [
      inputs.cognee.darwinModules.clientTrust
      (
        { pkgs, ... }:
        {
          # mini serves Cognee, but its own clients (the cognee-memory plugin in
          # this checkout) reach it at https://cognee.mini.home.lan like every other
          # host, so mini trusts its Caddy root too.
          services.cognee.clientTrust = {
            enable = true;
            certificateFile = "${pkgs.callPackage ../../../lib/cognee-root-ca.nix { }}";
          };

          # Host-specific user-level packages (always-on baseline lives in
          # modules/darwin/user-packages.nix). No podman stack on mini.
          users.users.k.packages = builtins.attrValues {
            inherit (pkgs)
              git-crypt # transparent git file encryption
              tig # text-mode git diff/commit viewer
              diffnav # git diff pager (config: home-manager/diffnav.nix)
              neovide # neovim GUI
              ;
          };
        }
      )
    ];

    # Keep this headless agent host reachable when displays are idle.
    power.sleep.computer = "never";

    # Hexley the platypus on the Nix snowflake (modules/darwin/fastfetch.nix).
    programs.fastfetch.logo = "hexley-nix.png";

    # Prompt-free commit signing for headless use (Claude under herdr core):
    # the automation signing key, read from 1Password by a service account
    # into a root-loaded ssh-agent (modules/darwin/git-signing-agent). k and
    # nebula sign with the same key, loaded from a shared sops file instead.
    # Setup, rotation and revocation:
    # knowledge/playbooks/git-signing-agent-setup.md.
    services.git-signing-agent = {
      enable = true;
      publicKey = ../git-signing.pub;
      sopsFile = ./secrets.yaml;
      opItem = "mini-automation/mini git signing key";
    };

    # Signing is needed by interactive headless agents. Background scheduling
    # competes poorly with login's GUI work; measure Standard on mini first.
    launchd.daemons.git-signing-agent.serviceConfig.ProcessType = lib.mkForce "Standard";

    # A second, key-only sshd on port 2122, independent of Remote Login
    # (modules/darwin/agent-remote.nix).
    services.agent-remote.enable = true;

    # The AI-usage collector + shared SOPS-backed GCP billing config behind Herdr's sidebar panel.
    services.ai-usage.enable = true;
    services.ai-usage.gcpBilling.enable = true;

    # The dotfiles project's Cognee memory key for Claude Code sessions in
    # this checkout (modules/darwin/dotfiles-cognee.nix).
    programs.dotfiles-cognee.enable = true;
    # The Cognee project's memory key for the sessions that maintain the
    # Cognee forks (modules/darwin/cognee-cognee.nix).
    programs.cognee-cognee.enable = true;
    # The UniFi gateway API key for Claude Code sessions in this checkout
    # (modules/darwin/unifi-api.nix).
    programs.unifi-api.enable = true;
    # The pi coding agent on Gemini 4 Neon through Vertex AI, with its
    # settings stowed from home/pi (modules/darwin/pi.nix).
    programs.pi.enable = true;
    # FreeHand, Microsoft's agent harness, built with the patch that reports its
    # turns to the Herdr app (modules/darwin/freehand.nix, ./flakes/freehand).
    programs.freehand.enable = true;

    # The LAN Nix cache (modules/darwin/nix-cache.nix): serve this store to
    # the other Macs, pull from k's, and pre-build every Mac's system from
    # origin/main so they find it here first.
    services.nix-cache = {
      enable = true;
      server = "mini";
      prebuild.enable = true;
    };

    nixpkgs.hostPlatform = "aarch64-darwin";
    nixpkgs.overlays = builtins.attrValues config.flake.overlays;
  };
}
