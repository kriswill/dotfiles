{
  description = "Cognee agent memory as a native Apple Silicon package and nix-darwin service";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    pyproject-nix = {
      url = "github:pyproject-nix/pyproject.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    uv2nix = {
      url = "github:pyproject-nix/uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pyproject-nix.follows = "pyproject-nix";
    };
    pyproject-build-systems = {
      url = "github:pyproject-nix/build-system-pkgs";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pyproject-nix.follows = "pyproject-nix";
      inputs.uv2nix.follows = "uv2nix";
    };
  };

  outputs =
    inputs@{ flake-parts, self, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "aarch64-darwin" ];

      perSystem = { config, pkgs, ... }: {
        packages.cognee = pkgs.callPackage ./package.nix {
          inherit (inputs) uv2nix pyproject-nix pyproject-build-systems;
        };
        packages.cognee-frontend = pkgs.callPackage ./frontend.nix { };
        packages.default = config.packages.cognee;
        checks.cognee-imports = pkgs.runCommand "cognee-imports" { } ''
          export HOME="$TMPDIR"
          export SYSTEM_ROOT_DIRECTORY="$TMPDIR/system"
          export DATA_ROOT_DIRECTORY="$TMPDIR/data"
          export TELEMETRY_DISABLED=1
          export COGNEE_LOG_FILE=false
          ${config.packages.cognee}/bin/python - <<'PY'
          from importlib.util import find_spec
          import asyncpg, fastembed, ladybug, psycopg2
          from cognee.api.client import app
          assert find_spec("transformers") is None, "unexpected Transformers dependency"
          PY
          touch "$out"
        '';
        # Ladybug 0.22.3's macOS wheel loads its JSON extension at run time; the
        # fork ships the binary (since v1.6.11+custom.2), so a fresh home loads it from
        # the package instead of downloading it. Fails when a ladybug bump asks
        # for a binary the package does not carry.
        checks.cognee-ladybug-json = pkgs.runCommand "cognee-ladybug-json" { } ''
          export HOME="$TMPDIR/home"
          mkdir -p "$HOME"
          export TELEMETRY_DISABLED=1
          export COGNEE_LOG_FILE=false
          ${config.packages.cognee}/bin/python - <<'PY'
          import os, tempfile
          import ladybug
          from cognee_db_workers._kuzu_helpers import bundled_json_extension_path, load_json_extension
          connection = ladybug.Connection(ladybug.Database(os.path.join(tempfile.mkdtemp(), "graph")))
          assert bundled_json_extension_path(connection.execute), "no bundled JSON extension for this ladybug"
          load_json_extension(connection.execute)
          assert connection.execute("""RETURN json_extract('{"a": 7}', 'a')""").get_next() == ["7"]
          installed = [name for _root, _dirs, files in os.walk(os.environ["HOME"]) for name in files]
          assert not installed, f"the extension was installed into the home: {installed}"
          PY
          touch "$out"
        '';
        checks.cognee-admin-users = pkgs.runCommand "cognee-admin-users" { } ''
          export HOME="$TMPDIR"
          export SYSTEM_ROOT_DIRECTORY="$TMPDIR/system"
          export DATA_ROOT_DIRECTORY="$TMPDIR/data"
          export PYTHON_DOTENV_DISABLED=1
          export TELEMETRY_DISABLED=1
          export COGNEE_LOG_FILE=false
          export REQUIRE_AUTHENTICATION=false
          export ENABLE_BACKEND_ACCESS_CONTROL=false
          export HASH_API_KEY=true
          ${config.packages.cognee}/bin/python ${./backend/test-admin-users.py}
          touch "$out"
        '';
        # Issues a key into sops ciphertext and decrypts it with a throwaway age key.
        checks.cognee-admin-socket = pkgs.runCommand "cognee-admin-socket" { } ''
          export HOME="$TMPDIR"
          export SYSTEM_ROOT_DIRECTORY="$TMPDIR/system"
          export DATA_ROOT_DIRECTORY="$TMPDIR/data"
          export PYTHON_DOTENV_DISABLED=1
          export TELEMETRY_DISABLED=1
          export COGNEE_LOG_FILE=false
          export REQUIRE_AUTHENTICATION=true
          export ENABLE_BACKEND_ACCESS_CONTROL=false
          export HASH_API_KEY=true
          export COGNEE_ADMIN_SOPS=${pkgs.sops}/bin/sops
          ${pkgs.age}/bin/age-keygen -o "$TMPDIR/age.txt" 2>/dev/null
          export TEST_AGE_KEY_FILE="$TMPDIR/age.txt"
          TEST_AGE_RECIPIENT=$(${pkgs.age}/bin/age-keygen -y "$TMPDIR/age.txt")
          export TEST_AGE_RECIPIENT
          ${config.packages.cognee}/bin/python ${./backend}/test-admin-socket.py
          touch "$out"
        '';
        checks.cognee-local-overview = pkgs.runCommand "cognee-local-overview" { } ''
          export HOME="$TMPDIR"
          export SYSTEM_ROOT_DIRECTORY="$TMPDIR/system"
          export DATA_ROOT_DIRECTORY="$TMPDIR/data"
          export PYTHON_DOTENV_DISABLED=1
          export TELEMETRY_DISABLED=1
          export COGNEE_LOG_FILE=false
          export REQUIRE_AUTHENTICATION=true
          export ENABLE_BACKEND_ACCESS_CONTROL=false
          export LLM_MODEL=openai/gpt-5.6-luna
          export EMBEDDING_PROVIDER=fastembed
          export EMBEDDING_MODEL=BAAI/bge-small-en-v1.5
          ${config.packages.cognee}/bin/python ${./backend/test-local-overview.py}
          touch "$out"
        '';
        # The test loads dual-listener.py from its own directory, so pass the
        # directory. It binds a loopback port and a Unix socket.
        checks.cognee-dual-listener =
          pkgs.runCommand "cognee-dual-listener" { __darwinAllowLocalNetworking = true; }
            ''
              export HOME="$TMPDIR"
              ${config.packages.cognee}/bin/python -I ${./backend}/test-dual-listener.py -v
              touch "$out"
            '';
      };

      flake.lib.mkHermesPlugin = pythonPackages: pythonPackages.callPackage ./hermes-plugin.nix { };

      flake.darwinModules = {
        cognee = import ./darwin-module.nix self;
        clientTrust = import ./client-trust.nix { isDarwin = true; };
        default = self.darwinModules.cognee;
      };
      flake.nixosModules.clientTrust = import ./client-trust.nix { isDarwin = false; };
    };
}
