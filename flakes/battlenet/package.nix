# battlenet: Blizzard's Battle.net launcher in a Proton prefix, without Steam
# or umu. Two halves, a reporting tool and a backup tool:
#
#   battlenet (./battlenet.sh) runs on the host. It finds the prefix's
#     wineserver in any sandbox, joins or refuses, and does `kill`. It can't
#     run in the sandbox, where bwrap's user namespace hides other processes'
#     cwd and environ.
#   battlenet-threads (./battlenet-threads.sh) runs on the host too and only
#     reports where a running game's threads run.
#   battlenet-wow-backup (./battlenet-wow-backup.sh) runs on the host as well
#     and commits each WoW client's settings to a git repository; the NixOS
#     module runs it from a user timer.
#   battlenet-proton (./battlenet-proton.sh) runs inside nixpkgs' Steam FHS
#     runtime (steam.buildRuntimeEnv, the builder behind steam-run and nixpkgs'
#     umu-launcher), which provides the /lib64 loader and python3 that Proton's
#     prebuilt files expect. It sets Proton's environment, installs, and runs
#     the Proton verb battlenet picked.
#
# Two systemd units hold other work off the session's CPUs (confineSlices,
# confineNixDaemon); the NixOS module installs them.
#
# Battle.net itself never enters the store: the launcher downloads Blizzard's
# installer on first run, and Battle.net updates itself from then on.
{
  lib,
  steam,
  runCommand,
  symlinkJoin,
  writeShellApplication,
  writeTextDir,
  makeDesktopItem,
  coreutils,
  curl,
  git,
  libnotify,
  openssh,
  procps,
  systemd,
  util-linux,
  proton-ge-bin,
  # A Proton build: a package with a `steamcompattool` output (proton-ge-bin)
  # or a package/store path holding a `proton` script.
  proton ? proton-ge-bin,
  # Compat data directory (STEAM_COMPAT_DATA_PATH); the Wine prefix is its
  # pfx/. A relative path is under the user's home; null means
  # $XDG_DATA_HOME/battlenet (~/.local/share/battlenet), resolved at run time.
  prefix ? null,
  # CPUs the whole session (Battle.net, WoW, Proton, the wineserver) runs on,
  # as a `taskset -c` list such as "0-5,12-17" (no strides); null leaves
  # affinity alone.
  cpus ? null,
  # User slices held to the CPUs outside `cpus` while a session runs, such as
  # [ "app.slice" ]. Needs `cpus`, and the cpuset controller delegated to the
  # user's systemd (the NixOS module does that).
  confineSlices ? [ ],
  # Hold nix-daemon.service there too. Needs the polkit rule the NixOS module
  # adds.
  confineNixDaemon ? false,
  # Process names (as in /proc/PID/comm, any case) that turn the confinement
  # on: it holds only while one of them runs in the session, such as
  # [ "Wow.exe" ]. Empty: for as long as the session runs.
  confineWhile ? [ ],
  # Language for Blizzard's installer (--lang).
  locale ? "enUS",
  # Icon name or absolute path for the "Battle.net" entry. "battlenet" is the
  # launcher logo in ./icons, installed with the package.
  icon ? "battlenet",
  # Extra variables for Proton, e.g. { PROTON_ENABLE_WAYLAND = "1"; }.
  environment ? { },
  # Where World of Warcraft is installed, inside the Wine prefix (pfx/).
  wowDirectory ? "drive_c/Program Files (x86)/World of Warcraft",
  # WoW client folder -> the directory of the git repository its settings are
  # backed up to (a relative path is under the user's home), e.g.
  # { _retail_ = "src/wow-settings"; }. battlenet-wow-backup backs these up
  # when run with no arguments.
  wowBackupClients ? { },
}:
let
  version = "0.1.0";
  protonName = proton.version or (lib.getName proton);

  # GE-Proton bundles an old libxkbcommon (newest version tag V_1.9.0) and puts
  # its own lib directories first on LD_LIBRARY_PATH. Inside Valve's runtime
  # that copy matches everything else; in this FHS it shadows nixpkgs'
  # libxkbcommon, and nixpkgs' SDL3 needs V_1.10.0. SDL3 failed to load
  # ("Failed loading SDL3 library." from sdl2-compat), so Wine's winebus ran
  # without its SDL game-controller backend. This is the Proton tree with the
  # bundled libxkbcommon and libxkbregistry left out, so the FHS's nixpkgs
  # copies load: they keep every older version tag. Only the directories on
  # the way to those libraries are real; everything else is a symlink to the
  # original. Proton copies symlinks in files/share/default_pfx as symlinks
  # when it builds a prefix, so linking the files one by one there would put
  # store links into new prefixes.
  protonDir = runCommand "${protonName}-battlenet" { } ''
    shopt -s dotglob
    src=${proton.steamcompattool or proton}
    mirror() {
      mkdir -p "$out''${1:+/$1}"
      for entry in "$src''${1:+/$1}"/*; do
        ln -s "$entry" "$out''${1:+/$1}/"
      done
    }
    mirror ""
    for dir in files files/lib files/lib/x86_64-linux-gnu files/lib/i386-linux-gnu; do
      rm "$out/$dir"
      mirror "$dir"
    done
    rm "$out"/files/lib/{x86_64,i386}-linux-gnu/libxkb{common,registry}.so*
  '';

  inner = writeShellApplication {
    name = "battlenet-proton";
    runtimeInputs = [
      coreutils
      curl
      libnotify
      util-linux
    ];
    runtimeEnv = {
      BATTLENET_PROTON = "${protonDir}";
      BATTLENET_LOCALE = locale;
      BATTLENET_INSTALLER_URL = "https://downloader.battle.net/download/getInstaller?os=win&installer=Battle.net-Setup.exe";
    };
    # `environment` sets defaults rather than runtimeEnv's unconditional
    # exports, so a variable set for one run wins, e.g.
    # `PROTON_ENABLE_WAYLAND=0 battlenet` to try XWayland again.
    text =
      lib.concatStrings (
        lib.mapAttrsToList (name: value: ''
          : "''${${name}=${lib.escapeShellArg value}}"
          export ${name}
        '') environment
      )
      + builtins.readFile ./battlenet-proton.sh;
  };

  fhs = steam.buildRuntimeEnv {
    pname = "battlenet-proton";
    inherit version;
    runScript = lib.getExe inner;
    # Steam's FHS library set assumes Valve's runtime container supplies the
    # rest. Without it, Wine's unix modules dlopen these from the FHS, in both
    # widths: GE-Proton 11 still ships i386-unix, and Blizzard's installer is a
    # 32-bit program (without 32-bit FreeType it can't render text). Everything
    # Wine's unix modules name is then present except libodbc and libpcsclite
    # (databases, smart cards).
    extraLibraries =
      pkgs: with pkgs; [
        freetype
        fontconfig
        # Replaces Proton's bundled copy (see protonDir); also needed by SDL3.
        libxkbcommon
        libxcomposite
        libxcursor
        libxi
        libxinerama
        libxrandr
        libxrender
        libxxf86vm
        alsa-lib
        libpulseaudio
        SDL2
        libgcrypt
        # Proton's bundled ffmpeg (libavutil) links libvdpau. Without it the
        # whole ffmpeg stack fails to load, and so does winedmo, Wine's
        # ffmpeg-based Media Foundation demuxer and decoder.
        libvdpau
      ];
    # Wine finds a prefix's wineserver through a socket under /tmp/.wine-$UID.
    # With buildRuntimeEnv's default private /tmp, every invocation started its
    # own wineserver on the same prefix: `battlenet kill` and `battlenet run`
    # couldn't reach the running one, a second launch started a second
    # Battle.net, and two servers wrote one registry. nixpkgs' heroic shares
    # /tmp for the same builder too.
    privateTmp = false;
    # Wine processes outlive whatever started them: the installer starts
    # Battle.net and exits, Battle.net starts the games, and an app launcher
    # may spawn us through a parent that exits at once. bwrap's default
    # --die-with-parent would kill the sandbox then (nixpkgs' umu-launcher
    # turns it off for the same reason).
    dieWithParent = false;
  };

  launcher = writeShellApplication {
    name = "battlenet";
    runtimeInputs = [
      coreutils
      libnotify
      procps
      # systemctl and systemd-run, for confinement.
      systemd
      util-linux
    ];
    runtimeEnv = {
      BATTLENET_FHS = lib.getExe fhs;
      BATTLENET_DEFAULT_PREFIX = if prefix == null then "" else prefix;
      BATTLENET_DEFAULT_CPUS = if cpus == null then "" else cpus;
      BATTLENET_DEFAULT_CONFINE = lib.concatStringsSep " " (
        confineSlices ++ lib.optional confineNixDaemon "nix-daemon.service"
      );
      BATTLENET_DEFAULT_CONFINE_WHILE = lib.concatStringsSep " " confineWhile;
    };
    text = builtins.readFile ./battlenet.sh;
  };

  # Where a running game's threads run (./battlenet-threads.sh). It only
  # reads /proc and /sys on the host, so it takes none of the options.
  threads = writeShellApplication {
    name = "battlenet-threads";
    runtimeInputs = [
      coreutils
      procps
    ];
    text = builtins.readFile ./battlenet-threads.sh;
  };

  # Commits each WoW client's settings to its repository
  # (./battlenet-wow-backup.sh). openssh is for git's SSH commit signing,
  # where gpg.ssh.program is left at ssh-keygen.
  wowBackup = writeShellApplication {
    name = "battlenet-wow-backup";
    runtimeInputs = [
      coreutils
      git
      openssh
    ];
    runtimeEnv = {
      BATTLENET_DEFAULT_PREFIX = if prefix == null then "" else prefix;
      BATTLENET_WOW_DIR = wowDirectory;
      BATTLENET_WOW_CLIENTS = lib.concatStringsSep "\n" (
        lib.mapAttrsToList (client: repo: "${client}=${repo}") wowBackupClients
      );
    };
    text = builtins.readFile ./battlenet-wow-backup.sh;
  };

  # A user unit per confinement target and session CPU list, upheld by the
  # scope of every invocation that starts Wine (see ./battlenet.sh).
  # StopWhenUnneeded= ties it to those scopes: systemd starts it with the first
  # and stops it after the last. ExecStopPost= rather than ExecStop= also
  # releases after a failed start.
  confineUnit = writeTextDir "lib/systemd/user/battlenet-confine@.service" ''
    [Unit]
    Description=Battle.net CPU confinement (%i)
    StopWhenUnneeded=yes

    [Service]
    Type=oneshot
    RemainAfterExit=yes
    TimeoutSec=30s
    ExecStart=${lib.getExe launcher} _confine %i
    ExecStopPost=${lib.getExe launcher} _confine %i
  '';

  # With `confineWhile`, the scopes uphold this unit in place of the one above.
  # It watches the session for the named processes (`battlenet _gate`, see
  # ./battlenet.sh) and starts battlenet-playing@ while one runs, which in
  # turn upholds battlenet-confine@. BindsTo= stops battlenet-playing@ with the
  # watcher, however that ends, so a dead watcher releases the CPUs.
  gateUnit = writeTextDir "lib/systemd/user/battlenet-gate@.service" ''
    [Unit]
    Description=Battle.net CPU confinement while the game runs (%i)
    StopWhenUnneeded=yes

    [Service]
    Type=exec
    ExecStart=${lib.getExe launcher} _gate %i
    Restart=on-failure
    RestartSec=2s
  '';
  playingUnit = writeTextDir "lib/systemd/user/battlenet-playing@.service" ''
    [Unit]
    Description=Battle.net game running (%i)
    BindsTo=battlenet-gate@%i.service
    After=battlenet-gate@%i.service
    Upholds=battlenet-confine@%i.service
    Before=battlenet-confine@%i.service

    [Service]
    Type=oneshot
    RemainAfterExit=yes
    ExecStart=${lib.getExe' coreutils "true"}
  '';

  # Sets nix-daemon.service's AllowedCPUs as root, for the launcher's
  # confinement, which starts it with the CPU list as its instance
  # ("6-11_18-23", commas as underscores; "none" clears it). A user picks the
  # instance, so it takes no list but the CPUs outside `cpus`
  # (./battlenet-confine-nix.sh).
  confineNix = writeShellApplication {
    name = "battlenet-confine-nix";
    runtimeInputs = [ systemd ];
    runtimeEnv.BATTLENET_DEFAULT_CPUS = if cpus == null then "" else cpus;
    text = builtins.readFile ./battlenet-confine-nix.sh;
  };
  confineNixUnit = writeTextDir "lib/systemd/system/battlenet-confine-nix@.service" ''
    [Unit]
    Description=Battle.net CPU confinement of nix-daemon.service (%i)

    [Service]
    Type=oneshot
    TimeoutSec=30s
    ExecStart=${lib.getExe confineNix} %i
  '';

  desktopItem = makeDesktopItem {
    name = "battlenet";
    desktopName = "Battle.net";
    comment = "Blizzard's game launcher, in ${protonName}";
    exec = "battlenet";
    inherit icon;
    categories = [ "Game" ];
    startupNotify = true;
    # The window class under Wine: the app_id from its Wayland driver, the
    # WM_CLASS under XWayland. Docks and task bars match a window to its entry
    # (and so its icon) by this.
    startupWMClass = "battle.net.exe";
    actions.kill = {
      name = "Stop Battle.net and its games";
      exec = "battlenet kill";
    };
  };

  # Battle.net starts the games, so these entries launch nothing of their own.
  # They exist so a dock has a name and an icon for a game window. Every WoW
  # edition (_retail_, _forever_, _classic_) runs as Wow.exe, so Wine gives
  # them all the class "wow.exe": the first entry, with the retail icon. A
  # dock that can tell the editions apart asks for "wow-<edition>.exe" first
  # (Dux Shell does with overlays/dux-shell-dock-wine-editions.patch in the
  # dotfiles this flake lives in); the Forever entry answers that.
  wowDesktopItem = makeDesktopItem {
    name = "battlenet-wow";
    desktopName = "World of Warcraft";
    exec = "battlenet";
    icon = "battlenet-wow";
    categories = [ "Game" ];
    noDisplay = true;
    startupWMClass = "wow.exe";
  };
  wowForeverDesktopItem = makeDesktopItem {
    name = "battlenet-wow-forever";
    desktopName = "World of Warcraft: Forever";
    exec = "battlenet";
    icon = "battlenet-wow-forever";
    categories = [ "Game" ];
    noDisplay = true;
    startupWMClass = "wow-forever.exe";
  };

  # ./icons, in the hicolor theme. battlenet.png is the largest icon in
  # Battle.net.exe. battlenet-wow.png is the Midnight app icon with its
  # background cut out (the retail Wow.exe only carries a 48px icon).
  # battlenet-wow-forever.png is the largest icon in the Forever Wow.exe, the
  # same emblem Battle.net shows for the game.
  icons = runCommand "battlenet-icons" { } ''
    install -Dm444 ${./icons/battlenet.png} $out/share/icons/hicolor/256x256/apps/battlenet.png
    install -Dm444 ${./icons/battlenet-wow.png} $out/share/icons/hicolor/256x256/apps/battlenet-wow.png
    install -Dm444 ${./icons/battlenet-wow-forever.png} $out/share/icons/hicolor/512x512/apps/battlenet-wow-forever.png
  '';
in
symlinkJoin {
  name = "battlenet-${version}";
  paths = [
    launcher
    threads
    wowBackup
    desktopItem
    wowDesktopItem
    wowForeverDesktopItem
    icons
    confineUnit
    gateUnit
    playingUnit
    confineNixUnit
  ];
  passthru = {
    inherit
      fhs
      inner
      launcher
      threads
      wowBackup
      ;
  };
  meta = {
    description = "Battle.net in ${protonName}, run directly in an FHS environment (no Steam, no umu)";
    homepage = "https://download.battle.net/";
    mainProgram = "battlenet";
    platforms = [ "x86_64-linux" ];
  };
}
