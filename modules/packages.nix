# Custom package outputs (also surfaced onto `pkgs` for hosts via ./overlays.nix).
# Derivations live in pkgs/ (one file per package, callPackage'd here).
{ inputs, ... }:
let
  # Only selecting a private package should need Git access. Keep these
  # pins out of public lock updates and use each project's own toolchain.
  # Even a revision-pinned root input is fetched by `nix flake update`.
  coordinator = builtins.getFlake "git+https://github.com/kriswill/coordinator.git?rev=f830e22e9c4681b9a63bc486cc0fbd75993a3772";
  mcpClient = builtins.getFlake "git+https://github.com/kriswill/mcp-client.git?rev=5a97bb5cd55dccc9c5e245eb60ac6174d8bc1194";
in
{
  perSystem =
    {
      lib,
      pkgs,
      system,
      ...
    }:
    {
      packages = {
        # ai-usage — AI account usage (Claude Max limits, Anthropic API cost,
        # ChatGPT/Codex limits): a Bun collector daemon + terminal view, drawn
        # in herdr-app by the ai-usage mod. Cross-platform.
        ai-usage = pkgs.callPackage ../pkgs/ai-usage/package.nix { };
        iv = pkgs.callPackage ../pkgs/iv.nix { };
        pin-watch = pkgs.callPackage ../pkgs/pin-watch/package.nix { };
        coord = coordinator.packages.${system}.default;
        mcp-client = mcpClient.packages.${system}.mcp-client;
        # freehand (./flakes/freehand) — Microsoft's FreeHand agent harness from
        # the upstream tag; freehand-herdr adds the patch that reports turns
        # to the Herdr app. Hosts install it through programs.freehand
        # (modules/{nixos,darwin}/freehand.nix), built from their own pkgs.
        freehand = inputs.freehand.packages.${system}.freehand;
        freehand-herdr = inputs.freehand.packages.${system}.freehand-herdr;
        dots-adopt = pkgs.callPackage ../pkgs/dots-adopt.nix { };
        # cbissue/cbissues — open/browse Codeberg (Forgejo) issues from the CLI;
        # token via 1Password.
        cbissue = pkgs.callPackage ../pkgs/cbissue.nix { };
        cbissues = pkgs.callPackage ../pkgs/cbissues.nix { };
        # tomato — TOML get/set CLI (toml_edit, comment/format-preserving). Source
        # is the flake input (not a flake itself); built via rustPlatform.
        tomato = pkgs.callPackage ../pkgs/tomato.nix { tomato-src = inputs.tomato; };
        # pass-xdg — drop-in `pass` that defaults PASSWORD_STORE_DIR to
        # $XDG_DATA_HOME/password-store (~/.local/share/password-store).
        pass-xdg = pkgs.callPackage ../pkgs/pass-xdg.nix { };
        # noctalia-config / helium-config — snapshot/restore app-owned configs
        # into config/ without symlinking the live files (atomic-rename saves
        # would break stow links). See config/README.md.
        noctalia-config = pkgs.callPackage ../pkgs/noctalia-config.nix { };
        helium-config = pkgs.callPackage ../pkgs/helium-config.nix { };
        # ./flakes/herdr, on both OSes: herdr-core (`hc`) and the Herdr app
        # (upstream's release builds; the standalone wrap with telemetry off
        # and herdr-core on PATH), and herdr-update-check (either one behind
        # upstream, or running a stale build), herdr-open ($BROWSER that opens links where you look
        # at the terminal from), herdr-askpass (SUDO_ASKPASS that asks in the
        # Herdr window you look from), and herdr-md (a markdown viewer mod for the
        # app, with its `mdh` CLI).
        herdr-core = inputs.herdr.packages.${system}.herdr-core;
        herdr-app = inputs.herdr.packages.${system}.herdr-app;
        herdr-update-check = inputs.herdr.packages.${system}.herdr-update-check;
        herdr-open = inputs.herdr.packages.${system}.herdr-open;
        herdr-askpass = inputs.herdr.packages.${system}.herdr-askpass;
        herdr-md = inputs.herdr.packages.${system}.herdr-md;
        gh-config = pkgs.callPackage ../pkgs/gh-config.nix { };
        # system-update-report — HTML page of nvd diff (booted/previous vs current
        # generation) + the latest "nix flake update" commit. Cross-platform.
        system-update-report = pkgs.callPackage ../pkgs/system-update-report/package.nix { };
        # nrs — the rebuild helper (NixOS + nix-darwin; nrb and nrt ride on it).
        # See docs/nrs-pipeline.html.
        nrs = pkgs.callPackage ../pkgs/nrs.nix { };
        # kitten — prebuilt standalone binary (darwin-arm64 + linux-amd64);
        # fastfetch's kitty-icat logo shells out to it on both OSes.
        kitten = pkgs.callPackage ../pkgs/kitten.nix { };
        # fastfetch (./flakes/fastfetch) — nixpkgs' fastfetch with the kitten
        # shim and no logo chosen (config.jsonc decides). Hosts don't install
        # this one: their module builds its own from the host's pkgs, with the
        # host's logo (modules/{nixos,darwin}/fastfetch.nix).
        fastfetch = inputs.fastfetch.packages.${system}.fastfetch;
        # ccglass is built by its own flake (./flakes/ccglass); re-export it here.
        ccglass = inputs.ccglass.packages.${system}.ccglass;
        # ftlc (./flakes/ftlc) — the FTLC C/C++ compiler in nixpkgs' cc-wrapper.
        # To build with it: inputs.ftlc.legacyPackages.${system}.ftlcStdenv.
        ftlc = inputs.ftlc.packages.${system}.ftlc;
        # pi (./flakes/pi) — the pi coding agent from upstream's nix/package.nix.
        pi = inputs.pi.packages.${system}.pi;
        # okf (the knowledge-bundle CLI) is built from its own repo
        # (github:kriswill/okflight — private; nix consumers need a GitHub
        # token in access-tokens). The dev shell puts it on PATH (modules/dev.nix).
        okf = inputs.okf.packages.${system}.okf;
        # codebase-memory-mcp comes from our kriswill/codebase-memory-mcp `nix` fork.
        codebase-memory-mcp = inputs.codebase-memory-mcp.packages.${system}.codebase-memory-mcp;
      }
      # apple-container is built by its own flake (./flakes/apple-container) and is
      # Apple-Silicon-only; guard so the Linux systems in the root `systems` list
      # don't break eval on this line.
      // lib.optionalAttrs (system == "aarch64-darwin") {
        apple-container = inputs.apple-container.packages.${system}.apple-container;
        cognee = inputs.cognee.packages.${system}.cognee;
        cognee-frontend = inputs.cognee.packages.${system}.cognee-frontend;
        # Official prebuilt podman macOS remote client (aarch64-darwin only).
        podman = pkgs.callPackage ../pkgs/podman.nix { };
        # slack-leave-devopsinc — leave the Slack devopsinc-N incident channels
        # (CLI + Spotlight app); Keychain token + osascript notifications.
        slack-leave-devopsinc = pkgs.callPackage ../pkgs/slack-leave-devopsinc.nix { };
        # pam-tid-gate (./flakes/pam-tid-gate) — Touch ID for sudo only while
        # someone can reach this Mac's own readers; its darwin module is
        # re-exported by modules/darwin/pam-tid-gate.nix.
        pam-tid-gate = inputs.pam-tid-gate.packages.${system}.pam-tid-gate;
      }
      # Linux-only: wowup wraps an AppImage (needs the appimage runtime);
      # flatpak-user shims a Linux-only package manager.
      // lib.optionalAttrs (lib.hasSuffix "linux" system) {
        flatpak-user = pkgs.callPackage ../pkgs/flatpak-user.nix { };
        # wowPath (the Steam/Proton prefix) defaults inside pkgs/wowup.nix so
        # the overlay and this output stay in sync.
        wowup = pkgs.callPackage ../pkgs/wowup.nix { };
        # nixploit (the scanner) and its report renderer come from their own
        # flake (./flakes/nixploit), which is NixOS-only.
        nixploit = inputs.nixploit.packages.${system}.nixploit;
        nixploit-report = inputs.nixploit.packages.${system}.nixploit-report;
        # battlenet (./flakes/battlenet) is x86_64-linux only, the root's one
        # Linux system.
        battlenet = inputs.battlenet.packages.${system}.battlenet;
        # hermes-agent (./flakes/hermes-agent): the package its NixOS module
        # runs on nebula.
        hermes-agent = inputs.hermes-agent.packages.${system}.hermes-agent;
      };
    };

  # Re-export the sub-flakes' aarch64-linux outputs (deliberate coverage from
  # 371fa1b — ARM Linux boxes / Docker CI). The root `systems` list only has
  # aarch64-darwin + x86_64-linux, so perSystem doesn't produce these.
  flake.packages.aarch64-linux = {
    ccglass = inputs.ccglass.packages.aarch64-linux.ccglass;
    ftlc = inputs.ftlc.packages.aarch64-linux.ftlc;
    mcp-client = mcpClient.packages.aarch64-linux.mcp-client;
    freehand = inputs.freehand.packages.aarch64-linux.freehand;
    freehand-herdr = inputs.freehand.packages.aarch64-linux.freehand-herdr;
    codebase-memory-mcp = inputs.codebase-memory-mcp.packages.aarch64-linux.codebase-memory-mcp;
    okf = inputs.okf.packages.aarch64-linux.okf;
    nixploit = inputs.nixploit.packages.aarch64-linux.nixploit;
    nixploit-report = inputs.nixploit.packages.aarch64-linux.nixploit-report;
    herdr-core = inputs.herdr.packages.aarch64-linux.herdr-core;
    herdr-app = inputs.herdr.packages.aarch64-linux.herdr-app;
    herdr-update-check = inputs.herdr.packages.aarch64-linux.herdr-update-check;
    herdr-open = inputs.herdr.packages.aarch64-linux.herdr-open;
    herdr-askpass = inputs.herdr.packages.aarch64-linux.herdr-askpass;
    herdr-md = inputs.herdr.packages.aarch64-linux.herdr-md;
    fastfetch = inputs.fastfetch.packages.aarch64-linux.fastfetch;
    pi = inputs.pi.packages.aarch64-linux.pi;
  };
}
