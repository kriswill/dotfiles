---
title: 'Intel (Rosetta) sudo: "unable to initialize PAM" when a sudo_local module is arm64-only'
id: n-19e69de06d
kind: lesson
date: 2026-12-02
source:
  - knowledge/decisions/universal-sudo-pam-modules.md
  - commit b2848cb3
---

An Intel process gets the x86_64 slice of `/usr/bin/sudo`, whose OpenPAM fails `pam_start` with `sudo: unable to initialize PAM: Undefined error: 0` if any module in `/etc/pam.d/sudo_local` lacks an x86_64 slice. That happens before authentication, even for root. On work it crash-looped Lansweeper's agents every ~10 s and kept ReportCrash at ~0.9 cores. Every Nix-built sudo_local module must be universal (`lipo -archs`): `overlays/pam-reattach.nix` and pam-tid-gate build both slices and link no libpam. Test without root: `/usr/bin/arch -x86_64 /usr/bin/sudo -n true` should say "a password is required". Call `/usr/bin/arch` by path: coreutils' `arch` shadows it.
