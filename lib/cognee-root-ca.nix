# mini's Caddy root CA, public half ("Caddy Local Authority - 2026 ECC Root",
# valid to 2036-10-05), for services.cognee.clientTrust on every host. The PEM
# is committed beside this file: it is public, and it is needed at build time
# (security.pki's CA bundle, /etc/ssl/certs), which sops-nix's activation-time
# secrets can't serve. Its private key is in sops (modules/hosts/caddy-ca.yaml),
# for the Caddy on mini and on k (flakes/caddy, modules/darwin/caddy.nix).
#
# Added flat under the same name and sha256 that the old requireFile pin used,
# so the store path is unchanged (/nix/store/4z5b9kiidinj…-cognee-root.crt).
# builtins.path alone doesn't re-hash the file when that path is already in
# the store, so the assert reads the committed file on every evaluation and
# fails if it drifts from the pin. Rotating the root: replace cognee-root.crt
# with mini's new root.crt (check its fingerprint against
# `openssl s_client -connect cognee.mini.home.lan:443`) and update sha256
# (`shasum -a 256 lib/cognee-root.crt`).
_:
let
  sha256 = "a8cec046cdaf45661bf7c32e4af229f2151e1bca3244471d9255cdc79173a554";
in
assert builtins.hashFile "sha256" ./cognee-root.crt == sha256;
builtins.path {
  path = ./cognee-root.crt;
  name = "cognee-root.crt";
  recursive = false;
  inherit sha256;
}
