// Ours: the CSS an SVG's colours depend on, resolved in the SVG's own text for
// one colour scheme. The app's image loader draws colours as written: it
// knows no media queries, no custom properties and no light-dark(), and
// paints what it can't read black. view-svg.js runs resolve() over a file and
// has the app draw the result.
//
// Three things are resolved, each the way a browser showing the file as an
// image would:
//
//   - `@media (prefers-color-scheme: …)` blocks: the matching scheme's rules
//     stay where they stood, the other's go (resolveScheme);
//   - custom properties: every `var(--x, fallback)` in a style rule, a style
//     attribute or a presentation attribute becomes its value (resolveVars);
//   - `light-dark(a, b)`: one of the two, by the file's own `color-scheme`.
//
// This is text rewriting, not a CSS engine, so where a variable's value
// depends on which element is asked, the answer is the nearest one that can
// be had without matching selectors against a tree:
//
//   1. the element's own style attribute, then its ancestors' (exact);
//   2. inside a style rule, that rule's own declarations;
//   3. rules that select the root: `:root`, `svg`, `*`, or a class, id or
//      attribute the <svg> element has, by specificity then order (exact),
//      under the root's style attribute;
//   4. any other rule that sets it, the last one winning (a guess: a variable
//      set on `.a` is seen by every element, not just those inside `.a`).
//
// A var() with no value and no fallback makes its declaration invalid, as in
// CSS: the declaration or attribute is dropped, and the property falls back
// to what it inherits.
//
// The `--x: …` declarations themselves are removed from the result. The image
// loader stops reading a rule or a style attribute at the first one, so every
// declaration after it would be lost (seen on app 0.1.20:`--c: red; fill:
// green` fills black, `fill: green; --c: red` fills green).

// Does a media query select `scheme`? null: it says nothing about colour schemes.
export function mediaMatches(query, scheme) {
  const m = /prefers-color-scheme\s*:\s*(dark|light)/i.exec(query || "");
  if (!m) return null;
  const hit = m[1].toLowerCase() === scheme;
  return /\bnot\b/i.test(query) ? !hit : hit;
}

// An SVG's text with its prefers-color-scheme @media blocks resolved for
// `scheme`: a matching block is replaced by its own rules, where it stood (so
// the cascade is unchanged); the other scheme's is removed. Other @media
// blocks are left as they are.
export function resolveScheme(svg, scheme) {
  let out = "", pos = 0;
  const re = /@media\b([^{}]*)\{/gi;
  for (let m; (m = re.exec(svg));) {
    const hit = mediaMatches(m[1], scheme);
    if (hit === null) continue;
    let depth = 1, i = re.lastIndex;
    for (; i < svg.length && depth; i++) { const c = svg[i]; if (c === "{") depth++; else if (c === "}") depth--; }
    if (depth) break;   // an unclosed block: leave the rest alone
    out += svg.slice(pos, m.index) + (hit ? svg.slice(re.lastIndex, i - 1) : "");
    pos = re.lastIndex = i;
  }
  return out + svg.slice(pos);
}

// --- values ------------------------------------------------------------------

const USES = /(?:^|[^\w-])(?:var|light-dark)\(/i;
const SETS = /(?:^|[\s;{"'])--[\w-]+\s*:/;      // a custom property being declared
const touches = text => USES.test(text) || SETS.test(text);
const ENTITY = /^&(?:#\d+|#x[\da-f]+|[a-z][\w.-]*);/i;

// Split at the top-level occurrences of `sep`: not inside brackets or quotes,
// and not the `;` that ends an XML entity. [[start, end], …]
function split(s, sep, max = Infinity) {
  const out = []; let depth = 0, quote = "", from = 0;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (quote) { if (c === "\\") i++; else if (c === quote) quote = ""; }
    else if (c === '"' || c === "'") quote = c;
    else if (c === "(" || c === "[" || c === "{") depth++;
    else if (c === ")" || c === "]" || c === "}") depth--;
    else if (c === "&" && sep === ";") { const e = ENTITY.exec(s.slice(i, i + 12)); if (e) i += e[0].length - 1; }
    else if (c === sep && depth <= 0 && out.length < max - 1) { out.push([from, i]); from = i + 1; }
  }
  out.push([from, s.length]);
  return out;
}

// The index of the ")" that closes the "(" at `open`, or -1.
function closing(s, open) {
  let depth = 0, quote = "";
  for (let i = open; i < s.length; i++) {
    const c = s[i];
    if (quote) { if (c === "\\") i++; else if (c === quote) quote = ""; }
    else if (c === '"' || c === "'") quote = c;
    else if (c === "(") depth++;
    else if (c === ")" && !--depth) return i;
  }
  return -1;
}

// A value with its var() and light-dark() calls replaced: `look(name)` gives a
// custom property's value or undefined, `ld` is the scheme light-dark() picks.
// null: a var() has neither value nor fallback (or refers to itself), which
// makes the whole value invalid.
export function substitute(value, look, ld, seen = []) {
  const re = /(^|[^\w-])(var|light-dark)\(/gi;
  let out = "", pos = 0;
  for (let m; (m = re.exec(value));) {
    const at = m.index + m[1].length, open = re.lastIndex - 1, end = closing(value, open);
    if (end < 0) return null;
    const inner = value.slice(open + 1, end);
    const parts = split(inner, ",", 2).map(([a, b]) => inner.slice(a, b));
    let rep = null;
    if (m[2].toLowerCase() === "var") {
      const name = parts[0].trim(), v = seen.includes(name) ? undefined : look(name);
      if (v !== undefined) rep = substitute(v, look, ld, [...seen, name]);
      if (rep === null && parts.length === 2) rep = substitute(parts[1], look, ld, seen);
    } else if (parts.length === 2) rep = substitute(parts[ld === "dark" ? 1 : 0], look, ld, seen);
    if (rep === null) return null;
    out += value.slice(pos, at) + rep.trim();
    pos = re.lastIndex = end + 1;
  }
  return out + value.slice(pos);
}

// --- declarations and rules --------------------------------------------------

// The declarations of a block or a style attribute: { name, value, start, end }
// with the offsets of each (its `;` excluded).
function decls(body) {
  const out = [];
  for (const [a, b] of split(body, ";")) {
    const text = body.slice(a, b), colon = text.indexOf(":");
    if (colon < 0) continue;
    const name = text.slice(0, colon).trim();
    if (!/^(?:--[\w-]+|-?[A-Za-z_][\w-]*)$/.test(name)) continue;
    out.push({ name, value: text.slice(colon + 1).trim(), start: a + text.length - text.trimStart().length, end: b });
  }
  return out;
}

// The custom properties a block sets.
function customs(body) {
  const out = new Map();
  for (const d of decls(body)) if (d.name.startsWith("--")) out.set(d.name, d.value.replace(/\s*!important\s*$/i, ""));
  return out;
}

// A block with the values of its ordinary declarations resolved. One that
// can't be is dropped, and so is every custom property's own declaration.
function rewrite(body, look, ld) {
  let out = "", pos = 0;
  for (const d of decls(body)) {
    const custom = d.name.startsWith("--");
    if (!custom && !USES.test(d.value)) continue;
    const v = custom ? null : substitute(d.value, look, ld);
    out += body.slice(pos, d.start) + (v === null ? "" : `${d.name}: ${v}`);
    pos = v === null && body[d.end] === ";" ? d.end + 1 : d.end;
  }
  return out + body.slice(pos);
}

// A stylesheet's own rules: { selector, from, to }, the offsets being those of
// the block's inside. At-rules are skipped whole, as the image loader does.
function rules(css) {
  const out = []; let start = 0, quote = "";
  for (let i = 0; i < css.length; i++) {
    const c = css[i];
    if (quote) { if (c === "\\") i++; else if (c === quote) quote = ""; continue; }
    if (c === '"' || c === "'") { quote = c; continue; }
    if (c === ";" || c === "}") { start = i + 1; continue; }
    if (c !== "{") continue;
    let depth = 1, j = i + 1;
    for (; j < css.length && depth; j++) { if (css[j] === "{") depth++; else if (css[j] === "}") depth--; }
    if (depth) break;
    const selector = css.slice(start, i).replace(/<!\[CDATA\[|\]\]>|<!--|-->/g, "").trim();
    if (selector && !selector.startsWith("@")) out.push({ selector, from: i + 1, to: j - 1 });
    i = j - 1; start = j;
  }
  return out;
}

const noComments = css => css.replace(/\/\*[\s\S]*?\*\//g, "");

// --- the document --------------------------------------------------------------

const TAG = `(?:"[^"]*"|'[^']*'|[^'"<>])*>`;
// A comment, a CDATA section, a <style> element (its opening tag, text and
// closing tag) or any other tag: everything in an SVG that isn't text.
const PART = new RegExp(`<!--[\\s\\S]*?-->|<!\\[CDATA\\[[\\s\\S]*?\\]\\]>|(<style\\b(?:"[^"]*"|'[^']*'|[^'"<>/])*>)([\\s\\S]*?)(</style\\s*>)|<(/?)([A-Za-z_][\\w:.-]*)${TAG}`, "g");
const ATTR = /([^\s"'<>\/=]+)(\s*=\s*)("[^"]*"|'[^']*')/g;
// Attributes that hold text or names, never a CSS value.
const PLAIN = /^(?:id|class|href|xlink:href|title|alt|content|xmlns(?::.*)?|aria-.*|data-.*)$/i;

const attrsOf = tag => new Map([...tag.matchAll(ATTR)].map(m => [m[1].toLowerCase(), m[3].slice(1, -1)]));

// How strongly a selector selects the root element: its specificity as a
// number, -1 when it is aimed at the root but doesn't match it (`:root.dark`
// on an <svg> with no such class), null when it isn't about the root at all.
export function rootSpecificity(selector, root) {
  const m = /^(\*|[A-Za-z][\w-]*)?((?:[.#][\w-]+|\[[^\]]*\]|::?[\w-]+(?:\([^)]*\))?)*)$/.exec(selector.trim());
  if (!m || (!m[1] && !m[2])) return null;
  const type = (m[1] || "").toLowerCase();
  if (type && type !== "*" && type !== "svg") return null;
  let aimed = type === "svg", ok = true, spec = type === "svg" ? 1 : 0;
  for (const p of m[2].match(/[.#][\w-]+|\[[^\]]*\]|::?[\w-]+(?:\([^)]*\))?/g) || []) {
    if (p[0] === ".") { spec += 10; ok &&= (root.get("class") || "").split(/\s+/).includes(p.slice(1)); }
    else if (p[0] === "#") { spec += 100; ok &&= root.get("id") === p.slice(1); }
    else if (p[0] === "[") {
      spec += 10;
      const a = /^\[\s*([\w:-]+)\s*(?:=\s*["']?([^"'\]]*)["']?\s*)?\]$/.exec(p);
      ok &&= Boolean(a) && root.has(a[1].toLowerCase()) && (a[2] === undefined || root.get(a[1].toLowerCase()) === a[2]);
    }
    else if (/^:root$/i.test(p)) { spec += 10; aimed = true; }
    else ok = false;   // :hover, :not(…), ::before: nothing an image's root is
  }
  if (ok) return spec;
  return aimed ? -1 : null;
}

// The scheme light-dark() picks: the given one if the file says it works in
// both (`color-scheme: light dark`), dark if it says only dark, else light,
// which is what CSS does with no color-scheme at all.
export function lightDark(svg, scheme) {
  const said = [...svg.matchAll(/(?:^|[^\w-])color-scheme\s*:\s*([^;"'}<]+)/gi)].map(m => m[1].toLowerCase());
  if (said.some(v => /\blight\b/.test(v) && /\bdark\b/.test(v))) return scheme;
  return said.some(v => /\bdark\b/.test(v)) ? "dark" : "light";
}

// An SVG's text with every var() and light-dark() replaced by its value, and
// no custom property left in it.
export function resolveVars(svg, scheme) {
  if (!touches(svg)) return svg;
  const ld = lightDark(svg, scheme);

  // First pass: what the root sets (tier 3) and what anything else sets (tier 4).
  const rootTag = /<svg\b(?:"[^"]*"|'[^']*'|[^'"<>])*>/i.exec(svg)?.[0] ?? "";
  const rootAttrs = attrsOf(rootTag);
  const onRoot = [], other = new Map();
  let order = 0;
  for (const m of svg.matchAll(PART)) {
    if (m[1] === undefined) continue;
    const css = noComments(m[2]);
    for (const r of rules(css)) {
      const own = customs(css.slice(r.from, r.to));
      if (!own.size) continue;
      const specs = split(r.selector, ",").map(([a, b]) => rootSpecificity(r.selector.slice(a, b), rootAttrs));
      const best = Math.max(-1, ...specs.filter(s => s !== null));
      if (best >= 0) onRoot.push({ spec: best, order: order++, own });
      if (specs.includes(null)) for (const [k, v] of own) other.set(k, v);
    }
  }
  const root = new Map();
  for (const r of onRoot.sort((a, b) => a.spec - b.spec || a.order - b.order)) for (const [k, v] of r.own) root.set(k, v);
  for (const [k, v] of customs(rootAttrs.get("style") || "")) root.set(k, v);

  // Second pass: rewrite the style rules and the tags, keeping the stack of
  // open elements' own variables (tier 1) as the tags go by.
  const stack = [root];
  return svg.replace(PART, (all, styleOpen, styleText, styleClose, slash, name) => {
    if (styleOpen !== undefined) {
      const css = noComments(styleText);
      let out = "", pos = 0;
      for (const r of rules(css)) {
        const body = css.slice(r.from, r.to);
        if (!touches(body)) continue;
        const aimsAtRoot = split(r.selector, ",").some(([a, b]) => rootSpecificity(r.selector.slice(a, b), rootAttrs) !== null);
        const own = aimsAtRoot ? new Map() : customs(body);
        out += css.slice(pos, r.from) + rewrite(body, n => own.get(n) ?? root.get(n) ?? other.get(n), ld);
        pos = r.to;
      }
      return styleOpen + out + css.slice(pos) + styleClose;
    }
    if (name === undefined) return all;                       // a comment or CDATA
    if (slash) { if (stack.length > 1) stack.pop(); return all; }
    const mine = customs(attrsOf(all).get("style") || "");
    const scope = mine.size ? new Map([...stack.at(-1), ...mine]) : stack.at(-1);
    if (!all.endsWith("/>")) stack.push(scope);
    if (!touches(all)) return all;
    const look = n => scope.get(n) ?? other.get(n);
    return all.replace(ATTR, (attr, key, eq, quoted) => {
      const value = quoted.slice(1, -1);
      if (key.toLowerCase() === "style") return touches(value) ? key + eq + quoted[0] + rewrite(value, look, ld).trim() + quoted[0] : attr;
      if (PLAIN.test(key) || !USES.test(value)) return attr;
      const v = substitute(value, look, ld);
      return v === null ? "" : key + eq + quoted[0] + v + quoted[0];
    });
  });
}

// Everything, for one scheme: the text the app can draw as written.
export const resolve = (svg, scheme) => resolveVars(resolveScheme(svg, scheme), scheme);
