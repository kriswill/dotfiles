# A PostgreSQL client for mini's shared server (modules/darwin/postgres.nix):
# psql and pg_dump, a service entry so `psql service=mini` connects as k to
# pg.mini.home.lan over TLS verified against the LAN CA (lib/cognee-root.crt),
# and the k role's password in a pgpass file. sops-nix decrypts
# modules/hosts/postgres-roles.yaml with the host key and renders the file
# under /run (tmpfs), owned by k and mode 0400. ~/.pg_service.conf and
# ~/.pgpass, libpq's default paths, link to the two files, so every shell
# finds them at once: environment variables would reach only new login
# sessions, since shells in a running one inherit __NIXOS_SET_ENVIRONMENT_DONE.
# A real file already at either path is left alone.
#
# On only while the ciphertext is tracked (flakes see nothing else).
# Darwin twin: modules/darwin/postgres-client.nix.
{
  flake.modules.nixos.postgres-client =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    lib.mkIf (builtins.pathExists ../hosts/postgres-roles.yaml) {
      sops.secrets.postgres-role-k = {
        sopsFile = ../hosts/postgres-roles.yaml;
        key = "k";
      };
      sops.templates.pgpass = {
        owner = "k";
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
      };
      systemd.tmpfiles.rules = [
        "L /home/k/.pg_service.conf - - - - /etc/pg_service.conf"
        "L /home/k/.pgpass - - - - ${config.sops.templates.pgpass.path}"
      ];
    };
}
