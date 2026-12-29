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
  inherit (pkgs) fetchFromGitHub fetchPypi;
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
          # pin-watch: urllib3 tags urllib3/urllib3 * 2.x
          version = "2.8.1";
          src = fetchFromGitHub {
            owner = "urllib3";
            repo = "urllib3";
            tag = "2.8.1";
            hash = "sha256-wpo70XQk5iNxPxj2T/xAyMBDYRg0nuMDs+MmuohaSIM=";
          };
        };
    }
    {
      name = "opentelemetry-api";
      pinned = "1.46.2";
      why = "CVE-2026-114603 and -126360 (unbounded tracestate and traceparent parsing)";
      # Fixed in 1.45.2; the pin is the newest 1.x on 2026-12-17.
      fixedIn.opentelemetry-api = "1.45.2";
      overrides.opentelemetry-api =
        prev:
        prev.opentelemetry-api.overridePythonAttrs {
          # pin-watch: opentelemetry-api tags open-telemetry/opentelemetry-python v* 1.x
          version = "1.46.2";
          src = fetchFromGitHub {
            owner = "open-telemetry";
            repo = "opentelemetry-python";
            tag = "v1.46.2";
            hash = "sha256-YrzKKmbhMvEG9Axp9jcXq5PUAL+bBhVhYqG/hNZQi0c=";
          };
        };
    }
    (
      let
        # Each release line got its own fix: 1.85.5 and 1.86.1. 1.86.0 is
        # affected, and nixpkgs has it since 2026-12-28, so the entry stays
        # on for it and follows the line.
        fixedFor =
          version:
          if version == "1.86.0" then
            {
              # pin-watch: grpcio tags grpc/grpc v* 1.86.x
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
      name = "pyyaml";
      pinned = "6.0.5";
      why = "CVE-2026-142207 (CPU exhaustion building base-60 integers)";
      fixedIn.pyyaml = "6.0.5";
      # Build tools across the set sit on pyyaml.
      graftOnly = true;
      overrides.pyyaml =
        prev:
        prev.pyyaml.overridePythonAttrs {
          # pin-watch: pyyaml tags yaml/pyyaml * 6.x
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
      overrides =
        let
          # Those tools also brought cacert into the builds of httpx2 and
          # httpcore2, whose setup hook points SSL_CERT_FILE at a CA bundle.
          # Without it the variable names a file that does not exist, which
          # they read since 2.18.1: 104 of httpcore2's tests failed.
          withoutCertFile =
            name: prev:
            prev.${name}.overridePythonAttrs (old: {
              preCheck = old.preCheck or "" + ''
                unset SSL_CERT_FILE
              '';
            });
        in
        {
          truststore =
            prev:
            prev.truststore.overridePythonAttrs (old: {
              dependencies = builtins.filter (dependency: !isTestTool dependency) old.dependencies or [ ];
            });
          httpcore2 = withoutCertFile "httpcore2";
          httpx2 = withoutCertFile "httpx2";
        };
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
