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
    rev = "619afff850d832121d65a5d7532c6bcbe4b7b5e4";
    hash = "sha256-084cnsKmD6jVKr049qE/NVkO2w85Kkw66sOvNMK69To=";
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
