---
title: 'gh on mini can''t create GitHub repos: "Resource not accessible by personal access token (createRepository)"'
id: n-6de4660ba6
kind: reference
date: 2026-12-02
source: gh repo create on mini, 2026-12-02 (kriswill/cognee-notes)
---

mini's `gh` and its git pushes use a fine-grained token (`github_pat_…`) that can't create repositories. Kris creates a new repo on github.com, empty (no README, license or .gitignore), and the token needs the repo in its repository list with Contents read and write before a push from mini works. Add the remote locally meanwhile; don't try other credentials.
