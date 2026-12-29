# TEMPORARY: bun 1.5.0 ahead of nixpkgs.
#
# Our nixpkgs lock has bun 1.4.5; 1.5.0 came out on 2026-12-18
# (https://bun.com/blog/bun-v1.5) and nixpkgs has no bump yet. Each hash
# below was computed here from the official release zip
# (github.com/oven-sh/bun/releases/tag/bun-v1.5.0) and matches that
# release's SHASUMS256.txt.
#
# nixpkgs' bun is the upstream release binary repackaged, so the bump is a new
# version and source and nothing else; the asset names come from the old URL.
# A system without a hash here keeps nixpkgs' bun.
#
# This reaches what the hosts build from their own pkgs: the `bun` on PATH
# (modules/darwin/user-packages.nix, modules/nixos/node-runtime.nix),
# ai-usage, system-update-report and mini's Cognee capacity page, and also
# herdr-md and hermes-agent's CLI and Herdr hook, which their modules build
# from the host's pkgs. The sub-flakes' own packages use nixpkgs' package
# set instead; pi and ccglass are handed this bun where modules/overlays.nix
# puts them on pkgs, so the hosts' copies are compiled with it. That leaves
# one other bun in a host's build: hermes-agent's TUI runs a test with the
# bun of that flake's own nixpkgs pin, at build time only.
#
# Once the locked nixpkgs has the pinned version or newer the overlay changes
# nothing and every evaluation that uses bun prints a warning saying so:
# comment its line in modules/overlays.nix out again.
_final: prev:
let
  # pin-watch: bun tags oven-sh/bun bun-v*
  version = "1.5.0";
  hashes = {
    aarch64-darwin = "sha256-8ZTCyXwYzzseVbW+hrzG8x2PthThltomaYbfRAJ+bmc=";
    aarch64-linux = "sha256-JPAjC8twdHz0iSAZeiK6TgV9Z2NjgaOnZLanf3Bi8Vk=";
    # bun-linux-x64-baseline.zip, the asset nixpkgs fetches, not bun-linux-x64.zip.
    x86_64-linux = "sha256-leV+7L4V1FcLA1O60Onu4zZWyKTlM67oZ3ga2+LacB0=";
  };
  inherit (prev.stdenv.hostPlatform) system;
in
{
  bun =
    if !prev.lib.versionOlder prev.bun.version version then
      prev.lib.warn "overlays/bun.nix is no longer needed: nixpkgs has bun ${prev.bun.version} (the overlay pins ${version}). Comment its line in modules/overlays.nix out again." prev.bun
    else if hashes ? ${system} then
      prev.bun.overrideAttrs (old: {
        inherit version;
        src = prev.fetchurl {
          url = builtins.replaceStrings [ old.version ] [ version ] old.src.url;
          hash = hashes.${system};
        };
      })
    else
      prev.bun;
}
