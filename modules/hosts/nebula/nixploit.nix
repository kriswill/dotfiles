{
  configurations.nixos.nebula.module =
    { config, lib, ... }:
    let
      # Findings ignored because the server they are in does not run here.
      # Each group names the option that would start it. `assertions` below
      # fails the build if that option is on while the package is older than
      # a rule's fix, or the fix is unknown (`fixedIn = null`), so a rule
      # cannot outlive its reason. Advisories read 2026-12-17.
      notRunning = [
        {
          package = "krb5";
          what = "Kerberos KDC";
          option = "services.kerberos_server.enable";
          enabled = config.services.kerberos_server.enable;
          inherit (config.security.krb5.package) version;
          rules = [
            {
              id = "CVE-2026-137717";
              fingerprint = "beb4ec24f32ee1369ee149ea2ea3f793a0df78ea8b9f0e912f4653593a8b3044";
              fixedIn = "1.22.4";
              where = "the KDC (stack exhaustion from padata in an AS-REQ)";
            }
            {
              id = "CVE-2026-144714";
              fingerprint = "841389dd07cb48da712cc4f3f615e68fa14c1f0cc3ffef4076183414eefbbd90";
              fixedIn = "1.22.4";
              where = "the KDC (memory use in the cross-realm TGS principal lookup)";
            }
          ];
        }
        {
          package = "krb5";
          what = "Kerberos configuration (/etc/krb5.conf)";
          option = "security.krb5.enable";
          enabled = config.security.krb5.enable;
          inherit (config.security.krb5.package) version;
          rules = [
            {
              id = "CVE-2026-144713";
              fingerprint = "ebeb7a94616c62a67e0273c9187a5c4fd31b45bd37110c13f44c9c8030edbb6b";
              fixedIn = "1.22.4";
              where = "rule-based auth_to_local matching of tickets from a trusted realm";
            }
          ];
        }
        # Samba is here only as the client library under gvfs.
        # CVE-2026-126983 (AES-128-GMAC signing) is in the client too, so it
        # is not ignored.
        {
          package = "samba";
          what = "Samba server";
          option = "services.samba.enable";
          enabled = config.services.samba.enable;
          inherit (config.services.samba.package) version;
          rules = [
            {
              id = "CVE-2026-110538";
              fingerprint = "6e62f97c190440ffa014b79feab1eadee3bdd67a5f07ba0dc82c3c92d1190afe";
              fixedIn = "4.25.3";
              where = "the AD DC LDAP server";
            }
            {
              id = "CVE-2026-120972";
              fingerprint = "6e62f97c190440ffa014b79feab1eadee3bdd67a5f07ba0dc82c3c92d1190afe";
              fixedIn = "4.25.3";
              where = "the file server (smbd session reauthentication)";
            }
            {
              id = "CVE-2026-125628";
              fingerprint = "4a44d211c7f62509a9f76c61e0cad14e097166f75decc0e79f8da7229777c3d1";
              fixedIn = "4.25.3";
              where = "the AD DC LDAP server";
            }
            # The records for these two give no fixed version.
            {
              id = "CVE-2026-58221";
              fingerprint = "a9c307a0589729680a7ce36d373a43902937f10efc9d811802e75f73ef392259";
              fixedIn = null;
              where = "the AD DC LDAP server";
            }
            {
              id = "CVE-2026-135109";
              fingerprint = "b1455b9081541b76a03ff9524c1246318d13d0459d499ac3e325999f57ddeb26";
              fixedIn = null;
              where = "the SAMR password-change server";
            }
          ];
        }
      ];
      unfixed =
        group:
        builtins.filter (
          rule: rule.fixedIn == null || lib.versionOlder group.version rule.fixedIn
        ) group.rules;
    in
    {
      # Daily vulnerability scan of the running system's runtime closure
      # (modules/nixos/nixploit.nix, from ./flakes/nixploit), with upstream's
      # recommended settings: NVD feed from 2002, kernel findings filtered
      # through the running kernel's Kbuild config (kbuild.enable defaults on).
      # OSV adds the PyPI/npm/crates.io/Go dumps plus GIT, whose commit ranges
      # turn history.enable on by default: commit-only upstream clones that
      # suppress findings already fixed in the installed release. Report:
      # /var/lib/nixploit/report.json, viewer: file:///var/lib/nixploit/report.html;
      # scan now: `sudo systemctl start nixploit`.
      services.nixploit = {
        enable = true;
        calendar = "daily";
        providers = [
          "nvd"
          "osv"
        ];
        # The HTML viewer with dependency analysis, readable by k without sudo.
        report = {
          enable = true;
          readers = [ "k" ];
        };
        # So the report follows each nrs that adds or drops a package.
        rescanOnSwitch = true;
        # Reviewed findings. The fingerprint pins each rule to the evidence it
        # was reviewed against; if that changes, the finding comes back.
        settings.ignore = [
          {
            package = "libmad";
            id = "CVE-2018-7263";
            bucket = "affected";
            fingerprint = "dc83a783dcf76d806dd88528d31515680108b17a35d51568f3d3cb6b7f934758";
            reason = "Misattributed: the double free is in the caller (mpg321; Debian traced the duplicate CVE-2017-11552 there, #870406). mpg321 is not installed; sox and VLC use libmad's low-level stream/frame/synth API and never call mad_decoder_run. Tenacity libmad 0.16.5 leaves decoder.c unchanged, so no upgrade fixes it.";
          }
          # nixpkgs builds cyrus-sasl without the SRP plugin: lib/sasl2 has no
          # libsrp and libsasl2 has no SRP code (checked 2026-12-17).
          {
            package = "cyrus-sasl";
            id = "CVE-2026-129483";
            bucket = "affected";
            fingerprint = "ddfb86c06dd5fa5a8caa04f4ae73ab489c58df0eef53bad2fd8174faa783b1ec";
            reason = "Not compiled in: the bypass is in the SRP plugin (plugins/srp.c), which nixpkgs does not build.";
          }
          # Python's css-parser (ebook-utils/css-parser, a cssutils fork that
          # Gajim uses) shares a name with the Ruby gem premailer/css_parser.
          # All three advisories are for the gem (checked 2026-12-18).
          {
            package = "css-parser";
            id = "CVE-2026-53727";
            bucket = "affected";
            fingerprint = "a785e336fd8ee2dc56dc69b3a2da4b5a5a35f7e5da70641f81b417c4bc387f8c";
            reason = "Another project: the advisory is for the Ruby gem premailer/css_parser (CssParser::Parser#read_remote_file), not Python's ebook-utils/css-parser.";
          }
          {
            package = "css-parser";
            id = "CVE-2026-152881";
            bucket = "affected";
            fingerprint = "24863aacd6175e2593fd3558e33b0f10adb571dc2b79f2c4df42cf0309d072b5";
            reason = "Another project: the advisory is for the Ruby gem premailer/css_parser (RuleSet#parse_declarations!), not Python's ebook-utils/css-parser.";
          }
          {
            package = "css-parser";
            id = "CVE-2026-44312";
            bucket = "affected";
            fingerprint = "6525954f7e94225e9a3085d72e932e3a367867090c1586b10bec735c8c227137";
            reason = "Another project: the advisory is for the Ruby gem premailer/css_parser (https includes), not Python's ebook-utils/css-parser.";
          }
          {
            package = "black";
            id = "CVE-2026-114134";
            bucket = "affected";
            fingerprint = "96037632a4c6ea327c3d934492f7a067aa5525bd421a6ba4ab8c8e9f99eabeb5";
            reason = "Not in the package: the flaw is in Black's GitHub Action (it installs the required-version a pyproject.toml names), which the formatter here does not contain.";
          }
          {
            package = "mako";
            id = "CVE-2026-102991";
            bucket = "affected";
            fingerprint = "aaaf9c02f073cde8be520d567d0f2faab18fa8afc78242405e0115cd46a1709f";
            reason = "Windows only: the traversal needs a drive-letter URI in TemplateLookup.";
          }
          # Both advisories say "before 9.1", but release/9.0 took the fixes and
          # tagged them in n9.0.3, which ./ffmpeg-graft.nix swaps in. The rules
          # name that version, so an older ffmpeg still reports. Drop them with
          # the graft once nixpkgs ships a release the advisories clear.
          {
            package = "ffmpeg";
            version = "9.0.3";
            id = "CVE-2026-135736";
            bucket = "affected";
            fingerprint = "044d6f6df175b53523c0b22060b0dc9c7ee26622ebaf0fb075eb6b4b13abf166";
            reason = "Fixed in 9.0.3: release/9.0 commit ce132eb0331f (vf_deband rejects the coupling command for subsampled formats) is in tag n9.0.3.";
          }
          {
            package = "ffmpeg";
            version = "9.0.3";
            id = "CVE-2026-135743";
            bucket = "affected";
            fingerprint = "0fae8db5a05f3a6c835c2f490065bbeff2999c45b7b053774d6d0b1f1f9005d3";
            reason = "Fixed in 9.0.3: release/9.0 commits 09c7df297109, e0e0fbd0b704, f49b4466febd and 58a0ba5be986 (af_dynaudnorm frame length and window resizing) are in tag n9.0.3.";
          }
        ]
        # The only busybox here is the /bin/sh Nix mounts in build sandboxes
        # (busybox-sandbox-shell: Determinate Nix, and the nixpkgs Nix libraries
        # under cachix, nixd, devenv and nix-eval-jobs). It is built with ash
        # alone, so findings in other applets can't apply. Checked 2026-12-17:
        # neither binary contains tftp, ftpd, awk, tar, netstat or unzip code.
        # The two ash findings (CVE-2026-38754, CVE-2026-38755) stay visible.
        # A rule matches by package name, so these would also hide the findings
        # for a full busybox: drop them if one is ever installed.
        ++
          map
            (
              rule:
              rule
              // {
                package = "busybox";
                bucket = "affected";
                reason = "Not compiled in: Nix's sandbox shell is busybox built with ash only, and the finding is in ${rule.reason}.";
              }
            )
            [
              {
                id = "CVE-2026-136411";
                fingerprint = "700ac8845941c7aee1250d922bdfb7fefb3bdf4ea867361daaef77d6d31b104e";
                reason = "tftpd (networking/tftp.c)";
              }
              {
                id = "CVE-2026-136442";
                fingerprint = "d29921405511189c81284582af256551f4bbcae2b3a5cb81490ab07f02fcb4ed";
                reason = "ftpd";
              }
              {
                id = "CVE-2026-92205";
                fingerprint = "d29921405511189c81284582af256551f4bbcae2b3a5cb81490ab07f02fcb4ed";
                reason = "archive unpacking (libarchive)";
              }
              {
                id = "CVE-2026-38753";
                fingerprint = "1678b59e4649d56eff8a1af5c07b6c32bc99f6bbdeb77fcdf7e2928aafaf0e57";
                reason = "awk (editors/awk.c)";
              }
              {
                id = "CVE-2026-38752";
                fingerprint = "f1729b2a46fde379fddcd615e143678eab84613273d853f189c326ca3782133a";
                reason = "awk (editors/awk.c)";
              }
              {
                id = "CVE-2025-46394";
                fingerprint = "95561b921b6043f0eedce22b8b4ec1099a70986abf1e2ca9c58295fbb14d164d";
                reason = "tar";
              }
              {
                id = "CVE-2024-58251";
                fingerprint = "4dd2011846ca74d890c4edd692f2faa44b8b2a26e0b60de732dac5f9da82b4d9";
                reason = "netstat";
              }
            ]
        ++ lib.concatMap (
          group:
          map (rule: {
            inherit (group) package;
            inherit (rule) id fingerprint;
            bucket = "affected";
            reason = "Not running: the finding is in ${rule.where}, and nebula has no ${group.what}. The build fails if ${group.option} is set while the rule stands.";
          }) group.rules
        ) notRunning;
      };

      assertions = map (group: {
        assertion = !group.enabled || unfixed group == [ ];
        message = ''
          ${group.option} is on, but modules/hosts/nebula/nixploit.nix ignores
          ${group.package} findings on the grounds that nebula has no ${group.what}:
          ${
            lib.concatMapStringsSep ", " (
              rule:
              "${rule.id} (${
                if rule.fixedIn == null then "no fixed version recorded" else "fixed in ${rule.fixedIn}"
              })"
            ) (unfixed group)
          }.
          The installed ${group.package} is ${group.version}. Upgrade it past the fix, or
          remove those rules from `notRunning` and rescan, before turning this on.
        '';
      }) notRunning;

      # The module turns node_exporter on for its textfile metrics, listening on
      # 0.0.0.0:9100 by default. Nothing scrapes it off-host (the firewall keeps
      # it closed anyway), so keep it on loopback.
      services.prometheus.exporters.node.listenAddress = "127.0.0.1";
    };
}
