# Private previews of finished HTML pages, beside the Reading Room and apart
# from it: other folders, another program and another address,
# https://preview.mini.home.lan. The Reading Room's reader signs in here too.
#
# A preview's scripts run, so the browser must treat every page as a stranger:
# the `sandbox` policy below gives each one an origin of its own, without
# storage, cookies, service workers, windows, forms or requests. WebRTC is the
# known gap: no header stops it, so preview only pages with trusted scripts.
# Keep the headers as docs/previews.md in the Reading Room's repository has
# them; never add `allow-same-origin`, and never serve previews from
# docs.mini.home.lan.
{
  configurations.darwin.mini.module =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      root = "/var/lib/reading-room-preview";
      reader = config.sops.secrets.reading-room-reader.path;
    in
    lib.mkIf (builtins.pathExists ./reading-room.yaml) {
      # The parent stays root's, so k cannot swap a folder below it for a link
      # that activation would then follow as root. New files take their
      # folder's group on macOS, which is how _caddy reads a page.
      system.activationScripts.launchd.text = lib.mkBefore ''
        # --- reading-room-preview: what is prepared, the records and the pages ---
        /usr/bin/install -d -o root -g wheel -m 0755 ${root} || exit 1
        /usr/bin/install -d -o k -g staff -m 0700 ${root}/inbox ${root}/state ${root}/app || exit 1
        /usr/bin/install -d -o k -g _caddy -m 0750 ${root}/site || exit 1
      '';

      # Takes expired previews away, and every preview if it cannot tell which
      # have expired. Idle until a release and its folders exist. Runs at load
      # too: a preview may have expired while the machine was off.
      launchd.daemons.reading-room-preview-sweep = {
        script = ''
          cd ${root} || exit 1
          [ -e app/live/preview.ts ] && [ -d site/live ] || exit 0
          exec ${pkgs.bun}/bin/bun --no-install --no-env-file app/live/preview.ts sweep --root ${root}
        '';
        serviceConfig = {
          UserName = "k";
          RunAtLoad = true;
          StartInterval = 300;
          ProcessType = "Background";
          # Opened as k, who cannot create a file in /var/log.
          StandardErrorPath = "/Users/k/Library/Logs/reading-room-preview-sweep.log";
        };
      };

      services.caddy.sites.reading-room-preview = {
        hostNames = [ "preview.mini.home.lan" ];
        # Not the work VLAN, which modules/darwin/caddy.nix allows by default.
        allowedNetworks = [
          "127.0.0.0/8"
          "::1/128"
          "192.168.0.0/24"
        ];
        extraConfig = ''
          header {
            Content-Security-Policy "sandbox allow-scripts; default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:; font-src data:; media-src data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
            X-Content-Type-Options nosniff
            Referrer-Policy no-referrer
            Cache-Control "private, no-store"
            Cross-Origin-Resource-Policy same-origin
          }
          basic_auth {
            reader {file.${reader}}
          }
          root * ${root}/site/live
          file_server {
            hide .*
          }
        '';
      };
    };
}
