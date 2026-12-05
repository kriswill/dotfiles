---
title: 'pi bash tool keeps only the TAIL of truncated output in context (100 KB / 2,000-line cap, then 50 KB context limit)'
id: n-8e8f8dcbeb
kind: how-it-works
date: 2026-12-05
source: session on k, 2026-12-05 (auto-compaction filler test, herdr t11q; pi 1.8.0)
---

pi's bash tool caps each call's output at 100 KB and 2,000 lines
(`BASH_OUTPUT_LIMIT = 100 * 1024`), and the context side truncates tool
results again to a 50.0 KB limit — in both cases keeping the TAIL of the
output: the head collapses to "... (N earlier lines, ctrl+o to expand)"
and the full text goes to a `/var/folders/.../pi-bash-*.log` temp file the
tool result points at. Measured: a 16,000-line sed chunk contributed only
its last 2,000 lines; a 1,000-line × 91-char chunk was cut to 562 lines.
So to push real text into context (filler tests, big listings), size chunks
under 2,000 lines AND ~50 KB, or the earlier lines never reach the model —
and note it is output truncation, not compaction, when outputs vanish.