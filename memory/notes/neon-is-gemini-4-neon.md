# "Neon" or "Neon 4" means Google's gemini-4-neon, the model agy runs on Vertex AI

id: n-9b1bc160b8
kind: reference
date: 2026-12-03
source: knowledge/decisions/pi-upstream-nix-on-vertex.md; knowledge/modules/pi.md; session on nebula, 2026-12-03

When Kris says Neon (or Carbon, Argon, Hydrogen) he means a Gemini 4 model: `gemini-4-neon`, `gemini-4-carbon` and so on. agy (Antigravity CLI, `~/.local/bin/agy`) runs them on Vertex AI under GCP project `singular-array-330521`, location `us`; its `~/.gemini/antigravity-cli/settings.json` holds both, and the suite retros' "agy Neon" reviewer is the same model. pkgs/ai-usage prices them in `agyModelRates`. pi on nebula reaches Neon through its `google-vertex` provider on that project with gcloud ADC (`pi --list-models neon`). No model or agent elsewhere in the repo is called Neon.
