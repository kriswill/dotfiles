# dotbar — braille-dot progress bars for statuslines and terminals
# (tlehman/dotbar). The Claude Code statuslines draw their context and
# rate-limit bars with it (home/claude-me/.claude-me/statusline.sh,
# home/claude-work/.claude-work/statusline-command.sh) and fall back to plain
# text without it. The package is the flake input's own, put on pkgs by the
# inline overlay in modules/overlays.nix.
{
  flake.modules.darwin.dotbar = { pkgs, ... }: { environment.systemPackages = [ pkgs.dotbar ]; };
}
