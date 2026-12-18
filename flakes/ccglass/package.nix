{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  bun,
}:
# ccglass is a pure-ESM Node app published as `ccglass` on npm. We build it into a
# single standalone executable with `bun build --compile`. buildNpmPackage gives us
# reproducible node_modules from the upstream package-lock.json (populated offline by
# npmConfigHook before buildPhase); bun then bundles + compiles.
#
# A small fork (fork.patch) is required because the compiled binary cannot do the
# script-relative disk reads upstream relies on:
#   - cli.js reads ../package.json for the version at load   -> hardcode the version
#   - server.js serves web/ via path.join(__dirname, ...)    -> embed assets in the binary
#   - cli.js spawns the MCP server as `process.execPath mcp.js` -> self-exec sentinel
# Re-check the patch on every version bump (see Risks in the plan).
let
  # --trim (bun 1.5, experimental) leaves the bun command line out of the
  # executable: about 65 MiB less, and it can't run as bun under BUN_BE_BUN.
  # Only for a bun that has the flag: the sub-flake's standalone build gets
  # nixpkgs' bun, which may be older than the hosts' (overlays/bun.nix).
  trim = lib.optionalString (lib.versionAtLeast bun.version "1.5.0") "--trim";
in
buildNpmPackage (finalAttrs: {
  pname = "ccglass";
  # pin-watch: ccglass tags jianshuo/ccglass v*
  version = "1.1.2-unstable-2026-10-11";

  src = fetchFromGitHub {
    owner = "jianshuo";
    repo = "ccglass";
    # No tag past v1.1.2 yet: pinned to upstream main. Go back to
    # `tag = "v${finalAttrs.version}"` at the next release.
    # pin-watch: ccglass-main ref jianshuo/ccglass heads/main
    rev = "aebfed32d1e9e36425f3c99fcfd6218aebe3eed7";
    hash = "sha256-SgRUJDN7Mz2wpMp/PpqFf1h3sXbtUigt1Con9z5oaNI=";
  };

  npmDepsHash = "sha256-wAs46NnewSWJn40WdXuNOd3xeEs96oPF1S325qhPwxQ=";

  patches = [
    ./fork.patch
    # Features, not compile fixes (upstreamable): decode zstd/gzip/br request
    # bodies for the log, and store Responses `instructions` as request.system.
    ./request-capture.patch
    # Off unless asked for: --auth-command (the proxy supplies the upstream bearer
    # token) and --client-key-env (requests must present a key). See the README.
    ./auth-command.patch
  ];

  nativeBuildInputs = [ bun ];
  dontNpmBuild = true; # upstream has no build script; we compile with bun instead

  buildPhase = ''
    runHook preBuild
    export HOME=$TMPDIR # keep bun from touching the real home
    bun build --compile ${trim} ./bin/ccglass.js --outfile ccglass
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 ccglass $out/bin/ccglass
    runHook postInstall
  '';

  meta = {
    description = "Local logging reverse-proxy + web dashboard that shows what coding agents send to the model";
    homepage = "https://github.com/jianshuo/ccglass";
    license = lib.licenses.mit;
    mainProgram = "ccglass";
    # Pure-JS deps + `bun build --compile` → builds a native binary on darwin and linux.
    platforms = lib.platforms.darwin ++ lib.platforms.linux;
    maintainers = [ { github = "kriswill"; } ];
  };
})
