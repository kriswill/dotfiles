# A PostgreSQL client for mini's shared server (modules/darwin/postgres.nix):
# psql and pg_dump, a service entry so `psql service=mini` connects as k to
# pg.mini.home.lan over TLS verified against the LAN CA (lib/cognee-root.crt),
# and the k role's password in a pgpass file. sops-nix decrypts
# modules/hosts/postgres-roles.yaml with the host key and renders the file
# under /run, owned by the primary user and mode 0400.
#
# Host-selective: flip `programs.postgres-client.enable` in a host's
# default.nix and make that host a recipient of the file in .sops.yaml. Off
# until the ciphertext is tracked. NixOS twin: modules/nixos/postgres-client.nix.
{
  flake.modules.darwin.postgres-client =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      options.programs.postgres-client.enable = lib.mkEnableOption "psql and a login to mini's shared PostgreSQL";

      config =
        lib.mkIf
          (config.programs.postgres-client.enable && builtins.pathExists ../hosts/postgres-roles.yaml)
          {
            sops.secrets.postgres-role-k = {
              sopsFile = ../hosts/postgres-roles.yaml;
              key = "k";
            };
            sops.templates.pgpass = {
              owner = config.system.primaryUser;
              mode = "0400";
              content = ''
                pg.mini.home.lan:5432:*:k:${config.sops.placeholder.postgres-role-k}
                mini.home.lan:5432:*:k:${config.sops.placeholder.postgres-role-k}
              '';
            };
            environment = {
              systemPackages = [ pkgs.postgresql_18 ];
              etc."pg_service.conf".text = ''
                [mini]
                host=pg.mini.home.lan
                port=5432
                user=k
                dbname=postgres
                sslmode=verify-full
                sslrootcert=${../../lib/cognee-root.crt}
              '';
              variables = {
                PGSERVICEFILE = "/etc/pg_service.conf";
                PGPASSFILE = config.sops.templates.pgpass.path;
              };
            };
          };
    };
}
