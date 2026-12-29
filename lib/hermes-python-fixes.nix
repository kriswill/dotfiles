# The fixed Python modules of ./python-fixes.nix for Hermes. A module body
# for both classes: modules/{nixos,darwin}/python-fixes.nix import it.
#
# Hermes brings its own locked modules (uv2nix, flakes/hermes-agent), so
# neither the build set nor a graft reaches them. Our derivation can put a
# nixpkgs build in a locked module's place
# (services.hermes-agent.newerPythonPackages), and takes one only where it is
# a newer release of the same major version than the lock has. Hermes 1.1.2's
# lock (the same as 1.1.1's) has the fixed httpx2, httpcore2, pydantic, pydantic-core,
# filelock and markdown. Still offered: pyyaml (6.0.4 there) and urllib3
# (2.8.0 there, without 2.8.1's fixes for CVE-2026-141412 to -141415).
#
# The offer is `pkgs.pythonFixes.modules`, nixpkgs' set with every fix
# applied (graft-only ones too), so it outlives the table:
# once nixpkgs ships a fixed release itself and the entry is deleted there,
# Hermes gets nixpkgs' build. It ends when a Hermes release catches up: the
# module is then left as locked, and a warning says to take its name out of
# `offered`.
#
# Not offered: truststore and multidict, where Hermes's lock is already at a
# fixed release, and opentelemetry-api. Its lock has 1.46.1, past
# the release with the fix (1.45.2), and the rest of the OpenTelemetry family
# there (sdk, semantic-conventions) requires exactly that version: the table's
# newer 1.46.2 would break the set for no gain.
#
# Hermes pins some modules exactly (pydantic, httpx2, Markdown). Its package
# manager validates an environment only when it builds one, which it never
# does for a Nix package (pm/nix_admission.py), so nothing enforces the
# pins here. A plugin that itself required one of those exact versions
# would be refused. Checked on nebula 2026-12-18: `hermes doctor` reads the
# same as before, and each replaced module works in Hermes's interpreter.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.hermes-agent;
  offered = {
    inherit (pkgs.pythonFixes.modules) pyyaml urllib3;
  };
  replaced = (cfg.package.override { newerPythonPackages = offered; }).replacedPythonModules;
  unused = lib.subtractLists replaced (builtins.attrNames offered);
in
{
  services.hermes-agent.newerPythonPackages = offered;
  warnings =
    lib.optional (cfg.enable && unused != [ ])
      "Hermes no longer takes ${lib.concatStringsSep ", " unused} from nixpkgs: its lock has that release or a newer one (or another major version). Remove ${
        if builtins.length unused == 1 then "it" else "them"
      } from `offered` in lib/hermes-python-fixes.nix.";
}
