# The Reading Room: a private library of finished pages, published as plain
# files and served by mini's shared Caddy (flakes/caddy) at
# https://docs.mini.home.lan, behind one reader sign-in and for loopback and
# the home LAN only. The tools that publish run as k and never face the
# network. Caddy serves `site/current`, the live edition, and nothing else; its
# account can also read the older editions beside it, so serve no other folder.
#
# The site is declared only while the sign-in's sops file is tracked, so it is
# never served without one. That file must hold a bcrypt hash: Caddy refuses to
# start at all when a basic_auth hash is missing, empty or no hash at all, and
# every other site on mini goes down with it. Deliver a new secret in a switch
# of its own first (knowledge/modules/mini-reading-room.md).
{
  configurations.darwin.mini.module =
    { config, lib, ... }:
    let
      sopsFile = ./reading-room.yaml;
      haveReader = builtins.pathExists sopsFile;
      root = "/var/lib/reading-room";
    in
    {
      # The parent stays root's, so k cannot swap a folder below it for a link
      # that activation would then follow as root. New files take their
      # folder's group on macOS, which is how _caddy reads an edition.
      system.activationScripts.launchd.text = lib.mkBefore ''
        # --- reading-room: the library, the published site and the tools ---
        /usr/bin/install -d -o root -g wheel -m 0755 ${root} || exit 1
        /usr/bin/install -d -o k -g staff -m 0700 ${root}/library ${root}/app || exit 1
        /usr/bin/install -d -o k -g _caddy -m 0750 ${root}/site || exit 1
      '';

      sops.secrets.reading-room-reader = lib.mkIf haveReader {
        inherit sopsFile;
        owner = "_caddy";
        group = "_caddy";
        mode = "0400";
      };

      services.caddy.sites.reading-room = lib.mkIf haveReader {
        hostNames = [ "docs.mini.home.lan" ];
        # Not the work VLAN, which modules/darwin/caddy.nix allows by default.
        allowedNetworks = [
          "127.0.0.0/8"
          "::1/128"
          "192.168.0.0/24"
        ];
        extraConfig = ''
          header {
            Content-Security-Policy "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
            X-Content-Type-Options nosniff
            Referrer-Policy no-referrer
            Cache-Control "private, no-cache"
          }
          basic_auth {
            reader {file.${config.sops.secrets.reading-room-reader.path}}
          }
          root * ${root}/site/current
          file_server
        '';
      };
    };
}
