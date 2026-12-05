---
title: Google Chrome must never be installed; GoogleUpdater reinstalled it over the Helium shim
id: n-ef25909ae3
kind: preference
date: 2026-10-09
source:
  - ~/.claude-me/CLAUDE.md
  - knowledge/decisions/helium-chrome-shim.md
---

Kris uses Helium for privacy and refuses Google Chrome by any route: no brew cask, `playwright install chrome`, `@puppeteer/browsers` or dl.google.com. Chrome "kept reinstalling itself" because GoogleUpdater still held a com.google.Chrome ticket and updated the shim's version-less fake app into a real Chrome (2026-08-27). `programs.helium-chrome-shim.purgeGoogleChrome` evicts the updater on every rebuild. Point tools at `/Applications/Helium.app/Contents/MacOS/Helium` or the Chrome-channel shim path, which execs Helium. If a tool can't run on Helium, stop and say so.
