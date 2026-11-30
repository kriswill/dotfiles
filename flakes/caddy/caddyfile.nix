# Renders the Caddyfile for services.caddy (darwin-module.nix) from its option
# values. Pure, so check.nix formats and adapts the same text hosts run.
#
# Each site's directives sit inside one `route`, which keeps them in the
# order written: Caddy otherwise sorts directives, and `abort` would run after
# a site's own `handle`/`route` blocks, letting a client outside
# allowedNetworks reach them.
{ lib }:
cfg:
let
  inherit (lib)
    concatStringsSep
    mapAttrsToList
    optionalString
    ;

  pki = optionalString (cfg.ca.rootKeyFile != null) ''
    pki {
      ca local {
        root {
          cert ${toString cfg.ca.rootCertificate}
          key ${cfg.ca.rootKeyFile}
        }
      }
    }
  '';

  site = name: s: ''
    # ${name}
    ${concatStringsSep ", " (map (h: "https://${h}") s.hostNames ++ s.extraAddresses)} {
      tls internal
      route {
        ${optionalString (s.allowedNetworks != [ ]) ''
          @outside not remote_ip ${concatStringsSep " " s.allowedNetworks}
          abort @outside
        ''}
        ${s.extraConfig}
        ${optionalString (s.upstream != null) "reverse_proxy ${s.upstream}"}
      }
    }
  '';
in
''
  {
    admin off
    auto_https disable_redirects
    skip_install_trust
    ${pki}
    ${cfg.globalConfig}
  }

  ${concatStringsSep "\n" (mapAttrsToList site cfg.sites)}
''
