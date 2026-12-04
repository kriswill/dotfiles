# "Neon" or "Neon 4" means Google's gemini-4-neon, the model agy runs on Vertex AI

id: n-9b1bc160b8
kind: reference
date: 2026-12-04
source: knowledge/decisions/pi-upstream-nix-on-vertex.md; knowledge/modules/nebula-pi.md; knowledge/modules/pi.md; sessions on nebula, 2026-12-03, and k, 2026-12-04
verified: 2026-12-04 ebfbb09b

When Kris says Neon (or Carbon, Argon, Hydrogen) he means a Gemini 4 model: `gemini-4-neon`, `gemini-4-carbon` and so on. agy (Antigravity CLI, `~/.local/bin/agy`) runs them on Vertex AI under GCP project `singular-array-330521`, location `us`; its `~/.gemini/antigravity-cli/settings.json` holds both, and the suite retros' "agy Neon" reviewer is the same model. pkgs/ai-usage prices them in `agyModelRates`. pi reaches Neon through its `google-vertex` provider on that project with gcloud ADC (`pi --list-models neon`). Widened 2026-12-04: verified on nebula and on k, where a Mac opts in with `programs.pi.enable`; each machine needs its own ADC from `, gcloud auth application-default login`. No model or agent elsewhere in the repo is called Neon.
