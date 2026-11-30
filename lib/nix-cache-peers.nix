# The Macs that serve their Nix store to each other over the home LAN
# (modules/darwin/nix-cache.nix; why: knowledge/decisions/lan-nix-cache.md).
#
# A Mac listed here runs harmonia on a Unix socket behind its Caddy
# (flakes/caddy), at https://<cacheHost>, once its host sets
# services.nix-cache.server to its name; it signs what it serves with its own
# key from `sopsFile`. Every Mac with services.nix-cache.enable substitutes
# from all the servers but itself, lowest `priority` first, ahead of
# cache.nixos.org (40). A Mac that only pulls (SOC-Kris-Williams) is not
# listed. Each cacheHost needs a DNS record on the UniFi gateway
# (docs/unifi-dream-machine.md).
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
  servers = {
    mini = {
      # Always on, and it pre-builds every Mac's system from origin/main
      # (services.nix-cache.prebuild), so it is asked first.
      cacheHost = "cache.mini.home.lan";
      priority = 10;
      publicKey = "mini.home.lan-1:pDg5kuCJhhj8dsl7BhJV6b1DfJEvIRav1O9YoIYXSOQ=";
      sopsFile = ../modules/hosts/mini/nix-cache.yaml;
    };
    k = {
      # A laptop: often asleep or away, so it comes second. The record is a
      # CNAME to k.home.lan, so it follows k's DHCP address.
      cacheHost = "cache.k.home.lan";
      priority = 20;
      publicKey = "k.home.lan-1:ukc0Hq/AQd1VM6ft9SUrh5NEEVWF1S3jhyF2IW0xr6U=";
      sopsFile = ../modules/hosts/k/nix-cache.yaml;
    };
  };
}
