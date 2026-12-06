#!/usr/bin/env bun
// Re-copies the html-doc fragments into documents that carry them, after an
// asset has changed:
//
//   bun <skill-dir>/scripts/sync.ts [--add-rail] <file.html> [...]
//
// Each copy in the document is found by the fragment's first two lines and
// replaced through its last three, so a copy that has drifted in between is
// overwritten. Theme fragment 1 is synced from "/* body MUST set both" on, so
// colours a document added to its palette survive; new palette colours in the
// asset have to be added to the document's three blocks by hand.
//
// --add-rail inserts TOC fragments 1 to 3 after their theme counterparts in a
// document that lacks them. The skeleton (TOC fragment 4) is still written by
// hand. Run scripts/verify.ts afterwards.

const assets = `${import.meta.dir}/../assets`;

// Raw fragment lines (indentation kept), between a "FRAGMENT n of m" banner
// and the next banner, without blank lines at either end.
function fragments(text: string): Map<number, string[]> {
  const lines = text.split("\n");
  const out = new Map<number, string[]>();
  for (let i = 0; i < lines.length; i++) {
    if (!lines[i].startsWith("<!-- =====")) continue;
    const m = lines[i + 1]?.match(/FRAGMENT (\d+) of \d+/);
    if (!m) continue;
    let j = i + 1;
    while (j < lines.length && lines[j].startsWith("<!--")) j++;
    let k = j;
    while (k < lines.length && !lines[k].startsWith("<!-- =====")) k++;
    const body = lines.slice(j, k);
    while (body.length && !body[0].trim()) body.shift();
    while (body.length && !body[body.length - 1].trim()) body.pop();
    out.set(Number(m[1]), body);
    i = k - 1;
  }
  return out;
}

const theme = fragments(await Bun.file(`${assets}/theme.html`).text());
const toc = fragments(await Bun.file(`${assets}/toc.html`).text());
const t1 = theme.get(1)!;
const themeTail = t1.slice(t1.findIndex((l) => l.includes("/* body MUST set both")));

const named: [string, string[]][] = [
  ["theme fragment 1 (after the palette)", themeTail],
  ["theme fragment 2", theme.get(2)!],
  ["theme fragment 3", theme.get(3)!],
  ["TOC fragment 1", toc.get(1)!],
  ["TOC fragment 2", toc.get(2)!],
  ["TOC fragment 3", toc.get(3)!],
];

const same = (a: string, b: string) => a.trim() === b.trim();

// [first, last] line indexes of the copy of `frag` in `doc`, or null.
function locate(doc: string[], frag: string[]): [number, number] | null {
  const tail = frag.slice(-3);
  for (let i = 0; i + 1 < doc.length; i++) {
    if (!same(doc[i], frag[0]) || !same(doc[i + 1], frag[1])) continue;
    for (let j = i + tail.length - 1; j < doc.length; j++) {
      if (tail.every((l, n) => same(doc[j - tail.length + 1 + n], l))) return [i, j];
    }
  }
  return null;
}

const args = process.argv.slice(2);
const addRail = args.includes("--add-rail");
const files = args.filter((a) => a !== "--add-rail");
if (!files.length) {
  console.error("usage: sync.ts [--add-rail] <file.html> [...]");
  process.exit(2);
}

let failed = false;
for (const f of files) {
  if (files.length > 1) console.log(`== ${f}`);
  let doc = (await Bun.file(f).text()).split("\n");

  if (addRail) {
    // Each TOC fragment goes right after its theme counterpart; insert from
    // the bottom up so earlier positions stay valid.
    for (const n of [3, 2, 1]) {
      const frag = toc.get(n)!;
      if (locate(doc, frag)) { console.log(`ok   TOC fragment ${n} already present`); continue; }
      const anchor = locate(doc, n === 1 ? themeTail : theme.get(n)!);
      if (!anchor) { failed = true; console.log(`FAIL theme fragment ${n} not found, so TOC fragment ${n} has nowhere to go`); continue; }
      doc.splice(anchor[1] + 1, 0, ...(n === 1 ? ["", ...frag] : frag));
      console.log(`add  TOC fragment ${n}`);
    }
  }

  for (const [name, frag] of named) {
    const at = locate(doc, frag);
    if (!at) { console.log(`--   ${name}: not in this document`); continue; }
    const current = doc.slice(at[0], at[1] + 1);
    if (current.length === frag.length && current.every((l, i) => l === frag[i])) {
      console.log(`ok   ${name}: unchanged`);
      continue;
    }
    doc.splice(at[0], at[1] - at[0] + 1, ...frag);
    console.log(`sync ${name}`);
  }
  await Bun.write(f, doc.join("\n"));
}
process.exit(failed ? 1 : 0);
