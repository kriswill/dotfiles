# One Caddy per Mac in front of every web app it serves on the LAN (README.md).
# Apps declare `services.caddy.sites.<name>` instead of running proxies of
# their own; each site gets its own hostnames on port 443, with certificates
# from a local CA whose root the clients already trust.
#
# Runs as _caddy. macOS lets an unprivileged process bind ports below 1024
# only on the wildcard address, so Caddy listens on every interface, and each
# site's allowedNetworks aborts clients from anywhere else.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.caddy;
  inherit (lib) mkOption types;

  user = "_caddy";
  logDirectory = "/var/log/caddy";
  caddy = lib.getExe cfg.package;
  openssl = lib.getExe pkgs.openssl;
  render = import ./caddyfile.nix { inherit lib; };

  # Formatted and adapted at build time, so a broken site fails the system
  # build rather than the running proxy.
  caddyfile =
    pkgs.runCommand "Caddyfile"
      {
        nativeBuildInputs = [ cfg.package ];
        text = render cfg;
        passAsFile = [ "text" ];
      }
      ''
        export HOME=$TMPDIR XDG_DATA_HOME=$TMPDIR XDG_CONFIG_HOME=$TMPDIR
        caddy fmt - < "$textPath" > "$out"
        caddy adapt --config "$out" --adapter caddyfile > /dev/null
      '';

  site = types.submodule {
    options = {
      hostNames = mkOption {
        type = types.listOf types.str;
        default = [ ];
        example = [ "cognee.mini.home.lan" ];
        description = "Hostnames this site answers on port 443.";
      };
      extraAddresses = mkOption {
        type = types.listOf types.str;
        default = [ ];
        example = [ "https://app.home.lan:8443" ];
        description = "Further Caddy site addresses, such as the host:port an app used before.";
      };
      upstream = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "unix//var/lib/app/app.sock";
        description = "reverse_proxy target, after extraConfig. null: extraConfig handles every request.";
      };
      extraConfig = mkOption {
        type = types.lines;
        default = "";
        description = "Caddyfile directives inside the site's route, in order, before upstream.";
      };
      allowedNetworks = mkOption {
        type = types.listOf types.str;
        default = cfg.allowedNetworks;
        defaultText = lib.literalExpression "config.services.caddy.allowedNetworks";
        description = "Client networks (CIDR) this site serves; others are aborted. Empty: any.";
      };
    };
  };
in
{
  options.services.caddy = {
    enable = lib.mkEnableOption "Caddy as this Mac's LAN HTTPS front for its web apps";
    package = lib.mkPackageOption pkgs "caddy" { };
    uid = mkOption {
      type = types.ints.positive;
      default = 455;
      description = "UID and GID of the _caddy service account.";
    };
    dataDirectory = mkOption {
      type = types.str;
      default = "/var/lib/caddy";
      description = "Caddy's state (XDG_DATA_HOME): its intermediate CA and the sites' certificates.";
    };
    ca = {
      rootCertificate = mkOption {
        type = types.nullOr (types.either types.path types.str);
        default = null;
        description = "PEM root certificate of the local CA that signs every site. Clients must trust it.";
      };
      rootKeyFile = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "/run/secrets/caddy-ca-root-key";
        description = ''
          Runtime path of that root's private key, readable by _caddy. Caddy
          creates its own intermediate from it. Without it Caddy would mint a
          root of its own that no client trusts, so sites require it.
        '';
      };
    };
    allowedNetworks = mkOption {
      type = types.listOf types.str;
      default = [ ];
      example = [
        "127.0.0.0/8"
        "192.168.0.0/24"
      ];
      description = "Client networks (CIDR) every site serves unless it sets its own. Empty: any.";
    };
    sites = mkOption {
      type = types.attrsOf site;
      default = { };
      description = "The web apps this Caddy fronts, one site block each.";
    };
    globalConfig = mkOption {
      type = types.lines;
      default = "";
      description = "Extra Caddyfile global options.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.sites == { } || (cfg.ca.rootCertificate != null && cfg.ca.rootKeyFile != null);
        message = "services.caddy.sites need services.caddy.ca.rootCertificate and rootKeyFile; otherwise Caddy mints a root no client trusts.";
      }
    ]
    ++ lib.mapAttrsToList (name: s: {
      assertion = s.hostNames != [ ] || s.extraAddresses != [ ];
      message = "services.caddy.sites.${name} needs at least one hostName or extraAddress.";
    }) cfg.sites;

    users = {
      knownUsers = [ user ];
      knownGroups = [ user ];
      groups.${user}.gid = cfg.uid;
      users.${user} = {
        inherit (cfg) uid;
        gid = cfg.uid;
        home = cfg.dataDirectory;
        shell = "/usr/bin/false";
        description = "Caddy (LAN HTTPS)";
        isHidden = true;
      };
    };

    # After users exist, before launchd reloads Caddy on a new path. The
    # application firewall holds every inbound connection to a binary it
    # doesn't know, and "allow signed software" doesn't cover Nix's ad-hoc
    # signatures, so register the current binary. `--getappblocked` reports
    # "permitted" for a binary with no rule, hence the `--listapps` checks.
    # The firewall matches a binary to a rule by code-signing identifier,
    # which Nix's ad hoc signature sets to the file name (`caddy`), so a rule
    # allowing an earlier store path still covers this one. A managed
    # firewall refuses `--add` with exit 0, even from root, so only warn when
    # no allowed `--listapps` entry is a store path `bin/<identifier>`.
    system.activationScripts.launchd.text = lib.mkBefore ''
      # --- caddy: state and log directories, firewall rule ---
      /usr/bin/install -d -m 0700 -o ${user} -g ${user} ${lib.escapeShellArg cfg.dataDirectory} || exit 1
      /usr/bin/install -d -m 0755 -o ${user} -g ${user} ${logDirectory} || exit 1
      caddy_fw=/usr/libexec/ApplicationFirewall/socketfilterfw
      caddy_bin=${caddy}
      caddy_fw_allows() {
        local apps
        apps="$("$caddy_fw" --listapps 2>/dev/null)" || return 1
        /usr/bin/awk -v p="$caddy_bin" '
          index($0, p) { getline; ok = /Allow incoming connections/; exit }
          END { exit !ok }' <<<"$apps"
      }
      caddy_fw_allows_id() {
        local id apps
        id="$(/usr/bin/codesign -dv "$caddy_bin" 2>&1 | /usr/bin/sed -n 's/^Identifier=//p')"
        [[ -n "$id" ]] || return 1
        apps="$("$caddy_fw" --listapps 2>/dev/null)" || return 1
        /usr/bin/awk -v id="$id" '
          $3 ~ /^\/nix\/store\/[^\/]+\/bin\// {
            n = split($3, part, "/")
            if (part[n] == id) { getline; if (/Allow incoming connections/) { ok = 1; exit } }
          }
          END { exit !ok }' <<<"$apps"
      }
      if [[ "$("$caddy_fw" --getglobalstate 2>/dev/null)" == *enabled* ]] && ! caddy_fw_allows; then
        "$caddy_fw" --add "$caddy_bin" >/dev/null 2>&1 || true
        "$caddy_fw" --unblockapp "$caddy_bin" >/dev/null 2>&1 || true
        if caddy_fw_allows; then
          echo "caddy: application firewall now allows $caddy_bin"
        elif ! caddy_fw_allows_id; then
          echo "caddy: the application firewall did not accept $caddy_bin;" >&2
          echo "caddy: approve the caddy prompt on this Mac's desktop, or its sites hang" >&2
        fi
      fi
    '';

    launchd.daemons.caddy = {
      script = ''
        set -euo pipefail
        ${lib.optionalString (cfg.ca.rootKeyFile != null) ''
          # Never sign with a key that isn't the trusted root's.
          if [ "$(${openssl} pkey -in ${lib.escapeShellArg cfg.ca.rootKeyFile} -pubout)" \
            != "$(${openssl} x509 -in ${lib.escapeShellArg (toString cfg.ca.rootCertificate)} -pubkey -noout)" ]; then
            echo "caddy: ${cfg.ca.rootKeyFile} is not the key of ${toString cfg.ca.rootCertificate}; not starting" >&2
            exit 1
          fi
        ''}
        exec ${caddy} run --config ${caddyfile} --adapter caddyfile
      '';
      environment = {
        HOME = cfg.dataDirectory;
        XDG_DATA_HOME = cfg.dataDirectory;
        XDG_CONFIG_HOME = cfg.dataDirectory;
      };
      serviceConfig = {
        UserName = user;
        GroupName = user;
        RunAtLoad = true;
        # Also covers a boot where Caddy starts before sops has written the
        # root key: the check fails, and launchd retries.
        KeepAlive = true;
        ThrottleInterval = 10;
        StandardOutPath = "${logDirectory}/caddy.log";
        StandardErrorPath = "${logDirectory}/caddy.log";
      };
    };
  };
}
