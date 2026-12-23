# The Cognee API key of advisor@mini.home.lan, on the personal hosts only:
# the same three that .sops.yaml encrypts modules/hosts/cognee-advisor.yaml to.
# sops-nix decrypts it with the host key and renders
# /run/secrets/rendered/cognee-advisor.env, one COGNEE_API_KEY= line owned by k,
# mode 0400: the form the cognee-memory plugin's COGNEE_ENV_FILE takes, as
# for the other project keys (modules/darwin/cognee-cognee.nix).
let
  advisor =
    { config, ... }:
    {
      sops.secrets.cognee-advisor-api-key.sopsFile = ./hosts/cognee-advisor.yaml;
      sops.templates."cognee-advisor.env" = {
        owner = "k";
        mode = "0400";
        content = ''
          COGNEE_API_KEY="${config.sops.placeholder.cognee-advisor-api-key}"
        '';
      };
    };
in
{
  configurations = {
    nixos.nebula.module = advisor;
    darwin = {
      k.module = advisor;
      mini.module = advisor;
    };
  };
}
