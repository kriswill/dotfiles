# freehand — Microsoft's FreeHand agent harness (`freehand-ai` on PyPI; the
# command and import package are `freehand`). Built from the upstream tag.
#
# FreeHand requires anthropic>=1.13,<2 (SDK 2.x changes API-key
# authentication, upstream's pyproject says), and nixpkgs ships 2.x. So this
# package carries its own anthropic 1.17.0, inside its closure only: nothing
# else on the host sees it. Drop the pin once upstream accepts 2.x.
{
  lib,
  python3Packages,
  fetchFromGitHub,
  # Report interactive turns to the Herdr app (OSC 7501): ./herdr-status.patch.
  # The OpenRouter fixes and provider picker are in both builds.
  herdrStatus ? false,
}:
let
  anthropic = python3Packages.anthropic.overridePythonAttrs (_: rec {
    # pin-watch: freehand-anthropic tags anthropics/anthropic-sdk-python v* 1.x
    version = "1.17.0";
    src = fetchFromGitHub {
      owner = "anthropics";
      repo = "anthropic-sdk-python";
      tag = "v${version}";
      hash = "sha256-A4MOxZKCsc9LFiVDH1pL6ejDchOopJ4jHQiZQAwfbVU=";
    };
    # The SDK's suite needs a mock API server; nixpkgs tests its own version.
    doCheck = false;
  });
in
python3Packages.buildPythonApplication rec {
  # The project's name on PyPI, which nixpkgs' metadata check compares since
  # 2026-12-26. Command and module are `freehand`.
  pname = "freehand-ai";
  # pin-watch: freehand tags microsoft/FreeHand v*
  version = "0.2.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "microsoft";
    repo = "FreeHand";
    tag = "v${version}";
    hash = "sha256-n+oRhY0WNkGKYyriPGnq0i6Kh4jJxECVYbnAVgxsaRc=";
  };

  patches = [
    # TEMPORARY: OpenRouter app attribution headers, upstream PR #589 (see the
    # patch's header). Always on: it changes only requests to openrouter.ai.
    ./openrouter-attribution.patch
    ./openrouter-context.patch
    ./select-provider.patch
  ]
  ++ lib.optionals herdrStatus [
    ./herdr-status.patch
    ./herdr-askpass.patch
  ];

  build-system = [ python3Packages.setuptools ];

  dependencies = [
    python3Packages.prompt-toolkit
    python3Packages.rich
    anthropic
    # Since 0.1.6: resizes attached images over the sending budget in the terminal
    # (pillow>=13 on Python 3.11+).
    python3Packages.pillow
  ];

  # 0.2.0 tells the person about a newer release and to run `freehand update`,
  # which can't change a Nix build. Since 0.2.1 it also updates itself by
  # default, and this switches that off too (it would skip a store path anyway:
  # it needs a writable install from pip, uv or pipx).
  # FREEHAND_NO_UPDATE_CHECK= turns the notice on again.
  makeWrapperArgs = [
    "--set-default"
    "FREEHAND_NO_UPDATE_CHECK"
    "1"
  ];

  # Upstream's tests start model sessions and a browser.
  doCheck = false;
  pythonImportsCheck = [ "freehand" ];

  # Exercise the installed code without a network, account or live session.
  postInstall = ''
    export PYTHONPATH="$out/${python3Packages.python.sitePackages}:$PYTHONPATH"
    ${python3Packages.python.interpreter} ${./openrouter-context-test.py}
    ${python3Packages.python.interpreter} ${./select-provider-test.py}
  ''
  + lib.optionalString herdrStatus ''
    ${python3Packages.python.interpreter} ${./herdr-status-test.py}
    ${python3Packages.python.interpreter} ${./herdr-askpass-test.py}
  '';

  # The wrapper runs the real script as `.freehand-wrapped`, and that is the
  # process name tools then see (`ps`, the Herdr app's program table). Keep
  # the script under its own name so the process is called `freehand`.
  postFixup = ''
    mkdir -p $out/libexec/freehand
    mv $out/bin/.freehand-wrapped $out/libexec/freehand/freehand
    substituteInPlace $out/bin/freehand \
      --replace-fail "$out/bin/.freehand-wrapped" "$out/libexec/freehand/freehand"
  '';

  meta = {
    description = "Agent harness that leaves the decisions to the model, including what stays in its context";
    homepage = "https://github.com/microsoft/FreeHand";
    changelog = "https://github.com/microsoft/FreeHand/blob/v${version}/CHANGELOG.md";
    license = lib.licenses.mit;
    mainProgram = "freehand";
    platforms = lib.platforms.unix;
  };
}
