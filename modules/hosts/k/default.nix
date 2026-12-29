# k - my personal macbook pro M1 max, 64GB RAM
{
  config,
  inputs,
  lib,
  ...
}:
{
  configurations.darwin.k.module = {
    imports = (builtins.attrValues config.flake.modules.darwin) ++ [
      inputs.cognee.darwinModules.clientTrust
      (
        { pkgs, ... }:
        {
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
              diffnav # git diff pager (config: modules/darwin/diffnav.nix)
              neovide # neovim GUI
              podman-desktop # config: home/podman-desktop stow tree
              podman # bundles its vfkit + gvproxy machine helpers (pkgs/podman.nix)
              k9s # kubernetes TUI
              socat # TCP port plumbing tool
              ;
          };

          # GUI apps go in systemPackages: nix-darwin copies only those into
          # /Applications/Nix Apps, where Spotlight indexes them.
          environment.systemPackages = [
            # P4V/P4Admin/P4Merge, bumped past nixpkgs' 2026.1. dontStrip: stdenv
            # strips Applications/ on darwin, invalidating Perforce's notarized
            # signature. Perforce reissues patch builds at the same URL, so a
            # hash mismatch here means a new 26.4 build shipped.
            (pkgs.p4v.overrideAttrs {
              # pin-watch: p4v-line perforce P4V.dmg
              version = "2026.4";
              dontStrip = true;
              src = pkgs.fetchurl {
                # pin-watch: p4v sha256sums
                url = "https://cdist2.perforce.com/perforce/r26.4/bin.macosx12u/P4V.dmg";
                hash = "sha256-E4NLYCe80oPtUXzcLUvX1FkdpW6G+W6gLXaXJBaJdKk=";
              };
            })
          ];
        }
      )
    ];

    # sops-nix (machinery: modules/darwin/sops.nix; recipients: .sops.yaml).
    # smoke-test secret proves decryption end-to-end on this host — replace
    # with real secrets as they arrive; edit with `sops modules/hosts/k/secrets.yaml`.
    sops = {
      defaultSopsFile = ./secrets.yaml;
      secrets.sops-smoke-test = { };
    };

    # Prompt-free commit signing, so the AI harnesses on k (Claude Code and
    # Codex under herdr) can commit without a 1Password approval nobody is
    # there to give. The key is the one mini already signs with, held in a
    # shared sops file and loaded into a root-loaded ssh-agent
    # (modules/darwin/git-signing-agent). It applies to every commit made on
    # this host, at the keyboard or not: /etc/git/host.inc overrides the
    # op-ssh-sign signer for all of them. Setup, rotation and revocation:
    # knowledge/playbooks/git-signing-agent-setup.md.
    services.git-signing-agent = {
      # On only while the key is in the tree (tracked: flakes see nothing
      # else). Without it the host still builds and signs through 1Password,
      # so deleting the file is also how the key is withdrawn.
      enable = builtins.pathExists ../git-signing.yaml;
      publicKey = ../git-signing.pub;
      sopsFile = ../git-signing.yaml;
    };

    # Host-selective features: their modules are imported on every host but
    # ship disabled; enabling here is what mounts them into k.
    services.apple-container.enable = true;
    services.pin-watch.enable = true;
    programs.ssh-private-hosts.enable = true;
    services.codebase-memory-mcp.enable = false;
    programs.podman-desktop.enable = true;
    # The AI-usage collector (Claude Max limits from the keychain login,
    # Codex limits) behind Herdr's ai-usage sidebar panel and `ai-usage`.
    services.ai-usage.enable = true;
    # A second, key-only sshd on port 2122, independent of Remote Login
    # (modules/darwin/agent-remote.nix).
    services.agent-remote.enable = true;
    # The dotfiles project's Cognee memory key for Claude Code sessions in
    # this checkout (modules/darwin/dotfiles-cognee.nix).
    programs.dotfiles-cognee.enable = true;
    # The Cognee project's memory key for the sessions that maintain the
    # Cognee forks (modules/darwin/cognee-cognee.nix).
    programs.cognee-cognee.enable = true;
    # psql and a TLS login to mini's shared PostgreSQL: `psql service=mini`
    # (modules/darwin/postgres-client.nix).
    programs.postgres-client.enable = true;
    # The UniFi gateway API key for Claude Code sessions in this checkout
    # (modules/darwin/unifi-api.nix).
    programs.unifi-api.enable = true;
    # The OpenRouter API key (P4 Cloud) as OPENROUTER_API_KEY in zsh
    # (modules/darwin/openrouter-api.nix).
    programs.openrouter-api.enable = true;
    # FreeHand, Microsoft's agent harness, built with the patch that reports its
    # turns to the Herdr app (modules/darwin/freehand.nix, ./flakes/freehand).
    programs.freehand.enable = true;
    # The pi coding agent on Gemini 4 Neon through Vertex AI, with its
    # settings stowed from home/pi (modules/darwin/pi.nix).
    programs.pi.enable = true;
    # Generation 289 reduced ai-usage's launch handshake from 62s to 0.49s.
    # Keep this scheduling policy local to k.
    launchd.user.agents.ai-usage.serviceConfig.ProcessType = lib.mkForce "Standard";
    # Chrome is gone for good: Helium is the browser; Google's updater kept
    # reinstalling Chrome over the Helium shim (modules/darwin/helium-chrome-shim.nix).
    programs.helium-chrome-shim.purgeGoogleChrome = true;

    # Hexley the platypus on the Nix snowflake (modules/darwin/fastfetch.nix).
    programs.fastfetch.logo = "hexley-nix.png";

    programs.claude-account-selector = {
      enable = true;
      defaultProfile = "me";
      profiles = [
        "me"
        "work"
      ];
      rules = {
        "/Users/k/src/perforce" = "work";
      };
      # Pin the GUI Claude desktop app to ~/.claude-me (GUI apps can't do the
      # per-$PWD switching the shell wrapper does). See the module README.
      desktopProfile = "me";
      # Backstop for launches that miss CLAUDE_CONFIG_DIR entirely (launchd env
      # lost to a login race / var-less relaunch): ~/.claude → ~/.claude-me.
      fallbackProfile = "me";
    };

    services.ai-usage.gcpBilling.enable = true;

    # The LAN Nix cache (modules/darwin/nix-cache.nix): serve this store to
    # the other Macs and pull from mini's first.
    services.nix-cache = {
      enable = true;
      server = "k";
    };

    nixpkgs.hostPlatform = "aarch64-darwin";
    nixpkgs.overlays = builtins.attrValues config.flake.overlays;
  };
}
