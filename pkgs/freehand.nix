# freehand — Microsoft's FreeHand agent harness (`freehand-ai` on PyPI; the
# command and import package are `freehand`). Built from the upstream tag.
#
# FreeHand requires anthropic>=1.13,<2 (SDK 2.x changes API-key
# authentication, upstream's pyproject says), and nixpkgs ships 2.x. So this
# package carries its own anthropic 1.13.0, inside its closure only: nothing
# else on the host sees it. Drop the pin once upstream accepts 2.x.
{
  lib,
  python3Packages,
  fetchFromGitHub,
}:
let
  anthropic = python3Packages.anthropic.overridePythonAttrs (_: rec {
    version = "1.13.0";
    src = fetchFromGitHub {
      owner = "anthropics";
      repo = "anthropic-sdk-python";
      tag = "v${version}";
      hash = "sha256-slAzRfL6v31R59mCo3ta4Gixws0aIyykE0LJgQ96vws=";
    };
    # The SDK's suite needs a mock API server; nixpkgs tests its own version.
    doCheck = false;
  });
in
python3Packages.buildPythonApplication rec {
  pname = "freehand";
  version = "0.1.5";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "microsoft";
    repo = "FreeHand";
    tag = "v${version}";
    hash = "sha256-dmyw5A4gMvWS39Z15o/U+H92z6XePCk11onMnrd+0hg=";
  };

  # Herdr identifies agents by OSC 7501, not the icon table. User hooks lack turn start.
  patches = [ ./freehand-herdr.patch ];

  build-system = [ python3Packages.setuptools ];

  dependencies = [
    python3Packages.prompt-toolkit
    python3Packages.rich
    anthropic
  ];

  # Upstream's tests start model sessions and a browser.
  doCheck = false;
  pythonImportsCheck = [ "freehand" ];
  postInstall = ''
    PYTHONPATH="$out/${python3Packages.python.sitePackages}:$PYTHONPATH" \
      ${python3Packages.python.interpreter} ${./freehand-herdr-test.py}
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
