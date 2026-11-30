# The Macs that serve their Nix store to each other over the home LAN
# (modules/darwin/nix-cache.nix; why: knowledge/decisions/lan-nix-cache.md).
#
# A Mac listed here runs harmonia on `port` once its host sets
# services.nix-cache.server to its name, and signs what it serves with its own
# key from `sopsFile`. Every Mac with services.nix-cache.enable substitutes
# from all the servers but itself, lowest `priority` first, ahead of
# cache.nixos.org (40). A Mac that only pulls (SOC-Kris-Williams) is not
# listed.
#
# Adding a server: add a creation rule for modules/hosts/<host>/nix-cache.yaml
# to .sops.yaml (that host's recipient only), then, from any checkout:
#   key=$(nix key generate-secret --key-name <host>.home.lan-1)
#   printf '%s' "$key" | nix key convert-secret-to-public    # -> publicKey
#   printf 'nix-cache-signing-key: "%s"\n' "$key" | sops encrypt \
#     --filename-override modules/hosts/<host>/nix-cache.yaml \
#     --input-type yaml --output-type yaml /dev/stdin > modules/hosts/<host>/nix-cache.yaml
# Rotating a key is the same, with the next number (-2) in the key name.
{
  port = 5050; # macOS's AirPlay Receiver holds harmonia's default, 5000

  servers = {
    mini = {
      # Always on, and it pre-builds every Mac's system from origin/main
      # (services.nix-cache.prebuild), so it is asked first.
      host = "mini.home.lan";
      priority = 10;
      publicKey = "mini.home.lan-1:pDg5kuCJhhj8dsl7BhJV6b1DfJEvIRav1O9YoIYXSOQ=";
      sopsFile = ../modules/hosts/mini/nix-cache.yaml;
    };
    k = {
      # A laptop: often asleep or away, so it comes second.
      host = "k.home.lan";
      priority = 20;
      publicKey = "k.home.lan-1:ukc0Hq/AQd1VM6ft9SUrh5NEEVWF1S3jhyF2IW0xr6U=";
      sopsFile = ../modules/hosts/k/nix-cache.yaml;
    };
  };
}
