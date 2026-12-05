---
title: Herdr window ignores edits to a stowed settings.json or layout until the link is touched
id: n-919ca25c6e
kind: lesson
date: 2026-12-03
source:
  - session on k, 2026-12-03
  - flakes/herdr/README.md#Config files and stow
verified: 2026-12-05 49e58ecc
---

`~/.config/herdr-app/settings.json`, `keys.json` and `layouts/personal.json` are stow links into `home/herdr-app*/` in the repo. Writing the repo file (an editor, `jq > file`, `git pull`) doesn't reach a running window: on app 0.1.19 a `layouts.personal` change in the repo's settings.json showed nothing until `touch -h ~/.config/herdr-app/settings.json`. Touch the link after editing, before you judge whether the change worked. `herdr-app do layout.switch --name <layout>` loads a layout file fresh. `herdr-app shot <file.png>` and `herdr-app status` (its `errors`) check the result without asking Kris to look.
