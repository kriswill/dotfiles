// Read the literal *next to* each rule, not a second list of pins. No Nix
// evaluation, builds, clones, or downloads of release assets during a poll.
import { execFile, execFileSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { dirname, join } from "node:path";
import { parseArgs, promisify } from "node:util";

const run = promisify(execFile);
const usage = `pin-watch [--list | --cached | --window | --notify] [--json] [--repo DIR] [NAME ...]
  default    check upstream now (read-only); optionally select names
  --list     list pinned → upstream (reuse checks under 24h; --json for offline rules)
  --cached   show the last scheduled report offline
  --window   open the cached report in Pin Watch (macOS)
  --notify   save a full report and open Pin Watch for new changes only
  --repo     checkout to scan (default: $DOTFILES or ~/src/dotfiles)`;

type Pin = { name: string; file: string; current: string } & (
  | { kind: "tags" | "release"; repo: string; pattern: string; series: string }
  | { kind: "ref"; repo: string; ref: string }
  | { kind: "sha256sums"; url: string }
);
type Result = Pin &
  ({ status: "current" | "update"; latest: string; url: string } | { status: "error"; error: string });
type Report = {
  checkedAt: string;
  results: Result[];
  notified?: Record<string, string>;
  assets?: Record<string, string>;
};
const stable = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/;

// Deliberately not a Nix parser. A moved annotation or computed value is an
// error with a source location, never an implicit "up to date".
export function parsePins(path: string, source: string): Pin[] {
  const pins: Pin[] = [];
  const lines = source.split("\n");
  for (const [i, line] of lines.entries()) {
    const rule = line.match(/^\s*# pin-watch:\s*(.*)$/);
    if (!rule) continue;
    const file = `${path}:${i + 2}`;
    const [name, kind, repo, pattern, series = "*", ...extra] = rule[1].trim().split(/\s+/);
    const bad = (reason: string): never => {
      throw new Error(`${file}: ${reason} (${rule[1]})`);
    };
    const literal = (offset: number, ...keys: string[]) => {
      const m = lines[i + offset]?.match(/^\s*(\w+)\s*=\s*"([^"$\\]+)";\s*(?:#.*)?$/);
      if (!m || !keys.includes(m[1])) return bad(`expected literal ${keys.join(" or ")}`);
      return m[2];
    };
    if (!/^[a-z0-9][a-z0-9.-]*$/.test(name) || extra.length) bad("invalid rule");
    if (kind === "sha256sums") {
      const url = literal(1, "url"),
        current = literal(2, "hash");
      if (repo || !/^https:\/\/cdist2\.perforce\.com\/[\w./-]+$/.test(url) || !/^sha256-[\w+/]{43}=$/.test(current))
        bad("expected Perforce asset and SRI hash");
      pins.push({ name, file, kind, url, current });
      continue;
    }
    if (!/^[\w.-]+\/[\w.-]+$/.test(repo) || !pattern) bad("expected owner/repo and selector");
    if (kind === "ref") {
      const current = literal(1, "rev");
      if (series !== "*" || !/^(HEAD|(?:heads|tags)\/[\w./-]+)$/.test(pattern) || !/^[a-f0-9]{40}$/.test(current))
        bad("expected HEAD, heads/branch or tags/tag and a full commit SHA");
      pins.push({ name, file, kind, repo, ref: pattern, current });
    } else if (kind === "release" || kind === "tags") {
      if (!/^[\w./-]*\*$/.test(pattern) || !/^(\*|\d+\.x)$/.test(series)) bad("invalid version selector");
      if (kind === "release" && series !== "*") bad("use tags to constrain the major version");
      const value = literal(1, "version", "url");
      const prefix = `github:${repo}/${pattern.slice(0, -1)}`;
      const current = value.startsWith(prefix)
        ? value.slice(prefix.length)
        : value.replace(/-unstable-\d{4}-\d\d-\d\d$/, "");
      if (!stable.test(current) || !Bun.semver.satisfies(current, series))
        bad("expected a matching stable version or flake URL");
      pins.push({ name, file, kind, repo, pattern, series, current });
    } else bad("unknown strategy");
  }
  return pins;
}

function discover(root: string): Pin[] {
  const files = execFileSync("git", ["ls-files", "-z", "--", "*.nix"], { cwd: root, encoding: "utf8" });
  const pins = files
    .split("\0")
    .filter(Boolean)
    .flatMap((file) => parsePins(file, readFileSync(join(root, file), "utf8")));
  if (!pins.length) throw new Error(`no pin-watch rules in ${root}`);
  const seen = new Set<string>();
  for (const pin of pins) {
    if (seen.has(pin.name)) throw new Error(`${pin.file}: duplicate rule ${pin.name}`);
    seen.add(pin.name);
  }
  return pins.sort((a, b) => a.name.localeCompare(b.name));
}

export function newest(tags: string[], pattern: string, series: string): string {
  const prefix = pattern.slice(0, -1);
  let best = "";
  for (const tag of tags) {
    if (!tag.startsWith(prefix)) continue;
    const v = tag.slice(prefix.length);
    if (stable.test(v) && Bun.semver.satisfies(v, series) && (!best || Bun.semver.order(v, best) > 0)) best = v;
  }
  if (!best) throw new Error(`no stable tag matching ${pattern} ${series}`);
  return best;
}

async function get(url: string) {
  const response = await fetch(url, { signal: AbortSignal.timeout(15000) });
  if (!response.ok) throw new Error(`${url}: HTTP ${response.status}`);
  return response;
}

// execFile's message is the whole command, with git's explanation on a later
// line. Reports show one line, so make that line the reason.
function gitFailure(e: any, timeout: number) {
  if (e.killed) return new Error(`git ls-remote timed out after ${timeout / 1000} s`);
  const lines: string[] = (e.stderr ?? "").trim().split("\n");
  const reason = lines.find((line) => line.startsWith("fatal:")) ?? lines.at(-1);
  return reason ? new Error(reason) : e;
}

// A full ref name matters: a branch and tag can share a name. For annotated
// tags compare the peeled commit, not the object ID of the tag itself.
// Git filters by selector only after the server has sent its refs; --tags makes
// the server skip branches and pull requests (Hermes: 173k refs without it).
// The timeout is long because GitHub sometimes holds the first request to that
// repository for about 35 s before it answers.
export async function refs(repo: string, selector: string, { git = "git", timeout = 90000 } = {}) {
  const only = selector.startsWith("refs/tags/") ? ["--tags"] : [];
  const { stdout } = await run(
    git,
    ["-c", "credential.helper=", "ls-remote", ...only, `https://github.com/${repo}.git`, selector, `${selector}^{}`],
    {
      timeout,
      maxBuffer: 8 * 1024 * 1024,
      env: { ...process.env, GIT_TERMINAL_PROMPT: "0" },
    },
  ).catch((e) => {
    throw gitFailure(e, timeout);
  });
  const remote = new Map<string, string>();
  for (const [, sha, ref] of stdout.matchAll(/^([0-9a-f]{40})\t(.+)$/gm)) remote.set(ref, sha);
  return remote;
}

export async function lookup(
  pin: Pin,
  remoteRefs: (repo: string, selector: string) => Promise<Map<string, string>> = refs,
  request = get,
) {
  if (pin.kind === "sha256sums") {
    const sums = new URL("SHA256SUMS", pin.url).href;
    const text = await (await request(sums)).text();
    const file = pin.url.split("/").at(-1);
    for (const line of text.split(/\r?\n/)) {
      const m = line.match(/^([a-fA-F0-9]{64}) [ *](.+)$/);
      if (m && m[2] === file) return { latest: `sha256-${Buffer.from(m[1], "hex").toString("base64")}`, url: sums };
    }
    throw new Error(`no checksum for ${file}`);
  }
  const base = `https://github.com/${pin.repo}`;
  if (pin.kind === "ref") {
    const ref = pin.ref === "HEAD" ? "HEAD" : `refs/${pin.ref}`;
    const remote = await remoteRefs(pin.repo, ref);
    const latest = remote.get(`${ref}^{}`) ?? remote.get(ref);
    if (!latest) throw new Error(`missing ${ref}`);
    return { latest, url: `${base}/compare/${pin.current}...${latest}` };
  }
  let tags: string[];
  if (pin.kind === "release") {
    const response = await request(`https://api.github.com/repos/${pin.repo}/releases/latest`);
    const data = (await response.json()) as { tag_name: string };
    tags = [data.tag_name];
  } else {
    const remote = await remoteRefs(pin.repo, `refs/tags/${pin.pattern}`);
    tags = [...remote.keys()]
      .filter((ref) => ref.startsWith("refs/tags/"))
      .map((ref) => ref.slice("refs/tags/".length));
  }
  const latest = newest(tags, pin.pattern, pin.series);
  const tag = pin.pattern.replace("*", latest);
  return { latest, url: `${base}/${pin.kind === "release" ? "releases/tag" : "tree"}/${tag}` };
}

export async function check(pin: Pin, query = lookup): Promise<Result> {
  try {
    const { latest, url } = await query(pin);
    const changed =
      pin.kind === "ref" || pin.kind === "sha256sums"
        ? latest !== pin.current
        : Bun.semver.order(latest, pin.current) > 0;
    return { ...pin, latest, url, status: changed ? "update" : "current" };
  } catch (e) {
    return { ...pin, status: "error", error: String(e).split("\n")[0] };
  }
}

function short(value: string) {
  return value.length > 24 ? value.slice(0, 14) : value;
}

export function changes(results: Result[], previous: Record<string, string>) {
  const notified: Record<string, string> = Object.create(null);
  const newUpdates: string[] = [];
  for (const r of results) {
    if (r.status === "error") {
      if (previous[r.name]) notified[r.name] = previous[r.name];
    } else if (r.status === "update") {
      notified[r.name] = r.latest;
      if (previous[r.name] !== r.latest) newUpdates.push(r.name);
    }
  }
  return { notified, newUpdates };
}

// Opening a document delivers an event even to an already running app.
// Launching the app without one (Spotlight or --window) never sends a banner.
async function openWindow(cache: string, notify = false) {
  const app = process.env.PIN_WATCH_APP;
  if (process.platform !== "darwin" || !app) throw new Error("requires the macOS pin-watch package");
  const args = ["-a", app, "--env", `PIN_WATCH_REPORT=${cache}`];
  if (notify) args.push(cache);
  await run("/usr/bin/open", args);
}

export async function save(report: Report, cache: string, send = openWindow) {
  const old: Report | undefined = existsSync(cache) ? JSON.parse(readFileSync(cache, "utf8")) : undefined;
  const { notified, newUpdates } = changes(report.results, old?.notified ?? {});
  mkdirSync(dirname(cache), { recursive: true });
  function publish(seen?: Record<string, string>) {
    const tmp = `${cache}.${process.pid}`;
    writeFileSync(tmp, JSON.stringify({ ...report, newUpdates, notified: seen }));
    renameSync(tmp, cache);
  }
  // Publish before launch so the app can't read yesterday's report. If Launch
  // Services fails, keep the check but leave the alert pending for next time.
  publish(notified);
  if (newUpdates.length) {
    try {
      await send(cache, true);
    } catch (error) {
      publish(old?.notified);
      throw error;
    }
  }
}

// A different worktree can reuse a pin name with a different tracking rule.
function matches(pin: Pin, saved: Result, assets?: Record<string, string>) {
  if (pin.current !== saved.current || pin.kind !== saved.kind) return false;
  if (pin.kind === "sha256sums") return assets?.[pin.name] === pin.url;
  if (saved.kind === "sha256sums" || pin.repo !== saved.repo) return false;
  if (pin.kind === "ref") return saved.kind === "ref" && pin.ref === saved.ref;
  return saved.kind !== "ref" && pin.pattern === saved.pattern && pin.series === saved.series;
}

export async function checkAll(pins: Pin[], report?: Report, query = lookup) {
  const age = report ? Date.now() - Date.parse(report.checkedAt) : NaN;
  const recent = new Map<string, Result>();
  if (report && age >= 0 && age < 24 * 60 * 60 * 1000) {
    for (const r of report.results) if (r.status !== "error") recent.set(r.name, r);
  }
  const resolve = (pin: Pin) => {
    const saved = recent.get(pin.name);
    return saved && matches(pin, saved, report?.assets) ? saved : check(pin, query);
  };
  const results: Result[] = [];
  for (let i = 0; i < pins.length; i += 4)
    results.push(...(await Promise.all(pins.slice(i, i + 4).map(resolve))));
  return results;
}

export function formatList(results: Result[], links: boolean) {
  const rows = results.map((r) => {
    const compact = (v: string) => {
      if (r.kind === "sha256sums") return v.slice(7, 16) + "…";
      return r.kind === "ref" ? v.slice(0, 9) : v;
    };
    const latest = r.status === "error" ? "unavailable" : compact(r.latest);
    let label = r.kind === "sha256sums" ? new URL(r.url).hostname : r.repo;
    if (links && r.status !== "error") {
      const url =
        r.kind === "ref" && r.current === r.latest ? `https://github.com/${r.repo}/commit/${r.latest}` : r.url;
      // OSC 8: link only the label, never padding or the rest of the line.
      if (/^https:\/\/[^\s\x00-\x1f\x7f-\x9f]+$/.test(url)) label = `\x1b]8;;${url}\x1b\\${label}\x1b]8;;\x1b\\`;
    }
    return { name: r.name, current: compact(r.current), latest, label };
  });
  const width = (key: "name" | "current" | "latest") => Math.max(...rows.map((r) => r[key].length));
  const nameWidth = width("name"), currentWidth = width("current"), latestWidth = width("latest");
  return rows
    .map(({ name, current, latest, label }) =>
      `${name.padEnd(nameWidth)}  ${current.padStart(currentWidth)} → ${latest.padEnd(latestWidth)}  ${label}`
    )
    .join("\n");
}

async function main() {
  const { values: flags, positionals: names } = parseArgs({
    allowPositionals: true,
    options: {
      help: { type: "boolean", short: "h" },
      list: { type: "boolean" },
      cached: { type: "boolean" },
      window: { type: "boolean" },
      notify: { type: "boolean" },
      json: { type: "boolean" },
      repo: { type: "string" },
    },
  });
  if (flags.help) return console.log(usage);
  if (
    [flags.list, flags.cached, flags.notify, flags.window].filter(Boolean).length > 1 ||
    (flags.notify && names.length) ||
    (flags.window && (names.length || flags.json || flags.repo))
  )
    throw new Error(usage);
  const root = flags.repo ?? process.env.DOTFILES ?? join(homedir(), "src/dotfiles");
  const dir = join(process.env.XDG_CACHE_HOME ?? join(homedir(), ".cache"), "pin-watch");
  const cache = join(dir, "report.json");
  if (flags.window) return openWindow(cache);
  function select<T extends Pin>(pins: T[]): T[] {
    for (const name of names) if (!pins.some((p) => p.name === name)) throw new Error(`unknown pin: ${name}`);
    return names.length ? pins.filter((p) => names.includes(p.name)) : pins;
  }
  let report: Report;
  if (flags.cached) {
    if (!existsSync(cache)) throw new Error("no scheduled report yet; run pin-watch for a live check");
    report = JSON.parse(readFileSync(cache, "utf8"));
    report.results = select(report.results);
  } else {
    const pins = select(discover(root));
    if (flags.list && flags.json) return console.log(JSON.stringify(pins, null, 2));
    const cached = flags.list && existsSync(cache) ? JSON.parse(readFileSync(cache, "utf8")) : undefined;
    const results = await checkAll(pins, cached);
    report = { checkedAt: new Date().toISOString(), results };
    if (flags.notify) {
      // The result URL points at a shared checksum manifest, not the watched file.
      report.assets = Object.fromEntries(pins.filter((p) => p.kind === "sha256sums").map((p) => [p.name, p.url]));
      await save(report, cache);
    }
  }
  const { checkedAt, results } = report;
  const updates = results.filter((r) => r.status === "update").length;
  const errors = results.filter((r) => r.status === "error").length;
  if (flags.list) console.log(formatList(results, !!process.stdout.isTTY && process.env.TERM !== "dumb"));
  else if (flags.json) console.log(JSON.stringify({ checkedAt, results }, null, 2));
  else {
    console.log(`${checkedAt}  ${results.length} checked, ${updates} updates, ${errors} errors`);
    for (const r of results) {
      if (r.status === "update")
        console.log(`${r.name.padEnd(20)} ${short(r.current)} → ${short(r.latest)}  ${r.file}\n  ${r.url}`);
      if (r.status === "error") console.error(`${checkedAt} ${r.name}: ${r.error}`);
    }
  }
  if (errors) process.exitCode = 1;
}

if (import.meta.main)
  main().catch((err) => {
    console.error(`pin-watch: ${err.message}`);
    process.exitCode = 1;
  });
