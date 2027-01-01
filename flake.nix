{
  description = "Kris' Nix configurations — macOS (nix-darwin) + NixOS";

  # hyprland.cachix.org is configured where it's actually trusted — nebula's
  # daemon (modules/hosts/nebula/hyprland.nix) — not via flake nixConfig,
  # which untrusted clients just warn about.

  # Dendritic layout: flake-parts wraps `import-tree ./modules`, so every `.nix`
  # file under `modules/` is a flake-parts module (auto-discovered). Host config
  # lives as first-class files under `modules/hosts/` merging into
  # `configurations.{darwin,nixos}.<host>.module`. Outputs are exposed through
  # flake-parts (`flake.darwinConfigurations`, `flake.nixosConfigurations`,
  # `flake.overlays`, `flake.modules.{darwin,nixos}.*`, per-system `packages`).
  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);

  inputs = {
    # nixos-unstable rather than nixpkgs-unstable: the same package set gated on
    # the NixOS test suite — safe for darwin (it lags a few days), required
    # regression cover for nebula.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    import-tree.url = "github:vic/import-tree";

    ### darwin
    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    yazi-plugins = {
      url = "github:yazi-rs/plugins";
      flake = false;
    };
    ccglass = {
      url = "./flakes/ccglass";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    apple-container = {
      url = "./flakes/apple-container";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    pam-tid-gate = {
      url = "./flakes/pam-tid-gate";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    # okf ships from FlakeHub (kriswill/okflight, public); "0" tracks the 0.x
    # release series — `nix flake update okf` moves to the newest release.
    # If it ever goes private: FlakeHub supports private flakes (netrc auth).
    okf = {
      url = "https://flakehub.com/f/kriswill/okflight/0";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    # dotbar pinned to the nix-flake PR head (tlehman/dotbar#1) while the flake
    # packaging bakes upstream; bump to a tag (or drop the rev) once it merges.
    dotbar = {
      url = "github:tlehman/dotbar/040777d";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    codebase-memory-mcp = {
      url = "github:kriswill/codebase-memory-mcp/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ### nixos
    # Determinate Nix's nix-darwin module, for the Macs (installer-managed
    # Determinate; modules/darwin/determinate.nix). nebula used its NixOS
    # module until 2026-12-18 and runs nixpkgs' Nix now
    # (modules/nixos/nix-daemon.nix). Deliberately NO nixpkgs follows:
    # upstream recommends against it (FlakeHub cache misses).
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    snowglobe-factory = {
      url = "github:kriswill/snowglobe-factory/unstable";
      # url = "git+file:///home/k/src/codeberg/kriswill/snowglobe-factory";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        import-tree.follows = "import-tree";
        sops-nix.follows = "sops-nix";
        nixos-hardware.follows = "nixos-hardware";
      };
    };
    # Explicit sops-nix (snowglobe-factory follows it, above): also provides
    # darwinModules.sops for secrets on the macOS hosts.
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Nix closure vulnerability scanner (manic-systems/nixploit) wrapped with
    # the HTML report step (./flakes/nixploit); its NixOS module is
    # re-exported by modules/nixos/nixploit.nix. Upstream is pinned in the
    # sub-flake's flake.lock and follows our nixpkgs through it (no binary
    # cache, builds from source).
    nixploit = {
      url = "./flakes/nixploit";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # Battle.net in GE-Proton without Steam or umu (./flakes/battlenet); its
    # NixOS module (programs.battlenet) is re-exported by
    # modules/nixos/battlenet.nix.
    battlenet = {
      url = "./flakes/battlenet";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # Everything herdr (./flakes/herdr): Herdr's desktop app + herdr-core
    # (`hc`) repackaged from upstream's release builds (nothing compiles, so
    # no binary cache is needed; `bun flakes/herdr/update.ts` bumps them), and
    # the herdr-md viewer mod. herdr-update-check flags releases past ours.
    # Its NixOS and nix-darwin modules (programs.herdr-core /
    # programs.herdr-app / programs.herdr-md, services.herdr-update-check)
    # are re-exported by
    # modules/{nixos,darwin}/herdr.nix; no overlay puts herdr on pkgs.
    herdr = {
      url = "./flakes/herdr";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # fastfetch (./flakes/fastfetch): nixpkgs' fastfetch wrapped with a logo
    # picked per host and a kitten shim that makes the kitty-icat logo draw
    # in Herdr panes. Its module (programs.fastfetch.logo, .logoPaddingTop,
    # .finalPackage; one file for both OSes) is re-exported by
    # modules/{nixos,darwin}/fastfetch.nix, which also install the result.
    # The module wraps each host's own pkgs.fastfetch, so no overlay.
    fastfetch = {
      url = "./flakes/fastfetch";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # Hermes Agent (NousResearch): agent CLI + messaging/cron gateway, built
    # from a trimmed copy of upstream's nix/ (./flakes/hermes-agent); its
    # single-owner modules (services.hermes-agent) are re-exported by
    # modules/{nixos,darwin}/hermes-agent.nix and enabled on nebula and mini
    # (on macOS inside a Seatbelt sandbox). Follows our nixpkgs since
    # 2026-12-17: the sub-flake's own pin (the one upstream's tag was tested
    # with) kept an older sqlite, openssl and Python under Hermes, which the
    # vulnerability scan kept reporting. Built standalone, the sub-flake still
    # uses that pin. No cache is lost: hermes-agent.cachix.org held neither
    # v0.22.5's nor main's package (checked 2026-10-29).
    hermes-agent = {
      url = "./flakes/hermes-agent";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # pi coding agent (earendil-works/pi), built from upstream's own
    # nix/package.nix at a pinned release tag (./flakes/pi), where local
    # patches go. Follows our nixpkgs: no pi cache exists to lose.
    pi = {
      url = "./flakes/pi";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # FreeHand, Microsoft's agent harness (./flakes/freehand): the package
    # from the upstream tag, an optional patch that reports turns to the
    # Herdr app, and one programs.freehand module for NixOS and nix-darwin.
    freehand = {
      url = "./flakes/freehand";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # One Caddy per Mac in front of its LAN web apps (Cognee, Hermes, the Nix
    # cache), each on its own hostname on 443, signed by the shared LAN CA.
    caddy = {
      url = "./flakes/caddy";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    # Native Cognee runtime and system launchd services for Apple Silicon.
    cognee = {
      url = "./flakes/cognee";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # nixpkgs' replaceDirectDependencies, patched (./flakes/replace-dependencies):
    # used by nebula's git graft (modules/hosts/nebula/git-graft.nix) and
    # the Python ones (modules/nixos/python-fixes.nix);
    # kept between grafts for the next one.
    replace-dependencies = {
      url = "./flakes/replace-dependencies";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # FTLC, a C23/C++23 compiler (./flakes/ftlc): upstream's release binary in
    # nixpkgs' cc-wrapper, with ftlcStdenv, runCommandFtlc and writeFtlc*Bin
    # beside it, as nixpkgs has them for gcc. They are in legacyPackages and
    # overlays.default; no host's pkgs has the overlay.
    ftlc = {
      url = "./flakes/ftlc";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # Weekly prebuilt nix-index database (command-not-found + `, <prog>` via
    # comma-with-db). snowglobe-factory used to carry this input and enable it
    # by default; its 2026-10 debloat dropped both, so nebula wires it itself
    # (modules/nixos/user-packages.nix).
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Deliberately NO nixpkgs follows (unlike everything else here): following
    # rebuilds the whole hypr* stack against our nixpkgs, which only matches
    # hyprland.cachix.org when our rev happens to be
    # drv-equivalent to their lock's. Un-followed, the drvs are byte-identical
    # to upstream CI's — guaranteed cache hits. Costs a second nixpkgs eval.
    # Consumed via inputs.hyprland.packages (modules/hosts/nebula/hyprland.nix),
    # NOT the overlays — overlay builds would rebuild against our nixpkgs and
    # defeat the cache anyway.
    hyprland.url = "github:hyprwm/Hyprland";
    noctalia = {
      # Pinned past v5.1.0 to pick up 960d4d4 "fix(hyprland): support normal
      # workspace IPC identities" (2026-09-18) — v5.1.0 rejects nebula's
      # bleeding-edge Hyprland's workspace IPC schema, so the workspaces bar
      # widget never renders. Revert to a `vX.Y.Z` tag once one ships past
      # that commit.
      url = "github:noctalia-dev/noctalia-shell/e7acd065406bdac81b631e1a336611bfcfaca711";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # devenv from OUR fork's `custom` branch: upstream's v2.4.0 tag plus our
    # patch commits — the kitty graphics patch and the terminal-query reply ordering fix for the
    # `devenv shell` virtual-terminal mux (cachix/devenv#3130: CPR is answered
    # locally while OSC queries round-trip to the real terminal, so termenv
    # users like gh/glow got the cursor report first and left the colour
    # reply in the tty buffer for zsh to eat), and a meson build-dir fix for
    # the static nix-store (libstore's `build/` subdir collides with meson's
    # default build dir; meson >= 1.12 then fails the unity build), plus a
    # cherry-pick of upstream's bundled-Nix bump to 2.35.3 (2.35.2 discards a
    # nodiscard future::get(), a -Werror failure under darwin's newer clang;
    # drops out at the next upstream tag). Rebase `custom` onto each new
    # upstream tag and drop commits as they land upstream. Builds from source
    # (devenv.cachix.org only caches upstream commits); the nixpkgs follow is
    # deliberate so it shares our package set rather than pulling a second one.
    devenv = {
      url = "github:kriswill/devenv/custom";
      inputs.nixpkgs.follows = "nixpkgs";
      # The fork locks Cachix 1.12.1, which fails with crypton >= 1.1
      # (memory → ram, cachix/cachix#746). A lock-only bump gets reset by
      # a full flake update. Drop this once the fork locks Cachix >= 1.13.
      inputs.cachix = {
        url = "github:cachix/cachix/v1.15.0";
        # Keep the fork's follows; otherwise Cachix pulls in a second devenv.
        inputs.devenv.follows = "devenv";
        inputs.flake-compat.follows = "devenv/flake-compat";
        inputs.git-hooks.follows = "devenv/git-hooks";
        inputs.nixpkgs.follows = "devenv/nixpkgs";
      };
    };
    # discord-phoenix — Discord's native client, from the open nixpkgs PR
    # (NixOS/nixpkgs#600743) pinned at its head commit. Only the package files
    # are used (overlay in modules/overlays.nix), built with our nixpkgs. Drop
    # this input and the overlay once the PR reaches nixos-unstable.
    nixpkgs-discord-phoenix = {
      url = "github:NixOS/nixpkgs/dd662757251b338990a0375f5ccda989b629ccdb";
      flake = false;
    };
    # tomato — Rust CLI to get/set TOML values preserving comments + formatting
    # (built on toml_edit). Not a flake; built via rustPlatform in pkgs/tomato.nix
    # and exposed as pkgs.tomato. Used by the Hyprland gaps-toggle to flip
    # Noctalia's [shell.screen_corners].enabled.
    tomato = {
      url = "github:ceejbot/tomato";
      flake = false;
    };
  };
}
