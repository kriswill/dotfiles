# nix/python.nix — uv2nix virtual environment builder
#
# Ours: dropped the editable venv, which only the dev shell used (it is
# rooted at the live checkout).
{
  lib,
  callPackage,
  uv2nix,
  pyproject-nix,
  pyproject-build-systems,
  stdenv,
  # Filtered Python source (see lib.nix pythonSrc) — keeps JS/docs/skills
  # edits from invalidating the venv derivation.
  pythonSrc,
  dependency-groups ? [ "all" ],
  # nixpkgs Python packages the user adds (extraPythonPackages), built for this interpreter.
  extraPythonPackages ? [ ],
  # Ours: locked module name -> a build of it from nixpkgs, for this
  # interpreter. Takes the lock's place only where it is a newer release of
  # the same major version (a security fix the lock has not caught up with).
  newerPythonPackages ? { },
}:
let
  # The interpreter family comes from pm/lock.json (pythonLock.nix owns the
  # selection); every override below must be built for THAT interpreter.
  pythonLock = callPackage ./pythonLock.nix { };
  python = pythonLock.interpreter;
  pythonPackages = python.pkgs;

  workspace = uv2nix.lib.workspace.loadWorkspace { workspaceRoot = pythonSrc; };
  hacks = callPackage pyproject-nix.build.hacks { };

  overlay = workspace.mkPyprojectOverlay {
    sourcePreference = "wheel";
  };

  isAarch64Darwin = stdenv.hostPlatform.system == "aarch64-darwin";

  # Keep the workspace locked through uv2nix, but supply the local voice stack
  # from nixpkgs so wheel-only transitive artifacts do not break evaluation.
  mkPrebuiltPassthru = dependencies: {
    inherit dependencies;
    optional-dependencies = { };
    dependency-groups = { };
  };

  mkPrebuiltOverride =
    final: from: dependencies:
    hacks.nixpkgsPrebuilt {
      inherit from;
      prev = {
        nativeBuildInputs = [ final.pyprojectHook ];
        passthru = mkPrebuiltPassthru dependencies;
      };
    };

  # extraPythonPackages join the venv as prebuilt members, the way the voice stack does, so the
  # application imports them from its own site-packages whatever PYTHONPATH it was started with.
  # They take names of their own: a locked package of the same name stays the lock's.
  extraModules = lib.filter (package: package ? pythonModule) (
    pythonPackages.requiredPythonModules extraPythonPackages
  );
  extraName = package: "nixpkgs-extra-${package.pname}";
  extraOverlay =
    final: _prev:
    lib.listToAttrs (
      map (
        package: lib.nameValuePair (extraName package) (mkPrebuiltOverride final package { })
      ) extraModules
    );
  # Ours: the lock is read as data, so which modules are replaced does not
  # depend on the package set being built (that would recurse).
  lockedVersions = lib.listToAttrs (
    map (locked: lib.nameValuePair locked.name (locked.version or "0"))
      (builtins.fromTOML (builtins.readFile "${pythonSrc}/uv.lock")).package
  );
  newerThanLock = lib.filterAttrs (
    name: package:
    lockedVersions ? ${name}
    && lib.versions.major lockedVersions.${name} == lib.versions.major package.version
    && lib.versionOlder lockedVersions.${name} package.version
  ) newerPythonPackages;
  # Each keeps the dependencies the lock gave the module it replaces.
  newerOverlay =
    final: prev:
    lib.mapAttrs (
      name: package: mkPrebuiltOverride final package prev.${name}.passthru.dependencies
    ) newerThanLock;
  venvMembers = {
    hermes-agent = dependency-groups;
  }
  // lib.listToAttrs (map (package: lib.nameValuePair (extraName package) [ ]) extraModules);

  buildSystemOverrides = final: prev: {
    # The locked sdist has no build-system metadata; setup.py imports
    # setuptools and uses CFFI to compile the bundled libolm.
    python-olm = prev.python-olm.overrideAttrs (old: {
      nativeBuildInputs =
        (old.nativeBuildInputs or [ ])
        ++ final.resolveBuildSystem {
          setuptools = [ ];
          cffi = [ ];
        };
    });
    # [kittentts] locks misaki as a git source. uv.lock records no build
    # backend for it, so supply the hatchling its pyproject declares.
    misaki = prev.misaki.overrideAttrs (old: {
      nativeBuildInputs =
        (old.nativeBuildInputs or [ ])
        ++ final.resolveBuildSystem {
          hatchling = [ ];
        };
    });
  };

  pythonPackageOverrides =
    final: _prev:
    if isAarch64Darwin then
      {
        numpy = mkPrebuiltOverride final pythonPackages.numpy { };

        pyarrow = mkPrebuiltOverride final pythonPackages.pyarrow { };

        av = mkPrebuiltOverride final pythonPackages.av { };

        humanfriendly = mkPrebuiltOverride final pythonPackages.humanfriendly { };

        coloredlogs = mkPrebuiltOverride final pythonPackages.coloredlogs {
          humanfriendly = [ ];
        };

        onnxruntime = mkPrebuiltOverride final pythonPackages.onnxruntime {
          coloredlogs = [ ];
          numpy = [ ];
          packaging = [ ];
        };

        ctranslate2 = mkPrebuiltOverride final pythonPackages.ctranslate2 {
          numpy = [ ];
          pyyaml = [ ];
        };

        faster-whisper = mkPrebuiltOverride final pythonPackages.faster-whisper {
          av = [ ];
          ctranslate2 = [ ];
          huggingface-hub = [ ];
          onnxruntime = [ ];
          tokenizers = [ ];
          tqdm = [ ];
        };
      }
    else
      { };

  pythonSet =
    (callPackage pyproject-nix.build.packages {
      inherit python;
    }).overrideScope
      (
        lib.composeManyExtensions [
          pyproject-build-systems.overlays.default
          overlay
          buildSystemOverrides
          pythonPackageOverrides
          newerOverlay
          extraOverlay
          # ``setup.py`` permits wheel/sdist creation only from the sealed
          # Hermes derivation. This is deliberately a derivation environment
          # variable, not a devShell variable: ``nix develop -c uv build``
          # must remain blocked.
          (final: prev: {
            hermes-agent = prev.hermes-agent.overrideAttrs (old: {
              # Ours: store modes must not make profile skill copies read-only.
              patches = (old.patches or [ ]) ++ [
                ./writable-skill-copies.patch
                # Ours: non-owning adapter for an externally bounded CuaDriver.
                ./external-cua-socket.patch
                # Ours: same-profile, opt-in Cognee recall for delegated children.
                ./subagent-cognee-recall.patch
                # Ours: private kernel RPC socket inside the inherited Seatbelt.
                ./mini-runtime.patch
              ];
              HERMES_NIX_BUILD = "1";
            });
          })
        ]
      );
in
{
  inherit python;

  # Ours: the names newerPythonPackages replaced, for a caller that wants to
  # say when an offer is no longer needed.
  replacedPythonModules = builtins.attrNames newerThanLock;

  venv = pythonSet.mkVirtualEnv "hermes-agent-env" venvMembers;
}
