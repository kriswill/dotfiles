# NOT APPLIED since 2026-12-13: nixpkgs has bun 1.4.5, so the line that
# imports this file in modules/overlays.nix is commented out. The file stays
# (Kris, 2026-12-13) for the next time bun should run ahead of nixpkgs: set
# `version` and `hashes` below, check each hash against the release asset,
# and uncomment that line. The rest of this header describes it when applied.
#
# TEMPORARY: bun 1.4.5 ahead of nixpkgs.
#
# Our nixpkgs lock has bun 1.4.4; the bump to 1.4.5 is NixOS/nixpkgs#592725,
# still open on 2026-12-04. The hashes below are that PR's, and each was
# checked here against the official release zip it names
# (github.com/oven-sh/bun/releases/tag/bun-v1.4.5).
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
  version = "1.4.5";
  hashes = {
    aarch64-darwin = "sha256-tda8LhPK8U5XyJZh6J79Bz/xYWW0G/5DiCYWQQYJzRA=";
    aarch64-linux = "sha256-GGVqO/DqVkH1eWrkITt1JVV5pwoP3tLzN5M3hVaM34Q=";
    x86_64-linux = "sha256-3LI6GKHC//EtV7zvaW27tC62f94p9DgW7LWVRZokxGM=";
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
