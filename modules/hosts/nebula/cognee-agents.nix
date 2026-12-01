# Cognee memory keys for the coordinating agents and their workers on
# nebula (all run as k). Each key's sessions enable the cognee-memory plugin
# in their own project settings and point COGNEE_ENV_FILE at the file
# rendered here: one dotenv line with that principal's API key.
#
#   coordinators   every coordinating session (coordinator, a2a and suite
#                  homes): the coordinating account, which reads and writes
#                  every store
#   worker-coord   workers of the coordinator project: coord-worker, the
#                  coord store (coord workers used `coordinators` until
#                  2026-12-01; keep it until they have switched)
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
    "worker-coord"
    "worker-wowdps"
    "worker-a2a"
  ];
  sopsFile = name: ./cognee-${name}.yaml;
  present = builtins.filter (name: builtins.pathExists (sopsFile name)) keys;

  # Raw keys for the coordinator's launcher (~/.config/cognee/keys/NAME) and
  # recall clients (~/.config/recall/*.key), which point at these files. One
  # sops file per key in ./cognee-keys, written by mini's operator socket
  # (`cognee-admin issue-key ... --recipients nebula --secret-name NAME`), and
  # its one entry is named like the file. Each renders as the bare key, a
  # regular file owned by k, mode 0400, on tmpfs:
  #   - a worker key (NAME ends in -worker; the launcher publishes worker
  #     reports with it) at /run/secrets/cognee-keys/NAME. sops-nix writes a
  #     secret whose name has a slash into a subdirectory of its own
  #     (0751 root:keys), and the worker sandboxes deny that directory as a
  #     whole. The launcher needs exactly that: a regular file, not a
  #     symlink, in a directory its workers cannot read. Nothing a worker
  #     must read may be put there.
  #   - any other key (the recall readers, which sandboxed workers do read)
  #     at /run/secrets/cognee-key-NAME.
  # A new key readable by k under /run/secrets is visible to every sandboxed
  # worker unless the coordinator denies it: tell it the path before nrs.
  keyDir = ./cognee-keys;
  keyFiles =
    if builtins.pathExists keyDir then
      map (file: builtins.substring 0 (builtins.stringLength file - 5) file) (
        builtins.filter (file: builtins.match "[a-z0-9-]+[.]yaml" file != null) (
          builtins.attrNames (builtins.readDir keyDir)
        )
      )
    else
      [ ];
in
{
  configurations.nixos.nebula.module =
    { config, lib, ... }:
    {
      sops.secrets =
        lib.listToAttrs (
          map (name: lib.nameValuePair "cognee-${name}-api-key" { sopsFile = sopsFile name; }) present
        )
        // lib.listToAttrs (
          map (
            name:
            lib.nameValuePair
              (if lib.hasSuffix "-worker" name then "cognee-keys/${name}" else "cognee-key-${name}")
              {
                sopsFile = keyDir + "/${name}.yaml";
                key = name;
                owner = "k";
                mode = "0400";
              }
          ) keyFiles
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
