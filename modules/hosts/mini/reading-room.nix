# The Reading Room: a private library of finished pages, published as plain
# files and served by mini's shared Caddy (flakes/caddy) at
# https://docs.mini.home.lan, behind one reader sign-in and for loopback and
# the home LAN only. The tools that publish run as k and never face the
# network. Caddy serves `site/current`, the live edition, and nothing else; its
# account can also read the older editions beside it, so serve no other folder.
#
# Two steps, so a bad sign-in cannot take mini's other sites down: this makes
# the folders and delivers the sign-in secret; the site follows once Caddy has
# been seen to start with that secret.
{
  configurations.darwin.mini.module =
    { lib, ... }:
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
    };
}
