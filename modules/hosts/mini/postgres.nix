# mini's one PostgreSQL server (modules/darwin/postgres.nix), shared by its
# services. Kris administers it from his own account: `psql -U postgres`
# finds the socket through PGHOST. Each service declares its role and
# database beside its own configuration (Cognee's in ./cognee.nix).
{
  configurations.darwin.mini.module = {
    services.postgres = {
      enable = true;
      admins = [ "k" ];
    };
  };
}
