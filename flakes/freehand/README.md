# freehand

[FreeHand](https://github.com/microsoft/FreeHand), Microsoft's agent harness
(`freehand-ai` on PyPI, MIT), built from the upstream tag. The flake has the
package, an optional patch that reports turns to the
[Herdr](https://herdr.dev) desktop app, and one module for NixOS and
nix-darwin.

## Outputs

| Output | What |
|---|---|
| `packages.<system>.freehand` (`default`) | upstream's source, unpatched |
| `packages.<system>.freehand-herdr` | the same with `herdr-status.patch`; its check runs in the build |
| `checks.<system>.*` | both packages |
| `nixosModules.freehand`, `darwinModules.freehand` (`default`) | `programs.freehand`, the same file for both |

Systems: `aarch64-darwin`, `aarch64-linux`, `x86_64-linux`.

## The module

```nix
programs.freehand = {
  enable = true;              # FreeHand on the system PATH
  herdrStatus.enable = true;  # build with the Herdr status patch (default: false;
                              # a consumer can tie it to its Herdr option)
  # package = …;              # default: ./package.nix built from the host's pkgs
};
```

`programs.freehand.finalPackage` (read-only) is what gets installed:
`package.override { herdrStatus = …; }`. A replacement `package` must accept
that override. The module sets nothing else. FreeHand keeps its state and
sign-in in `~/.freehand` (`freehand login`).

## Packaging notes

- FreeHand requires `anthropic>=1.13,<2` and nixpkgs ships 2.x, so
  `package.nix` builds its own `anthropic` 1.13.0: nixpkgs' derivation with
  the version and source swapped and the tests off. It is in this package's
  closure only. Drop it once upstream accepts 2.x.
- `postFixup` moves the real script to `libexec/freehand/freehand`, so the
  process is called `freehand` and not `.freehand-wrapped`.
- `freehand update` does not apply to this build.

## The Herdr status patch

Herdr lists a terminal as an agent only when its program reports a status
with OSC 7501. FreeHand 0.1.5 reports none, and its user hooks have no
turn-start event. `herdr-status.patch` adds the reports to the interactive
screen (`src/freehand/ui.py`):

- `idle` when the screen starts and `working` when a turn starts. When the
  busy interval ends: `done` if the model replied or the person stopped the
  turn, `error` if the turn ended on its own without a reply (the provider
  failed, the context is full, another FreeHand holds the session). The
  reason is on the screen. A later turn replaces the state.
- It reports only when `HC_TERMINAL_ID` is set and standard output is a
  terminal, and never when `COORD_LAUNCHED_BY` or `SUITE_LAUNCHED_BY` is set:
  a coordinator's supervisor reports for its own workers.
- The status carries the state and `app=freehand`, nothing from the
  conversation.
- On a reporting terminal the periodic redraw goes from 120 ms to 1 s,
  because the faster one kept `hc send` from seeing settled output and
  delivering a message. FreeHand draws its working dot, the light along the
  line and the clocks from the time of each redraw, so while a turn runs the
  patch redraws every 120 ms itself.

`herdr-status-test.py` runs in the patched build with a scripted turn (no
provider, model or account): what is written and when, the cases that must
stay silent, and that the 120 ms redraw runs during a turn and stops after.

Not reported: `blocked` (FreeHand has no permission prompt; its own
questions do not report).

## Updating

1. Set `version` in `package.nix` to the new tag and the hash to
   `lib.fakeHash`; build and paste the hash nix prints.
2. `nix build .#freehand-herdr`. If the patch no longer applies, apply it by
   hand in a checkout of the new tag and replace the file with `git diff`.
3. In a Herdr terminal run the patched build with `FREEHAND_HOME` pointing
   at a scratch folder. `hc get <terminal> --json` should show
   `{"app":"freehand","state":"idle"}`; after `hc send <terminal> "hi"` it
   shows `working`, then `done`, and `turn` goes up by one. With
   `--api-base http://127.0.0.1:9/v1` and any `OPENAI_API_KEY` the turn
   fails without a network call and ends in `error`.
4. Remove the patch when upstream reports to the terminal itself.

## Using it from another flake

```nix
inputs.freehand = {
  url = "./flakes/freehand"; # or the repository it moves to
  inputs.nixpkgs.follows = "nixpkgs";
  inputs.flake-parts.follows = "flake-parts";
};
```

Import `inputs.freehand.nixosModules.freehand` or
`inputs.freehand.darwinModules.freehand` and set `programs.freehand.enable`.
