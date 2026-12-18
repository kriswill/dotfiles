# pkgs.pythonFixes: fixed releases of Python modules nixpkgs still ships
# with known vulnerabilities, as a package set to build on (`packages`) and
# as spot grafts (`replacements`). The table and the reasoning are in
# ../lib/python-fixes.nix. This only adds a lazy attribute: nothing is
# rebuilt until a module or package asks for it.
final: _prev: {
  pythonFixes = import ../lib/python-fixes.nix {
    inherit (final) lib;
    pkgs = final;
  };
}
