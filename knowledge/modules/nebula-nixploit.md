---
type: NixOS Module
title: Nixploit
description: 'Turns on nixploit''s daily vulnerability scan on nebula with upstream''s recommended settings plus the OSV provider (and with it the upstream-history check), renders the HTML report for k, and keeps the node_exporter the module brings in bound to loopback.'
resource: modules/hosts/nebula/nixploit.nix
tags: [nixos-module, host-specific]
generated: { by: claude-code/opus-5.5, at: 2026-10-24T23:30:00-07:00 }
sources:
  - id: nixploit-readme
    resource: https://github.com/manic-systems/nixploit
    title: 'nixploit README (NixOS section)'
  - id: node-exporter-listen
    resource: https://search.nixos.org/options?channel=unstable&query=services.prometheus.exporters.node.listenAddress
    title: 'NixOS option: services.prometheus.exporters.node.listenAddress'
---

Turns on [nixploit](nixploit.md) on [nebula](../hosts/nebula.md) with the
README's recommended block, `enable = true; calendar = "daily";`, and adds
`providers = [ "nvd" "osv" ]`.[^nixploit-readme] That means:

- NVD is imported from 2002 on.
- OSV downloads all five dumps (PyPI, npm, crates.io, Go and GIT). OSV claims
  only match packages built by the matching nixpkgs language builder.
- GIT's commit ranges turn `history.enable` on by default. Before each scan,
  `nixploit history` refreshes commit-only clones of the upstream projects
  named by affected findings (kernel excluded). It suppresses findings whose
  fix is already in the installed release's tag.
- The kernel Kbuild filter is on (nebula's kernel has a `configfile`).
- Build dependencies are off.

It also sets `report = { enable = true; readers = [ "k" ]; }`, the
[nixploit sub-flake's](../packages/nixploit.md) options. After every run,
`/var/lib/nixploit/report.html` is rendered with the dependency analysis, k
joins the `nixploit` group, and `report.json` becomes group-readable. On
nebula, new group membership only reaches the desktop after a reboot: Hyprland
runs under the systemd user manager, which survives logout because ly keeps
the old session until the next login.

`rescanOnSwitch = true` makes the report follow `nrs`: a switch that adds or
drops a package rescans 2 to 17 min later, instead of leaving the report
stale until the daily run
([decision](../decisions/nixploit-rescan-on-switch.md)). It was first used
on 2026-10-25, to clear two of the three ffmpeg builds out of the report.
Disabling Lutris (its FHS runtime) dropped ffmpeg 6.1.6 and its 39 findings.
Disabling VLC and Tor Browser dropped 7.1.5 and its 41. That leaves 9.0.2
(5 findings), which Qt multimedia, Thunderbird, Wireshark and others pull
in.

The NVD-only baseline scan (2026-10-24, run before OSV was added) found 397
unique package/version/CVE matches: 17 critical, none known-exploited. Most
critical findings came from Determinate Nix's own bundled closure (curl,
openssl and wasmtime, which our nixpkgs already ships fixed) and from the
Steam/Lutris/WowUp FHS sandboxes.

`settings.ignore` holds reviewed findings. Each rule pins the finding's
fingerprint, so changed evidence brings it back.[^nixploit-readme] The first
was libmad's CVE-2018-7263: the double free was traced to mpg321, which isn't
installed ([decision](../decisions/libmad-cve-2018-7263-ignore.md)). That
rule was removed on 2026-12-18: nixpkgs ships libmad 0.16.5 and the scan no
longer reports the finding.

Three more were added on 2026-12-17, after the rescan that followed the
[ffmpeg and git grafts](../decisions/ffmpeg-git-grafts.md). cyrus-sasl's
CVE-2026-129483 is an SRP bypass, and nixpkgs builds cyrus-sasl without the
SRP plugin (no `libsrp` in `lib/sasl2`, no `--enable-srp`). FFmpeg's
CVE-2026-135736 and CVE-2026-135743 say "before 9.1", but their fixes are
in tag n9.0.3, which the graft swapped in; those two rules named
`version = "9.0.3"`. They were removed on 2026-12-18, when the graft moved
to FFmpeg 9.1 and the advisories stopped matching.

Five Python rules were added on 2026-12-18. css-parser's three
(CVE-2026-53727, -152881, -44312) are for the Ruby gem
`premailer/css_parser`; the installed module is Python's
`ebook-utils/css-parser`, which Gajim uses. black's CVE-2026-114134 is in
its GitHub Action, which the package does not contain. mako's
CVE-2026-102991 needs a Windows drive-letter path.

The same day's pass over the 40 distinct Python findings in the `unknown`
bucket (advisories the scanner could not tie to the installed module) found
29 for another project of the same name or for long-fixed releases. The
rest: pydantic, pyyaml and markdown are fixed through
[Python Fixes](python-fixes.md); docutils 0.23 (three advisories, fixed in
0.23.1, which nixpkgs' `staging-next` has) sits on Gajim's path but Gajim
does not import it; pillow 13.0.0 and httpx 0.28.1 have no fixed release.
No rules were written for that bucket: it is outside the counted findings.

Five cJSON 1.7.19 findings are ignored (2026-12-18). cJSON is on nebula
only under librist, which FFmpeg links for the `rist://` protocol and which
the Steam and Battle.net sandboxes carry with FFmpeg. Four of the bugs are
in the utilities library (JSON Pointer, JSON Patch, Merge Patch), which
nixpkgs does not build: there is no `libcjson_utils` in either the 64-bit
or the 32-bit copy, and an assertion fails the build if nixpkgs' cjson
ever sets `ENABLE_CJSON_UTILS`. The fifth is in `cJSON_Compare`, which
librist never calls: it imports eight functions that build and print its
own statistics object. CVE-2026-16554, an integer overflow whose record
names no function, stays visible. No release after 1.7.19 exists; upstream
master has only the Merge Patch fix. Building FFmpeg without RIST was
considered and dropped: the sandboxes link librist's files directly, so a
graft would leave cJSON in the system.

A `notRunning` list holds findings ignored because the server they are in
does not run on nebula (2026-12-17): two krb5 KDC crashes, krb5's
auth_to_local cross-realm match (needs an `/etc/krb5.conf`), and five Samba
server findings (AD DC LDAP, smbd reauthentication, SAMR password change).
Samba is here only as the client library under gvfs. Each group names the
option that would start the server (`services.kerberos_server.enable`,
`security.krb5.enable`, `services.samba.enable`), and an assertion fails
the build if that option is on while the package is older than a rule's
fix, or the rule has no recorded fix. Samba's CVE-2026-126983 (AES-128-GMAC
signing nonce reuse) is in the client too, so it was never ignored.

The five Samba rules were removed on 2026-12-18. An advisory database
update had moved every Samba finding to the unmatched ("unknown") bucket,
which is not counted, so the rules matched nothing. The Samba group stays
in `notRunning` with `ignore = false`: it writes no rules and keeps the
assertion, because the scan would not say that turning the server on with
Samba 4.25.1 is unsafe. If the scan matches Samba again, the five findings
come back as reported.

Seven busybox 1.37.0 findings are ignored as not compiled in (2026-12-17).
The only busybox on nebula is the `/bin/sh` Nix mounts in build sandboxes,
from the nixpkgs Nix libraries under the system's nix, cachix, nixd, devenv
and nix-eval-jobs (and, until 2026-12-18, Determinate Nix). It is built with `ash` alone: neither binary
contains tftpd, ftpd, awk, tar, netstat or archive code, which is where the
seven are (the 9.3 tftpd path traversal CVE-2026-136411 among them). The
two `ash` findings, CVE-2026-38754 and CVE-2026-38755, stay visible. Rules
match by package name, so they would also hide these findings for a full
busybox: drop them if one is ever installed. To test rules before a switch,
scan the store paths with the generated config:
`sudo -u nixploit nixploit --cache-dir=/var/cache/nixploit scan --config=<nixploit.toml> -R --json <paths>`.
`--package=NAME@VERSION` is no test: without derivation metadata every
finding lands in `unknown`, and `affected` rules match nothing.

One deviation: the module enables node_exporter, which listens on
`0.0.0.0:9100` by default. Nebula has no Prometheus and nothing scrapes it from
another host. The firewall already keeps the port closed, so the file sets
`listenAddress = "127.0.0.1"` as an extra guard.[^node-exporter-listen]

This file is merged straight into the host's configuration per the
[host-mounted modules pattern](../patterns/host-mounted-modules.md). It's a
host-side enable gate like
[nebula-codebase-memory-mcp](nebula-codebase-memory-mcp.md).

## Source

- Module: [`modules/hosts/nebula/nixploit.nix`](../../modules/hosts/nebula/nixploit.nix)

[^nixploit-readme]: nixploit README (NixOS section)
[^node-exporter-listen]: NixOS option: services.prometheus.exporters.node.listenAddress
