# neovim that takes its size from the tty, not from in-band resize reports.
# A function from the wrapper's arguments (viAlias, withPython3, ...) to the
# wrapped package: modules/{nixos,darwin}/neovim.nix install it.
#
# nvim asks the terminal to report its size in-band (mode 2048) and trusts
# that over the tty. In Herdr, every window showing a terminal answers, each
# with its own pane's size, and nvim keeps the last answer. With one space
# open on nebula, k and mini, a 56x145 terminal answered 56x145, 56x61 and
# 53x90, and nvim drew itself at 53x90 in a corner (2026-12-18, herdr-core
# 0.1.23, app 0.1.21, nvim 0.13.0). yazi and lazygit read the tty, so it
# showed when they opened a file in nvim.
#
# nvim has no setting for this. Correcting 'lines' and 'columns' from the
# config gets the size right and the drawing wrong: the terminal UI keeps
# its own size and scrolls stale cells. So ./neovim-no-resize-events.patch
# adds a switch, NVIM_TUI_NO_RESIZE_EVENTS, and the wrapper sets it: nvim
# then never turns mode 2048 on and follows SIGWINCH and the tty, as it did
# before 0.11. That is right in every terminal, so it is not limited to
# Herdr. To see whether Herdr is fixed: `NVIM_TUI_NO_RESIZE_EVENTS= nvim`
# in a terminal that a second Herdr window also shows.
#
# Cost: neovim-unwrapped is compiled, not substituted from cache.nixos.org.
# CI builds it for nebula and k and pushes it to the FlakeHub cache.
#
# Drop this file, the patch and the two uses once Herdr answers mode 2048
# once, with the pty's size.
{ pkgs }:
let
  unwrapped = pkgs.neovim-unwrapped.overrideAttrs (old: {
    patches = old.patches or [ ] ++ [ ./neovim-no-resize-events.patch ];
  });
in
args:
pkgs.wrapNeovim unwrapped (
  args
  // {
    extraMakeWrapperArgs = "${
      args.extraMakeWrapperArgs or ""
    } --set-default NVIM_TUI_NO_RESIZE_EVENTS 1";
  }
)
