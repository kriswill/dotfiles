---
title: 'Claude Code''s Bash tool runs zsh: an unquoted $OPTS string stays one argument, an unmatched glob says "no matches found"'
id: n-72a6ac214b
kind: lesson
date: 2026-12-04
source:
  - session on k, 2026-12-04 (an ssh loopback test matrix)
  - Kris asked for the rule
see-also: n-a5fabe5a0d
---

On k the Bash tool's shell is `/bin/zsh` 5.9, not bash. zsh doesn't word-split an unquoted parameter: `C="-p 22 -o X=y"; ssh $C host` passes one argument, ssh exits with a usage error, and a `| grep` after it turns that into empty output. Three test runs were lost before the cause showed. A glob with no match (`cat notes/foo*.md`) fails with "no matches found" and the command never runs. For option strings, loops or a test matrix, write a script with a `#!/usr/bin/env bash` shebang or run `bash -c '…'`; inline, use an array (`C=(-p 22 -o X=y); ssh $C host`) or `${=C}`. When a pipeline into grep prints nothing, rerun it without the grep before concluding anything.
