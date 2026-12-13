# freehand — Microsoft's FreeHand agent harness. See pkgs/freehand.nix.
_final: prev: {
  freehand = prev.callPackage ../pkgs/freehand.nix { };
}
