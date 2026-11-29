_final: prev: {
  # TEMPORARY — nixpkgs moved haskellPackages to GHC 9.12, and two of
  # hadolint's dependencies now fail at Cabal configure on stale upper bounds
  # against the GHC 9.12 boot libraries:
  #   - language-docker 16.0.0: time >=1.12.2 && <1.14
  #   - spdx 1.1.0.1: Cabal-syntax <3.11 || 3.12.* || 3.16.*  (boot ships 3.14)
  # Jailbreaking both is enough: hadolint 2.15.1 builds and its full test suite
  # passes (verified 2026-11-29, nixpkgs f684076). Scoped to a private package
  # set so no other Haskell package is rebuilt.
  # Remove once `nix build nixpkgs#hadolint` succeeds on an unpatched nixpkgs.
  hadolint =
    let
      hl = prev.haskell.lib.compose;
      hp = prev.haskellPackages.extend (
        _: hprev: {
          language-docker = hl.doJailbreak hprev.language-docker;
          spdx = hl.doJailbreak hprev.spdx;
        }
      );
    in
    hl.justStaticExecutables hp.hadolint;
}
