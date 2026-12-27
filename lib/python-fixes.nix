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
#   modules        nixpkgs' default set with each fixed module as the
#                  grafted system holds it, graft-only fixes included. For
#                  picking single modules (Hermes, ./hermes-python-fixes.nix).
#                  Do not build a package on it: its other members are
#                  built against the unfixed modules.
#
# The reach is nixpkgs' default Python set. A program that brings its own
# locked modules is outside it. Hermes does (uv2nix, flakes/hermes-agent):
# ./hermes-python-fixes.nix hands it the fixed modules through an option of
# our derivation.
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
# for any module is left out of `replacements` with a warning (the default
# output is grafted; name others a prebuilt program holds in `alsoOutputs`), and still
# fixed in `packages` unless it is `graftOnly`. A grafted program is not rebuilt or retested against the new
# module, so keep to releases its dependents accept (same major version).
#
# Imported by path with a package set, since the nixos evaluation does not
# get the extended lib (modules/AGENTS.md).
{ lib, pkgs }:
let
  inherit (pkgs) fetchFromGitHub fetchPypi rustPlatform;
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

  # Advisories are the ones nebula's scans reported on 2026-12-17 and -18.
  fixes = [
    {
      name = "urllib3";
      pinned = "2.8.1";
      why = "CVE-2026-97689 (unbounded chunk-size line), CVE-2026-97687 (HTTPS proxy TLS settings ignored), CVE-2026-97688, and in 2.8.1 CVE-2026-141412 to -141415 (proxy headers sent through tunnels, unbounded or endless response decoding)";
      fixedIn.urllib3 = "2.8.1";
      # sphinx, requests and pip sit on urllib3. With it in the build set,
      # FreeHand rebuilt 38 derivations where 10 do, and the system held a
      # second anyio.
      graftOnly = true;
      overrides.urllib3 =
        prev:
        prev.urllib3.overridePythonAttrs {
          version = "2.8.1";
          src = fetchFromGitHub {
            owner = "urllib3";
            repo = "urllib3";
            tag = "2.8.1";
            hash = "sha256-wpo70XQk5iNxPxj2T/xAyMBDYRg0nuMDs+MmuohaSIM=";
          };
        };
    }
    (
      let
        # httpcore2 is built from the same repository and moves with httpx2.
        bump =
          name: prev:
          prev.${name}.overridePythonAttrs (old: {
            version = "2.18.3";
            src = fetchFromGitHub {
              owner = "pydantic";
              repo = "httpx2";
              tag = "v2.18.3";
              hash = "sha256-GaZJjlQ3fRzO8gx0dDeT9yiYQI1OrSyV4kT7YfQyy0k=";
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
        pinned = "2.18.3";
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
      # Hermes's lock has 4.2.6. Nothing in nebula's system holds nixpkgs'
      # filelock on 2026-12-18, so the graft changes nothing there today.
      name = "filelock";
      pinned = "4.7.0";
      why = "31 advisories of 2026-12 (CVE-2026-144334 to -144395: lock files followed, removed or left behind on shared paths)";
      fixedIn.filelock = "4.3.0";
      # virtualenv and tox sit on filelock.
      graftOnly = true;
      # From nixpkgs' 4.3.3 (staging-next, 2026-12-18). Builds on Linux only:
      # on macOS its stale-lock recovery tests fail (4.3.3's too).
      overrides.filelock =
        prev:
        prev.filelock.overridePythonAttrs (old: {
          version = "4.7.0";
          src = fetchFromGitHub {
            owner = "tox-dev";
            repo = "filelock";
            tag = "4.7.0";
            hash = "sha256-cA1++e9E/qOjG3TJDrOnOEJc/Bv2rQqx5vcvQ7X2ZAI=";
          };
          # python-sbom in the build system would be an infinite recursion.
          # Since 4.6 it wraps the backend; hatchling is the one it calls.
          postPatch = old.postPatch or "" + ''
            substituteInPlace pyproject.toml \
              --replace-fail '"python_sbom_backend:hatchling"' '"hatchling.build"' \
              --replace-fail '"python-sbom-backend>=0.1",' ""
          '';
          build-system = old.build-system ++ [ prev.hatch-fancy-pypi-readme ];
          # Circular dependency with virtualenv
          disabledTestPaths = [ "tests/test_installed_package.py" ];
          disabledTests = old.disabledTests or [ ] ++ [
            # Hard link from /build to /tmp: invalid cross-device link.
            "test_read_write_lock_checks_owner_of_reused_probe"
          ];
        });
    }
    {
      # 6.9.1 is the last 6.x; nixpkgs goes to 7.x (staging-next). Hermes's
      # lock runs 6.9.1 under the same aiohttp 3.14.5 and yarl 1.25.1.
      name = "multidict";
      pinned = "6.9.1";
      why = "CVE-2026-104874 (reference leak in items-view union and subtraction)";
      fixedIn.multidict = "6.9.1";
      # aiohttp and yarl sit on multidict.
      graftOnly = true;
      overrides.multidict =
        prev:
        prev.multidict.overridePythonAttrs (old: {
          version = "6.9.1";
          src = fetchFromGitHub {
            owner = "aio-libs";
            repo = "multidict";
            tag = "v6.9.1";
            hash = "sha256-Xe8n3Y8x5fOS+xme5pKJuiiU6y+oXosZLoEA1Rkp+Qw=";
          };
          # The leak tests run their scripts under coverage, which the
          # build does not have.
          postPatch = old.postPatch or "" + ''
            substituteInPlace tests/test_leaks.py \
              --replace-fail '"-m", "coverage", "run", ' ""
          '';
        });
    }
    (
      let
        # Each release line got its own fix: 1.85.5 and 1.86.1. 1.86.0 is
        # affected, and it is what nixpkgs moves to next (staging-next,
        # 2026-12-18), so the entry stays on for it and follows the line.
        # The 1.86 half has not been built.
        fixedFor =
          version:
          if version == "1.86.0" then
            {
              version = "1.86.1";
              hash = "sha256-RkWOtuseElUvFP1u8tacqxgpgoByVT1B/rC6TsASjOg=";
            }
          else
            {
              version = "1.85.5";
              hash = "sha256-mtoMY+jI++cRDzt1vRWoSlpnwQBtmfUq8zkS0YN9r/8=";
            };
      in
      {
        # opensnitch-ui holds it on nebula. Its server is the threaded
        # grpc.server, not grpc.aio, and its generated stubs ask for 1.85.1
        # or newer.
        name = "grpcio";
        pinned = "1.85.5";
        why = "CVE-2026-149818 (critical: use after free in the asyncio server, grpc.aio)";
        needed = olderThan "grpcio" "1.85.5" || stock.grpcio.version == "1.86.0";
        # protobuf tooling and grpcio-tools sit on grpcio.
        graftOnly = true;
        # grpcio-tools holds the dev output, a list of propagated inputs.
        # Left as it is, a path named grpcio-1.85.1-dev stays in the system.
        alsoOutputs.grpcio = [ "dev" ];
        overrides.grpcio =
          prev:
          let
            fixed = fixedFor prev.grpcio.version;
          in
          prev.grpcio.overridePythonAttrs {
            inherit (fixed) version;
            src = fetchPypi {
              pname = "grpcio";
              inherit (fixed) version hash;
            };
          };
      }
    )
    {
      # The advisory says "through 3.11.2", but 3.11.3 is as slow: 8,000
      # unmatched "[" took 5.9 s on it and 5.4 s on 3.11.2 (2026-12-18).
      # The fix is #798, released in 3.11.4.
      name = "markdown";
      pinned = "3.11.5";
      why = "CVE-2019-25781 (quadratic time on many unclosed square brackets)";
      fixedIn.markdown = "3.11.4";
      # Documentation builds across the set sit on markdown.
      graftOnly = true;
      overrides.markdown =
        prev:
        prev.markdown.overridePythonAttrs {
          version = "3.11.5";
          src = fetchFromGitHub {
            owner = "Python-Markdown";
            repo = "markdown";
            tag = "3.11.5";
            hash = "sha256-GD7EY7c9jx2hy6Wnr5fU8V9GzcGcN4X9TxLlSdar4b4=";
          };
        };
    }
    {
      name = "pyyaml";
      pinned = "6.0.5";
      why = "CVE-2026-142207 (CPU exhaustion building base-60 integers)";
      fixedIn.pyyaml = "6.0.5";
      # Build tools across the set sit on pyyaml.
      graftOnly = true;
      overrides.pyyaml =
        prev:
        prev.pyyaml.overridePythonAttrs {
          version = "6.0.5";
          src = fetchFromGitHub {
            owner = "yaml";
            repo = "pyyaml";
            tag = "6.0.5";
            hash = "sha256-HOc6K4EXLW+v8pStka4y8s5XcLX1YdzRzgYbfg4Z92M=";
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
      inherit module;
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

  modules =
    stock
    // lib.listToAttrs (
      lib.concatMap (fix: map (pair: lib.nameValuePair pair.module pair.new) (pairsOf fix)) active
    );

  # Names of the fixes in force, for the docs and for checks.
  active = map (fix: fix.name) active;

  replacements = lib.concatMap (
    fix:
    lib.concatMap (
      pair:
      [
        {
          oldDependency = pair.old;
          newDependency = pair.new;
        }
      ]
      ++ map (output: {
        oldDependency = pair.old.${output};
        newDependency = pair.new.${output};
      }) (fix.alsoOutputs.${pair.module} or [ ])
    ) (pairsOf fix)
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
