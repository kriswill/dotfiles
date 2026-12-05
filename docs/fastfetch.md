# fastfetch manual (nebula)

A working reference for **fastfetch** as configured on `nebula` (Hyprland;
day to day inside Herdr panes, also bare ghostty and ghostty+tmux). Distilled
from the upstream wiki and **verified against the binary and live rendering
on this machine** (screenshots of real ghostty, tmux and Herdr panes).
Maintained for Claude's use: keep it accurate, prune what stops being true,
and record real gotchas in **Learned behaviours & workarounds** at the bottom.

## Version & state on nebula (read this first)

Checked 2026-11-21:

```
$ fastfetch --version
fastfetch 2.70.0 (x86_64)
$ kitten --version
kitten 0.48.2 created by Kovid Goyal    # from pkgs/kitten.nix (prebuilt static binary)
$ command -v fastfetch kitten
/run/current-system/sw/bin/fastfetch
/run/current-system/sw/bin/kitten        # required by logo type "kitty-icat"
$ ghostty --version; tmux -V; hc --version; herdr-app --version
Ghostty 1.4.0
tmux 3.8
hc 0.1.21
herdr-app 0.1.16
```

Where the PNG logo renders:

| Terminal | Logo | Why |
|---|---|---|
| ghostty | ✓ | `kitty-icat` works as is |
| ghostty + tmux | ✓ | needs tmux's `TERM` ≠ `screen` (below) |
| ghostty + herdr TUI (`herdr`, our fork) | removed | the TUI was dropped on 2026-12-05 (upstream no longer maintains it); it drew the logo with `experimental.kitty_graphics` + the pixel-size fix (≥ v0.8.0) |
| Herdr app / herdr-core (`hc`) pane | ✓ | only through the kitten shim ("Inside Herdr" below) |
| `devenv shell` inside a Herdr pane | ✓ | same shim |

- **Install:** fastfetch comes from snowglobe-factory's package set (it's on the
  system `PATH`, not declared in this repo). `kitten` comes from
  `pkgs/kitten.nix` (prebuilt static binary, darwin-arm64 + linux-amd64),
  added to nebula's `environment.systemPackages` in
  `modules/hosts/nebula/configuration.nix`. It used to ride in with the full
  `kitty` package from snowglobe's hyprland module until commit `907cf90`
  dropped kitty — which silently broke the logo (ASCII fallback,
  ``running `kitten icat` failed command not found``).
- **Config:** `home/fastfetch/.config/fastfetch/config.jsonc`, a **stowed**
  dotfile (symlinked into `~/.config/fastfetch/` by `dotfiles-stow.nix`, not
  nix-managed). The config carries no logo `source`: each host sets
  `programs.fastfetch.logo` (a filename beside the config in the stow tree —
  `Nebula.png` here, `hexley-nix.png` on the Macs) and the module wraps the
  binary with `--logo`; CLI flags beat config.jsonc, so a stray
  `source` (the `76a05ff` merge once pointed it at the Apple `logo.png`)
  can no longer change what renders.
- **Nix side:** the `flakes/fastfetch` sub-flake (its `README.md` is the
  reference): `package.nix` is the wrapper, `kitten-shim.sh` the shim,
  `module.nix` the options for both OSes. `modules/{darwin,nixos}/fastfetch.nix`
  re-export that module and install its `finalPackage`.

## The logo image situation on nebula (the load-bearing facts)

**Terminal here is ghostty (1.4.0 now, 1.3.1 when this was tested), not kitty.** ghostty speaks the kitty graphics
protocol but is *not* the kitty terminal — this is why the macOS recipe doesn't
transplant unchanged. Two independent things have to be true for the PNG to
render inside tmux:

1. **`logo.type` must be `"kitty-icat"`.** It is the *only* image protocol that
   renders in ghostty+tmux here. Verified by screenshotting every variant in a
   real pane:

   | `logo.type` | ghostty direct | ghostty + tmux | why |
   |---|---|---|---|
   | `kitty` (native) | ✗ malformed | ✗ | fastfetch emits a payload **2× the declared size** → ghostty logs `unexpected length … expected_len=594000 actual_len=1188000` / `erroneous kitty graphics response: EINVAL` and draws nothing |
   | `kitty-direct` | ✓ | ✗ (ASCII) | terminal reads the file itself; falls back to builtin ASCII under tmux |
   | `sixel` | — | ✗ (ASCII) | falls back to builtin ASCII under tmux |
   | `kitty-icat` | ✓ | **✓** | shells out to `kitten icat`, which handles tmux passthrough correctly |

2. **tmux's `TERM` must NOT be the literal string `"screen"`.** This is the part
   that actually broke nebula. See next section.

`kitty-icat` shells out to `kitten icat`; pros = works in tmux + gif animations +
good performance; con = it **clears the screen** before drawing (a `kitten icat`
limitation). The `kitten` binary must be on `PATH` (it is here).

## Why it silently fell back to ASCII inside tmux (the bug we fixed)

fastfetch hard-blocks **every** image logo type when `TERM` is *exactly*
`"screen"`. From `src/logo/image/image.c` (2.64.2):

```c
const char* term = getenv("TERM");
if ((term && ffStrEquals(term, "screen")) || getenv("ZELLIJ")) {
    if (printError)
        fputs("Logo: Image logo is not supported in terminal multiplexers\n", stderr);
    return false;   // → falls back to builtin ASCII
}
```

tmux on nebula had **no `default-terminal`** set, so it defaulted to bare
`screen` → `TERM=screen` inside every pane → the guard tripped → builtin NixOS
ASCII snowflake instead of the PNG, **silently** (the error only prints with
`--show-errors`). It works on macOS because that tmux uses a non-`screen` TERM.

**The check is an exact string compare.** Anything else — `tmux-256color`,
`screen-256color`, `xterm-ghostty` — passes. Fix lives in
[`tmux.md`](tmux.md): `set -g default-terminal "tmux-256color"`. After that,
`logo.type: "kitty-icat"` renders in ghostty+tmux. (Both changes are required;
either one alone still shows ASCII.)

> Diagnostic reflex: if the logo is ASCII when you expect the image, run
> `fastfetch --show-errors` in the real pane. `Image logo is not supported in
> terminal multiplexers` = the `TERM=="screen"` guard. `Image logo is not
> supported in pipe mode` = stdout is redirected/not a tty (e.g. you piped it).

## Inside Herdr: herdr-core (`hc`) and the Herdr app

The Herdr app draws kitty images, but fastfetch's fixed `kitten icat`
arguments never get one onto the screen there. Two separate failures, both
reproduced on hc 0.1.21 / herdr-app 0.1.16 (2026-11-21):

| Where | What you see | Cause |
|---|---|---|
| a plain Herdr pane | the builtin ASCII logo | the pty reports no pixel size, and kitten refuses to draw without one |
| `devenv shell` in a Herdr pane | an empty logo box beside the text | kitten sends the image as a temp file, which Herdr refuses |

**No pixel size in the pty.** `TIOCGWINSZ` gives `(46, 123, 0, 0)`: rows and
columns, zero pixels. kitten reads only that, and fails with `Terminal does
not support reporting screen sizes in pixels`
(``Logo (kitty-icat): `kitten icat` returned empty output`` under
`--show-errors`). The terminal does know its size: `CSI 14 t` answers
`ESC[4;1196;1476t` and `CSI 16 t` answers a 26×12 cell. Upstream:
[herdr-app#81](https://github.com/herdrdev/herdr-app/issues/81), with the
core half proposed in
[herdr-core#217](https://github.com/herdrdev/herdr-core/pull/217) (open, and
by its own review a freshly opened pane would still start at 0×0).

**File transfer inside `devenv shell`.** devenv 2.4 runs the shell in its own
pty behind its own libghostty-vt, and that pty does report pixels, so kitten
gets further. It then asks which transfer methods work, devenv's layer says
yes to files, and kitten emits 112 bytes: `ESC_Ga=T,q=2,t=t,…;<path under
/dev/shm>`. Herdr refuses file media
([herdr-app#302](https://github.com/herdrdev/herdr-app/issues/302); its reply
to the query is `EINVAL: unsupported medium`) and `q=2` hides the error.
fastfetch has already reserved the 27 columns, hence the empty box. A viewer
on another machine couldn't open that path anyway.

**The fix is `flakes/fastfetch/kitten-shim.sh`**, a `kitten` that
`flakes/fastfetch/package.nix` puts first on fastfetch's PATH and nowhere
else. For `icat` in a herdr-core terminal (`HC_TERMINAL_ID` is set, and
survives into `devenv shell`), it asks the terminal for `CSI 14 t` and runs
the real kitten with two more arguments:

```
--transfer-mode=stream --use-window-size=<cols>,<rows>,<width px>,<height px>
```

Any other call goes to the real kitten unchanged, so ghostty and tmux behave
exactly as before. So does a call with no terminal, or one whose terminal
hasn't answered within 0.3 s. It costs about 5 ms a run (62 ms against 57 ms for kitten
alone, 30 runs each).

Forcing `stream` does a second job. Herdr answers a kitty graphics query late
and more than once
([herdr-app#533](https://github.com/herdrdev/herdr-app/issues/533)): a probe
of query + DA1 read back `OK`, DA1, `OK`. kitten's detection stops reading at
DA1, so the second reply lands in the shell as typed text
(`^[_Gi=1;OK^[\…` on the prompt). With `stream` kitten asks nothing.
`CSI 14 t` is answered by the core alone, once.

What still doesn't work, and what to expect:

- **Only fastfetch is fixed.** A bare `kitten icat x.png` in a Herdr pane
  still fails on the pixel size. By hand:
  `kitten icat --transfer-mode=stream --use-window-size=$COLUMNS,$LINES,<w>,<h> x.png`.
- **A terminal no window is showing** still answers `CSI 14 t`, with a
  default 10×20 cell, so the logo is sent into it. An image sent before a
  viewer attaches may be missing once one does
  ([herdr-core#234](https://github.com/herdrdev/herdr-core/issues/234)):
  an empty box, where there used to be ASCII.
- **The logo is 18.7 rows tall in a Herdr pane** (27 columns of a 12×26
  cell are 324 px, so the 2:3 image is 486 px), and fastfetch leaves the
  cursor on row 19. Whatever prints next overlaps the logo's last row; with
  the prompt's leading blank line that's invisible.
- **When to remove the shim:** `--use-window-size` once a release fills the
  pty's pixel fields (#217), `--transfer-mode=stream` once Herdr takes file
  media or answers queries in order (#302, #533). To test without the shim,
  run the unwrapped binary that sits beside the wrapper:
  `"$(dirname "$(readlink -f "$(command -v fastfetch)")")/.fastfetch-wrapped" --logo ~/.config/fastfetch/Nebula.png`.

### Testing in a Herdr pane

No ghostty window needed: drive a pane with `hc` and take the app's own
frame.

```sh
hc ls                                  # find a zsh pane in the visible tab
hc send t13n "clear; fastfetch --show-errors; echo FF_DONE"
hc wait t13n --output FF_DONE --timeout 30
herdr-app shot /tmp/shot.png           # the whole window, 3336x1352 here
magick /tmp/shot.png -crop 1700x700+1800+40 +repage /tmp/pane.png   # then Read it
hc read t13n | cat -n                  # text rows, to check where the cursor ended
```

- The shim's logic has a check that needs no pane:
  `nix build ./flakes/fastfetch#checks.x86_64-linux.kitten-shim -L` runs it
  against a stand-in kitten and three `script(1)` terminals. It can't show
  the image on screen; the steps above do.
- `herdr-app shot` is the frame the window shows. If the person has moved to
  another tab, it is their tab, not the pane under test: check
  `herdr-app ls` for the active tab, and count bytes instead of switching
  their view.
- Run probes from a script inside the pane and log to a file. The agent's
  own shell has no tty, and `hc read` returns text, never images.
- The pixel fields of any pane, from outside:
  `python3 -c "import fcntl,termios,struct,os,sys; print(struct.unpack('HHHH', fcntl.ioctl(os.open(sys.argv[1], os.O_RDONLY|os.O_NOCTTY), termios.TIOCGWINSZ, b'\0'*8)))" /dev/pts/N`
  (`readlink /proc/<pid>/fd/0` for N, pid from `hc get <t>`).
- What kitten really emits: run it as fastfetch does, with stdout to a file
  (`kitten icat -n --align=left --place=27x20@0x0 --scale-up x.png > out.bin`).
  112 bytes is a file handoff, about 260 KB is the image streamed.
- Don't send the next command while `devenv shell` is exiting. It runs in
  the inner shell, and devenv's teardown wipes the image it just drew, which
  reads as a failure.
- `hc run <cmd>` from the agent's shell makes a terminal with no pane, at a
  default 120×200. It is not a stand-in for a pane the app shows.

## Config options (official `logo` object)

`config.jsonc` → top-level `"logo": { … }`. Keys verified against the upstream
wiki (2.64.2):

| Key | Meaning | Default |
|---|---|---|
| `type` | logo type enum (below) | `"auto"` |
| `source` | file path / builtin name / data | `""` |
| `width` | image width **in characters** (aspect-preserved if `height` unset) | — |
| `height` | image height **in characters** | — |
| `padding` | shorthand for left+right padding | — |
| `paddingTop` | rows above the logo | `0` |
| `paddingLeft` | columns left of the logo | `0` |
| `paddingRight` | columns between logo and info block | `4` |
| `color1`…`color9` | override builtin-ASCII colors | `""` |
| `preserveAspectRatio` | iTerm protocol only | `false` |
| `recache` | refresh cached logo data | — |
| `separate` | render logo on its own line, info below | — |
| `printRemaining` | print info lines that overflow past the logo | `true` |

**`type` enum:** `auto`, `builtin`, `small`, `file`, `file-raw`, `data`,
`data-raw`, `sixel`, `kitty`, `kitty-direct`, `kitty-icat`, `iterm`, `chafa`,
`raw`, `none`. CLI shortcuts exist for the image ones (`--kitty-icat <path>` ==
`--logo-type kitty-icat --logo <path>`).

Remarks that matter here:
- `kitty-direct` and `iterm` **require** both `width` and `height`.
- `kitty-icat` sizes via `kitten icat`; our config sets `width: 27, height: 20`
  (characters) to match the info block height.
- Image protocols (`sixel`/`kitty`/`iterm`/`chafa`) need fastfetch built with
  ImageMagick — `kitty-icat` sidesteps that by delegating to `kitten`.

## Current nebula config (the working state)

```jsonc
"logo": {
  "type": "kitty-icat",
  // source comes from the wrapper: programs.fastfetch.logo = "Nebula.png"
  "width": 27,
  "height": 20
}
```

## How these facts were tested (ghostty + Hyprland + grim harness)

There is no controlling tty in the agent's shell, so `kitten icat`/fastfetch
image rendering can't be reproduced by running them directly — they error with
`open /dev/tty: no such device or address` or fall to "pipe mode". The image
*does* render in a real on-screen ghostty pane, so the reliable method is to
**launch a real ghostty window, run the command in it, and screenshot the
compositor.** Recipe (Hyprland, Wayland output `wayland-1`):

```sh
export HYPRLAND_INSTANCE_SIGNATURE=$(ls /run/user/1000/hypr | head -1)

# 1. Launch ghostty detached, running the test, holding open with sleep.
#    Use setsid + disown so it survives the tool call; a unique --title makes
#    it findable. Wrap in tmux for the in-tmux case.
setsid zsh -lc 'WAYLAND_DISPLAY=wayland-1 ghostty --title=TEST -e zsh -lc \
  "cd ~/.config/fastfetch; fastfetch --show-errors --logo-type kitty-icat \
   --logo ~/.config/fastfetch/Nebula.png; echo READY; sleep 600"' & disown

# 2. Find the window's pixel geometry by its title (scale is 1.0 here, so
#    compositor logical coords == grim pixel coords).
hyprctl clients -j | jq -r '.[]|select(.title=="TEST")|"\(.size[0])x\(.size[1])+\(.at[0])+\(.at[1])"'
# e.g. 1691x1362+1462+1022

# 3. Screenshot the whole layout, crop to the window, downscale to read it.
WAYLAND_DISPLAY=wayland-1 grim /tmp/shot.png
magick /tmp/shot.png -crop 1691x1362+1462+1022 +repage -resize 900x /tmp/win.png
# then Read /tmp/win.png
```

Hard-won gotchas from doing this (so the next session doesn't relearn them):

- **`grim` captures all outputs into one image** (here `4880x3440` across two
  3440x1440 monitors at `+0,0` and `+1440,1000`). Crop by the window geometry
  from `hyprctl`, don't eyeball.
- **Match the window by a unique `--title`, not by `pid` or a title substring.**
  This Claude session's own ghostty window had `fastfetch` in its title and kept
  getting matched/cropped by mistake. All ghostty share `class
  com.mitchellh.ghostty`; the editor/Claude window here is pid `2853` — exclude
  it when bulk-killing test windows.
- **The window must be wide enough** or fastfetch drops the image and prints the
  big builtin ASCII logo — a too-narrow tiled pane (e.g. 411px) reads as a false
  "fallback". Float+enlarge or just let it tile full-width.
- **`default-terminal` only applies at pane creation**, so testing the tmux fix
  needs a *fresh* tmux server with the setting already loaded — don't `tmux set`
  it into a running pane and expect `TERM` to change. Use a private socket and an
  explicit config so you don't disturb the user's live server:
  `tmux -L test -f /tmp/test.conf new-session "…"`, and
  `tmux -L test kill-server` to clean up.
- **Don't redirect fastfetch's stdout to capture errors** — it then thinks it's
  piped and refuses the image for an unrelated reason ("pipe mode"). Run on the
  tty with `--show-errors` and read the error off the screenshot instead.
- **Avoid `pkill -f` to clean up test windows** — it matched and killed the
  agent's own command chain (exit 144). Kill by explicit pid from `hyprctl
  clients -j` instead.

## Learned behaviours & workarounds

- **Both OSes pick the logo at the package layer, not in config.jsonc** —
  the `flakes/fastfetch` module (re-exported by
  `modules/{darwin,nixos}/fastfetch.nix`) declares `programs.fastfetch.logo` (+ `logoPaddingTop`) and wraps the
  binary in `package.nix` (symlinkJoin + wrapProgram, same idiom as
  `modules/darwin/diffnav.nix`) with `--logo
  "$HOME/.config/fastfetch/<logo>"`; each host sets the option beside its
  registration. On nixos the wrapped package rides in through snowglobe-factory's
  own `programs.fastfetch.package` option (no colliding second copy); the
  darwin twin adds it to `environment.systemPackages`. Darwin hosts use
  `hexley-nix.png` (Hexley the platypus — Darwin's mascot — on the Nix
  snowflake, 580×502; lives in the stow tree beside Nebula.png, as does
  `dark-apple.png`, the old Apple logo renamed). Logo type and the 27×20 box
  still come from config.jsonc; `kitten icat` fits the image inside the box
  preserving aspect — by screenshot the wide Hexley image width-fits at ~13
  rows beside ~19 rows of output, so darwin defaults `logoPaddingTop = 3` to
  drop it toward vertical center (nebula uses 0). Tune the option, or add
  `--logo-width`/`--logo-height` in the wrapper for independent sizing.
  (2026-08-03)
- **A root-owned `.cache/` inside a stow package silently kills its restow** —
  a sudo'd tool (most plausibly a root `fastfetch` run resolving the stowed
  config to its repo realpath and dropping its cache next to it) created
  root-owned `home/fastfetch/.config/fastfetch/.cache/`. User-level stow
  couldn't read it → errored → activation logged only
  `stow: WARNING conflict/error on fastfetch, skipped` (since 2026-10-24 a
  `{"stow":"conflict","pkg":"fastfetch",…}` event that carries stow's own
  message; nrs renders it as `✗ fastfetch conflicted, skipped`) → files added/renamed
  in the package after that point never got symlinked (the wrapper's
  `--logo` path dangled, so macOS fell back to the builtin ASCII apple; git
  isn't involved anywhere — stow deploys the live working tree, tracked or
  not). Same phenomenon previously hit the repo root (2026-07-15 `.gitignore`
  entry). Fixed in `lib/stow-restow-script.nix`: stow now runs with
  `--ignore='\.cache' --ignore='\.DS_Store'` (name-matched before opening, so
  unreadable droppings can't fail the package), and `.gitignore` ignores
  `**/.cache/`. Removing such a dir without sudo: you can't `mv` it to a new
  parent (macOS needs write on the dir itself to rewrite `..`) — only
  `sudo rm -rf` it. (2026-08-03)
- **The Herdr app and herdr-core need the kitten shim.** The pty has no pixel
  size, and inside `devenv shell` kitten hands the image over as a file that
  Herdr refuses. `flakes/fastfetch/kitten-shim.sh` adds `--use-window-size`
  (from `CSI 14 t`) and `--transfer-mode=stream` for fastfetch only. Checked
  by screenshot in a plain pane and in `devenv shell`, 20 of 20 runs each
  streaming the full image; the Macs get the same wrapper but weren't
  tested. Full story: "Inside Herdr" above. (2026-11-21)
- **A `stty` timeout does not survive bash's `read -d`.** The shim first
  waited for the size reply with `stty raw min 0 time 3`. With a delimiter,
  `read` sets the terminal to block (VMIN 1) for the read, so against a
  terminal that never answers it waited for ever. Every terminal tried by
  hand answered; the sub-flake's check, which has a silent one, found it.
  The wait is `read -t 0.3` now. (2026-11-21)
- **History since 2026-12-05: the herdr TUI is no longer installed** (its
  fork input, `home/herdr` config and `herdr-nav` are gone), so nothing below
  about it applies to a current machine.
- **The entry below is about the herdr TUI (`herdr`, the `herdr-cli` fork),
  not the app.** Its fix, a pty that reports pixels, is exactly what
  herdr-core still lacks.
- **No image logo is possible inside herdr (0.7.5 stable)** — but with the
  upstream-flake pin below this is FIXED on both OSes: darwin joined the pin
  in `df2d5ae` (2026-08-01), and the kitty-icat logo verified rendering inside
  herdr on macOS by screenshot (2026-08-03). The rest of this entry describes
  stock 0.7.5. herdr's pty reports no
  pixel dimensions and doesn't answer the `CSI 14 t` screen-size query, so
  *every* image path dies: `kitty-icat` → ``kitten icat` returned empty
  output` (`kitten icat --detect-support` → "Terminal does not support
  reporting screen sizes in pixels"), `chafa` →
  `getCharacterPixelDimensions() failed` even with explicit
  `--logo-width/--logo-height`. Inside herdr fastfetch always falls back to
  the builtin ASCII; the PNG renders only in a bare ghostty pane (or
  ghostty+tmux — tmux passes the pixel ioctl through). Not fastfetch-specific:
  yazi's image preview is blank under herdr for the same reason (`yazi
  --debug`: detects Ghostty via the leaked `GHOSTTY_*` env vars and picks the
  Kgp adapter, but `csi_16t: (0, 0)` and `Dimension.available … width: 0,
  height: 0`). Both halves are known upstream
  ([herdrdev/herdr](https://github.com/herdrdev/herdr)); nothing to file:
  - **Graphics passthrough** exists behind `experimental.kitty_graphics =
    true` in herdr's `config.toml` — off by default; our stow config
    (`home/herdr`) now sets it. Enabling it silently requires a server
    restart + fresh pane; `herdr server reload-config` claims "applied" but
    renders nothing
    ([#1843](https://github.com/herdrdev/herdr/issues/1843), feature origin
    [#111](https://github.com/herdrdev/herdr/issues/111)).
  - **Pixel-size queries** (CSI 14t/16t answered 0×0, `TIOCGWINSZ` pixel
    fields zero) were exactly
    [#835](https://github.com/herdrdev/herdr/issues/835) — fixed on master,
    first shipped in preview `preview-2026-07-29-44b3adb12552`, now in stable
    [`v0.8.0`](https://github.com/herdrdev/herdr/releases/tag/v0.8.0)
    (released 2026-08-03), **which nixpkgs does not yet carry** (still 0.7.5).
    Both OSes therefore pin ≥ v0.8.2 via the `herdr` flake input — bumped to
    the `v0.8.2` tag (2026-08-22), and since 2026-08-30 pointing at the
    kriswill/herdr staging fork's `custom` branch, now its `v0.9.5-custom` tag (upstream tag + our tab-bar
    commits; see knowledge/decisions/herdr-ansi-tab-bar-entries.md).
    `modules/{darwin,nixos}/herdr.nix` consume it, built from source — the
    binary reports the pinned version + fork rev (e.g.
    `0.8.2-kriswill-custom.b1b9e98`), unlike the earlier preview pin which
    still said "0.7.5". (2026-08-03) The pin no longer tracks nixpkgs at all: the
    fork carries patches nixpkgs will never ship, so nebula's
    `herdr-update-check` timer instead flags each new upstream (herdrdev/herdr)
    stable release newer than the fork's base, the cue to rebase `custom` and
    retag. (2026-10-24)

- **ASCII instead of the PNG inside tmux = `TERM=="screen"` guard**, not a
  terminal/passthrough problem. Proof: raw `kitten icat ~/.config/fastfetch/Nebula.png`
  renders perfectly in the same ghostty+tmux pane. Fix is the tmux
  `default-terminal`, not anything in fastfetch. (2026-06-20)
- **Use `kitty-icat`, never native `kitty`, with ghostty.** Native `kitty`
  ships a payload exactly 2× the declared length and ghostty rejects it
  (`EINVAL`). `kitty-direct`/`sixel` work bare but fall back to ASCII under tmux.
  (2026-06-20)
- **`KITTY_WINDOW_ID=1` does NOT bypass the guard** — tried it; the gate is purely
  `TERM=="screen" || $ZELLIJ`, it does not consult terminal-identity env vars.
  Only changing `TERM` works. (2026-06-20)
- **ghostty leaks `GHOSTTY_RESOURCES_DIR`/`GHOSTTY_BIN_DIR` through tmux** (they
  survive into the pane), but fastfetch's image guard ignores them. Inside tmux
  fastfetch reports `Terminal: tmux 3.6a`; outside it reports `Terminal: ghostty
  1.3.1`. Not actionable for the logo, but explains the "Terminal" line flipping.
  (2026-06-20)

## Sources

- [fastfetch — Logo options wiki](https://github.com/fastfetch-cli/fastfetch/wiki/Logo-options)
- [fastfetch `src/logo/image/image.c` @ 2.64.2](https://github.com/fastfetch-cli/fastfetch/blob/2.64.2/src/logo/image/image.c) — the `TERM=="screen"` guard
- [fastfetch #861 — Don't disable image logos inside tmux](https://github.com/fastfetch-cli/fastfetch/issues/861)
- [Discussion #1039 — use kitten icat for logo](https://github.com/fastfetch-cli/fastfetch/discussions/1039)
- Machine-verified on nebula via screenshots of real ghostty+tmux panes (grim + `magick` crop), `fastfetch --show-errors`, `fastfetch -s terminal`, and `env` diffs in/out of tmux, 2026-06-20.
- [herdr-app#81](https://github.com/herdrdev/herdr-app/issues/81) (no pixel size in `TIOCGWINSZ`), [herdr-core#217](https://github.com/herdrdev/herdr-core/pull/217) (the proposed fix), [herdr-app#302](https://github.com/herdrdev/herdr-app/issues/302) (file media never draws), [herdr-app#533](https://github.com/herdrdev/herdr-app/issues/533) (late graphics replies)
- Machine-verified in Herdr panes on nebula (`hc send` + `herdr-app shot`), with `TIOCGWINSZ`/`CSI 14t`/`16t` probes and kitten's raw output captured, 2026-11-21.
