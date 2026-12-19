{
  configurations.nixos.nebula.module =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # Findings ignored because the server they are in does not run here.
      # Each group names the option that would start it. `assertions` below
      # fails the build if that option is on while the package is older than
      # a rule's fix, or the fix is unknown (`fixedIn = null`), so a rule
      # cannot outlive its reason. Advisories read 2026-12-17.
      #
      # A group with `ignore = false` writes no ignore rules and keeps only
      # that check: the scan no longer counts its findings, so nothing else
      # would say that turning the server on is unsafe.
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
        # Samba is here only as the client library under gvfs. Its five
        # server findings had ignore rules until 2026-12-18; the scan has
        # since filed every Samba finding as unmatched ("unknown", not
        # counted), so the rules matched nothing and only the check is left.
        {
          package = "samba";
          what = "Samba server";
          option = "services.samba.enable";
          enabled = config.services.samba.enable;
          inherit (config.services.samba.package) version;
          ignore = false;
          rules = [
            {
              id = "CVE-2026-110538";
              fixedIn = "4.25.3";
              where = "the AD DC LDAP server";
            }
            {
              id = "CVE-2026-120972";
              fixedIn = "4.25.3";
              where = "the file server (smbd session reauthentication)";
            }
            {
              id = "CVE-2026-125628";
              fixedIn = "4.25.3";
              where = "the AD DC LDAP server";
            }
            # The records for these two give no fixed version.
            {
              id = "CVE-2026-58221";
              fixedIn = null;
              where = "the AD DC LDAP server";
            }
            {
              id = "CVE-2026-135109";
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
          # nixpkgs builds cyrus-sasl without the SRP plugin: lib/sasl2 has no
          # libsrp and libsasl2 has no SRP code (checked 2026-12-17).
          {
            package = "cyrus-sasl";
            id = "CVE-2026-129483";
            bucket = "affected";
            fingerprint = "ddfb86c06dd5fa5a8caa04f4ae73ab489c58df0eef53bad2fd8174faa783b1ec";
            reason = "Not compiled in: the bypass is in the SRP plugin (plugins/srp.c), which nixpkgs does not build.";
          }
          # cJSON is here only under librist (FFmpeg's rist:// protocol, and
          # through FFmpeg the Steam and Battle.net sandboxes). Checked
          # 2026-12-18 on both the 64-bit and 32-bit copies: nixpkgs builds no
          # libcjson_utils, where four of the findings are, and librist
          # imports eight functions that only build and print its own
          # statistics object, never cJSON_Compare or a parser. An assertion
          # below fails the build if nixpkgs turns the utilities on.
          # CVE-2026-16554 (an integer overflow whose record names no
          # function) stays visible. No release after 1.7.19 fixes any of
          # them.
          {
            package = "cjson";
            id = "CVE-2026-29036";
            bucket = "affected";
            fingerprint = "f72875fbb7e3ca0f4a113a20d70d55ac4cacf5676e50928b856f3fdd13f34e35";
            reason = "Not compiled in: the bug is in JSON Pointer escape decoding (cJSON_Utils.c), and nixpkgs builds cJSON without the utilities library (no libcjson_utils).";
          }
          {
            package = "cjson";
            id = "CVE-2026-67215";
            bucket = "affected";
            fingerprint = "d93edf727e2ea4f2ce91d03b5f2197188984fb0b7ba822506f27d09ea5345ddc";
            reason = "Not compiled in: the bug is in JSON Patch copy/add (cJSON_Utils.c), and nixpkgs builds cJSON without the utilities library (no libcjson_utils).";
          }
          {
            package = "cjson";
            id = "CVE-2026-67217";
            bucket = "affected";
            fingerprint = "d93edf727e2ea4f2ce91d03b5f2197188984fb0b7ba822506f27d09ea5345ddc";
            reason = "Not compiled in: the bug is in JSON Patch application (cJSON_Utils.c), and nixpkgs builds cJSON without the utilities library (no libcjson_utils).";
          }
          {
            package = "cjson";
            id = "CVE-2026-87933";
            bucket = "affected";
            fingerprint = "cec9229554b8e82b5ec00bfed6586e01eb7143b82e83008819e8f76e4ba031d8";
            reason = "Not compiled in: the bug is in cJSONUtils_MergePatch (cJSON_Utils.c), and nixpkgs builds cJSON without the utilities library (no libcjson_utils).";
          }
          {
            package = "cjson";
            id = "CVE-2026-67216";
            bucket = "affected";
            fingerprint = "d93edf727e2ea4f2ce91d03b5f2197188984fb0b7ba822506f27d09ea5345ddc";
            reason = "Not called: the bug is in cJSON_Compare, and librist, the only program here that links cJSON, never calls it (it imports only the functions that create, fill, print and delete an object).";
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
        ]
        # The only busybox here is the /bin/sh Nix mounts in build sandboxes
        # (busybox-sandbox-shell: the nixpkgs Nix libraries under the system's
        # nix, cachix, nixd, devenv and nix-eval-jobs). It is built with ash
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
        ) (builtins.filter (group: group.ignore or true) notRunning);
      };

      assertions = [
        {
          assertion = !lib.any (lib.hasInfix "ENABLE_CJSON_UTILS") (pkgs.cjson.cmakeFlags or [ ]);
          message = ''
            nixpkgs' cjson now sets ENABLE_CJSON_UTILS, but
            modules/hosts/nebula/nixploit.nix ignores four cJSON findings
            (CVE-2026-29036, CVE-2026-67215, CVE-2026-67217, CVE-2026-87933)
            on the grounds that the utilities library is not built. Check
            whether it is built now and remove those rules if so.
          '';
        }
      ]
      ++ map (group: {
        assertion = !group.enabled || unfixed group == [ ];
        message = ''
          ${group.option} is on, but modules/hosts/nebula/nixploit.nix ${
            if group.ignore or true then "ignores" else "lists"
          }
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
          remove those entries from `notRunning` and rescan, before turning this on.
        '';
      }) notRunning;

      # The module turns node_exporter on for its textfile metrics, listening on
      # 0.0.0.0:9100 by default. Nothing scrapes it off-host (the firewall keeps
      # it closed anyway), so keep it on loopback.
      services.prometheus.exporters.node.listenAddress = "127.0.0.1";
    };
}
