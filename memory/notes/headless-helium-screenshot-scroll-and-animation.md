---
title: 'Headless Helium screenshot shows the top or blank, or an animated element missing: scrolled pages and virtual time'
id: n-4d5b64e561
kind: lesson
date: 2026-12-05
source:
  - session on k, 2026-12-05 (docs/pi.html contents rail)
  - home/agents/.agents/skills/html-doc/SKILL.md#Rendering headless
see-also: n-d84eb3f223
---

In `--headless=new --screenshot` runs, a page scrolled by a `#fragment` or a click painted blank regions or the top of the page instead. Under `--virtual-time-budget` no animation frames run, so CSS transitions and animations never advance: an element fading in from opacity 0 stays invisible though its class is set. Scroll events don't fire on their own, and the screenshot step fires a `resize` that re-runs a page's resize handlers. What works: a window tall enough for the whole page, cropped with `magick -crop`; `--force-prefers-reduced-motion` to see the resting state; for behaviour, a probe script that clicks, dispatches `new Event("scroll")` and writes into a `<pre>` read back with `--dump-dom`.
