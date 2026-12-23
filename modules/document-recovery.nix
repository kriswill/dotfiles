# Declare only on personal hosts, matching the dedicated SOPS recipient set.
let
  recovery = {
    sops.secrets.document-recovery = {
      sopsFile = ./hosts/document-recovery.yaml;
      owner = "k";
      mode = "0400";
    };
  };
in
{
  configurations = {
    nixos.nebula.module = recovery;
    darwin = {
      k.module = recovery;
      mini.module = recovery;
    };
  };
}
