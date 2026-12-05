---
title: 'pi seems slow or hung on Neon: Vertex''s shared pool, not pi, so pi defaults to Codex now'
id: n-938953f55d
kind: lesson
date: 2026-12-04
source:
  - sessions on k and nebula, 2026-12-04 (pi 1.8.0)
  - scripts/pi-bench.ts
  - knowledge/modules/nebula-pi.md
---

`pi -p` on `gemini-4-neon` looked hung, and was neither pi's build nor its credentials. `scripts/pi-bench.ts` timed Neon through pi and straight to Vertex with no harness: both waited 3 to 200 s for the first byte at busy hours, then streamed in 1 to 4 s, while pi's own time was 0.2 s. agy logged `RESOURCE_EXHAUSTED` 429s on the same project. Hydrogen on the same route answered in about 2 s, and Codex through pi in about 1 s. Kris then made `openai-codex/gpt-6.2-sol` (medium) pi's default; Neon stays a `/model` choice. Before blaming pi for a slow model, run pi-bench against another model on the same harness.
