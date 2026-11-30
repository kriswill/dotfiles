# Cognee memory keys for the coordinating agents and their workers on
# nebula (all run as k). Each key's sessions enable the cognee-memory plugin
# in their own project settings and point COGNEE_ENV_FILE at the file
# rendered here: one dotenv line with that principal's API key.
#
#   coordinators   every coordinating session (coordinator, a2a and suite
#                  homes) and the coordinator project's workers: one shared
#                  memory across projects, plus read on every project's
#                  knowledge dataset
#   worker-wowdps  workers of every wowdps project (suite, wowdps, replay,
#                  editors): the shared wowdps workers' memory
#   worker-a2a     workers of the a2a projects: the a2a workers' memory
#
# Grants live on mini's Cognee and are provisioned by its cognee-manager;
# this file only delivers the keys. Same mechanism as the dotfiles key
# (modules/nixos/dotfiles-cognee.nix): sops-nix decrypts each file with
# nebula's key and renders /run/secrets/rendered/cognee-<name>.env, owned by
# k, mode 0400, on tmpfs. Separate files so a launcher can expose one key
# to its workers and hide the rest. A key stays off until its ciphertext is
# tracked. Several keys under one HOME need the patched plugin (one uploader
# per key); upstream cognee-memory 1.8.14 delivers only one key's captures.
let
  keys = [
    "coordinators"
    "worker-wowdps"
    "worker-a2a"
  ];
  sopsFile = name: ./cognee-${name}.yaml;
  present = builtins.filter (name: builtins.pathExists (sopsFile name)) keys;
in
{
  configurations.nixos.nebula.module =
    { config, lib, ... }:
    {
      sops.secrets = lib.listToAttrs (
        map (name: lib.nameValuePair "cognee-${name}-api-key" { sopsFile = sopsFile name; }) present
      );
      sops.templates = lib.listToAttrs (
        map (
          name:
          lib.nameValuePair "cognee-${name}.env" {
            owner = "k";
            mode = "0400";
            content = ''
              COGNEE_API_KEY="${config.sops.placeholder."cognee-${name}-api-key"}"
            '';
          }
        ) present
      );
    };
}
