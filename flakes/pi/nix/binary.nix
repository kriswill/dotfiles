# Ours, entirely: pi as the standalone executable upstream ships in its
# releases, compiled with `bun build --compile`, instead of the npm bundle run
# by Node that upstream's nix/package.nix (./package.nix) installs.
#
# It follows upstream's scripts/build-binaries.sh for one platform: the same
# three entry points and compile flags, then the files the executable reads
# from its own directory (isBunBinary in src/config.ts: package.json for the
# version, themes, assets, the export template, docs, examples, photon's wasm
# and the native TUI helper for this OS and CPU).
#
# The workspace build is upstream's, reused through ./package.nix's
# passthru.workspacePackages with only its installPhase replaced, so `patches`
# and the model-catalog pin apply here too. Node and npm are needed for that
# build and for nothing after it: the result must not reference Node
# (disallowedReferences), and the wrapper puts none on PATH. `pi install
# npm:…` therefore needs an npm from the user's own PATH (upstream's wrapper
# appended Node's for that); `npmCommand` in settings.json names another.
#
# A compiled executable is a copy of bun with the program appended, so it must
# not be stripped or have its ELF headers rewritten. nixpkgs' bun already has
# the right interpreter, and only the native helper is auto-patched on Linux.
{
  lib,
  stdenv,
  autoPatchelfHook,
  bun,
  fd,
  libxcb,
  makeWrapper,
  nodejs_22,
  pi-node,
  ripgrep,
  wl-clipboard,
  xclip,
}:

let
  os = if stdenv.hostPlatform.isDarwin then "darwin" else "linux";
  cpu = if stdenv.hostPlatform.isAarch64 then "arm64" else "x64";
  native = "native/${os}/prebuilds";
  # --trim (bun 1.5, experimental) leaves the bun command line out of the
  # executable: about 65 MiB less, and it can't run as bun under BUN_BE_BUN.
  # Only for a bun that has the flag: the sub-flake's standalone build gets
  # nixpkgs' bun, which may be older than the hosts' (overlays/bun.nix).
  trim = lib.optionalString (lib.versionAtLeast bun.version "1.5.0") "--trim";
in
pi-node.passthru.workspacePackages.overrideAttrs (old: {
  pname = "pi";

  nativeBuildInputs =
    old.nativeBuildInputs
    ++ [
      bun
      makeWrapper
    ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    stdenv.cc.cc.lib
    libxcb
  ];

  dontStrip = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;

  installPhase = ''
    runHook preInstall

    export HOME="$TMPDIR" # keep bun's cache out of the real home
    mkdir -p "$out/lib/pi/theme" "$out/lib/pi/assets" "$out/lib/pi/${native}" "$out/bin"
    cd packages/coding-agent

    # Bun embeds a worker script only when it is an explicit entry point, and
    # places it relative to the entry points' common directory, so the main
    # entry stays in dist/ (upstream's note in scripts/build-binaries.sh).
    bun build --compile ${trim} \
      --no-compile-autoload-bunfig --no-compile-autoload-dotenv \
      --compile-autoload-package-json \
      ./dist/bun/cli.js ./src/utils/image-resize-worker.ts ./src/extensions/codemode/worker.ts \
      --outfile "$out/lib/pi/pi"

    cp package.json README.md CHANGELOG.md \
      ../../node_modules/@silvia-odwyer/photon-node/photon_rs_bg.wasm "$out/lib/pi/"
    cp dist/modes/interactive/theme/*.json "$out/lib/pi/theme/"
    cp dist/modes/interactive/assets/* "$out/lib/pi/assets/"
    cp -R dist/core/export-html docs examples "$out/lib/pi/"
    cp -R "../tui/${native}/${os}-${cpu}" "$out/lib/pi/${native}/"

    # fd, ripgrep and the clipboard tools are pi's own dependencies and take
    # precedence. PI_SKIP_VERSION_CHECK: a store path can't take `pi update`.
    makeWrapper "$out/lib/pi/pi" "$out/bin/pi" \
      --set-default PI_SKIP_VERSION_CHECK 1 \
      --prefix PATH : ${
        lib.makeBinPath (
          [
            fd
            ripgrep
          ]
          ++ lib.optionals stdenv.hostPlatform.isLinux [
            wl-clipboard
            xclip
          ]
        )
      }

    runHook postInstall
  '';

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    autoPatchelf "$out/lib/pi/native"
  '';

  disallowedReferences = [ nodejs_22 ];

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test "$("$out/bin/pi" --version)" = "${old.version}"
    # Load the native TUI helper, so a missing library fails the build rather
    # than silently disabling clipboard support.
    for helper in "$out/lib/pi/${native}/${os}-${cpu}"/*.node; do
      bun -e "require('$helper')"
    done
    runHook postInstallCheck
  '';

  meta = pi-node.meta // {
    platforms = [
      "aarch64-darwin"
      "aarch64-linux"
      "x86_64-linux"
    ];
  };
})
