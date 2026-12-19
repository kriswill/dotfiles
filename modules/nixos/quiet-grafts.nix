# Grafts without the per-path chatter. nixpkgs' replaceDependencies prints
# one evaluation warning for every listed path the system does not hold
# ("… does not depend on …, so it will not be replaced"), on every nrb and
# nrs. The grafts here list every output of a package (FFmpeg's -dev, -doc
# and -man are never in the system) and every entry of the shared Python
# fixes table (some are only in Hermes's or FreeHand's environment), so the
# lines are expected and say nothing: 17 of them on 2026-12-18.
#
# Skipping such a path is all the function does about it, with or without
# the warning, and a replacement that is skipped is never built. Each graft
# module still says when it can be deleted, through `warnings`.
#
# `verbose = false` is replaceDependencies' own switch. The wrapper keeps
# `.override`, which NixOS calls to hand in the rewriter.
{
  flake.modules.nixos.quiet-grafts = {
    nixpkgs.overlays = [
      (_final: prev: {
        replaceDependencies =
          let
            quiet = replaceDependencies: {
              __functor = _: args: replaceDependencies ({ verbose = false; } // args);
              override = overrides: quiet (replaceDependencies.override overrides);
            };
          in
          quiet prev.replaceDependencies;
      })
    ];
  };
}
