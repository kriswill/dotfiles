# Renders a sample configuration with caddyfile.nix, then formats and adapts
# it with Caddy: the same steps the module's build runs, so a renderer change
# that breaks the Caddyfile fails `nix flake check` here first.
{ pkgs, lib }:
let
  render = import ./caddyfile.nix { inherit lib; };
  sample = render {
    ca = {
      rootCertificate = "/nonexistent/root.crt";
      rootKeyFile = "/nonexistent/root.key";
    };
    globalConfig = "";
    sites = {
      app = {
        hostNames = [ "app.example.lan" ];
        extraAddresses = [ "https://example.lan:8443" ];
        upstream = "unix//var/lib/app/app.sock";
        extraConfig = ''
          @blocked path /admin /admin/*
          respond @blocked 404
        '';
        allowedNetworks = [
          "127.0.0.0/8"
          "192.168.0.0/24"
        ];
      };
      open = {
        hostNames = [ "open.example.lan" ];
        extraAddresses = [ ];
        upstream = "127.0.0.1:9000";
        extraConfig = "";
        allowedNetworks = [ ];
      };
    };
  };
in
pkgs.runCommand "caddyfile-check"
  {
    nativeBuildInputs = [ pkgs.caddy ];
    text = sample;
    passAsFile = [ "text" ];
  }
  ''
    export HOME=$TMPDIR XDG_DATA_HOME=$TMPDIR XDG_CONFIG_HOME=$TMPDIR
    caddy fmt - < "$textPath" > Caddyfile
    caddy adapt --config Caddyfile --adapter caddyfile > adapted.json
    grep -q '"remote_ip"' adapted.json
    grep -q '"abort"' adapted.json
    cp Caddyfile "$out"
  ''
