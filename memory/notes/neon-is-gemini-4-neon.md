---
title: '"Neon" or "Neon 4" means Google''s gemini-4-neon, the model agy runs on Vertex AI'
id: n-9b1bc160b8
kind: reference
date: 2026-12-04
source:
  - knowledge/decisions/pi-upstream-nix-on-vertex.md
  - knowledge/modules/nebula-pi.md
  - knowledge/modules/pi.md
  - knowledge/decisions/pi-vertex-service-account.md
  - sessions on nebula, 2026-12-03, and k, 2026-12-04
verified: 2026-12-05 3112bd22
---

When Kris says Neon (or Carbon, Argon, Hydrogen) he means a Gemini 4 model: `gemini-4-neon`, `gemini-4-carbon` and so on. agy (Antigravity CLI, `~/.local/bin/agy`) runs them on Vertex AI under GCP project `singular-array-330521`, location `us`; its `~/.gemini/antigravity-cli/settings.json` holds both, and the suite retros' "agy Neon" reviewer is the same model. pkgs/ai-usage prices them in `agyModelRates`. pi reaches Neon through its `google-vertex` provider on that project (`pi --list-models neon`), on nebula and on Macs with `programs.pi.enable`. Changed 2026-12-04: it authenticates with the `pi-vertex` service-account key from sops, not a gcloud login. No model or agent elsewhere in the repo is called Neon.
