# mini's one PostgreSQL server (modules/darwin/postgres.nix), shared by its
# services. Kris administers it from his own account: `psql` logs in as the
# k role (a superuser) through the socket that PGHOST names, and
# `psql -U postgres` as the superuser itself. Each service declares its
# role and database beside its own configuration (Cognee's in ./cognee.nix).
#
# Other machines on the home LAN log in over TLS at pg.mini.home.lan (or
# mini.home.lan) with a role's password, from modules/hosts/postgres-roles.yaml;
# the certificate comes from the LAN CA that Caddy's sites use, so clients
# already trust it. k and nebula get `psql service=mini` from
# postgres-client.nix.
{
  configurations.darwin.mini.module =
    { config, lib, ... }:
    let
      roleSecrets = ../postgres-roles.yaml;
      haveRoleSecrets = builtins.pathExists roleSecrets;
    in
    {
      sops.secrets.postgres-role-k = lib.mkIf haveRoleSecrets {
        sopsFile = roleSecrets;
        key = "k";
        owner = "_postgres";
        mode = "0400";
      };

      services.postgres = {
        enable = true;
        admins = [ "k" ];
        allowedNetworks = [ "192.168.0.0/24" ]; # home LAN
        tls = {
          hostNames = [
            "pg.mini.home.lan"
            "mini.home.lan"
          ];
          caCertificate = ../../../lib/cognee-root.crt;
          caKeyFile = config.sops.secrets.caddy-ca-root-key.path;
        };
        roles.k = {
          superuser = true;
          osUsers = [ "k" ];
          passwordFile = lib.mkIf haveRoleSecrets config.sops.secrets.postgres-role-k.path;
        };
      };
    };
}
