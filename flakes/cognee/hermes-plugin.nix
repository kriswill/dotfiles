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
    rev = "5d31ba289e4eb8d1e549598d55f36433cfb45ccf";
    hash = "sha256-YUBRc5sHqa4MmnncGOnDziBdW0TBtkHXJF74eOY3UZs=";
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
