# Patch Dux Shell (./dux-shell-dock-wine-editions.patch) to give the dock a
# different icon for each edition of a Wine game. Wine names a window after
# its exe, and World of Warcraft's editions are all Wow.exe (_retail_,
# _forever_), so they shared the app id "wow.exe" and one icon. The dock
# button now reads the window's pid from Hyprland and the edition directory
# from /proc/PID/cmdline, and looks for a desktop entry whose StartupWMClass
# is "wow-<edition>.exe" before the plain app id's. flakes/battlenet ships
# the entries. Hyprland only, and only the dock: the bar's running-apps
# widget and the window switcher still go by app id. Cut against 2.2.0.
#
# It is applied by hand in postPatch, not through `patches`: the package
# builds from core/ (sourceRoot), and the QML lives beside it in
# ../quickshell, read-only until made writable. Only nebula builds dux-shell.
#
# A second patch, for a tray icon's own menu opening a screen away from a
# bottom bar, went on 2026-12-28: 2.2.0 computes the point itself
# (duxlabs-dev/dux-shell 9d52d9d15).
_final: prev: {
  dux-shell = prev.dux-shell.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      chmod -R u+w ../quickshell
      patch -d .. -p1 < ${./dux-shell-dock-wine-editions.patch}
    '';
  });
}
