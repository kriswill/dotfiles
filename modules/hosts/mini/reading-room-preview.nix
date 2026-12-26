# Previews of finished HTML pages, beside the Reading Room and apart from it:
# other folders, another program, another account and another address,
# https://preview.mini.home.lan. There is no sign-in: any device on the home
# LAN, and any program on mini, can read a preview, so nothing private goes
# here. docs.mini.home.lan keeps its own sign-in.
#
# Two processes serve a page. mini's shared Caddy (flakes/caddy) has the
# address, the certificate, the networks and the headers. It never opens a
# preview file: k can put a link in the served folder, a file server follows
# links, and _caddy can read the LAN CA's private key and the Reading Room's
# pages. So a second, small Caddy reads the files and answers on a socket, as an
# account that can read them, its own web/ folder and otherwise only what
# everyone on mini can. Keep nothing private in web/: a link can show it.
#
# A preview's scripts run, so the browser must treat every page as a stranger:
# the `sandbox` policy below gives each one an origin of its own, without
# storage, cookies, service workers, windows, forms or requests. No header here
# stops a script from sending data out through WebRTC, in the host name of a
# preconnect or dns-prefetch link, or by moving its own tab, so preview only
# pages with trusted scripts.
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
      user = "_reading-room-preview";
      caddy = config.services.caddy.package;
      socket = "${root}/web/pages.sock";

      # Formatted and adapted at build time, as the shared Caddy's file is.
      # Mode 0220: _caddy connects through the folder's group, nobody else.
      # `hide .*` looks at the whole path, so never move the root below a folder
      # whose name starts with a dot: every page would be a 404.
      caddyfile =
        pkgs.runCommand "reading-room-preview-Caddyfile"
          {
            nativeBuildInputs = [ caddy ];
            text = ''
              {
                admin off
                auto_https off
                persist_config off
                log {
                  level ERROR
                }
              }

              http:// {
                bind unix/${socket}|0220
                root * ${root}/site/live
                file_server {
                  hide .*
                }
              }
            '';
            passAsFile = [ "text" ];
          }
          ''
            export HOME=$TMPDIR XDG_DATA_HOME=$TMPDIR XDG_CONFIG_HOME=$TMPDIR
            caddy fmt - < "$textPath" > "$out"
            caddy adapt --config "$out" --adapter caddyfile > /dev/null
          '';
    in
    {
      # 461 is free on mini (Cognee and Caddy hold 451-457, the Nix cache 460).
      users = {
        knownUsers = [ user ];
        knownGroups = [ user ];
        groups.${user}.gid = 461;
        users.${user} = {
          uid = 461;
          gid = 461;
          home = "/var/empty";
          shell = "/usr/bin/false";
          description = "Reading Room previews";
          isHidden = true;
        };
      };

      # The parent stays root's, so k cannot swap a folder below it for a link
      # that activation would then follow as root. New files take their
      # folder's group on macOS: that is how the web account reads a page, and
      # how _caddy reaches the socket.
      system.activationScripts.launchd.text = lib.mkBefore ''
        # --- reading-room-preview: what is prepared, the records and the pages ---
        /usr/bin/install -d -o root -g wheel -m 0755 ${root} || exit 1
        /usr/bin/install -d -o k -g staff -m 0700 ${root}/inbox ${root}/state ${root}/app || exit 1
        /usr/bin/install -d -o k -g ${user} -m 0750 ${root}/site || exit 1
        /usr/bin/install -d -o ${user} -g _caddy -m 0750 ${root}/web || exit 1
      '';

      launchd.daemons.reading-room-preview-web = {
        script = "exec ${lib.getExe caddy} run --config ${caddyfile} --adapter caddyfile";
        environment = {
          HOME = "${root}/web";
          XDG_DATA_HOME = "${root}/web";
          XDG_CONFIG_HOME = "${root}/web";
        };
        serviceConfig = {
          UserName = user;
          GroupName = user;
          RunAtLoad = true;
          KeepAlive = true;
          ThrottleInterval = 10;
          # Opened as the account, which cannot create a file in /var/log.
          StandardErrorPath = "${root}/web/web.log";
        };
      };

      # Takes expired previews away, and every preview if it cannot tell which
      # have expired. Quiet only while there is nothing to expire: a release that
      # is missing later must show in the log. Runs at load too: a preview may
      # have expired while the machine was off.
      launchd.daemons.reading-room-preview-sweep = {
        script = ''
          cd ${root} || exit 1
          [ -d site/live ] || exit 0
          [ -e app/live/preview.ts ] || { echo "No release in app/live: previews do not expire." >&2; exit 1; }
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
        # The only gate. Not the work VLAN, which modules/darwin/caddy.nix
        # allows by default.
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
        '';
        upstream = "unix/${socket}";
      };
    };
}
