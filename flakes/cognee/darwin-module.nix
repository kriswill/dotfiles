self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.cognee;
  pg = cfg.postgresql;
  proxy = cfg.https;
  ui = cfg.frontend;
  appUser = "_cognee";
  pgUser = "_cognee-postgres";
  uiUser = "_cognee-frontend";
  uiState = "${cfg.stateDirectory}-frontend";
  group = "_cognee";
  logGroup = "cognee-logs";
  adminGroup = "cognee-admins";
  adminDir = "/var/lib/cognee-admin";
  adminSocket = "${adminDir}/admin.sock";
  adminEnabled = cfg.admin.operators != [ ];
  adminLog = "${cfg.stateDirectory}/admin-audit.log";
  # Serves the admin socket only when there is one: dual-listener.py.
  listenerArgs =
    lib.optionals capacityEnabled [
      "--unix"
      proxy.capacityApiSocket
    ]
    ++ lib.optionals adminEnabled [
      "--admin-unix"
      adminSocket
    ];
  cogneeAdmin = pkgs.writeShellScriptBin "cognee-admin" ''
    export COGNEE_ADMIN_SOCKET="''${COGNEE_ADMIN_SOCKET:-${adminSocket}}"
    exec ${pkgs.python3}/bin/python3 -I ${./backend/cognee-admin.py} "$@"
  '';
  passwordFile = "${pg.stateDirectory}/password";
  postgres = pkgs.postgresql_17.withPackages (ps: [ ps.pgvector ]);
  emptyEnvironment = pkgs.writeText "cognee-empty.env" "";
  apiAddress = "127.0.0.1:${toString cfg.port}";
  capacityEnabled = proxy.enable && proxy.capacitySocket != null;
  capacityApiSocketDir = "/var/lib/cognee-api-socket";
  apiUpstream = if capacityEnabled then "unix/${proxy.capacityApiSocket}" else apiAddress;
  httpsOrigin = proxy.origin;
  pgPort = toString pg.port;
  cogneeJob = lib.escapeShellArg "system/${config.launchd.daemons.cognee.serviceConfig.Label}";

  postgresEnvironment = {
    DB_PROVIDER = "postgres";
    DB_HOST = "127.0.0.1";
    DB_PORT = pgPort;
    DB_NAME = "cognee";
    DB_USERNAME = "cognee";
    VECTOR_DB_PROVIDER = "pgvector";
    VECTOR_DATASET_DATABASE_HANDLER = "pgvector_shared";
    VECTOR_DB_HOST = "127.0.0.1";
    VECTOR_DB_PORT = pgPort;
    VECTOR_DB_NAME = "cognee";
    VECTOR_DB_USERNAME = "cognee";
  };

  # Each enabled job's log, with the directories a reader passes through to
  # open it (the parent of the state directory is already searchable).
  logFiles = [
    {
      file = "${cfg.stateDirectory}/cognee.log";
      owner = appUser;
      ownerGroup = group;
      dirs = [ cfg.stateDirectory ];
    }
  ]
  ++ lib.optional pg.enable {
    file = "${pg.stateDirectory}/cluster/cognee-postgresql.log";
    owner = pgUser;
    ownerGroup = group;
    dirs = [
      pg.stateDirectory
      "${pg.stateDirectory}/cluster"
    ];
  }
  ++ lib.optional adminEnabled {
    file = adminLog;
    owner = appUser;
    ownerGroup = group;
    dirs = [ cfg.stateDirectory ];
  }
  ++ lib.optional ui.enable {
    file = "${uiState}/cognee-frontend.log";
    owner = uiUser;
    ownerGroup = uiUser;
    dirs = [ uiState ];
  };

  mkUser = uid: home: {
    inherit uid home;
    gid = cfg.uid;
  };
  daemon = user: logPath: {
    UserName = user;
    GroupName = group;
    RunAtLoad = true;
    KeepAlive = true;
    ExitTimeOut = 30;
    ThrottleInterval = 10;
    StandardOutPath = logPath;
    StandardErrorPath = logPath;
    Umask = 63; # 077
  };
  postgresLauncher = pkgs.writeShellApplication {
    name = "cognee-postgresql";
    runtimeInputs = [
      postgres
      pkgs.coreutils
    ];
    text = builtins.readFile ./postgresql.sh;
  };
  # The HTTPS front's routes for this instance, for a Caddy site's route
  # block (services.cognee.https.caddyRoutes): self-registration is closed,
  # the capacity page and API go to their sockets, the rest to the dashboard.
  caddyRoutes = ''
    @register path /api/v1/auth/register /api/v1/auth/register/
    respond @register 404
    ${lib.optionalString capacityEnabled ''
      @capacity path /capacity /capacity/ /capacity/storage.json
      handle @capacity {
        reverse_proxy unix/${proxy.capacitySocket}
      }
    ''}
    ${
      if ui.enable then
        ''
          @api path /api/v1 /api/v1/* /health /health/* /docs /docs/* /redoc /openapi.json
          handle @api {
            reverse_proxy ${apiUpstream}
          }
          handle {
            reverse_proxy 127.0.0.1:${toString ui.port}
          }
        ''
      else
        "reverse_proxy ${apiUpstream}"
    }
  '';
  directory = lib.types.strMatching "/[a-zA-Z0-9._/-]+";
in
{
  options.services.cognee = {
    enable = lib.mkEnableOption "the native Cognee memory API";
    package = lib.mkPackageOption self.packages.${pkgs.stdenv.hostPlatform.system} "cognee" { };
    uid = lib.mkOption {
      type = lib.types.ints.positive;
      default = 451;
      description = "UID of _cognee and GID of the shared _cognee group.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 8000;
      description = "Loopback port for the Cognee REST API.";
    };
    stateDirectory = lib.mkOption {
      type = directory;
      default = "/var/lib/cognee";
      description = "Persistent Cognee state, ingested files, and model cache.";
    };
    secretsFile = lib.mkOption {
      type = lib.types.nullOr directory;
      default = null;
      example = "/run/secrets/cognee-env";
      description = "Runtime dotenv file readable by _cognee for signing secrets and provider credentials.";
    };
    environment = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Non-secret Cognee settings inherited by the API process.";
    };
    logs = {
      readers = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "alice" ];
        description = ''
          Accounts that may read the jobs' logs without sudo. They join the
          cognee-logs group, which an ACL lets open each log file and pass
          through the directories above it, but not list those directories
          or read anything else in them: the state directories hold the
          database, every dataset, and the API key and password hashes.
        '';
      };
      gid = lib.mkOption {
        type = lib.types.ints.positive;
        default = 456;
        description = "GID of the cognee-logs group.";
      };
    };
    admin = {
      operators = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "alice" ];
        description = ''
          Accounts that may use the operator interface, without sudo. They
          join the cognee-admins group, the only one that can open the admin
          socket. The Cognee process serves it with its own authority, so no
          superuser account or password is involved: an operator can create
          passwordless service accounts, issue their API keys as sops
          ciphertext, create datasets as their owners, set service accounts'
          permissions on datasets no superuser owns, rename those datasets,
          and restart the server. Nothing can be deleted through it. The
          `cognee-admin` command is its client; every change is appended to
          admin-audit.log in the state directory. Operators can also read and
          write everything in the state directory (an ACL entry, inherited by
          what Cognee creates there), but not the PostgreSQL data directory.
        '';
      };
      gid = lib.mkOption {
        type = lib.types.ints.positive;
        default = 457;
        description = "GID of the cognee-admins group.";
      };
      capacitySnapshot = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Path to a trusted aggregate capacity snapshot for cognee-admin status.";
      };
      recipients = lib.mkOption {
        type = lib.types.attrsOf (lib.types.strMatching "age1[0-9a-z]+");
        default = { };
        example = {
          mini = "age1...";
        };
        description = "Age public keys, by name, that an issued API key may be encrypted to.";
      };
      socket = lib.mkOption {
        type = lib.types.str;
        readOnly = true;
        default = adminSocket;
        description = "The operator interface's Unix socket.";
      };
    };
    frontend = {
      enable = lib.mkEnableOption "the Cognee web dashboard behind its HTTPS proxy";
      package =
        lib.mkPackageOption self.packages.${pkgs.stdenv.hostPlatform.system} "cognee-frontend"
          { };
      uid = lib.mkOption {
        type = lib.types.ints.positive;
        default = 454;
        description = "UID and GID of the _cognee-frontend service account.";
      };
      port = lib.mkOption {
        type = lib.types.ints.between 1024 65535;
        default = 3000;
        description = "Loopback port for the Cognee web dashboard.";
      };
    };
    postgresql = {
      enable = lib.mkEnableOption "Cognee's dedicated PostgreSQL 17 and pgvector LaunchDaemon";
      uid = lib.mkOption {
        type = lib.types.ints.positive;
        default = 452;
        description = "UID of the _cognee-postgres service account.";
      };
      port = lib.mkOption {
        type = lib.types.port;
        default = 55432;
        description = "Loopback port for Cognee's dedicated PostgreSQL server.";
      };
      stateDirectory = lib.mkOption {
        type = directory;
        default = "/var/lib/cognee-postgresql";
        description = "Persistent PostgreSQL cluster and generated database credential.";
      };
    };
    https = {
      enable = lib.mkEnableOption ''
        serving Cognee over HTTPS through an external Caddy. This module no
        longer runs a proxy: give caddyRoutes to the Caddy site that serves
        origin (in this repo, services.caddy.sites from flakes/caddy)
      '';
      origin = lib.mkOption {
        type = lib.types.strMatching "https://[a-zA-Z0-9]([a-zA-Z0-9.-]*[a-zA-Z0-9])?(:[0-9]+)?";
        example = "https://cognee.mini.home.lan";
        description = "Public HTTPS origin the dashboard and clients use; the frontend sends browsers here.";
      };
      caddyRoutes = lib.mkOption {
        type = lib.types.lines;
        readOnly = true;
        default = caddyRoutes;
        description = "Caddyfile directives for the HTTPS site's route block: closed self-registration, then the capacity page, API and dashboard.";
      };
      capacitySocket = lib.mkOption {
        type = lib.types.nullOr (lib.types.strMatching "/var/lib/[a-zA-Z0-9_-]+/[a-zA-Z0-9_-]+[.]sock");
        default = null;
        description = "Optional Unix socket for a separately authenticated operator dashboard, in a directory writable only by its service account.";
      };
      capacityApiSocket = lib.mkOption {
        type = lib.types.str;
        readOnly = true;
        default = "${capacityApiSocketDir}/api.sock";
        description = "Protected API socket for the capacity dashboard, available when capacitySocket is enabled.";
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        assertions = [
          {
            assertion = !proxy.enable || cfg.secretsFile != null;
            message = "services.cognee.https requires a runtime secretsFile.";
          }
          {
            assertion =
              !capacityEnabled
              || (
                builtins.stringLength proxy.capacitySocket < 104
                && dirOf proxy.capacitySocket != capacityApiSocketDir
              );
            message = "The capacity listener needs a short socket path in its own directory.";
          }
          {
            assertion =
              !pg.enable || (cfg.uid != pg.uid && cfg.port != pg.port && cfg.stateDirectory != pg.stateDirectory);
            message = "Cognee and its managed PostgreSQL need distinct UIDs, ports, and state directories.";
          }
          {
            assertion = !ui.enable || proxy.enable;
            message = "services.cognee.frontend requires services.cognee.https.enable.";
          }
          {
            assertion =
              !ui.enable
              || (
                ui.uid != cfg.uid && ui.port != cfg.port && (!pg.enable || (ui.uid != pg.uid && ui.port != pg.port))
              );
            message = "The Cognee web dashboard needs its own UID and port.";
          }
        ];

        users.knownUsers = [ appUser ];
        users.knownGroups = [ group ];
        users.groups.${group}.gid = cfg.uid;
        users.users.${appUser} = mkUser cfg.uid cfg.stateDirectory;

        # nix-darwin creates users before processing the system launchd jobs.
        system.activationScripts.launchd.text = lib.mkBefore ''
          /usr/bin/install -d -m 0700 -o ${appUser} -g ${group} ${lib.escapeShellArg cfg.stateDirectory} || exit 1
        '';

        launchd.daemons.cognee = {
          environment = {
            LANG = "en_US.UTF-8";
            TELEMETRY_DISABLED = "1";
            GRAPH_EXTRACTOR = "llm";
            GLINER_AUTO_INSTALL = "false";
            DATASET_QUEUE_MAX_CONCURRENT = "2";
            DATABASE_MAX_LRU_CACHE_SIZE = "2";
            KUZU_NUM_THREADS = "2";
            # Per open graph (at most two, above). 256 MiB ran out during an
            # improve of dotfiles-knowledge on 2026-11-29 ("Buffer manager
            # exception: Unable to allocate memory! The buffer pool is full").
            # All 19 graphs then totalled 592 MB, so 1 GiB holds any one of
            # them whole; pages are allocated as used, not up front.
            KUZU_BUFFER_POOL_SIZE = "1073741824";
            POOL_ARGS = builtins.toJSON {
              pool_size = 2;
              max_overflow = 2;
            };
            VECTOR_POOL_ARGS = builtins.toJSON {
              pool_size = 2;
              max_overflow = 1;
            };
          }
          // cfg.environment
          // {
            HOME = cfg.stateDirectory;
            DATA_ROOT_DIRECTORY = "${cfg.stateDirectory}/data";
            SYSTEM_ROOT_DIRECTORY = "${cfg.stateDirectory}/system";
            HF_HOME = "${cfg.stateDirectory}/cache/huggingface";
            COGNEE_ENV_FILE = toString emptyEnvironment;
            COGNEE_LOG_FILE = "false";
            ENABLE_BACKEND_ACCESS_CONTROL = "true";
            HASH_API_KEY = "true";
          }
          // lib.optionalAttrs proxy.enable { AUTH_TOKEN_COOKIE_SECURE = "true"; }
          // lib.optionalAttrs adminEnabled {
            COGNEE_ADMIN_SOPS = "${pkgs.sops}/bin/sops";
            COGNEE_ADMIN_RECIPIENTS = builtins.toJSON cfg.admin.recipients;
            COGNEE_ADMIN_AUDIT_LOG = adminLog;
          }
          // lib.optionalAttrs (adminEnabled && cfg.admin.capacitySnapshot != null) {
            COGNEE_ADMIN_CAPACITY_SNAPSHOT = cfg.admin.capacitySnapshot;
          }
          // lib.optionalAttrs pg.enable postgresEnvironment;
          script = ''
              set -euo pipefail
            ${lib.optionalString (cfg.secretsFile != null) ''
              if [[ ! -r ${lib.escapeShellArg cfg.secretsFile} ]]; then
                echo 'Cognee runtime secrets file is unreadable.' >&2
                exit 1
              fi
            ''}
              ${lib.optionalString pg.enable ''
                export DB_PASSWORD
                DB_PASSWORD="$(/bin/cat ${lib.escapeShellArg passwordFile})"
                export VECTOR_DB_PASSWORD="$DB_PASSWORD"

                for attempt in {1..20}; do
                  if PGPASSWORD="$DB_PASSWORD" PGCONNECT_TIMEOUT=2 \
                    ${postgres}/bin/psql -XAt -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USERNAME" \
                      -d "$DB_NAME" -c 'SELECT 1' >/dev/null 2>&1; then
                    break
                  fi
                  if [[ "$attempt" == 20 ]]; then
                    echo 'Cognee PostgreSQL did not accept an authenticated connection.' >&2
                    exit 1
                  fi
                  /bin/sleep 1
                done
              ''}
              exec ${
                if listenerArgs != [ ] then
                  "${cfg.package}/bin/python -I ${./backend/dual-listener.py} --port ${toString cfg.port} ${lib.escapeShellArgs listenerArgs}"
                else
                  "${cfg.package}/bin/uvicorn cognee.api.client:app --host 127.0.0.1 --port ${toString cfg.port} --workers 1 --timeout-graceful-shutdown 10"
              } \
                ${lib.optionalString (
                  cfg.secretsFile != null
                ) "--env-file ${lib.escapeShellArg cfg.secretsFile}"}
          '';
          serviceConfig = daemon appUser "${cfg.stateDirectory}/cognee.log" // {
            WorkingDirectory = cfg.stateDirectory;
          };
        };
      }
      {
        # Listed even with no readers, so that emptying the list deletes the group.
        users.knownGroups = [ logGroup ];
      }
      (lib.mkIf (cfg.logs.readers != [ ]) {
        users.groups.${logGroup} = {
          gid = cfg.logs.gid;
          members = cfg.logs.readers;
          description = "Read access to the Cognee service logs";
        };
        # After the jobs are loaded. A log that does not exist yet is created
        # as its job would create it, so the grant has a file to attach to.
        # Grants are re-applied on every activation: a log that is deleted
        # and recreated by its job loses its ACL until the next one.
        system.activationScripts.postActivation.text = lib.mkOrder 1950 ''
          cognee_log_grant() {
            /bin/chmod -a "group:${logGroup} allow $2" "$1" 2>/dev/null || true
            /bin/chmod +a "group:${logGroup} allow $2" "$1" \
              || echo "cognee: could not let ${logGroup} $2 $1" >&2
          }
          ${lib.concatMapStrings (log: ''
            ${lib.concatMapStrings (dir: ''
              cognee_log_grant ${lib.escapeShellArg dir} search
            '') log.dirs}
            if [[ ! -e ${lib.escapeShellArg log.file} ]]; then
              /usr/bin/install -m 0600 -o ${log.owner} -g ${log.ownerGroup} /dev/null ${lib.escapeShellArg log.file}
            fi
            cognee_log_grant ${lib.escapeShellArg log.file} read
          '') logFiles}
        '';
      })
      {
        # Listed even with no operators, so that emptying the list deletes the group.
        users.knownGroups = [ adminGroup ];
      }
      (lib.mkIf adminEnabled {
        users.groups.${adminGroup} = {
          gid = cfg.admin.gid;
          members = cfg.admin.operators;
          description = "Cognee operators: the admin socket";
        };
        # Only _cognee writes here and only the operators pass through, so the
        # socket's group (inherited from the directory) is the whole grant.
        system.activationScripts.launchd.text = lib.mkBefore ''
          test ! -L ${adminDir} || exit 1
          /usr/bin/install -d -m 0750 -o ${appUser} -g ${adminGroup} ${adminDir} || exit 1
        '';
        environment.systemPackages = [ cogneeAdmin ];
        # Operators read and write Cognee's state: an ACL entry on every
        # directory, inherited by what is created in it later, and one on
        # every existing file. Applied once, when the state directory lacks
        # the entry; directories go deepest first, so the top one is marked
        # only when the rest is done. A file moved in from outside the tree
        # does not inherit it: `sudo chmod -a` the top directory's entry and
        # activate again to re-apply.
        system.activationScripts.postActivation.text = lib.mkOrder 1960 ''
          cognee_state=${lib.escapeShellArg cfg.stateDirectory}
          if [[ -d "$cognee_state" ]] && ! /bin/ls -led "$cognee_state" | /usr/bin/grep -q 'group:${adminGroup} allow'; then
            /usr/bin/find "$cognee_state" -type f -exec /bin/chmod +a \
                "group:${adminGroup} allow read,write,append,readattr,writeattr,readextattr,writeextattr,readsecurity" {} + \
              && /usr/bin/find -d "$cognee_state" -type d -exec /bin/chmod +a \
                "group:${adminGroup} allow list,add_file,search,add_subdirectory,delete_child,readattr,writeattr,readextattr,writeextattr,readsecurity,file_inherit,directory_inherit" {} + \
              || echo "cognee: could not give ${adminGroup} the state directory" >&2
          fi
        '';
      })
      (lib.mkIf capacityEnabled {
        system.activationScripts.launchd.text = lib.mkBefore ''
          test ! -L ${capacityApiSocketDir} || exit 1
          /usr/bin/install -d -m 0755 -o ${appUser} -g ${group} ${capacityApiSocketDir} || exit 1
        '';
      })
      (lib.mkIf (cfg.secretsFile != null) {
        # sops-nix installs its runtime files at order 1500. The receipt under
        # /var/run records what was last handed to launchd, even after a failed activation.
        system.activationScripts.postActivation.text = lib.mkOrder 1900 ''
          (
            set -euo pipefail
            umask 077
            cognee_receipt=/var/run/cognee-secrets.sha256
            cognee_digest=$(/usr/bin/shasum -a 256 < ${lib.escapeShellArg cfg.secretsFile})
            if [[ -f "$cognee_receipt" && "$(<"$cognee_receipt")" == "$cognee_digest" ]]; then
              exit 0
            fi

            # KeepAlive starts a new process after Cognee drains its work on SIGTERM.
            /bin/launchctl kill SIGTERM ${cogneeJob} 2>/dev/null || /bin/launchctl kickstart ${cogneeJob}

            cognee_receipt_tmp=$(/usr/bin/mktemp "$cognee_receipt.XXXXXX")
            trap '/bin/rm -f "$cognee_receipt_tmp"' EXIT
            printf '%s\n' "$cognee_digest" > "$cognee_receipt_tmp"
            /bin/mv -f "$cognee_receipt_tmp" "$cognee_receipt"
          )
        '';
      })
      (lib.mkIf pg.enable {
        users.knownUsers = [ pgUser ];
        users.users.${pgUser} = mkUser pg.uid "${pg.stateDirectory}/cluster";
        system.activationScripts.launchd.text = lib.mkBefore ''
            cognee_pg_state=${lib.escapeShellArg pg.stateDirectory}
          /usr/bin/install -d -m 0750 -o root -g ${group} "$cognee_pg_state" || exit 1
          /usr/bin/install -d -m 0700 -o ${pgUser} -g ${group} "$cognee_pg_state/cluster" || exit 1
            if [[ ! -s "$cognee_pg_state/password" ]]; then
              if [[ -e "$cognee_pg_state/cluster/data/PG_VERSION" ]]; then
                echo 'Restore the Cognee PostgreSQL password file for the existing cluster.' >&2
                exit 1
              fi
              (
                set -euo pipefail
                password_tmp="$(/usr/bin/mktemp "$cognee_pg_state/password.XXXXXX")"
                trap '/bin/rm -f "$password_tmp"' EXIT
                ${pkgs.openssl}/bin/openssl rand -hex 32 > "$password_tmp"
                /usr/sbin/chown root:${group} "$password_tmp"
                /bin/chmod 0440 "$password_tmp"
                /bin/mv -f "$password_tmp" "$cognee_pg_state/password"
              ) || exit 1
            fi
        '';
        launchd.daemons.cognee-postgresql = {
          command = "${postgresLauncher}/bin/cognee-postgresql";
          environment = {
            COGNEE_PG_STATE = pg.stateDirectory;
            COGNEE_PG_PORT = pgPort;
            LC_ALL = "C";
          };
          serviceConfig = daemon pgUser "${pg.stateDirectory}/cluster/cognee-postgresql.log" // {
            WorkingDirectory = "${pg.stateDirectory}/cluster";
          };
        };
      })
      (lib.mkIf ui.enable {
        users.knownUsers = [ uiUser ];
        users.knownGroups = [ uiUser ];
        users.groups.${uiUser}.gid = ui.uid;
        users.users.${uiUser} = mkUser ui.uid uiState // {
          gid = ui.uid;
        };
        system.activationScripts.launchd.text = lib.mkBefore ''
          /usr/bin/install -d -m 0700 -o ${uiUser} -g ${uiUser} ${lib.escapeShellArg uiState} || exit 1
        '';
        launchd.daemons.cognee-frontend = {
          command = "${lib.getExe ui.package}";
          environment = {
            HOME = uiState;
            HOSTNAME = "127.0.0.1";
            PORT = toString ui.port;
            COGNEE_BACKEND_URL = httpsOrigin;
            COGNEE_INTERNAL_BACKEND_URL = "http://${apiAddress}";
          };
          serviceConfig = daemon uiUser "${uiState}/cognee-frontend.log" // {
            GroupName = uiUser;
            WorkingDirectory = uiState;
          };
        };
      })
    ]
  );
}
