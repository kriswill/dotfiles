---
title: agy signed in with Kris's Workspace account gets Starter Quota (Hydrogen only) and drops Vertex
id: n-fb88badd29
kind: lesson
date: 2026-12-04
source:
  - session on nebula, 2026-12-04 (agy 1.5.24)
  - https://antigravity.google/docs/workspace/
---

agy uses its Antigravity sign-in when it has one and falls back to `gcp` (Vertex Pay As You Go) only without it. Signing in as kris@kris.net, a Workspace account, gave "Antigravity Starter Quota": Hydrogen only, so every agy session lost Neon, the wowdps-suite reviewers included. Workspace accounts can't use the Gemini app's Pro plan in agy. `/logout` clears the gcp sign-in too, and agy then asks for a billing model: pick Pay As You Go with project `singular-array-330521` to get Neon on Vertex back. Subscription needs a Gemini Enterprise license on the project.
