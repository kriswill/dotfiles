#!/usr/bin/env bun
// Local only. The sibling html-doc skill owns the theme, TOC and verification.
import { mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, resolve } from "node:path";
import { strict as assert } from "node:assert";

const [input, output, mode, ...extra] = Bun.argv.slice(2);
assert(input && output && (!mode || mode === "--preview") && !extra.length,
  "usage: render.ts review.md index.html [--preview]");
const here = dirname(realpathSync(import.meta.path)); // Works through Stow links
const shared = resolve(here, "../../html-doc");
const read = (path: string) => readFileSync(path, "utf8");

// Split at html-doc's numbered banners, never embed a fork of its assets.
function fragments(file: string, expected: number) {
  const chunks = read(`${shared}/assets/${file}.html`).split(/^<!-- =+ -->\n(?=<!-- (?:TOC )?FRAGMENT )/m).slice(1);
  assert.equal(chunks.length, expected, `Check ${file}.html fragment format`);
  return chunks.map(chunk => chunk.replace(/^(?:<!--[^\n]*-->\n)+\n*/, "").trimEnd());
}
const [theme, themeHead, themeBody] = fragments("theme", 3);
const [toc, tocHead, tocBody, skeleton] = fragments("toc", 4);
// Remove remote font import and its comment; preserve the three palettes.
const palette = theme.slice(theme.indexOf("  :root {"));
assert(palette.startsWith("  :root {") && !palette.includes("@import"));

let body = Bun.markdown.html(read(input), { noHtmlBlocks: true, noHtmlSpans: true });
assert(!/<img\b|<a\b(?! href="(?:https:\/\/|#))/i.test(body), "Only HTTPS citations and section links; no Markdown images");
const plain = (text: string) => {
  assert(text.trim() && !text.includes("<"), "Use short plain-text headings");
  return text.trim(); // already escaped by the Markdown renderer
};
const heading = body.match(/^<h1>(.*?)<\/h1>/);
assert(heading && body.match(/<h1>/g)?.length === 1, "Start with exactly one # title");
const title = plain(heading[1]);
const links: string[] = [];
const ids = new Set(["top", "here", "toc", "theme-toggle", "toc-toggle"]);
body = body.replace(/<h2>(.*?)<\/h2>/g, (_, heading) => {
  const label = plain(heading);
  const id = label.toLowerCase().replace(/&[#\w]+;/g, " ").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
  assert(id && !ids.has(id), `Choose a distinct section heading: ${label}`);
  ids.add(id);
  links.push(`<li><a href="#${id}">${label}</a></li>`);
  return `<h2 id="${id}">${label}</h2>`;
});
assert(links.length, "Include at least one ## section");
for (const [, ref] of body.matchAll(/<a href="#([^"]*)"/g)) assert(ids.has(ref), `Unknown section: #${ref}`);
const rail = skeleton.split("<h1>")[0]
  .replace("Document title", () => title)
  .replace(/<ol>[\s\S]*<\/ol>/, () => `<ol>\n${links.join("\n")}\n</ol>`);
assert(rail.includes('id="here"') && rail.includes(links[0]), "Check html-doc TOC skeleton");

// Fenced code is already escaped. Build text-first diagrams in reading order.
function flow(phase: string, code: string) {
  const lines = code.trim().split("\n").map(line => line.trim()).filter(Boolean);
  assert(lines.length, `Empty ${phase} diagram`);
  const steps = lines.map(line => {
    const mark = line.match(/^([~!+])\s+(.+)$/);
    const role = mark?.[1] === "!" ? "Leak" : mark?.[1] === "~" ? "Seam" : mark?.[1] === "+" ? "Deep module" : "";
    const text = mark ? mark[2] : line;
    return `<li data-role="${role}">${role ? `<small>${role}</small>` : ""}${text}</li>`;
  });
  return `<figure><figcaption>${phase}</figcaption><ol>${steps.join("")}</ol></figure>`;
}
body = body.replace(/<pre><code class="language-before">([^<]*)<\/code><\/pre>\s*<pre><code class="language-after">([^<]*)<\/code><\/pre>/g,
  (_, a, b) => `<div class="comparison">${flow("Before", a)}${flow("After · proposed", b)}</div>`);
assert(!/class="language-(before|after)"/.test(body), "Pair each before fence with its after fence");
body = body.replace(/<p><strong>(Strong|Worth exploring|Speculative)<\/strong><\/p>/g,
  (_, grade) => `<p class="strength" data-grade="${grade}">${grade}</p>`);
for (const section of body.split('<h2 id="')) {
  if (section.includes('class="strength"')) assert(section.includes('class="comparison"'), "A rated candidate needs a before/after pair");
}
body = body.replace(/<code>([^<]{25,})<\/code>/g, '<code data-wrap>$1</code>');
const tags = mode ? `<meta name="preview-shelf" content="Designs">
<meta name="preview-subject" content="Interfaces, Evidence">
<meta name="preview-depth" content="Technical">` : "";
const trail = mode ? `<nav aria-label="Breadcrumb"><a href="/">Preview</a> / <a href="/#designs">Designs</a> / <span aria-current="page">Architecture review</span></nav>` : "";
const page = `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="referrer" content="no-referrer">
<title>${title}</title>${tags}
<style>
${palette}
${toc}
${read(resolve(here, "report.css"))}
</style>
${themeHead}
${tocHead}
</head><body>
${themeBody}
${tocBody}
${rail}
${trail}
${body}
</main></body></html>\n`;
const work = mkdtempSync(resolve(tmpdir(), "architecture-review-"));
try {
  const draft = resolve(work, "index.html");
  writeFileSync(draft, page, {flag: "wx", mode: 0o600});
  const checked = Bun.spawnSync([process.execPath, "--no-install", "--no-env-file",
    `${shared}/scripts/verify.ts`, draft], {stdout: "inherit", stderr: "inherit"});
  assert.equal(checked.exitCode, 0, "html-doc rejected the report");
  writeFileSync(output, page, {flag: "wx", mode: 0o600});
} finally {
  rmSync(work, {recursive: true, force: true});
}
console.log(`Wrote ${output} (${links.length} sections). Inspect both themes and phone layout before sharing.`);
