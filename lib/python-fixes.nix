# Fixed releases of Python modules that nixpkgs still ships with known
# vulnerabilities, or packages wrongly. One table (`fixes`), used two ways:
#
#   packages       nixpkgs' default Python set with the fixes applied. A
#                  package we build ourselves takes it in place of
#                  `python3Packages` and is compiled against the fixed
#                  modules; nothing outside its closure changes. Works on
#                  every host (FreeHand: modules/{nixos,darwin}/freehand.nix).
#                  A fix marked `graftOnly` is left out of this set.
#   replacements   the same fixed modules as spot grafts for
#                  system.replaceDependencies. Prebuilt programs (Gajim,
#                  virt-manager) get the fixed module swapped into their
#                  closure without a rebuild. NixOS only
#                  (modules/nixos/python-fixes.nix): nix-darwin has no
#                  system.replaceDependencies, and no Mac holds such a
#                  program.
#
# The reach is nixpkgs' default Python set. A program that brings its own
# locked modules is outside it: Hermes (uv2nix, flakes/hermes-agent) keeps
# the versions of its lock file, and moves only with a Hermes release.
#
# Replacing the default set for everyone (pythonPackagesExtensions) would
# apply the fixes too, but rebuilds every Python package that depends on a
# fixed module, and with urllib3 that is most of them. The graft rebuilds
# only the fixed modules.
#
# Both uses share one build of each module, so a grafted program and a
# program built on `packages` hold the same store path.
#
# A fix applies only while nixpkgs needs it: while any of its modules is
# older than the release that fixed it (`fixedIn`, which can be lower than
# the version pinned here). Then the fix switches off and `warnings`
# carries a line that says which entry to delete here. The overlay (overlays/python-fixes.nix) puts
# the result on `pkgs.pythonFixes`; the class modules print the warnings.
#
# Adding a fix: one entry in `fixes`. `fixedIn` maps each module to the
# first release with the fix, `overrides` maps it to a function from the
# unfixed set to its fixed package. Modules that need each other's exact
# version (pydantic and pydantic-core) go in one entry: an entry is applied
# and grafted whole or not at all. Set `graftOnly` for a
# module that build and test tools depend on (urllib3): in `packages` it
# would rebuild those tools for every package built on the set. A graft needs the
# fixed store name to be as long as the old one; an entry where that fails
# for any module is left out of `replacements` with a warning, and still
# fixed in `packages` unless it is `graftOnly`. A grafted program is not rebuilt or retested against the new
# module, so keep to releases its dependents accept (same major version).
#
# Imported by path with a package set, since the nixos evaluation does not
# get the extended lib (modules/AGENTS.md).
{ lib, pkgs }:
let
  inherit (pkgs) fetchFromGitHub rustPlatform;
  stock = pkgs.python3Packages;
  # Nix orders "2.8.0rc1" after "2.8.0"; Python (PEP 440) puts it before.
  # A pre-release of the fixed version counts as older.
  olderThan =
    name: version:
    let
      current = stock.${name}.version;
      parts = builtins.match "([0-9]+(\\.[0-9]+)*)((a|b|rc|\\.?dev|\\.?pre).*)?" current;
    in
    if parts == null then
      lib.versionOlder current version
    else
      lib.versionOlder (builtins.head parts) version
      || (builtins.head parts == version && builtins.elemAt parts 2 != null);
  # truststore's test tools, which nixpkgs lists as its runtime dependencies.
  isTestTool =
    dependency:
    builtins.elem (dependency.pname or "") [
      "aiohttp"
      "httpx"
      "pyopenssl"
      "requests"
      "trustme"
    ];

  # Advisories are the ones nebula's scan reported on 2026-12-17.
  fixes = [
    {
      name = "urllib3";
      pinned = "2.8.0";
      why = "CVE-2026-97689 (unbounded chunk-size line), CVE-2026-97687 (HTTPS proxy TLS settings ignored), CVE-2026-97688";
      fixedIn.urllib3 = "2.8.0";
      # sphinx, requests and pip sit on urllib3. With it in the build set,
      # FreeHand rebuilt 38 derivations where 10 do, and the system held a
      # second anyio.
      graftOnly = true;
      overrides.urllib3 =
        prev:
        prev.urllib3.overridePythonAttrs {
          version = "2.8.0";
          src = fetchFromGitHub {
            owner = "urllib3";
            repo = "urllib3";
            tag = "2.8.0";
            hash = "sha256-/EABIEAZDr5936K5Utjlx0nsGHWsHoimqC6dGDuOJAo=";
          };
        };
    }
    (
      let
        # httpcore2 is built from the same repository and moves with httpx2.
        bump =
          name: prev:
          prev.${name}.overridePythonAttrs (old: {
            version = "2.18.1";
            src = fetchFromGitHub {
              owner = "pydantic";
              repo = "httpx2";
              tag = "v2.18.1";
              hash = "sha256-ydotOA0Sh+Me/9RHhA3xgFWVvwG1+P+h7T8lLf2ggYs=";
            };
            # This release reads SSL_CERT_FILE, which a Nix build points at
            # a file that does not exist: 104 tests failed on it.
            preCheck = old.preCheck or "" + ''
              unset SSL_CERT_FILE
            '';
          });
      in
      {
        name = "httpx2";
        pinned = "2.18.1";
        why = "CVE-2026-142230 and -142020 (unbounded iter_lines buffering), CVE-2026-140868 (Proxy-Authorization kept across origins), CVE-2026-132651";
        fixedIn = {
          httpx2 = "2.18.1";
          httpcore2 = "2.18.1";
        };
        overrides = {
          httpx2 = bump "httpx2";
          httpcore2 = bump "httpcore2";
        };
      }
    )
    (
      let
        # pydantic needs exactly the pydantic-core of its release, built
        # from the same commit under a second tag.
        hash = "sha256-RZ70cbRbA+fNAgzZdEQbklTICmvvtz0oD53ZqUCQPzg=";
      in
      {
        name = "pydantic";
        pinned = "2.14.4";
        why = "CVE-2026-133424, -133426, -133428, -133429 (validation bypasses and unbounded work)";
        fixedIn = {
          pydantic = "2.14.4";
          pydantic-core = "2.50.5";
        };
        overrides = {
          pydantic =
            prev:
            prev.pydantic.overridePythonAttrs (old: {
              version = "2.14.4";
              src = fetchFromGitHub {
                owner = "pydantic";
                repo = "pydantic";
                tag = "v2.14.4";
                inherit hash;
              };
              # This release contains that patch.
              patches = builtins.filter (
                patch: patch.name or (baseNameOf (toString patch)) != "pytest-9.1-compat.patch"
              ) old.patches or [ ];
              # As nixpkgs has them for this release (staging-next,
              # 2026-12-17): a test file that needs pytest-examples, and
              # one test that now passes where a failure is expected.
              disabledTestPaths = old.disabledTestPaths or [ ] ++ [ "tests/pydantic_core/test_docstrings.py" ];
              disabledTests = old.disabledTests or [ ] ++ [
                "test_exceptions_and_markers_report_python_references"
              ];
            });
          pydantic-core =
            prev:
            prev.pydantic-core.overridePythonAttrs (old: rec {
              version = "2.50.5";
              src = fetchFromGitHub {
                owner = "pydantic";
                repo = "pydantic";
                tag = "core-v${version}";
                inherit hash;
              };
              cargoDeps = rustPlatform.fetchCargoVendor {
                inherit (old) pname sourceRoot;
                inherit version src;
                hash = "sha256-D1oZbsjTEh6f4Quo9bBEz5WtB4L+zeQPxxqDkC8w5Vc=";
              };
            });
        };
      }
    )
    {
      name = "opentelemetry-api";
      pinned = "1.46.2";
      why = "CVE-2026-114603 and -126360 (unbounded tracestate and traceparent parsing)";
      # Fixed in 1.45.2; the pin is the newest 1.x on 2026-12-17.
      fixedIn.opentelemetry-api = "1.45.2";
      overrides.opentelemetry-api =
        prev:
        prev.opentelemetry-api.overridePythonAttrs {
          version = "1.46.2";
          src = fetchFromGitHub {
            owner = "open-telemetry";
            repo = "opentelemetry-python";
            tag = "v1.46.2";
            hash = "sha256-YrzKKmbhMvEG9Axp9jcXq5PUAL+bBhVhYqG/hNZQi0c=";
          };
        };
    }
    {
      # Not a version: nixpkgs lists truststore's test tools (aiohttp,
      # httpx, requests, pyopenssl, trustme) as runtime dependencies, and
      # it has none. A package built on `packages` loses them from its
      # closure (FreeHand: 24 paths). A grafted program keeps them, since
      # its own files name them, but shares the one truststore.
      name = "truststore";
      pinned = null;
      why = "five test tools listed as runtime dependencies";
      needed = builtins.any isTestTool stock.truststore.dependencies or [ ];
      overrides.truststore =
        prev:
        prev.truststore.overridePythonAttrs (old: {
          dependencies = builtins.filter (dependency: !isTestTool dependency) old.dependencies or [ ];
        });
    }
  ];

  # An entry is needed while any of its modules is older than its fix.
  isNeeded =
    fix:
    fix.needed
      or (lib.any (module: olderThan module fix.fixedIn.${module}) (builtins.attrNames fix.fixedIn));
  active = builtins.filter isNeeded fixes;
  retired = builtins.filter (fix: !isNeeded fix) fixes;
  graftOnly = fix: fix.graftOnly or false;

  # A set with the given fixes applied.
  apply =
    chosen:
    stock.overrideScope (
      _final: prev:
      lib.mergeAttrsList (map (fix: builtins.mapAttrs (_: override: override prev) fix.overrides) chosen)
    );
  packages = apply (builtins.filter (fix: !graftOnly fix) active);

  # Each graft takes its module from the smallest set that has it: the build
  # set, or for a graft-only fix a set with that fix alone. A set with every
  # fix would rebuild the others against the graft-only modules' dependents
  # and put a second copy of each beside the one FreeHand is built on.
  pairsOf =
    fix:
    map (module: {
      old = stock.${module};
      new = (if graftOnly fix then apply [ fix ] else packages).${module};
    }) (builtins.attrNames fix.overrides);
  sameLength = pair: builtins.stringLength pair.old.name == builtins.stringLength pair.new.name;
  # Whole entries only: half of a pair that needs exact versions would break
  # the program it is grafted into.
  graftable = fix: lib.all sameLength (pairsOf fix);
  this = "lib/python-fixes.nix";
in
{
  inherit packages;

  # Names of the fixes in force, for the docs and for checks.
  active = map (fix: fix.name) active;

  replacements = lib.concatMap (
    fix:
    map (pair: {
      oldDependency = pair.old;
      newDependency = pair.new;
    }) (pairsOf fix)
  ) (builtins.filter graftable active);

  warnings =
    map (
      fix:
      if fix.pinned == null then
        "python-fixes: nixpkgs' ${fix.name} is fixed (${fix.why}), so that fix is off. Delete the `${fix.name}` entry from `fixes` in ${this}."
      else
        "python-fixes: nixpkgs now ships ${fix.name} ${stock.${fix.name}.version}, so the pin at ${fix.pinned} is off (it was for ${fix.why}). Delete the `${fix.name}` entry from `fixes` in ${this}."
    ) retired
    ++ map (
      fix:
      let
        pair = lib.findFirst (pair: !sameLength pair) null (pairsOf fix);
      in
      "python-fixes: the ${fix.name} fix is NOT grafted: ${pair.new.name} can't replace ${pair.old.name} (store names of different lengths), so prebuilt programs keep the old ${lib.concatStringsSep " and " (builtins.attrNames fix.overrides)}. ${
        if graftOnly fix then
          "Nothing has this fix now"
        else
          "Packages built on pkgs.pythonFixes.packages still have it"
      }. Pin a release whose name has the same length in ${this}."
    ) (builtins.filter (fix: !graftable fix) active);
}
