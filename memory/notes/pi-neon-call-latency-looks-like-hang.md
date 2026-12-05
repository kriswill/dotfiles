# pi -p seems to hang with tools: single Neon calls on Vertex took 2.5 to 58 s

id: n-938953f55d
kind: lesson
date: 2026-12-04
source: session on k, 2026-12-04 (pi 1.8.0, gemini-4-neon on google-vertex)

`pi -p` with tools enabled ran past 70 s and 300 s limits on k and looked like a hang caused by that day's changes: the service-account key, then the bun-compiled build. It was neither. Six timed runs (`--mode json`, a timestamp per event) showed one `gemini-4-neon` call on Vertex taking anywhere from 2.5 s to 58 s, with the service account and with a gcloud login alike, on the Node and the bun build; the same prompt finished in 8 s or 60 s minutes apart. Direct `curl` calls to `…/publishers/google/models/gemini-4-neon:generateContent` answered in 3 to 17 s. `pi -p` prints nothing until the final answer, so a slow call is silent. Give a pi test 150 s or more per run, read where the time goes with `--mode json`, and compare credentials or runtimes over several samples before blaming one.
