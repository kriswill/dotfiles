# caddy

One [Caddy](https://caddyserver.com) per Mac in front of every web app it
serves on the LAN. Apps declare a site; this module runs the proxy, so no app
runs a Caddy of its own. Each site gets its own hostnames on port 443, with
certificates from a local CA whose root the clients already trust.

It exposes `darwinModules.caddy` (and `default`) and one check; there is no
package, it runs nixpkgs' `caddy`.

## Options (`services.caddy`)

| Option | Default | |
|---|---|---|
| `enable` | `false` | |
| `sites.<name>.hostNames` | `[ ]` | Served as `https://<name>` on 443. |
| `sites.<name>.extraAddresses` | `[ ]` | Other site addresses, e.g. an app's old `host:port`. |
| `sites.<name>.upstream` | `null` | `reverse_proxy` target (`127.0.0.1:9119`, `unix//path.sock`). |
| `sites.<name>.extraConfig` | `""` | Directives before the upstream, in order. |
| `sites.<name>.allowedNetworks` | `allowedNetworks` | Client CIDRs served; others are aborted. |
| `allowedNetworks` | `[ ]` (any) | Default for every site. |
| `ca.rootCertificate`, `ca.rootKeyFile` | `null` | The local CA's root: PEM certificate, and the runtime path of its key. Required once there are sites. |
| `uid` | `455` | `_caddy`'s UID and GID. |
| `dataDirectory` | `/var/lib/caddy` | Intermediate CA and site certificates. |
| `globalConfig` | `""` | Extra global options. |

```nix
services.caddy = {
  enable = true;
  ca = {
    rootCertificate = ./root.crt;
    rootKeyFile = config.sops.secrets.caddy-ca-root-key.path;
  };
  allowedNetworks = [ "127.0.0.0/8" "192.168.0.0/24" ];
  sites.dashboard = {
    hostNames = [ "dashboard.home.lan" ];
    upstream = "127.0.0.1:3000";
  };
};
```

## How it works

- **The CA.** Caddy loads the root from `ca.rootCertificate` and
  `ca.rootKeyFile` (`pki { ca local { root { cert key } } }`), creates its
  own intermediate under `dataDirectory`, and signs each site with
  `tls internal`. Hosts given the same root issue certificates that every
  client trusting it accepts. The launcher compares the key's public half
  with the certificate's and refuses to start on a mismatch, so Caddy never
  signs with the wrong key. Without a key Caddy would mint a root of its own
  that no client trusts, which is why sites assert both options.
- **Binding.** It runs as `_caddy`. macOS lets an unprivileged process bind
  ports below 1024 only on the wildcard address (binding `192.168.0.79:443`
  as a user fails; `0.0.0.0:443` and `[::]:443` work), so Caddy listens on
  every interface, and `allowedNetworks` aborts clients from anywhere else.
- **Directive order.** A site's directives sit inside one `route`, so they
  run as written. Caddy otherwise sorts directives, and `abort` would come
  after a site's own `handle` blocks.
- **Validation.** The Caddyfile is rendered by `caddyfile.nix`, then
  formatted and adapted with Caddy at build time, so a broken site fails the
  system build. `nix flake check` here runs the same steps on a sample.
- **Firewall.** Activation adds the current `caddy` binary to the macOS
  application firewall, as it changes path with every update. The firewall
  matches rules by code-signing identifier, which Nix's ad hoc signature
  sets to the file name, so a rule allowing an earlier `caddy` still covers
  a new build. Activation warns only when no allowed `--listapps` entry is
  a store path `bin/caddy`, as on a Mac whose MDM-managed firewall refuses
  `--add`.
- **No admin API.** `admin off`: a change rebuilds the Caddyfile, and launchd
  restarts Caddy with it. Logs go to `/var/log/caddy/caddy.log`.

## In the dotfiles

`modules/darwin/caddy.nix` imports the module and sets the defaults: the LAN
CA (public root `lib/cognee-root.crt`; key in sops,
`modules/hosts/caddy-ca.yaml`, for mini and k) and an allowlist of loopback,
the home LAN and the work VLAN. Sites today:

| Host | Site | Hostnames | Upstream |
|---|---|---|---|
| mini | cognee | `cognee.mini.home.lan` | Cognee's routes |
| mini | hermes | `hermes.mini.home.lan` | `127.0.0.1:9119` |
| mini | nix-cache | `cache.mini.home.lan` | harmonia's socket |
| mini | reading-room | `docs.mini.home.lan` | static files, behind a sign-in |
| mini | reading-room-preview | `preview.mini.home.lan` | a second Caddy's socket: static files, sandboxed, no sign-in |
| k | nix-cache | `cache.k.home.lan` | harmonia's socket |

The DNS records live on the UniFi gateway (`docs/unifi-dream-machine.md`).

Putting the CA's root key in sops, from mini's old Cognee proxy state:

```sh
K=/var/lib/cognee-proxy/caddy/pki/authorities/local/root.key
diff <(sudo openssl pkey -in $K -pubout) <(openssl x509 -in lib/cognee-root.crt -pubkey -noout)
sudo cat $K | awk 'BEGIN{print "caddy-ca-root-key: |"} {print "  " $0}' \
  | sops encrypt --filename-override modules/hosts/caddy-ca.yaml --input-type yaml --output-type yaml /dev/stdin \
  > modules/hosts/caddy-ca.yaml
```
