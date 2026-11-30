# The Cognee project's memory key, for the Claude Code sessions that maintain
# the Cognee forks (kriswill/cognee, kriswill/cognee-integrations). Their
# project settings point the cognee-memory plugin's COGNEE_ENV_FILE at the
# file rendered here: one dotenv line holding the API key of
# cognee@mini.home.lan, which owns the `cognee` dataset on mini's Cognee and
# reads `dotfiles-knowledge`.
#
# sops-nix decrypts modules/hosts/cognee-cognee.yaml with the host key and
# renders the file on activation, owned by k and mode 0400, under /run
# (tmpfs), so the plaintext never sits on disk. The path is the same on both
# OSes. Same mechanism as the dotfiles key (dotfiles-cognee.nix).
#
# On only while the ciphertext is tracked (flakes see nothing else).
# Darwin twin: modules/darwin/cognee-cognee.nix.
{
  flake.modules.nixos.cognee-cognee =
    { config, lib, ... }:
    lib.mkIf (builtins.pathExists ../hosts/cognee-cognee.yaml) {
      sops.secrets.cognee-cognee-api-key.sopsFile = ../hosts/cognee-cognee.yaml;
      sops.templates."cognee-cognee.env" = {
        owner = "k";
        mode = "0400";
        content = ''
          COGNEE_API_KEY="${config.sops.placeholder.cognee-cognee-api-key}"
        '';
      };
    };
}
