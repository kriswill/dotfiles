---
title: 'pi run from its /nix/store path says "The model … does not exist" (404): the host wrapper was skipped'
id: n-316fa6899f
kind: lesson
date: 2026-12-18
source:
  - session on k, 2026-12-18 (testing a --trim build of pi 1.10.0)
  - modules/darwin/pi.nix
---

The `pi` on PATH is two wrappers deep: the host module's wrapper sets `GOOGLE_CLOUD_PROJECT`, `GOOGLE_CLOUD_LOCATION` and `GOOGLE_APPLICATION_CREDENTIALS` (the sops Vertex key), then runs the package's own wrapper. A freshly built `…-pi-<version>/bin/pi` run straight from the store has none of that, so pi falls back to another provider's default model and `pi -p` returns a 404 `model_not_found`, while the installed pi answers. It looks like the new build broke; the old package's store path fails the same way. To test a pi build before a switch, export those three variables as the installed wrapper has them (`cat "$(readlink -f "$(which pi)")"`), or compare against the unwrapped old build, not the installed one.
