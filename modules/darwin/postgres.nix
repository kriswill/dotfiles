# One PostgreSQL server for a Mac's own services (on mini: Cognee's main
# database, Authelia later). It runs as macOS's built-in _postgres account in
# the system launchd domain, so it serves before any GUI login. nix-darwin's
# own services.postgresql cannot: it is a per-user agent, and it refuses
# ensureDatabases/ensureUsers on darwin.
#
# Services connect over the Unix socket in <stateDirectory>/run with peer
# authentication: each role names the macOS accounts that may log in as it, so
# there is no password to leak. A role with a passwordFile may also log in
# over loopback TCP with SCRAM, for a client that can't use the socket.
#
# Roles, databases and extensions are declared here and applied by
# postgres-provision: at every server start, and at each activation while the
# server runs. It creates and alters but never drops; removing a role or a
# database from the configuration leaves it for an operator to drop.
{
  flake.modules.darwin.postgres =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.postgres;
      inherit (lib) mkOption types;

      package = cfg.package.withPackages cfg.extensions;
      major = lib.versions.major cfg.package.version;
      dataDir = "${cfg.stateDirectory}/${major}";
      socketDir = "${cfg.stateDirectory}/run";
      logDir = "${cfg.stateDirectory}/log";
      provisionPath = "/etc/postgres/provision.sql";

      # Plain SQL identifiers, so names never need quoting rules in Nix.
      sqlName = types.strMatching "[a-z_][a-z0-9_]{0,62}";
      macUser = types.strMatching "[A-Za-z_][A-Za-z0-9_.-]*";

      toValue =
        v:
        if builtins.isBool v then
          (if v then "on" else "off")
        else if builtins.isInt v then
          toString v
        else
          "'${lib.replaceStrings [ "'" ] [ "''" ] v}'";
      confFile = pkgs.writeText "postgresql.conf" (
        lib.concatStrings (lib.mapAttrsToList (k: v: "${k} = ${toValue v}\n") cfg.settings)
      );

      # Peer logins: the server's own account and the admins become the
      # superuser; each role's accounts become that role.
      identFile = pkgs.writeText "pg_ident.conf" (
        lib.concatMapStrings (u: "local ${u} postgres\n") ([ "_postgres" ] ++ cfg.admins)
        + lib.concatStrings (
          lib.mapAttrsToList (role: r: lib.concatMapStrings (u: "local ${u} ${role}\n") r.osUsers) cfg.roles
        )
      );
      hbaFile = pkgs.writeText "pg_hba.conf" ''
        # TYPE  DATABASE  USER  ADDRESS       METHOD
        local   all       all                 peer map=local
        host    all       all   127.0.0.1/32  scram-sha-256
        host    all       all   ::1/128       scram-sha-256
      '';

      # Runs as the superuser over the socket. Declared state wins on each
      # run: login and attributes, password or none, database owner and
      # CONNECT, extensions (updated after a package upgrade).
      provisionSql = pkgs.writeText "provision.sql" (
        ''
          \set ON_ERROR_STOP on
          -- Keep ALTER ROLE ... PASSWORD out of the server log.
          SET log_statement = 'none';
          SET log_min_duration_statement = -1;
          SET client_min_messages = warning;
        ''
        + lib.concatStrings (
          lib.mapAttrsToList (role: r: ''
            SELECT 'CREATE ROLE ${role}' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = '${role}') \gexec
            ALTER ROLE ${role} LOGIN NOSUPERUSER ${
              if r.createDatabases then "CREATEDB" else "NOCREATEDB"
            } NOCREATEROLE NOREPLICATION NOBYPASSRLS;
            ${
              if r.passwordFile == null then
                "ALTER ROLE ${role} PASSWORD NULL;"
              else
                ''
                  \set password `/bin/cat ${lib.escapeShellArg r.passwordFile}`
                  ALTER ROLE ${role} PASSWORD :'password';
                  \unset password''
            }
          '') cfg.roles
        )
        + lib.concatStrings (
          lib.mapAttrsToList (db: d: ''
            SELECT 'CREATE DATABASE ${db} OWNER ${d.owner}' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '${db}') \gexec
            ALTER DATABASE ${db} OWNER TO ${d.owner};
            REVOKE CONNECT, TEMPORARY ON DATABASE ${db} FROM PUBLIC;
          '') cfg.databases
        )
        + lib.concatStrings (
          lib.mapAttrsToList (
            db: d:
            lib.optionalString (d.extensions != [ ]) (
              ''
                \connect ${db}
                SET client_min_messages = warning;
              ''
              + lib.concatMapStrings (e: ''
                CREATE EXTENSION IF NOT EXISTS "${e}";
                ALTER EXTENSION "${e}" UPDATE;
              '') d.extensions
            )
          ) (cfg.databases // { postgres.extensions = cfg.adminExtensions; })
        )
      );

      provision = pkgs.writeShellApplication {
        name = "postgres-provision";
        runtimeInputs = [ package ];
        # POSTGRES_PROVISION_SQL points a test run at an unpublished file.
        text = ''
          exec psql -X -q -h ${lib.escapeShellArg socketDir} -p ${toString cfg.port} \
            -U postgres -d postgres -f "''${POSTGRES_PROVISION_SQL:-${provisionPath}}"
        '';
      };

      launcher = pkgs.writeShellApplication {
        name = "postgres-launcher";
        runtimeInputs = [
          package
          pkgs.coreutils
        ];
        text = ''
          data_dir=${lib.escapeShellArg dataDir}
          socket_dir=${lib.escapeShellArg socketDir}
          umask 077

          if [[ ! -s "$data_dir/PG_VERSION" ]]; then
            if [[ -e "$data_dir" ]]; then
              echo "postgres: $data_dir exists but has no PG_VERSION; not initialising over it." >&2
              exit 1
            fi
            staging=$(mktemp -d ${lib.escapeShellArg cfg.stateDirectory}/init.XXXXXX)
            trap 'rm -rf -- "$staging"' EXIT
            initdb -D "$staging" --username=postgres --auth-local=peer \
              --auth-host=scram-sha-256 --encoding=UTF8 --locale=C
            mv -- "$staging" "$data_dir"
            trap - EXIT
          fi
          # The configuration is declared, not edited in place.
          ln -sfn ${confFile} "$data_dir/postgresql.conf"

          postgres -D "$data_dir" &
          postgres_pid=$!
          # launchd stops with SIGTERM, which PostgreSQL takes as a smart
          # shutdown that waits for every client to leave. Ask for a fast one.
          stop_postgres() {
            kill -INT "$postgres_pid" 2>/dev/null || true
            wait "$postgres_pid" || true
            exit 0
          }
          trap stop_postgres HUP INT TERM

          for _ in $(seq 1 120); do
            pg_isready -q -h "$socket_dir" -p ${toString cfg.port} && break
            kill -0 "$postgres_pid" 2>/dev/null || break
            sleep 0.5
          done
          if ! ${provision}/bin/postgres-provision; then
            echo 'postgres: provisioning failed; the server keeps running.' >&2
          fi
          wait "$postgres_pid"
        '';
      };
    in
    {
      options.services.postgres = {
        enable = lib.mkEnableOption "a shared PostgreSQL server in the system launchd domain";
        package = lib.mkPackageOption pkgs "postgresql_18" { };
        extensions = mkOption {
          type = types.functionTo (types.listOf types.package);
          default = ps: [ ps.pgvector ];
          defaultText = lib.literalExpression "ps: [ ps.pgvector ]";
          description = "Extension packages beyond contrib (which the package already ships), for package.withPackages.";
        };
        port = mkOption {
          type = types.port;
          default = 5432;
          description = "Port for loopback TCP; also names the Unix socket (.s.PGSQL.<port>).";
        };
        listenAddresses = mkOption {
          type = types.listOf types.str;
          default = [
            "127.0.0.1"
            "::1"
          ];
          description = "TCP addresses to listen on; only roles with a passwordFile can log in over TCP.";
        };
        stateDirectory = mkOption {
          type = types.strMatching "/[a-zA-Z0-9_./-]+";
          default = "/var/lib/postgres";
          description = "Holds <major>/ (the cluster), run/ (the socket directory clients use as their host) and log/.";
        };
        socketDirectory = mkOption {
          type = types.str;
          readOnly = true;
          default = socketDir;
          description = "The Unix socket directory: a client's host, e.g. DB_HOST.";
        };
        admins = mkOption {
          type = types.listOf macUser;
          default = [ ];
          example = [ "k" ];
          description = "macOS accounts that may log in as the postgres superuser over the socket (psql -U postgres), and read the server log.";
        };
        adminExtensions = mkOption {
          type = types.listOf types.str;
          default = [ "pg_stat_statements" ];
          description = "Extensions created in the postgres database, for admins.";
        };
        roles = mkOption {
          default = { };
          description = "Login roles for services. Never superusers; an admin grants anything beyond owning their database.";
          type = types.attrsOf (
            types.submodule {
              options = {
                osUsers = mkOption {
                  type = types.listOf macUser;
                  default = [ ];
                  description = "macOS accounts that may log in as this role over the socket.";
                };
                createDatabases = mkOption {
                  type = types.bool;
                  default = false;
                  description = "Whether the role may create databases (CREATEDB); it owns those it creates.";
                };
                passwordFile = mkOption {
                  type = types.nullOr (types.strMatching "/[^'\"`$\\\\]*");
                  default = null;
                  description = "File holding a password for loopback TCP logins; it must be readable by _postgres. Without one the role has no password.";
                };
              };
            }
          );
        };
        databases = mkOption {
          default = { };
          description = "Databases, each owned by a declared role; only its owner (and superusers) may connect.";
          type = types.attrsOf (
            types.submodule {
              options = {
                owner = mkOption {
                  type = sqlName;
                  description = "The role that owns the database.";
                };
                extensions = mkOption {
                  type = types.listOf types.str;
                  default = [ ];
                  example = [ "vector" ];
                  description = "Extensions to create in this database.";
                };
              };
            }
          );
        };
        settings = mkOption {
          default = { };
          description = "postgresql.conf settings; these defaults suit a 16 GB Mac that runs other services.";
          type = types.submodule {
            freeformType = types.attrsOf (
              types.oneOf [
                types.bool
                types.int
                types.str
              ]
            );
          };
        };
      };

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = !config.services.postgresql.enable;
            message = "services.postgres replaces nix-darwin's services.postgresql; enable only one.";
          }
          {
            assertion = builtins.all (r: builtins.match "[a-z_][a-z0-9_]{0,62}" r != null) (
              builtins.attrNames cfg.roles ++ builtins.attrNames cfg.databases
            );
            message = "services.postgres: role and database names must be plain lower-case SQL identifiers.";
          }
          {
            assertion = builtins.all (d: cfg.roles ? ${d.owner}) (builtins.attrValues cfg.databases);
            message = "services.postgres: every database's owner must be a declared role.";
          }
          {
            assertion = builtins.all (e: builtins.match "[a-z0-9_-]+" e != null) (
              cfg.adminExtensions ++ lib.concatMap (d: d.extensions) (builtins.attrValues cfg.databases)
            );
            message = "services.postgres: extension names are lower-case letters, digits, _ and -.";
          }
          {
            assertion = !(cfg.roles ? postgres) && !(cfg.databases ? postgres);
            message = "services.postgres: postgres is the superuser and its database; don't declare it.";
          }
        ];

        services.postgres.settings = lib.mapAttrs (_: lib.mkDefault) {
          listen_addresses = lib.concatStringsSep "," cfg.listenAddresses;
          inherit (cfg) port;
          unix_socket_directories = socketDir;
          hba_file = "${hbaFile}";
          ident_file = "${identFile}";
          # Settings live in this file only, not in postgresql.auto.conf.
          allow_alter_system = false;
          password_encryption = "scram-sha-256";
          timezone = "UTC";
          log_timezone = "UTC";
          max_connections = 100;
          shared_buffers = "512MB";
          effective_cache_size = "4GB";
          work_mem = "16MB";
          maintenance_work_mem = "256MB";
          shared_preload_libraries = "pg_stat_statements";
          logging_collector = true;
          log_directory = logDir;
          log_filename = "postgresql-%a.log";
          log_rotation_age = "1d";
          log_rotation_size = 0;
          log_truncate_on_rotation = true;
          log_line_prefix = "%m [%p] %q%u@%d ";
          log_lock_waits = true;
          log_min_duration_statement = 2000;
        };

        environment = {
          systemPackages = [
            package
            provision
          ];
          etc."postgres/provision.sql".source = provisionSql;
          # psql and pg_dump find the server without flags (psql -U postgres).
          variables = {
            PGHOST = socketDir;
            PGPORT = toString cfg.port;
          };
        };

        system.activationScripts.launchd.text = lib.mkBefore ''
          /usr/bin/install -d -m 0755 -o _postgres -g _postgres ${lib.escapeShellArg cfg.stateDirectory} || exit 1
          /usr/bin/install -d -m 0755 -o _postgres -g _postgres ${lib.escapeShellArg socketDir} || exit 1
          /usr/bin/install -d -m 0700 -o _postgres -g _postgres ${lib.escapeShellArg logDir} || exit 1
        '';

        # Admins read the log through an inherited ACL entry; the cluster's
        # own directory stays 0700 _postgres, as PostgreSQL requires.
        system.activationScripts.postActivation.text = lib.mkOrder 1970 ''
          ${lib.concatMapStrings (admin: ''
            /bin/chmod +a ${lib.escapeShellArg "user:${admin} allow list,search,read,readattr,readextattr,readsecurity,file_inherit,directory_inherit"} \
              ${lib.escapeShellArg logDir} 2>/dev/null || true
            /usr/bin/find ${lib.escapeShellArg logDir} -type f -exec /bin/chmod +a \
              ${lib.escapeShellArg "user:${admin} allow read,readattr,readextattr,readsecurity"} {} + 2>/dev/null || true
          '') cfg.admins}
          # A running server takes new roles, databases and extensions now;
          # a stopped one applies them when launchd starts it.
          if ${package}/bin/pg_isready -q -h ${lib.escapeShellArg socketDir} -p ${toString cfg.port}; then
            /usr/bin/sudo -u _postgres ${provision}/bin/postgres-provision \
              || echo 'warning: postgres provisioning failed; see the output above.' >&2
          fi
        '';

        launchd.daemons.postgres = {
          command = "${launcher}/bin/postgres-launcher";
          serviceConfig = {
            UserName = "_postgres";
            GroupName = "_postgres";
            RunAtLoad = true;
            KeepAlive = true;
            ExitTimeOut = 60;
            ThrottleInterval = 10;
            WorkingDirectory = cfg.stateDirectory;
            # Startup and launcher messages; the server logs to log/.
            StandardOutPath = "${logDir}/launcher.log";
            StandardErrorPath = "${logDir}/launcher.log";
          };
        };
      };
    };
}
