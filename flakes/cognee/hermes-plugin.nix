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
    rev = "a1bc3173fda2f9c7102cfc306c3f5d5a02372c2f";
    hash = "sha256-WXm/KuPmnDHfMVKBsW6SV0mGGELopXLCpjh8lnkvjP0=";
  };
  sourceRoot = "source/integrations/hermes-agent";
  patches = [ ./hermes-subagent-read-only.patch ];
  build-system = [
    setuptools
    wheel
  ];
}
