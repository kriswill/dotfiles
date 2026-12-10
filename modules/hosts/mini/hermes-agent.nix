# Hermes Agent on mini: the sub-flake's nix-darwin module (re-exported by
# modules/darwin/hermes-agent.nix). The gateway (cron, memory, messaging
# platforms; none configured) is a launchd user agent running as k, and the
# wrapped `hermes` CLI on PATH shares its HERMES_HOME
# (~/.hermes-agent/.hermes).
#
# Direct access remains confined to the system, agent state, private TMPDIR,
# and opted-in ~/src checkouts. Socket exceptions below grant desktop-driver
# access and FULL Herdr core access. The latter intentionally allows commands
# outside Seatbelt and interaction with local/remote agent sessions; this is
# not an end-to-end confinement boundary once hc is connected.
# Started outside readable paths, Hermes uses ~/.hermes-agent/workspace.
#
# The model provider is OpenAI through the ChatGPT/Codex login, as on nebula:
# `hermes auth add openai-codex` (device code) once on the machine, then
# `/model ... --global`. That is an OAuth session whose refresh token rotates,
# so it lives in $HERMES_HOME/auth.json, not in sops.
#
# API keys, when one is wanted, come from sops: the `hermes-env` secret in
# ./hermes-secrets.yaml holds KEY=value lines (ANTHROPIC_API_KEY=sk-...),
# sourced from 1Password. sops-nix decrypts it root-only under /run/secrets, which the
# sandbox cannot read; activation (root) copies it into $HERMES_HOME/.env.
# The file is separate from ./secrets.yaml so it can be rewritten with only
# mini's public recipient (the command is in
# knowledge/modules/mini-hermes-agent.md). Until it is committed the secret
# is not declared. Cognee has its own agent key in ./hermes-cognee.yaml.
let
  sopsFile = ./hermes-secrets.yaml;
  haveSecrets = builtins.pathExists sopsFile;
in
{
  configurations.darwin.mini.module =
    {
      config,
      inputs,
      lib,
      pkgs,
      ...
    }:
    let
      dashboardDir = "${config.services.hermes-agent.stateDir}/dashboard";
      dashboardEnv = "${dashboardDir}/auth.env";
    in
    {
      imports = [ ../../../flakes/hermes-agent/nix/cua-calculator-module.nix ];

      sops.secrets = {
        hermes-env = lib.mkIf haveSecrets { inherit sopsFile; };
        hermes-cognee-env.sopsFile = ./hermes-cognee.yaml;
      };

      # This is mini's primary workload. Keep the sub-flake's default for
      # other hosts while measuring normal scheduling against cold boot.
      launchd.user.agents.hermes-agent.serviceConfig.ProcessType = lib.mkForce "Standard";

      # The dashboard on mini's shared Caddy (flakes/caddy), signed by the LAN
      # CA, without exposing the backend's TCP port.
      services.caddy = {
        enable = true;
        sites.hermes = {
          hostNames = [ "hermes.mini.home.lan" ];
          upstream = "127.0.0.1:9119";
        };
      };

      # Provision once before the shared Hermes environment is assembled (2000).
      # Credentials are runtime-only and survive rebuilds; never print them.
      system.activationScripts.postActivation.text = lib.mkOrder 1900 ''
        /usr/bin/install -d -o k -g staff -m 0700 ${dashboardDir}
        ${pkgs.python3}/bin/python3 ${./hermes-dashboard-auth.py} ${dashboardDir}
        chown k:staff ${dashboardDir}/auth.env ${dashboardDir}/login.json
      '';

      services.hermes-agent = {
        enable = true;
        addToSystemPackages = true;
        backend.mode = "dashboard";
        settings.dashboard.public_url = "https://hermes.mini.home.lan";
        # Idle/working/blocked status in the Herdr app's Agents list.
        herdr.enable = true;
        # Official signed immutable bundle + reviewed manual user-side launcher.
        # No startup/approval assertion is performed by activation or Hermes.
        cuaCalculator.enable = true;
        # Every checkout under ~/src, read and write. That includes this
        # repo, which `nrs` builds and activates as root: review what the
        # agent changed here before rebuilding.
        sandbox.readWritePaths = [ "/Users/k/src" ];
        # Explicit desktop-control boundary: connect to the user-launched
        # Calculator-only CuaDriver without enabling LaunchServices or Apple events.
        # This grants access to the daemon, not merely a filesystem path;
        # keep its authorization policy enabled. No GUI auto-start here.
        sandbox.unixSockets = [
          # The helper grants only its dedicated hermes-cua-calculator/driver.sock;
          # the unrestricted/default CuaDriver endpoint is deliberately absent.
          # Full access to the existing desktop core: deliberately permits
          # unsandboxed commands, other terminals, and configured machines.
          "/Users/k/.local/state/herdr-core/default/default.sock"
          # Cognee's operator interface, for cognee-manager (`cognee-admin`):
          # bounded account, key, dataset and grant operations, no deletes.
          # Seatbelt matches the resolved path; /var is a symlink.
          "/private/var/lib/cognee-admin/admin.sock"
        ];
        # Shared environment is loaded by both the CLI and launchd gateway.
        # HOME stays confined; hc must not discover a separate core there.
        # The desktop app owns core startup; no new launchd service is added.
        environment = {
          HC_SOCKET = "/Users/k/.local/state/herdr-core/default/default.sock";
          COGNEE_BASE_URL = "https://cognee.mini.home.lan";
          COGNEE_PLUGIN_DATASET = "mini-hermes";
          COGNEE_PLUGIN_RECALL_MODE = "auto";
          # Give Improve prompts and answers without uploading raw tool traces.
          COGNEE_CAPTURE = "true";
          COGNEE_CAPTURE_DENY_TOOLS = "*";
          # The parent explicitly selects verified delegation findings to retain.
          COGNEE_CAPTURE_DELEGATION = "false";
          COGNEE_UPDATE_CHECK = "false";
        };
        environmentFiles = lib.optional haveSecrets config.sops.secrets.hermes-env.path ++ [
          config.sops.secrets.hermes-cognee-env.path
          dashboardEnv
        ];
        extraPythonPackages = [
          (inputs.cognee.lib.mkHermesPlugin config.services.hermes-agent.package.python.pkgs)
        ];
        settings.memory.provider = "cognee";
        settings.delegation.subagent_cognee_recall = true;
        # The plugin lets cognee.json override the COGNEE_* environment above
        # (only the recall mode is exempt), and `hermes memory setup cognee`
        # writes that file even on this managed install. Activation replaces
        # it, so the environment stays authoritative for everything else.
        hermesHomeFiles."cognee.json" = builtins.toJSON { improve_on_end = true; };
        # Model selection belongs to Hermes (/model, including --global); see
        # nebula's file for why it is not declared here.

        # Turn latency and context growth, measured on 2026-11-30 in a long
        # cognee-manager session (knowledge/modules/mini-hermes-agent.md).
        # A session-level `/reasoning` still overrides the effort default.
        settings.agent.reasoning_effort = "medium";
        # Compaction defaults to the main model and effort and blocked turns
        # for 4.5–6.5 min.
        settings.auxiliary.compression.reasoning_effort = "low";
        # The post-turn self-review patched a skill in about half its runs, and
        # the grown skills were then re-read. `/refine` still runs it on demand.
        settings.auxiliary.background_review.enabled = false;
        # A 500k window compacts at 375k; until then old tool output is re-sent
        # on every call. Prune results over 8000 chars without an LLM call.
        settings.compression.proactive_prune_tokens = 150000;
        settings.tool_output.max_bytes = 20000;
        # Typing while a turn runs steers it after the current tool call. The
        # TUI otherwise defaults to queueing until the turn ends (its
        # TUI_BUSY_DEFAULT), unlike the gateway's `interrupt`. Compaction
        # still queues input by design.
        settings.display.busy_input_mode = "steer";

        # The passive startup check reports a bogus "Update available" on
        # every Nix build (it compares the pinned tag with main's tip).
        # Updates come from bumping ./flakes/hermes-agent.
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
