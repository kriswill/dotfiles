# Determinate Nix's own nix-darwin module. (nebula left Determinate Nix on
# 2026-12-18: modules/nixos/nix-daemon.nix.) determinate-nixd owns
# /etc/nix/nix.conf, which includes /etc/nix/nix.custom.conf; this module
# writes that file from
# determinateNix.customSettings (set by modules/darwin/nix-cache.nix), so the
# Macs' own Nix settings are declared rather than hand-edited. It also turns
# off nix-darwin's nix module, as core.nix already does.
#
# With no settings of ours, the file holds the module's defaults, cores = 0
# and sandbox = false, which are what these Macs already ran with. The module
# also always writes /etc/determinate/config.json (none existed) with the
# Native Linux Builder's cpuCount = 1 and memoryBytes = 8 GiB: the options
# can't be null, and those are determinate-nixd's documented defaults, so
# the builder is unchanged.
{ inputs, ... }:
{
  flake.modules.darwin.determinate = {
    imports = [ inputs.determinate.darwinModules.default ];

    # The installer leaves a two-line comment stub as nix.custom.conf (on mini
    # and SOC-Kris-Williams; k has none). nix-darwin refuses to replace an /etc
    # file it doesn't recognise, so name the stub's hash: activation then
    # moves it to nix.custom.conf.before-nix-darwin.
    environment.etc."nix/nix.custom.conf".knownSha256Hashes = [
      "3bd68ef979a42070a44f8d82c205cfd8e8cca425d91253ec2c10a88179bb34aa"
    ];

    # nix-daemon reads substituters and trusted keys only at startup.
    # determinate-nixd watches /etc/nix/nix.custom.conf, but after the first
    # activation that path is a symlink into /etc/static, and activation only
    # repoints /etc/static, so the watcher never fires again. Comparing with
    # /run/current-system doesn't work either: reloading
    # org.nixos.activate-system repoints it before postActivation. So record
    # the applied file's hash and restart determinate-nixd (which restarts
    # nix-daemon) when it changes. That ends builds in flight, which is why
    # it only happens on a change. fallback and connect-timeout don't need
    # it: clients send those with each connection.
    system.activationScripts.postActivation.text = ''
      # --- determinate: restart nix-daemon when nix.custom.conf changed ---
      determinate_stamp=/var/db/nix-darwin-determinate-custom-conf.sha256
      determinate_new=$(/usr/bin/shasum -a 256 /etc/static/nix/nix.custom.conf | /usr/bin/cut -d' ' -f1)
      if [ "$(/bin/cat "$determinate_stamp" 2>/dev/null)" != "$determinate_new" ]; then
        echo "restarting nix-daemon for the new nix.custom.conf..."
        if /bin/launchctl kickstart -k system/systems.determinate.nix-daemon; then
          echo "$determinate_new" > "$determinate_stamp"
        fi
      fi
    '';
  };
}
