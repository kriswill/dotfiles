# Nixpkgs overlays, exposed as flake outputs and consumed by the host modules
# via `nixpkgs.overlays = builtins.attrValues config.flake.overlays`.
#
# Every host (darwin and nixos) applies the whole set: overlays that only make
# sense on one OS must either be internally platform-guarded (see
# overlays/podman.nix) or merely ADD lazy attrs that the other OS never
# evaluates (hyprland-packages, drop-alacritty-terminfo).
{ inputs, ... }:
{
  flake.overlays = {
    ai-usage = import ../overlays/ai-usage.nix;
    kitten = import ../overlays/kitten.nix;

    btop = import ../overlays/btop.nix;
    bun = import ../overlays/bun.nix; # TEMPORARY, see file header
    direnv = import ../overlays/direnv.nix;
    dux-shell = import ../overlays/dux-shell.nix; # TEMPORARY, see file header
    dots-adopt = import ../overlays/dots-adopt.nix;
    podman = import ../overlays/podman.nix;
    cbissue = import ../overlays/cbissue.nix;
    cbissues = import ../overlays/cbissues.nix;
    flatpak-user = import ../overlays/flatpak-user.nix;
    gfxstream = import ../overlays/gfxstream.nix; # TEMPORARY, see file header
    gh-config = import ../overlays/gh-config.nix;
    gh-op = import ../overlays/gh-op.nix;
    gitlint = import ../overlays/gitlint.nix; # TEMPORARY, see file header
    hadolint = import ../overlays/hadolint.nix; # TEMPORARY, see file header
    helium-config = import ../overlays/helium-config.nix;
    noctalia-config = import ../overlays/noctalia-config.nix;
    nrs = import ../overlays/nrs.nix;
    pam-reattach = import ../overlays/pam-reattach.nix;
    pass-xdg = import ../overlays/pass-xdg.nix;
    pin-watch = import ../overlays/pin-watch.nix;
    python-fixes = import ../overlays/python-fixes.nix; # TEMPORARY entries, see lib/python-fixes.nix
    slack-leave-devopsinc = import ../overlays/slack-leave-devopsinc.nix;
    iv = import ../overlays/iv.nix;
    wowup = import ../overlays/wowup.nix;
    # ccglass comes from its own flake (./flakes/ccglass), not an in-tree package.
    # Overlays are pure final/prev functions, so we close over `inputs` here rather
    # than importing a separate file. The system is read off prev at eval time.
    # It is compiled with the hosts' bun (overlays/bun.nix) rather than the one
    # in the sub-flake's own nixpkgs, so the flake's standalone build differs
    # from this one while that overlay moves bun.
    ccglass = final: prev: {
      ccglass = inputs.ccglass.packages.${prev.stdenv.hostPlatform.system}.ccglass.override {
        inherit (final) bun;
      };
    };
    # devenv from the kriswill/devenv fork's `custom` branch (upstream tag +
    # our patch commits, see flake.nix); close over `inputs` like ccglass
    # above. Replaces pkgs.devenv wholesale so modules/{darwin,nixos}/devenv.nix
    # keep installing `pkgs.devenv` unchanged.
    #
    # On macOS its outputs are evaluated with one overlay more (TEMPORARY):
    # devenv links libghostty-vt, and nixpkgs' zig 0.16 for that does not
    # compile with clang 23, nixpkgs' default since 2026-12-26. The flag is the
    # one from NixOS/nixpkgs#608337 (merged 2026-12-28) and is skipped once the
    # pin has it; then go back to the plain line. devenv imports nixpkgs
    # itself, so our own overlays never reach its zig; it does take overlays
    # from its rust-overlay input, which is where this one is added.
    devenv =
      _final: prev:
      let
        inherit (prev) lib;
        inherit (prev.stdenv.hostPlatform) system isDarwin;
        flag = "-Wno-error=incompatible-pointer-types";
        fixZig = _: pkgs: {
          zig_0_16 =
            if lib.any (lib.hasInfix flag) pkgs.zig_0_16.cmakeFlags then
              pkgs.zig_0_16
            else
              pkgs.zig_0_16.overrideAttrs (old: {
                cmakeFlags = old.cmakeFlags ++ [ (lib.cmakeFeature "CMAKE_C_FLAGS" flag) ];
              });
        };
        inherit (inputs.devenv.inputs) rust-overlay;
        fixed = (import "${inputs.devenv}/flake.nix").outputs (
          inputs.devenv.inputs
          // {
            self = inputs.devenv;
            rust-overlay = rust-overlay // {
              overlays = rust-overlay.overlays // {
                default = lib.composeExtensions rust-overlay.overlays.default fixZig;
              };
            };
          }
        );
      in
      {
        devenv = (if isDarwin then fixed else inputs.devenv).packages.${system}.devenv;
      };
    # dotbar comes from its flake input (pinned to the nix-flake PR head, see
    # flake.nix); modules/{darwin,nixos}/dotbar.nix install it. Close over
    # `inputs` like ccglass above.
    dotbar = _final: prev: {
      dotbar = inputs.dotbar.packages.${prev.stdenv.hostPlatform.system}.dotbar;
    };
    # codebase-memory-mcp comes from our kriswill/codebase-memory-mcp `nix` fork.
    codebase-memory-mcp = _final: prev: {
      codebase-memory-mcp =
        inputs.codebase-memory-mcp.packages.${prev.stdenv.hostPlatform.system}.codebase-memory-mcp;
    };
    # pi (the coding agent) comes from its own flake (./flakes/pi); nixpkgs'
    # `pi-coding-agent` is a separate, older build and stays untouched. Like
    # ccglass above it is compiled with the hosts' bun.
    pi = final: prev: {
      pi = inputs.pi.packages.${prev.stdenv.hostPlatform.system}.pi.override {
        inherit (final) bun;
      };
    };
    # discord-phoenix (TEMPORARY): the package from the open nixpkgs PR
    # NixOS/nixpkgs#600743 (input pinned in flake.nix), called with our pkgs.
    # Drop once nixos-unstable carries it. Unfree: nebula only.
    # The x86_64 build ships no icon and its desktop entry names the generic
    # `internet-chat`, so the entry is pointed at our own icon: Discord's,
    # with a gradient behind it to tell it from the Electron client.
    #
    # The PR's sources.json trails Discord's stable channel, and the client
    # nags to update when it does. `stable` below is the newer build, from
    #   curl 'https://updates.discord.com/distributions/phoenix/manifests/latest?channel=stable&platform=linux&arch=x64'
    # (`full.host_version`, `full.url`, `full.package_sha256`). It applies only
    # while it is newer than the PR's own, so a later pin bump retires it.
    discord-phoenix =
      final: _prev:
      let
        stable = {
          # pin-watch: discord-phoenix json https://updates.discord.com/distributions/phoenix/manifests/latest?channel=stable&platform=linux&arch=x64 full.host_version
          version = "2.0.102204";
          url = "https://stable.dl2.discordapp.net/distro/phoenix/stable/linux/x64/2.0.102204/full.distro";
          hash = "sha256:5c07dec9a82f8b5510b1d90e95fb71ce053b2c0067a0a7b23f3b4768f601a46b";
        };
        fromPr =
          final.callPackage "${inputs.nixpkgs-discord-phoenix}/pkgs/by-name/di/discord-phoenix/package.nix"
            {
              callPackage =
                path: args:
                final.callPackage path (
                  args
                  // {
                    makeDesktopItem =
                      item: final.makeDesktopItem (item // { icon = "${../overlays/discord-phoenix.png}"; });
                  }
                );
            };
      in
      {
        discord-phoenix =
          if
            final.stdenv.hostPlatform.system == "x86_64-linux"
            && final.lib.versionOlder fromPr.version stable.version
          then
            fromPr.overrideAttrs {
              inherit (stable) version;
              src = final.fetchurl {
                inherit (stable) url hash;
                name = "discord-phoenix-stable-${stable.version}-x86_64-linux.distro";
              };
            }
          else
            fromPr;
      };
    # tomato's source is a flake input (not a flake itself), so close over
    # `inputs` here like ccglass above.
    tomato = _final: prev: {
      tomato = prev.callPackage ../pkgs/tomato.nix { tomato-src = inputs.tomato; };
    };

    # NO hyprland overlays (dropped with the hyprland nixpkgs un-follow): the
    # overlays rebuilt hyprland + the whole hypr* dep stack against OUR
    # nixpkgs — never matching hyprland.cachix.org — and their bumped hyprutils
    # bled into unrelated nixpkgs packages (hyprpolkitagent), forcing source
    # rebuilds of those too. Hyprland now comes straight from
    # inputs.hyprland.packages in modules/hosts/nebula/hyprland.nix; everything
    # else hypr-adjacent stays pure nixpkgs (Hydra-cached).

    # snowglobe-factory hardcodes `alacritty.terminfo` into environment.systemPackages
    # (for ssh terminfo). Alacritty is otherwise removed on this system, so
    # neutralise its terminfo output to an empty dir to drop the leftover entirely.
    drop-alacritty-terminfo = final: prev: {
      alacritty = prev.alacritty // {
        terminfo = final.emptyDirectory;
      };
    };
  };
}
