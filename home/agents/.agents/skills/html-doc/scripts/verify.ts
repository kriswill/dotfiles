#!/usr/bin/env bun
// Checks a standalone HTML document against the html-doc skill:
//   bun <skill-dir>/scripts/verify.ts <file.html> [...]
//
// Theme: the three palette blocks agree, every var() is defined, no colour
// bypasses the palette, scripts parse, the theme resolves in <head>, there is
// no "auto" state, <style> tags balance, and fragments 2 and 3 (and the fixed
// part of fragment 1) are copied verbatim from assets/theme.html.
//
// Contents rail, when the document has one: fragments 1 to 3 of
// assets/toc.html are verbatim, and the skeleton is wired the way the script
// expects (title link first, every entry resolves to an h2/h3 in document
// order, every h2 listed, <main class="page" id="top"> with #here first).
// Without a rail it prints a NOTE when the document looks long enough to want
// one. Exits 1 if any line is a FAIL.

const assets = `${import.meta.dir}/../assets`;

// A fragment is the text between its banner (consecutive "<!--" lines naming
// "FRAGMENT n of m") and the next banner.
function fragments(text: string): Map<number, string> {
  const lines = text.split("\n");
  const out = new Map<number, string>();
  for (let i = 0; i < lines.length; i++) {
    if (!lines[i].startsWith("<!-- =====")) continue;
    const m = lines[i + 1]?.match(/FRAGMENT (\d+) of \d+/);
    if (!m) continue;
    let j = i + 1;
    while (j < lines.length && lines[j].startsWith("<!--")) j++;
    let k = j;
    while (k < lines.length && !lines[k].startsWith("<!-- =====")) k++;
    out.set(Number(m[1]), lines.slice(j, k).join("\n").trim());
    i = k - 1;
  }
  return out;
}

const norm = (s: string) => s.replace(/\s+/g, " ").trim();

const theme = fragments(await Bun.file(`${assets}/theme.html`).text());
const toc = fragments(await Bun.file(`${assets}/toc.html`).text());

const files = process.argv.slice(2);
if (!files.length) {
  console.error("usage: verify.ts <file.html> [...]");
  process.exit(2);
}

let failed = false;
for (const f of files) {
  const html = await Bun.file(f).text();
  const flat = norm(html);
  const ok = (msg: string) => console.log(`ok   ${msg}`);
  const fail = (msg: string) => { failed = true; console.log(`FAIL ${msg}`); };
  const note = (msg: string) => console.log(`NOTE ${msg}`);
  const check = (cond: boolean, good: string, bad: string) => (cond ? ok(good) : fail(bad));
  if (files.length > 1) console.log(`== ${f}`);

  // ---- theme ----
  const blocks = [...html.matchAll(/(:root(?:\[data-theme="dark"\]|:not\(\[data-theme="light"\]\))?)\s*\{([^}]*)\}/g)];
  const sets = blocks.map(([, sel, body]) => [sel, new Set([...body.matchAll(/--([a-z-]+):/g)].map((m) => m[1]))] as const);
  const all = new Set(sets.flatMap(([, s]) => [...s]));
  for (const [sel, s] of sets) {
    const missing = [...all].filter((v) => !s.has(v));
    check(!missing.length, `${sel} (${s.size} vars)`, `${sel} missing: ${missing}`);
  }
  if (sets.length !== 3) fail(`expected 3 palette blocks, found ${sets.length}`);
  const used = new Set([...html.matchAll(/var\(--([a-z-]+)\)/g)].map((m) => m[1]));
  const undef = [...used].filter((v) => !all.has(v));
  check(!undef.length, "no undefined vars", `undefined vars: ${undef}`);
  const style = (html.match(/<style>([\s\S]*?)<\/style>/) || [, ""])[1];
  const stray = [...style.matchAll(/#[0-9a-fA-F]{3,8}\b/g)].length -
    blocks.reduce((n, [, , b]) => n + [...b.matchAll(/#[0-9a-fA-F]{3,8}\b/g)].length, 0);
  check(stray <= 0, "no hardcoded colours", `${stray} hardcoded colour(s) outside the palette`);
  [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].forEach((m, i) => {
    try { new Function(m[1]); ok(`script ${i + 1} parses`); } catch (e) { fail(`script ${i + 1}: ${(e as Error).message}`); }
  });
  check(/<head>[\s\S]*localStorage.getItem\("theme"\)[\s\S]*<\/head>/.test(html),
    "theme fragment 2 is in <head>", "theme fragment 2 is not in <head> -- will flash the wrong theme");
  check(!/Theme: Auto|removeAttribute\("data-theme"\)/.test(html),
    "no auto state", "an auto state survives -- the theme must always be explicit");
  const so = (html.match(/<style>/g) || []).length, sc = (html.match(/<\/style>/g) || []).length;
  check(so === sc, "style tags balanced", `${so} <style> vs ${sc} </style> -- a literal style tag inside a stylesheet or SVG comment`);
  // Fragment 1's palette may gain colours (SKILL.md, "Adding colours"); the rest is fixed.
  const t1 = theme.get(1)!;
  const t1fixed = t1.slice(t1.indexOf("/* body MUST set both"));
  check(flat.includes(norm(t1fixed)), "theme fragment 1 (after the palette) is verbatim", "theme fragment 1 differs from assets/theme.html after the palette -- run scripts/sync.ts");
  check(flat.includes(norm(theme.get(2)!)), "theme fragment 2 is verbatim", "theme fragment 2 differs from assets/theme.html -- run scripts/sync.ts");
  check(flat.includes(norm(theme.get(3)!)), "theme fragment 3 is verbatim", "theme fragment 3 differs from assets/theme.html -- run scripts/sync.ts");

  // ---- size, for the rail decision ----
  const text = html
    .replace(/<style[\s\S]*?<\/style>/g, " ")
    .replace(/<script[\s\S]*?<\/script>/g, " ")
    .replace(/<nav class="toc"[\s\S]*?<\/nav>/g, " ")
    .replace(/<[^>]+>/g, " ")
    .replace(/&[a-z#0-9]+;/gi, " ");
  const words = (text.match(/\S+/g) || []).length;
  const h2s = [...html.matchAll(/<h2\b([^>]*)>/g)];
  const shape = `${h2s.length} sections, ~${words} words`;

  // ---- contents rail ----
  // The rail is the script-driven <nav id="toc"> (TOC fragments). Anything
  // else called "toc" is an older contents box in the flow of the page.
  const navMatch = html.match(/<nav class="toc" id="toc"[^>]*>([\s\S]*?)<\/nav>/);
  const railParts = /id="toc-toggle"|localStorage.getItem\("toc"\)|<div id="here"/.test(html);
  if (!navMatch) {
    if (railParts) { fail('rail fragments without <nav class="toc" id="toc"> -- add the skeleton from TOC fragment 4'); continue; }
    const box = /<[a-z]+[^>]*class="toc"/.test(html.replace(/<style[\s\S]*?<\/style>/g, ""));
    if (box) note(`an in-flow contents box, not the rail (${shape}): replace it with the rail if the document qualifies, see "Contents rail" in SKILL.md`);
    else if (h2s.length >= 5 || words > 1500) note(`no contents rail, but ${shape}: see "Contents rail" in SKILL.md`);
    else ok(`no contents rail (${shape})`);
    continue;
  }
  for (const n of [1, 2, 3]) {
    check(flat.includes(norm(toc.get(n)!)), `TOC fragment ${n} is verbatim`, `TOC fragment ${n} differs from assets/toc.html -- run scripts/sync.ts`);
  }
  check(/<head>[\s\S]*localStorage.getItem\("toc"\)[\s\S]*<\/head>/.test(html),
    "TOC fragment 2 is in <head>", "TOC fragment 2 is not in <head> -- the rail will jump after first paint");
  check((html.match(/class="toc"/g) || []).length === 1, "one contents list", "more than one contents list -- remove the old in-flow one");
  check(/<main class="page" id="top">\s*<div id="here"/.test(html),
    '<main class="page" id="top"> opens with #here', '<main class="page" id="top"> must wrap the content and open with <div id="here">');
  const main = (html.match(/<main class="page" id="top">([\s\S]*)<\/main>/) || [, ""])[1];
  check(/<h1\b/.test(main), "the title is an <h1> inside main", "no <h1> inside main -- the title's landing needs it");

  const hrefs = [...navMatch[1].matchAll(/href="#([^"]+)"/g)].map((m) => decodeURIComponent(m[1]));
  check(hrefs[0] === "top" && /<a class="toc-title" href="#top"/.test(navMatch[1]),
    "the rail starts with the title linking to #top", 'the rail must start with <a class="toc-title" href="#top">');
  let last = -1, orderOk = true;
  for (const id of hrefs) {
    const at = [...html.matchAll(new RegExp(`\\bid="${id.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}"`, "g"))];
    if (at.length !== 1) { fail(`rail entry #${id} matches ${at.length} elements`); continue; }
    if (id !== "top") {
      const tag = html.slice(html.lastIndexOf("<", at[0].index!), at[0].index!).match(/^<(\w+)/)?.[1];
      if (tag !== "h2" && tag !== "h3") fail(`rail entry #${id} points at a <${tag}>, not an h2 or h3`);
    }
    if (at[0].index! < last) orderOk = false;
    last = at[0].index!;
  }
  check(orderOk, "rail entries are in document order", "rail entries are out of document order -- the current-section tracking assumes order");
  const unlisted = h2s
    .filter(([, attrs]) => !/data-toc-skip/.test(attrs))
    .map(([, attrs]) => attrs.match(/\bid="([^"]+)"/)?.[1])
    .filter((id) => !id || !hrefs.includes(id));
  check(!unlisted.length, `every h2 is in the rail (${hrefs.length - 1} entries; ${shape})`,
    `h2s missing from the rail (give each an id and an entry, or data-toc-skip): ${unlisted.map((i) => i ?? "(no id)").join(", ")}`);
  if (h2s.length <= 3 && words < 800) note(`a rail on a short document (${shape}): see "Contents rail" in SKILL.md`);
}
process.exit(failed ? 1 : 0);
