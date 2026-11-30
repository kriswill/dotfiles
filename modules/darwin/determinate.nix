# Determinate Nix's own nix-darwin module, the twin of
# modules/nixos/determinate.nix. determinate-nixd owns /etc/nix/nix.conf,
# which includes /etc/nix/nix.custom.conf; this module writes that file from
# determinateNix.customSettings (set by modules/darwin/nix-cache.nix), so the
# Macs' own Nix settings are declared rather than hand-edited. It also turns
# off nix-darwin's nix module, as core.nix already does. determinate-nixd
# watches nix.custom.conf and restarts nix-daemon when it changes (its log:
# "Restarting the Determinate Nix daemon because /etc/nix/nix.custom.conf
# changed"), so a new setting takes effect at activation with nothing here.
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
  };
}
