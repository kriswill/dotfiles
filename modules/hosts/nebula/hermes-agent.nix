# Hermes Agent on nebula: the sub-flake's NixOS module (re-exported by
# modules/nixos/hermes-agent.nix), with the gateway (cron, memory, messaging
# platforms; none configured) running as k out of /var/lib/hermes. The
# wrapped `hermes` CLI on PATH (addToSystemPackages) uses that same
# HERMES_HOME, so k's interactive sessions share the gateway's sessions,
# skills and memory instead of starting a separate ~/.hermes.
#
# The service runs as k because hermes is single-owner by design (see the
# module's header): a separate service user's home can't be shared with k's
# CLI, and a separate service user can't see k's projects. The unit stays
# ProtectSystem=strict (writes only under /var/lib/hermes); it reads with
# k's access. The module's `hermes` group has no members, so the state dir
# and its 0640 .env stay off the shared `users` group.
#
# config.yaml is rendered from `settings` and deep-merged on every activation:
# keys set here win, keys hermes or the agent add at runtime survive. The CLI's
# config-mutating commands (`hermes setup`, `hermes config set`, `hermes
# gateway install`) refuse to run under the module; change settings here.
#
# The Anthropic key lives in the `hermes-env` sops secret as KEY=value lines
# (ANTHROPIC_API_KEY=sk-ant-...). Activation (root) merges it into
# $HERMES_HOME/.env, so the secret itself stays root-only. sops-nix validates
# declared keys at build time, so the key must exist before a rebuild.
#
# The package runs with the system's git and ffmpeg in place of the two it
# would bring. Its own git is nixpkgs' git with the Perl extras that
# ./git-graft.nix swaps out. Its ffmpeg is PM's prebuilt 9.0.1 binary, open
# to CVE-2026-135736 and CVE-2026-135743, and upstream's main pins the same
# build. Both go through `graft`, so while ./ffmpeg-graft.nix and
# ./git-graft.nix are on, Hermes gets the fixed builds directly.
#
# The rest of the package is built from our nixpkgs: the root flake makes the
# sub-flake follow it (2026-12-17). The sub-flake's own pin (2026-10-20 for
# v1.0.6) had left curl 8.22.0, brotli 1.2.0 (CVE-2026-111497, exploited),
# sqlite 3.53.3 and a second glibc and Python under Hermes.
#
# The package must come out of the system's rewrite untouched: PM records a
# digest of each tool's tree at build time, and a rewritten copy would no
# longer match it. That is why the ffmpeg is `ffmpeg-headless`. The fixed
# `ffmpeg` reaches PipeWire through SDL, PipeWire links the swapped
# ffmpeg-headless, so the fixed `ffmpeg` is itself rewritten, and Hermes with
# it (seen 2026-12-17: tools/ffmpeg pointed at a copy PM's digest didn't
# match). The headless build references nothing a graft replaces, and a
# gateway has no use for ffplay. To check after changing a graft, compare
# `config.services.hermes-agent.package` with the hermes-agent path in the
# built system's closure: they must be the same.
#
# PM's receipt still names the lock's ffmpeg pin, which is what makes PM
# accept the tool as installed; the digest it records is of the build
# actually shipped.
{ inputs, ... }:
{
  configurations.nixos.nebula.module =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # A package as the system will hold it: its replacement while a graft
      # swaps it, otherwise itself.
      graft =
        drv:
        (lib.findFirst (r: r.oldDependency == drv) {
          newDependency = drv;
        } config.system.replaceDependencies.replacements).newDependency;
    in
    {
      sops.secrets.hermes-env = { };

      services.hermes-agent = {
        enable = true;
        package =
          inputs.hermes-agent.packages.${pkgs.stdenv.hostPlatform.system}.hermes-agent.override
            (prev: {
              git = graft pkgs.git;
              pmPackages = prev.pmPackages // {
                ffmpeg = graft pkgs.ffmpeg-headless;
              };
            });
        user = "k";
        addToSystemPackages = true;
        # herdr's Hermes integration: reports the session id to the herdr pane
        # so herdr can resume Hermes sessions.
        herdr.enable = true;
        environmentFiles = [ config.sops.secrets.hermes-env.path ];
        # CODEX_HOME feeds explicit Codex CLI login import/recovery; it does
        # not auto-register a provider. `hermes auth add openai-codex` creates
        # an independent session and avoids sharing rotating refresh tokens.
        environment.CODEX_HOME = "/home/k/.codex";
        # Model selection belongs to Hermes (/model, including --global).
        # Do not partially override model here: activation would keep stale
        # base_url/api_mode fields from a different runtime-selected provider.

        # extraPackages reaches both the gateway and k's login-shell PATH.
        # The package wrapper's PATH alone does not reach terminal tools.
        extraPackages = [
          pkgs.ffmpeg
          pkgs.nixd
        ];
        settings.lsp.servers.nixd.command = [ "${pkgs.nixd}/bin/nixd" ];
        # The passive startup check reports a bogus "Update available" on every
        # Nix build: a store path has no git origin, so default_channel() falls
        # back to `main` (not `stable`) and compares the pinned tag against
        # main's moving tip. Updates come from bumping ./flakes/hermes-agent.
        settings.updates.check = false;

        # Hermes 1.0 installs its default catalog plugins into every home on
        # first start. These two are chat platforms nobody here uses. A default
        # that is listed as disabled is recorded without being fetched. This
        # list replaces the live one on every rebuild (configMergeScript.nix).
        settings.plugins.disabled = [
          "qqbot"
          "weixin"
        ];
      };
    };
}
