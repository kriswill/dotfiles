{
  configurations.darwin.mini.module =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      sopsFile = ./cognee-secrets.yaml;
      haveSecrets = builtins.pathExists sopsFile;
      capacityDir = "/var/lib/cognee-capacity";
      pageDir = "/var/lib/cognee-capacity-page";
      pageSocketDir = "/var/lib/cognee-capacity-web-socket";
      pageSocket = "${pageSocketDir}/page.sock";
      page = "${pkgs.bun}/bin/bun ${./cognee-capacity-page.js}";
      history = "/Users/k/.hermes-agent/.hermes/state/cognee-capacity/history.sqlite";
    in
    {
      # Publish aggregates only; the monitor needs no access to the private DB.
      system.activationScripts.launchd.text = lib.mkBefore ''
        /usr/bin/install -d -o _cognee -g staff -m 0750 ${capacityDir} || exit 1
        /usr/bin/install -d -o k -g _www -m 0750 ${pageDir} || exit 1
        test ! -L ${pageSocketDir} || exit 1
        /usr/bin/install -d -o _www -g _www -m 0755 ${pageSocketDir} || exit 1
      '';
      launchd.daemons.cognee-capacity-publish = {
        command = "${page} publish ${pageDir}/history.json ${history}";
        serviceConfig = {
          UserName = "k";
          RunAtLoad = true;
          StartInterval = 300;
          ProcessType = "Background";
        };
      };
      launchd.daemons.cognee-capacity-web = {
        command = "${pkgs.bun}/bin/bun --env-file=${pageDir}/viewer.env ${./cognee-capacity-page.js} serve ${pageDir}/history.json ${pageSocket} ${config.services.cognee.https.capacityApiSocket}";
        serviceConfig = {
          UserName = "_www";
          GroupName = "_www";
          RunAtLoad = true;
          KeepAlive = true;
        };
      };
      launchd.daemons.cognee-capacity = {
        # The packaged interpreter, so the sample can name the installed engine versions.
        command = "${config.services.cognee.package}/bin/python -I ${./cognee-capacity.py} ${config.services.cognee.stateDirectory} ${capacityDir}/latest.json ${config.services.postgres.package}/bin/psql ${config.services.postgres.socketDirectory}";
        serviceConfig = {
          UserName = "_cognee";
          GroupName = "_cognee";
          StartInterval = 3600;
          RunAtLoad = true;
          ProcessType = "Background";
          LowPriorityIO = true;
        };
      };
      sops.secrets = lib.mkIf haveSecrets {
        cognee-env = {
          inherit sopsFile;
          owner = "_cognee";
          mode = "0400";
        };
      };

      services.cognee = {
        enable = true;
        frontend.enable = true;
        https = {
          enable = true;
          origin = "https://cognee.mini.home.lan";
          capacitySocket = pageSocket;
        };
        secretsFile = lib.mkIf haveSecrets config.sops.secrets.cognee-env.path;
        # tail and grep the API, dashboard and database logs without sudo.
        logs.readers = [ "k" ];
        # The operator socket, for k and so for Hermes's cognee-manager
        # (`cognee-admin`): service accounts, their keys as sops ciphertext,
        # datasets created as their owners, grants and renames on datasets no
        # superuser owns. The recipients are the host keys in .sops.yaml.
        admin = {
          operators = [ "k" ];
          capacitySnapshot = "${capacityDir}/latest.json";
          recipients = {
            nebula = "age1gduheq5k8trpxduq56qt3yy6g0mveshx4h06nshccejvv6yxp4vq77m3qf";
            k = "age19lm2fsr2ugl0e2m4s84z885vluma0dlg8xv3vua72dn8zmu7paeq7tmqv2";
            mini = "age1l3xh6zwrwtlgrepvt05sjn73sd7x93my3rfjuhxtgnsj7alxx9aslwhdjw";
            soc = "age12r0fj4p0k693xl8gtedjfe84l8ny5pc0s30jqs0ln8asqxt0p4csm8dzvs";
          };
        };
        # The main database and session cache, on mini's shared PostgreSQL
        # (./postgres.nix), by peer login over its socket. Until 2026-12-01
        # they were SQLite files, whose single write lock starved the pool.
        database.url = "postgresql://cognee@/cognee?host=${config.services.postgres.socketDirectory}";
        environment = {
          EMBEDDING_PROVIDER = "fastembed";
          EMBEDDING_MODEL = "BAAI/bge-small-en-v1.5";
          # Per engine (the main database and the session cache each have
          # one): ingestion, recalls and the dashboard's polling borrow
          # connections at the same time, so up to 80 at a burst; Postgres
          # allows 200 (modules/darwin/postgres.nix). Only pool_size stay open
          # when idle. On 2026-12-01 a 4 + 4 pool deadlocked for minutes at a
          # time: every signed-in request held one connection and waited for a
          # second (fixed in the fork), and a waiter gave up only after
          # Cognee's default 360 s. A jam now clears within 60 s.
          POOL_ARGS = builtins.toJSON {
            pool_size = 10;
            max_overflow = 30;
            pool_timeout = 60;
          };
        }
        // lib.optionalAttrs haveSecrets {
          LLM_PROVIDER = "openai";
          LLM_MODEL = "openai/gpt-5.6-luna";
          GRAPH_EXTRACTOR = "llm";
        };
      };

      # Cognee's database on mini's shared PostgreSQL (./postgres.nix). The
      # server's account logs in as the cognee role over the socket, with no
      # password; vector is there for when vectors move off LanceDB. CSV
      # ingestion (dlt) creates a database per dataset, hence CREATEDB.
      services.postgres = {
        roles.cognee = {
          osUsers = [ "_cognee" ];
          createDatabases = true;
        };
        databases.cognee = {
          owner = "cognee";
          extensions = [ "vector" ];
        };
      };

      # Served by mini's shared Caddy (flakes/caddy, modules/darwin/caddy.nix)
      # at https://cognee.mini.home.lan only. The old mini.home.lan:8443 alias
      # was removed on 2026-11-29; clients use the name.
      services.caddy = {
        enable = true;
        sites.cognee = {
          hostNames = [ "cognee.mini.home.lan" ];
          extraConfig = config.services.cognee.https.caddyRoutes;
        };
      };
    };
}
