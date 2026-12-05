# herdr on nix-darwin: the ./flakes/herdr umbrella's module
# (flakes/herdr/modules/darwin.nix), re-exported into the Dendritic module set,
# with everything herdr on every mac. It brings programs.herdr-core (hc,
# upstream's signed macOS build), programs.herdr-app (upstream's signed
# Herdr.app, copied by nix-darwin into "/Applications/Nix Apps"),
# programs.herdr-md (a markdown viewer mod for the app) and
# services.herdr-update-check (a launchd agent). The herdr TUI (herdr-cli) is
# gone: upstream stopped maintaining it, and the app and hc replaced it here. The packages come from the
# umbrella, so no overlay is needed. NixOS twin: modules/nixos/herdr.nix, whose
# host-side enables live in modules/hosts/nebula/herdr.nix; the macs share one
# user and one setup, so theirs live here.
{ inputs, ... }:
{
  flake.modules.darwin.herdr = {
    imports = [ inputs.herdr.darwinModules.herdr ];

    # Herdr and hc. Telemetry stays off (the module's default): on macOS that
    # is a settings.json key the module writes at activation, like the core
    # pin (/etc/herdr-core/hc). Config files are NOT declared here (the file
    # options stay null): the stow packages home/herdr-core and home/herdr-app
    # own them, shared with nebula, so they're versioned and the app's saves
    # write through into the repo. keys.json there binds ctrl/alt like the
    # Linux defaults, not macOS's cmd. settings.json alone is per-OS, in
    # home/herdr-app-darwin (nebula's is home/herdr-app-linux): zoom suits
    # the display (5K here, a 3440x1440 OLED there), and the core pin this
    # module writes into it only exists on the macs.
    programs.herdr-app.enable = true;
    programs.herdr-core.users = [ "k" ];
    # BROWSER=herdr-open: a link opened in an hc terminal here (a click in
    # Claude Code) opens on the machine whose Herdr window shows it to you,
    # through the herdr-open mod in home/herdr-app. Outside hc, plain `open`.
    programs.herdr-core.browser.enable = true;
    # herdr-askpass at /run/current-system/sw/bin/herdr-askpass: with it as
    # SUDO_ASKPASS and DISPLAY set in an agent's env (Claude Code's
    # ~/.claude/settings.json), sudo there asks in a dialog of the Herdr window
    # showing that terminal, through the herdr-askpass mod in home/herdr-app.
    # Not exported system-wide: Homebrew would add -A to every sudo.
    programs.herdr-core.askpass.enable = true;

    # herdr-md, a markdown viewer mod, and `mdh`, which opens a file in it and
    # highlights passages (for agents), as on nebula: linked into
    # ~/.config/herdr-app/mods/herdr-md, where home/herdr-app's keys.json binds
    # ctrl-shift-m and ctrl-space m to a viewer in its file picker. Mermaid
    # diagrams need a Chromium-family browser on PATH or in CHROME_PATH.
    programs.herdr-md.enable = true;

    # Daily at 10:00 (a launchd agent; a run missed asleep happens on wake):
    # one notification when upstream releases past sources.json (bump with
    # `bun flakes/herdr/update.ts`, then nrs), or when a running core is older
    # than the installed build.
    services.herdr-update-check.enable = true;
  };
}
