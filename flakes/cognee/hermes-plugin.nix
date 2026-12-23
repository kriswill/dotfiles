{
  buildPythonPackage,
  fetchFromGitHub,
  setuptools,
  wheel,
}:
buildPythonPackage {
  pname = "cognee-integration-hermes-agent";
  version = "1.4.3";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "topoteretes";
    repo = "cognee-integrations";
    # pin-watch: cognee-hermes ref topoteretes/cognee-integrations heads/main
    rev = "03503b602645dedd7a13e6c62ba56d4d8f244790";
    hash = "sha256-+QCTEzXNMqweRphyd90wBGpzLh24adBkTYWFN5/kTQ0=";
  };
  sourceRoot = "source/integrations/hermes-agent";
  patches = [
    ./hermes-subagent-read-only.patch
    ./hermes-timing.patch
  ];
  build-system = [
    setuptools
    wheel
  ];
}
