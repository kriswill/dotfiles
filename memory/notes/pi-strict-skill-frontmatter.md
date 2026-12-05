---
title: pi warns "Nested mappings are not allowed in compact mappings" on a SKILL.md Claude Code accepts
id: n-ddc5767b45
kind: lesson
date: 2026-12-03
source: session on nebula, 2026-12-03 (~/.agents/skills/session-report/SKILL.md)
---

pi loads skills from `~/.agents/skills` and parses their frontmatter as strict YAML. An unquoted `description:` that contains `: ` (here "Be expressive: include …") fails with `Nested mappings are not allowed in compact mappings at line 2, column 14` under pi's "[Skill warnings]", and pi drops the skill. Claude Code reads the same file without complaint, so the error only shows up in pi. When writing or editing a SKILL.md, wrap `description` in single quotes (double any `'` inside) or use a `>-` block. Check every skill at once with the `yaml` package from bun.
