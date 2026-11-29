# Development shell and formatter.
{
  perSystem =
    {
      pkgs,
      inputs',
      self',
      ...
    }:
    {
      formatter = pkgs.nixfmt-tree;
      devShells.default = pkgs.mkShell {
        name = "dotfiles";
        packages = builtins.attrValues {
          inherit (pkgs)
            deadnix
            statix
            nixfmt-tree
            just
            # Nix tooling (from nebula's old shell.nix)
            nil
            nix-output-monitor
            # Secrets (sops-nix age keys — see .sops.yaml)
            sops
            age
            ssh-to-age
            # Dotfiles management
            stow
            ;
          # `okf` on the dev-shell PATH (scaffold|index|validate|viz) — the
          # nix-built CLI from the okflight input (github:kriswill/okflight).
          # For live okf hacking, run a checkout directly
          # (`bun ~/src/okflight/okf.ts <cmd>`) or rebuild this shell with
          # `--override-input okf path:$HOME/src/okflight`.
          okf = inputs'.okf.packages.okf;
          # HTML "what changed" report after an nrs (nvd diff + flake-update commit).
          inherit (self'.packages) system-update-report;
        };
        shellHook = ''
          # plain export: works under both direnv (use flake) and nix develop
          # (PATH_add is a direnv-only function)
          export PATH="$PWD/bin:$PATH"

          # mkShell exports every derivation attribute, so generic names like
          # `out`, `name`, `shell` and `system` arrive already exported. A
          # script or agent that then does `out=$(journalctl …)` pushes the
          # value into every child's environment, and once it passes 128 KiB
          # every exec fails with E2BIG ("argument list too long"). Nothing
          # in this shell runs build phases, so drop them.
          unset out outputs name builder shell system phases patches stdenv
        '';
      };
    };
}
