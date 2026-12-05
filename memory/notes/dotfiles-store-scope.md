---
title: The dotfiles Cognee store holds dotfiles facts only; work projects get their own store
id: n-b1b1ef5f57
kind: decision
date: 2026-12-02
source: Kris, session 56148634, 2026-12-02
---

Kris decided the dotfiles store keeps only facts about this repo, its hosts and tools. Knowledge from work projects (the Perforce checkouts and their TypeScript and Nix practices) goes into a separate work datastore, to be created when needed. Don't file work-project lessons here even when found in a dotfiles session.
