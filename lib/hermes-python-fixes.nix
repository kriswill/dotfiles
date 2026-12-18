# The fixed Python modules of ./python-fixes.nix for Hermes. A module body
# for both classes: modules/{nixos,darwin}/python-fixes.nix import it.
#
# Hermes brings its own locked modules (uv2nix, flakes/hermes-agent), so
# neither the build set nor a graft reaches them: on 2026-12-18 its lock had
# httpx2 and httpcore2 2.15.1, pydantic 2.14.1 with pydantic-core 2.50.1,
# filelock 4.2.6, pyyaml 6.0.3 and markdown 3.11.2, all below the fixed
# releases. Our derivation can put a nixpkgs build in a locked module's
# place (services.hermes-agent.newerPythonPackages), and takes one only
# where it is a newer release of the same major version than the lock has.
#
# The offer is `pkgs.pythonFixes.modules`, nixpkgs' set with every fix
# applied (graft-only ones too), so it outlives the table:
# once nixpkgs ships a fixed release itself and the entry is deleted there,
# Hermes gets nixpkgs' build. It ends when a Hermes release catches up: the
# module is then left as locked, and a warning says to take its name out of
# `offered`.
#
# Not offered: urllib3, truststore and multidict, where Hermes's lock is
# already at a fixed release, and opentelemetry-api. Its lock has 1.45.2, the release with the fix, and
# the rest of the OpenTelemetry family there (sdk, semantic-conventions)
# requires exactly that version: the table's newer 1.46.2 would break the
# set for no gain.
#
# Hermes itself pins pydantic==2.14.1, httpx2==2.15.1 and Markdown==3.11.2. Its package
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
    inherit (pkgs.pythonFixes.modules)
      httpx2
      httpcore2
      pydantic
      pydantic-core
      filelock
      pyyaml
      markdown
      ;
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
