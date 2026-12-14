# SOC-Kris-Williams - my work Apple M2 Pro, 32GB RAM
# hostname enforced by IT
{ config, inputs, ... }:
{
  configurations.darwin.SOC-Kris-Williams.module = {
    imports = (builtins.attrValues config.flake.modules.darwin) ++ [
      inputs.cognee.darwinModules.clientTrust
      (
        { pkgs, ... }:
        {
          # Mini's Cognee root CA, as on k: the cognee-memory plugin in this
          # checkout reaches https://cognee.mini.home.lan (on the home LAN only).
          services.cognee.clientTrust = {
            enable = true;
            certificateFile = "${pkgs.callPackage ../../../lib/cognee-root-ca.nix { }}";
          };

          # Host-specific user-level packages (always-on baseline lives in
          # modules/darwin/user-packages.nix).
          users.users.k.packages = builtins.attrValues {
            inherit (pkgs)
              git-crypt # transparent git file encryption
              tig # text-mode git diff/commit viewer
              diffnav # git diff pager (config: home-manager/diffnav.nix)
              neovide # neovim GUI
              podman-desktop # config: home/podman-desktop stow tree
              podman # bundles its vfkit + gvproxy machine helpers (pkgs/podman.nix)
              k9s # kubernetes TUI
              ;
          };
        }
      )
    ];

    # Host-selective features: their modules are imported on every host but
    # ship disabled; enabling here is what mounts them into this host.
    # alias-en0 is host-specific and lives beside this file (./alias-en0.nix).
    services.apple-container.enable = true;
    services.codebase-memory-mcp.enable = false;
    programs.podman-desktop.enable = true;
    # Reached from the home network as `work` (UniFi local DNS record); see
    # modules/darwin/remote-login.nix for why both switches need re-applying.
    services.remote-login.enable = true;
    # A second, key-only sshd on port 2122, independent of Remote Login
    # (modules/darwin/agent-remote.nix).
    services.agent-remote.enable = true;
    # Touch ID for sudo only while someone can reach this MacBook's own
    # readers; under sshd, at a locked screen, after 5 minutes without local
    # input, or while Universal Control is linked, sudo asks for the password
    # (./flakes/pam-tid-gate).
    security.pam-tid-gate.enable = true;

    # Prompt-free commit signing from the shared sops key, as on k
    # (modules/darwin/git-signing-agent). Commits here otherwise go through
    # 1Password's op-ssh-sign, which fails whenever the app is locked.
    # git-signing.yaml is encrypted to this host's age recipient (`soc` in
    # .sops.yaml); without that sops-install-secrets fails to activate.
    # Setup: knowledge/playbooks/git-signing-agent-setup.md.
    services.git-signing-agent = {
      # On only while the key is in the tree, as on k: deleting the file
      # withdraws the key and the host goes back to signing through 1Password.
      enable = builtins.pathExists ../git-signing.yaml;
      publicKey = ../git-signing.pub;
      sopsFile = ../git-signing.yaml;
    };

    # Hexley the platypus on the Nix snowflake (modules/darwin/fastfetch.nix).
    programs.fastfetch.logo = "hexley-nix.png";

    # The AI-usage collector + shared SOPS-backed GCP billing config behind Herdr's sidebar panel.
    services.ai-usage.enable = true;
    services.ai-usage.gcpBilling.enable = true;

    # The dotfiles project's Cognee memory key for Claude Code sessions in
    # this checkout (modules/darwin/dotfiles-cognee.nix).
    programs.dotfiles-cognee.enable = true;
    # The UniFi gateway API key for Claude Code sessions in this checkout
    # (modules/darwin/unifi-api.nix).
    programs.unifi-api.enable = true;
    # The OpenRouter API key (P4 Cloud) as OPENROUTER_API_KEY in zsh
    # (modules/darwin/openrouter-api.nix).
    programs.openrouter-api.enable = true;
    # FreeHand, Microsoft's agent harness, built with the patch that reports its
    # turns to the Herdr app (modules/darwin/freehand.nix, ./flakes/freehand).
    programs.freehand.enable = true;

    # The LAN Nix cache (modules/darwin/nix-cache.nix): pull from mini and k
    # while on the home network. Client only: an MDM-managed laptop that
    # also sits on office networks doesn't serve its store.
    services.nix-cache.enable = true;

    nixpkgs.hostPlatform = "aarch64-darwin";
    nixpkgs.overlays = builtins.attrValues config.flake.overlays;
  };
}
