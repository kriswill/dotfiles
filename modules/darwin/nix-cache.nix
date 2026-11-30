# The Macs share their Nix stores over the home LAN (registry:
# lib/nix-cache-peers.nix; why: knowledge/decisions/lan-nix-cache.md).
#
# Client (services.nix-cache.enable): substitute from every server in the
# registry but this Mac, trusting each one's key, ahead of the public caches.
# Off the home network the names don't resolve, and Nix skips them at once.
#
# Server (services.nix-cache.server = "<registry name>"): harmonia-cache serves
# this Mac's /nix/store on the registry port as _nix-cache. It signs each path
# as it serves it, so the store needs no `nix store sign`; it reads the Nix
# database directly (world-readable) and only the signing key is secret.
#
# Pre-build (services.nix-cache.prebuild.enable, mini): build every darwin
# host's system from origin/main whenever it moves, so the others find their
# closures here instead of building them.
{
  flake.modules.darwin.nix-cache =
    {
      lib,
      config,
      pkgs,
      self,
      ...
    }:
    let
      cfg = config.services.nix-cache;
      peers = import ../../lib/nix-cache-peers.nix;
      others = lib.filterAttrs (name: _: name != cfg.server) peers.servers;
      me = peers.servers.${cfg.server};

      user = "_nix-cache";
      logDir = "/var/log/nix-cache";
      harmonia = lib.getExe' pkgs.harmonia "harmonia-cache";
      harmoniaConfig = (pkgs.formats.toml { }).generate "harmonia.toml" {
        bind = "[::]:${toString peers.port}";
        inherit (me) priority;
        sign_key_paths = [ config.sops.secrets.nix-cache-signing-key.path ];
      };

      prebuild = pkgs.writeShellApplication {
        name = "nix-cache-prebuild";
        runtimeInputs = [
          pkgs.git
          pkgs.jq
        ];
        # The system's nix, not nixpkgs': it must match the daemon
        # (Determinate Nix), and it is first on the PATH set below.
        text = ''
          state=${lib.escapeShellArg cfg.prebuild.stateDirectory}
          url=${lib.escapeShellArg cfg.prebuild.url}
          ref=${lib.escapeShellArg cfg.prebuild.ref}
          hosts=(${lib.escapeShellArgs cfg.prebuild.hosts})

          mkdir -p "$state"
          rev=$(nix flake metadata --refresh --json "$url?ref=$ref" | jq -r '.locked.rev // empty')
          if [ -z "$rev" ]; then
            echo "$(date '+%F %T') could not resolve $url ref $ref" >&2
            exit 1
          fi
          if [ "$(cat "$state/rev" 2>/dev/null || true)" = "$rev" ]; then exit 0; fi

          echo "$(date '+%F %T') building ''${rev:0:8} for ''${hosts[*]}"
          failed=()
          for host in "''${hosts[@]}"; do
            if nix build --no-write-lock-file --out-link "$state/$host" \
              "$url?ref=$ref&rev=$rev#darwinConfigurations.$host.config.system.build.toplevel"; then
              echo "$(date '+%F %T') $host: $(readlink "$state/$host")"
            else
              failed+=("$host")
            fi
          done
          # Recorded even when a host failed: retrying the same commit every
          # interval would rebuild the failure; the next push retries.
          echo "$rev" > "$state/rev"
          if [ "''${#failed[@]}" -gt 0 ]; then
            echo "$(date '+%F %T') ''${rev:0:8} failed: ''${failed[*]}" >&2
            exit 1
          fi
          echo "$(date '+%F %T') ''${rev:0:8} done"
        '';
      };
    in
    {
      options.services.nix-cache = {
        enable = lib.mkEnableOption "substituting from the other Macs' Nix stores (lib/nix-cache-peers.nix)";

        server = lib.mkOption {
          type = lib.types.nullOr (lib.types.enum (builtins.attrNames peers.servers));
          default = null;
          example = "mini";
          description = ''
            This Mac's entry in lib/nix-cache-peers.nix, to serve its own store
            to the others. null: substitute only.
          '';
        };

        prebuild = {
          enable = lib.mkEnableOption "building every darwin host's system from origin/main, so the cache has it";
          url = lib.mkOption {
            type = lib.types.str;
            default = "git+https://github.com/kriswill/dotfiles";
            description = "The flake to build (git, public: the job runs without credentials).";
          };
          ref = lib.mkOption {
            type = lib.types.str;
            default = "main";
            description = "The branch whose new commits trigger a build.";
          };
          hosts = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = builtins.attrNames self.darwinConfigurations;
            defaultText = lib.literalExpression "builtins.attrNames self.darwinConfigurations";
            description = "darwinConfigurations to build. Their results are kept as GC roots.";
          };
          interval = lib.mkOption {
            type = lib.types.ints.positive;
            default = 1800;
            description = "Seconds between checks for a new commit.";
          };
          user = lib.mkOption {
            type = lib.types.str;
            default = "k";
            description = "Who runs the builds (through the daemon); owns the state directory.";
          };
          stateDirectory = lib.mkOption {
            type = lib.types.str;
            default = "/Users/${cfg.prebuild.user}/.local/state/nix-cache-prebuild";
            defaultText = lib.literalExpression ''"/Users/''${user}/.local/state/nix-cache-prebuild"'';
            description = "Holds the last built commit and one result link (a GC root) per host.";
          };
        };
      };

      config = lib.mkIf cfg.enable (
        lib.mkMerge [
          {
            determinateNix.customSettings = {
              extra-substituters = lib.mapAttrsToList (
                _: s: "http://${s.host}:${toString peers.port}?priority=${toString s.priority}"
              ) others;
              extra-trusted-public-keys = lib.mapAttrsToList (_: s: s.publicKey) others;
              # A sleeping server still resolves (the UniFi gateway keeps its
              # DHCP name), so its connects hang until this timeout, and Nix
              # tries each download 5 times. Without fallback, every missing
              # path pays that again: 3 packages took 87.6 s against a
              # blackholed peer at 2 s. With fallback, Nix disables a failing
              # HTTP cache for 60 s after its first failure, so a dead peer
              # costs one ~11 s retry cycle per minute of substitution (27.8 s
              # at 5 s). fallback also builds from source when a substitute
              # fails, rather than failing the build. connect-timeout bounds
              # the connect (DNS + TCP + TLS) to every HTTP fetch; the default
              # is 15.
              fallback = lib.mkDefault true;
              connect-timeout = lib.mkDefault 2;
              # Forget a miss after 5 minutes instead of an hour, so a path a
              # peer is still building is found once it lands. As on nebula
              # (modules/nixos/determinate.nix), for the same reason.
              narinfo-cache-negative-ttl = lib.mkDefault 300;
            };
          }

          (lib.mkIf (cfg.server != null) {
            # 460 is free on all three Macs (cognee holds 451-454).
            users = {
              knownUsers = [ user ];
              knownGroups = [ user ];
              groups.${user}.gid = 460;
              users.${user} = {
                uid = 460;
                gid = 460;
                home = "/var/empty";
                shell = "/usr/bin/false";
                description = "Nix binary cache (harmonia)";
                isHidden = true;
              };
            };

            sops.secrets.nix-cache-signing-key = {
              inherit (me) sopsFile;
              owner = user;
              group = user;
              mode = "0400";
            };

            # Runs after users exist and before launchd reloads the daemon on a
            # new path. The firewall part is agent-remote's (see there): the
            # application firewall holds every inbound connection to a binary
            # it doesn't know, harmonia's store path changes with each update,
            # and the firewall's "allow signed software" doesn't cover Nix's
            # ad-hoc signatures. Only k's firewall is on today.
            system.activationScripts.launchd.text = lib.mkBefore ''
              # --- nix-cache: harmonia's log directory and firewall rule ---
              /usr/bin/install -d -o ${user} -g ${user} -m 0755 ${logDir} || exit 1
              nix_cache_fw=/usr/libexec/ApplicationFirewall/socketfilterfw
              nix_cache_bin=${harmonia}
              nix_cache_fw_allows() {
                local apps
                apps="$("$nix_cache_fw" --listapps 2>/dev/null)" || return 1
                /usr/bin/awk -v p="$nix_cache_bin" '
                  index($0, p) { getline; ok = /Allow incoming connections/; exit }
                  END { exit !ok }' <<<"$apps"
              }
              if [[ "$("$nix_cache_fw" --getglobalstate 2>/dev/null)" == *enabled* ]] && ! nix_cache_fw_allows; then
                "$nix_cache_fw" --add "$nix_cache_bin" >/dev/null 2>&1 || true
                "$nix_cache_fw" --unblockapp "$nix_cache_bin" >/dev/null 2>&1 || true
                if nix_cache_fw_allows; then
                  echo "nix-cache: application firewall now allows $nix_cache_bin"
                else
                  echo "nix-cache: the application firewall did not accept $nix_cache_bin;" >&2
                  echo "nix-cache: approve the harmonia prompt on this Mac's desktop, or port ${toString peers.port} hangs" >&2
                fi
              fi
            '';

            launchd.daemons.nix-cache.serviceConfig = {
              ProgramArguments = [ harmonia ];
              EnvironmentVariables = {
                CONFIG_FILE = "${harmoniaConfig}";
                RUST_LOG = "info";
              };
              UserName = user;
              GroupName = user;
              RunAtLoad = true;
              # Also covers a boot where harmonia starts before sops has
              # written the key: it exits, and launchd retries.
              KeepAlive = true;
              ThrottleInterval = 10;
              StandardOutPath = "${logDir}/harmonia.log";
              StandardErrorPath = "${logDir}/harmonia.log";
            };
          })

          (lib.mkIf cfg.prebuild.enable {
            launchd.daemons.nix-cache-prebuild.serviceConfig = {
              ProgramArguments = [ (lib.getExe prebuild) ];
              EnvironmentVariables = {
                HOME = "/Users/${cfg.prebuild.user}";
                PATH = lib.concatStringsSep ":" [
                  "/nix/var/nix/profiles/default/bin"
                  "/run/current-system/sw/bin"
                  "/usr/bin"
                  "/bin"
                ];
              };
              UserName = cfg.prebuild.user;
              # No RunAtLoad: launchd loads this during activation, and an
              # activation that changes nix.custom.conf also restarts
              # nix-daemon (determinate-nixd does), which would cut a build
              # short and record it as failed. The first check comes one
              # interval after load.
              StartInterval = cfg.prebuild.interval;
              # The builds run in nix-daemon; this only keeps the client polite.
              ProcessType = "Background";
              StandardOutPath = "/Users/${cfg.prebuild.user}/Library/Logs/nix-cache-prebuild.log";
              StandardErrorPath = "/Users/${cfg.prebuild.user}/Library/Logs/nix-cache-prebuild.log";
            };
          })
        ]
      );
    };
}
