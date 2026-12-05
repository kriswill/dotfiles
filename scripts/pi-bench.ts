#!/usr/bin/env -S bun --no-env-file
// pi-bench: time model calls through pi and around it, to tell a slow model from a slow harness.
//
//   scripts/pi-bench.ts [options] [TARGET...]
//
// TARGET
//   pi:PROVIDER/MODEL   pi --mode json; one call per turn, timed from each turn_start
//   vertex:MODEL        Vertex AI streamGenerateContent with no harness, using the project,
//                       location and service-account key the pi wrapper (lib/pi-vertex.nix) sets
//   codex:MODEL         codex exec --json (the Codex CLI harness; it sends whole items, not deltas,
//                       so its ttft is the first finished item)
//   agy:MODEL           agy -p --output-format stream-json (Antigravity CLI). It signs in with the
//                       Antigravity (Google account) login when it has one and falls back to Vertex
//                       (its settings.json `gcp`); each run's own log says which, and how many 429s
//                       it retried, shown as `via`. MODEL is agy's id, e.g. gemini-4-neon; the
//                       --thinking level picks its effort suffix (gemini-4-neon-high).
// A Vertex target (vertex:… or pi:google-vertex/…) takes @LOCATION to override the wrapper's
// location for that target, e.g. vertex:gemini-4-neon@global.
// With no TARGET: pi and vertex for gemini-4-neon, plus pi:openai-codex/MODEL when pi has a Codex
// login (pi auth login openai-codex), codex:MODEL when codex is on PATH, and agy:gemini-4-neon when
// agy is. MODEL is the Codex CLI's own `model` from ~/.codex/config.toml.
//
// Options
//   -n N              runs per target, interleaved so a slow minute hits every target (default 3)
//   --task short|tool short: one answer, no tools (default); tool: one file read, then the answer
//   --prompt TEXT     replace the task's prompt (keeps the task's tools)
//   --thinking LEVEL  off|minimal|low|medium|high|xhigh (default high, pi's and Codex's setting here)
//   --context         let pi load AGENTS.md, skills, extensions and MCP as a normal session does
//   --timeout SEC     per run (default 300)
//   --out FILE        also write every run as JSON
//
// Columns (seconds unless named; median, with min–max when n > 1)
//   start   spawn to the harness's first event (pi: agent_start; codex: thread.started; agy: init)
//   wait    request to response headers (pi: assistant message_start; vertex: fetch resolved)
//   ttft    request to the first streamed delta of any kind (thinking, text or tool call)
//   text    request to the first answer-text delta
//   model   request to the end of the response, summed over the run's calls
//   out     output tokens, reasoning included; tok/s is out / model
//   tools   tool execution time reported by the harness
//   other   wall minus start, model and tools: the harness's own time between and after calls
//   wall    spawn to exit
//   retry   requests the harness retried (pi: auto_retry_start; agy: 429s in its log)
import { createSign } from "node:crypto";
import { existsSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { homedir, tmpdir } from "node:os";

type Call = { req: number; headers?: number; first?: number; text?: number; end?: number; out: number; input: number };
type Run = {
  target: string; run: number; ok: boolean; error?: string; retries: number;
  start?: number; wall: number; tools: number; calls: Call[]; via?: string;
};

const TASKS = {
  short: { prompt: "In three sentences, explain what a Nix flake lock file is for.", tools: false },
  tool: { prompt: "Use the read tool to read flake.nix, then reply with only the number of flake inputs it declares.", tools: true },
} as const;
const LEVELS = ["off", "minimal", "low", "medium", "high", "xhigh"];

function fail(message: string): never {
  console.error(`pi-bench: ${message}`);
  process.exit(2);
}

// ---- arguments -------------------------------------------------------------------------------
const argv = process.argv.slice(2);
const opts = { n: 3, task: "short" as keyof typeof TASKS, prompt: "", thinking: "high", context: false, timeout: 300, out: "" };
const targets: string[] = [];
for (let i = 0; i < argv.length; i++) {
  const a = argv[i], next = () => argv[++i] ?? fail(`${a} needs a value`);
  if (a === "-n") opts.n = Number(next());
  else if (a === "--task") opts.task = next() as keyof typeof TASKS;
  else if (a === "--prompt") opts.prompt = next();
  else if (a === "--thinking") opts.thinking = next();
  else if (a === "--context") opts.context = true;
  else if (a === "--timeout") opts.timeout = Number(next());
  else if (a === "--out") opts.out = next();
  else if (a === "-h" || a === "--help") {
    const lines = readFileSync(import.meta.path, "utf8").split("\n").slice(1);
    console.log(lines.slice(0, lines.findIndex((l) => !l.startsWith("//"))).map((l) => l.slice(3)).join("\n"));
    process.exit(0);
  } else if (a.startsWith("-")) fail(`unknown option ${a}`);
  else targets.push(a);
}
if (!(opts.task in TASKS)) fail(`--task must be one of ${Object.keys(TASKS).join(", ")}`);
if (!LEVELS.includes(opts.thinking)) fail(`--thinking must be one of ${LEVELS.join(", ")}`);
if (!(opts.n >= 1) || !(opts.timeout > 0)) fail("-n and --timeout must be positive");
const task = { ...TASKS[opts.task], prompt: opts.prompt || TASKS[opts.task].prompt };
if (task.tools && !existsSync("flake.nix") && !opts.prompt) fail("--task tool reads ./flake.nix: run it from the repo root");

const ok = (cmd: string[]) => Bun.spawnSync(cmd, { stdout: "ignore", stderr: "ignore" }).exitCode === 0;
const codexModel = (): string => {
  const file = `${process.env.CODEX_HOME ?? `${homedir()}/.codex`}/config.toml`;
  const model = existsSync(file) ? (Bun.TOML.parse(readFileSync(file, "utf8")) as { model?: string }).model : undefined;
  return model ?? fail("no model in ~/.codex/config.toml; name the Codex target explicitly");
};
if (!targets.length) {
  targets.push("pi:google-vertex/gemini-4-neon", "vertex:gemini-4-neon");
  if (ok(["pi", "auth", "check", "--provider", "openai-codex"])) targets.push(`pi:openai-codex/${codexModel()}`);
  else console.error("pi-bench: pi has no Codex login (pi auth login openai-codex); skipping pi:openai-codex");
  if (Bun.which("codex")) targets.push(`codex:${codexModel()}`);
  if (Bun.which("agy")) targets.push("agy:gemini-4-neon");
}
for (const t of targets) {
  if (!/^(pi:[\w.-]+\/[\w.:-]+|vertex:[\w.-]+|codex:[\w.-]+|agy:[\w.-]+)(@[\w-]+)?$/.test(t)) fail(`bad target ${t}`);
  if (t.includes("@") && !/^(vertex:|pi:google-vertex\/)/.test(t)) fail(`${t}: @LOCATION is for Vertex targets only`);
}
const at = (t: string) => t.split("@") as [string, string | undefined];
if (task.tools && targets.some((t) => t.startsWith("vertex:"))) {
  console.error("pi-bench: vertex targets run no tools; they answer the --task tool prompt without reading the file");
}

// ---- process plumbing ------------------------------------------------------------------------
const now = () => performance.now() / 1000;

/** Spawn a command, hand each stdout line to onLine with seconds since spawn, enforce the timeout. */
async function stream(cmd: string[], env: Record<string, string | undefined>, onLine: (line: string, t: number) => void) {
  const t0 = now();
  const proc = Bun.spawn(cmd, { stdout: "pipe", stderr: "pipe", stdin: "ignore", env });
  let timedOut = false;
  const timer = setTimeout(() => { timedOut = true; proc.kill(); }, opts.timeout * 1000);
  const stderr = new Response(proc.stderr).text();
  const decoder = new TextDecoder();
  let buffer = "";
  for await (const chunk of proc.stdout) {
    const t = now() - t0;
    buffer += decoder.decode(chunk, { stream: true });
    let nl: number;
    while ((nl = buffer.indexOf("\n")) >= 0) {
      const line = buffer.slice(0, nl).replace(/\r$/, "");
      buffer = buffer.slice(nl + 1);
      if (line.trim()) onLine(line, t);
    }
  }
  const code = await proc.exited;
  clearTimeout(timer);
  return { wall: now() - t0, code, timedOut, stderr: (await stderr).trim() };
}

// ---- pi --------------------------------------------------------------------------------------
async function runPi(target: string, run: number): Promise<Run> {
  const [base, location] = at(target);
  const [provider, model] = base.slice(3).split(/\/(.*)/s);
  const cmd = ["pi", "--mode", "json", "--no-session", "--provider", provider, "--model", model, "--thinking", opts.thinking];
  if (!opts.context) cmd.push("-nc", "-ns", "-ne", "--no-mcp", "-np");
  cmd.push(...(task.tools ? ["--tools", "read"] : ["--no-tools"]), task.prompt);
  const via = provider === "google-vertex" ? "vertex" : provider === "openai-codex" ? "chatgpt" : provider;
  const r: Run = { target, run, ok: false, retries: 0, wall: 0, tools: 0, calls: [], via };
  let call: Call | undefined, error: string | undefined;
  const env = location ? { ...process.env, GOOGLE_CLOUD_LOCATION: location } : process.env;
  const res = await stream(cmd, env, (line, t) => {
    let e: any;
    try { e = JSON.parse(line); } catch { return; }
    switch (e.type) {
      case "agent_start": r.start ??= t; break;
      case "turn_start": call = { req: t, out: 0, input: 0 }; r.calls.push(call); break;
      case "message_start": if (call && e.message?.role === "assistant") call.headers ??= t; break;
      case "message_update": {
        const kind = e.assistantMessageEvent?.type ?? "";
        if (call && (kind.endsWith("_delta") || kind === "toolcall_start")) call.first ??= t;
        if (call && kind === "text_delta") call.text ??= t;
        break;
      }
      case "message_end":
        if (call && e.message?.role === "assistant") {
          call.end = t;
          call.out = e.message.usage?.output ?? 0;
          call.input = (e.message.usage?.input ?? 0) + (e.message.usage?.cacheRead ?? 0);
          if (e.message.stopReason === "error" || e.message.stopReason === "aborted") error = e.message.errorMessage ?? e.message.stopReason;
        }
        break;
      case "tool_execution_end": r.tools += (e.durationMs ?? 0) / 1000; break;
      case "auto_retry_start": r.retries++; break;
    }
  });
  r.wall = res.wall;
  r.ok = !res.timedOut && res.code === 0 && !error && r.calls.length > 0 && r.calls.every((c) => c.end !== undefined);
  if (!r.ok) r.error = res.timedOut ? `timeout after ${opts.timeout}s` : error ?? (res.stderr.split("\n").at(-1) || `exit ${res.code}`);
  return r;
}

// ---- codex exec ------------------------------------------------------------------------------
async function runCodex(target: string, run: number): Promise<Run> {
  const model = target.slice(6);
  const cmd = ["codex", "exec", "--json", "--ephemeral", "--skip-git-repo-check", "-s", "read-only",
    "-m", model, "-c", `model_reasoning_effort="${opts.thinking === "off" ? "minimal" : opts.thinking}"`, task.prompt];
  const r: Run = { target, run, ok: false, retries: 0, wall: 0, tools: 0, calls: [], via: "chatgpt" };
  let call: Call | undefined, error: string | undefined;
  const toolStart = new Map<string, number>();
  const res = await stream(cmd, process.env, (line, t) => {
    let e: any;
    try { e = JSON.parse(line); } catch { return; }
    const item = e.item ?? {};
    switch (e.type) {
      case "thread.started": r.start ??= t; break;
      case "turn.started": call = { req: t, out: 0, input: 0 }; r.calls.push(call); break;
      case "item.started":
      case "item.updated":
      case "item.completed":
        if (!call) break;
        if (item.type === "reasoning" || item.type === "agent_message" || item.type === "command_execution") call.first ??= t;
        if (item.type === "agent_message") call.text ??= t;
        if (item.type === "command_execution" && e.type === "item.started") toolStart.set(item.id, t);
        if (item.type === "command_execution" && e.type === "item.completed" && toolStart.has(item.id)) r.tools += t - toolStart.get(item.id)!;
        break;
      case "turn.completed":
        if (call) {
          call.end = t;
          call.out = e.usage?.output_tokens ?? 0;
          call.input = e.usage?.input_tokens ?? 0;
        }
        break;
      case "turn.failed": error = e.error?.message ?? "turn failed"; break;
      case "error": error = e.message ?? "error"; break;
    }
  });
  r.wall = res.wall;
  // codex runs its tool loop inside one turn: the tools' time is inside `model`, so take it back out.
  if (call?.end !== undefined) call.end -= r.tools;
  r.ok = !res.timedOut && res.code === 0 && !error && call?.end !== undefined;
  if (!r.ok) r.error = res.timedOut ? `timeout after ${opts.timeout}s` : error ?? (res.stderr.split("\n").at(-1) || `exit ${res.code}`);
  return r;
}

// ---- agy (Antigravity CLI) -------------------------------------------------------------------
// agy's stream-json has no request or header event: a run is one call from init to the last
// agent_response step. Its 429 retries show only as bare error_message steps, so each run writes
// its own log, which names the auth method (gcp = Vertex) and each failed attempt.
async function runAgy(target: string, run: number): Promise<Run> {
  const base = target.slice(4);
  const effort = { off: "low", minimal: "low" }[opts.thinking] ?? opts.thinking;
  const model = /-(low|medium|high|xhigh)$/.test(base) ? base : `${base}-${effort}`;
  const dir = mkdtempSync(`${tmpdir()}/pi-bench-agy-`), log = `${dir}/agy.log`;
  const cmd = ["agy", "-p", task.prompt, "--output-format", "stream-json", "--model", model,
    "--disable-slash-commands", "--log-file", log, "--print-timeout", `${opts.timeout}s`];
  const r: Run = { target, run, ok: false, retries: 0, wall: 0, tools: 0, calls: [] };
  let call: Call | undefined, error: string | undefined, status: string | undefined;
  const res = await stream(cmd, process.env, (line, t) => {
    let e: any;
    try { e = JSON.parse(line); } catch { return; }
    const step = e.step_update ?? {};
    if (e.event === "init") { r.start ??= t; call = { req: t, out: 0, input: 0 }; r.calls.push(call); }
    else if (e.event === "step_update" && call) {
      if (step.step_type === "agent_response") {
        call.first ??= t;
        if (step.text_delta) call.text ??= t;
        if (step.state === "DONE") {
          call.end = t;
          call.out += step.usage?.output_tokens ?? 0;
          call.input = (step.usage?.input_tokens ?? 0) + (step.usage?.cache_read_tokens ?? 0);
        }
      } else if (step.step_type !== "user_input" && step.step_type !== "error_message") call.first ??= t;
    } else if (e.event === "result") { status = e.result?.status; if (status !== "SUCCESS") error = e.result?.error ?? status; }
  });
  const text = existsSync(log) ? readFileSync(log, "utf8") : "";
  rmSync(dir, { recursive: true, force: true });
  const auth = [...text.matchAll(/authMethod=(\w+)/g)].at(-1)?.[1];
  r.retries = (text.match(/attempt \d+ failed \(RESOURCE_EXHAUSTED/g) ?? []).length;
  r.via = auth === "gcp" ? "vertex" : auth ?? "?";
  r.wall = res.wall;
  r.ok = !res.timedOut && res.code === 0 && !error && status === "SUCCESS" && call?.end !== undefined;
  if (!r.ok) r.error = res.timedOut ? `timeout after ${opts.timeout}s` : error ?? (res.stderr.split("\n").at(-1) || `exit ${res.code}`);
  return r;
}

// ---- Vertex, no harness ----------------------------------------------------------------------
// The pi wrapper sets its Google defaults with makeWrapper --set-default; read them from it so
// this measures the same project, location and key on any host. The environment still wins.
function vertexSetup() {
  const wrapper = Bun.which("pi") ? realpathSync(Bun.which("pi")!) : "";
  const text = wrapper ? readFileSync(wrapper, "utf8") : "";
  const fromWrapper = (name: string) => text.match(new RegExp(`^export ${name}=\\$\\{${name}-'([^']*)'\\}`, "m"))?.[1];
  const get = (name: string) => process.env[name] || fromWrapper(name) || fail(`${name} is unset and not in the pi wrapper`);
  return { project: get("GOOGLE_CLOUD_PROJECT"), location: get("GOOGLE_CLOUD_LOCATION"), keyFile: get("GOOGLE_APPLICATION_CREDENTIALS") };
}
// @google/genai's choice of host (pi 1.8.0): global, a multi-region (us, eu), or a region.
const vertexHost = (location: string) => location === "global" ? "aiplatform.googleapis.com"
  : ["us", "eu"].includes(location) ? `aiplatform.${location}.rep.googleapis.com`
  : `${location}-aiplatform.googleapis.com`;

let vertex: ReturnType<typeof vertexSetup> & { token: string; expires: number } | undefined;
async function vertexToken(): Promise<string> {
  if (vertex && vertex.expires - Date.now() > 300_000) return vertex.token;
  const setup = vertex ?? vertexSetup();
  const key = JSON.parse(readFileSync(setup.keyFile, "utf8")) as { client_email: string; private_key: string; token_uri?: string };
  const aud = key.token_uri ?? "https://oauth2.googleapis.com/token";
  const b64 = (s: string | Buffer) => Buffer.from(s).toString("base64url");
  const iat = Math.floor(Date.now() / 1000);
  const unsigned = `${b64(JSON.stringify({ alg: "RS256", typ: "JWT" }))}.${b64(JSON.stringify({
    iss: key.client_email, scope: "https://www.googleapis.com/auth/cloud-platform", aud, iat, exp: iat + 3600,
  }))}`;
  const assertion = `${unsigned}.${b64(createSign("RSA-SHA256").update(unsigned).sign(key.private_key))}`;
  const res = await fetch(aud, {
    method: "POST",
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  if (!res.ok) fail(`token exchange for ${key.client_email}: HTTP ${res.status}`);
  const body = await res.json() as { access_token: string; expires_in: number };
  vertex = { ...setup, token: body.access_token, expires: Date.now() + body.expires_in * 1000 };
  return vertex.token;
}

async function runVertex(target: string, run: number): Promise<Run> {
  const [base, override] = at(target);
  const model = base.slice(7);
  const token = await vertexToken(); // outside the timing: pi caches its token across calls too
  const { project } = vertex!, location = override ?? vertex!.location;
  const url = `https://${vertexHost(location)}/v1/projects/${project}/locations/${location}/publishers/google/models/${model}:streamGenerateContent?alt=sse`;
  const generationConfig = opts.thinking === "off"
    ? { thinkingConfig: { thinkingBudget: 0 } }
    : { thinkingConfig: { includeThoughts: true, thinkingLevel: opts.thinking.toUpperCase() } };
  const r: Run = { target, run, ok: false, retries: 0, wall: 0, tools: 0, calls: [], start: 0, via: "vertex" };
  const t0 = now(), call: Call = { req: 0, out: 0, input: 0 };
  r.calls.push(call);
  const abort = AbortSignal.timeout(opts.timeout * 1000);
  try {
    const res = await fetch(url, {
      method: "POST", signal: abort,
      headers: { authorization: `Bearer ${token}`, "content-type": "application/json" },
      body: JSON.stringify({ contents: [{ role: "user", parts: [{ text: task.prompt }] }], generationConfig }),
    });
    call.headers = now() - t0;
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${(await res.text()).slice(0, 200).replace(/\s+/g, " ")}`);
    const decoder = new TextDecoder();
    let buffer = "";
    for await (const chunk of res.body!) {
      const t = now() - t0;
      buffer += decoder.decode(chunk, { stream: true });
      let nl: number;
      while ((nl = buffer.indexOf("\n")) >= 0) {
        const line = buffer.slice(0, nl).trim();
        buffer = buffer.slice(nl + 1);
        if (!line.startsWith("data:")) continue;
        const data = JSON.parse(line.slice(5));
        for (const part of data.candidates?.[0]?.content?.parts ?? []) {
          if (!part.text) continue;
          call.first ??= t;
          if (!part.thought) call.text ??= t;
        }
        const u = data.usageMetadata;
        if (u) { call.out = (u.candidatesTokenCount ?? 0) + (u.thoughtsTokenCount ?? 0); call.input = u.promptTokenCount ?? 0; }
      }
    }
    call.end = now() - t0;
    r.ok = true;
  } catch (e) {
    r.error = abort.aborted ? `timeout after ${opts.timeout}s` : (e as Error).message;
  }
  r.wall = now() - t0;
  return r;
}

// ---- report ----------------------------------------------------------------------------------
const sum = (xs: number[]) => xs.reduce((a, b) => a + b, 0);
const callTime = (c: Call) => (c.end ?? c.req) - c.req;
function metrics(r: Run) {
  const c0 = r.calls[0];
  const model = sum(r.calls.map(callTime)), out = sum(r.calls.map((c) => c.out));
  const rel = (x?: number) => (x === undefined || !c0 ? undefined : x - c0.req);
  return {
    start: r.start, wait: rel(c0?.headers), ttft: rel(c0?.first),
    text: (() => { const c = r.calls.find((c) => c.text !== undefined); return c ? c.text! - c.req : undefined; })(),
    model, out, tps: model > 0 ? out / model : undefined, input: c0?.input, calls: r.calls.length,
    tools: r.tools, other: Math.max(0, r.wall - (r.start ?? 0) - model - r.tools), wall: r.wall, retry: r.retries,
  };
}

const f1 = (x?: number) => (x === undefined ? "–" : x < 10 ? x.toFixed(2) : x.toFixed(1));
function line(r: Run): string {
  const via = r.via ? ` via ${r.via}` : "";
  if (!r.ok) return `${r.target} #${r.run}${via}: FAILED ${r.error}${r.retries ? ` (retries ${r.retries})` : ""}`;
  const m = metrics(r);
  return `${r.target} #${r.run}${via}: wait ${f1(m.wait)}  ttft ${f1(m.ttft)}  text ${f1(m.text)}  model ${f1(m.model)} (${m.calls} call${m.calls > 1 ? "s" : ""})  ` +
    `out ${m.out} (${f1(m.tps)} tok/s)  start ${f1(m.start)}  tools ${f1(m.tools)}  other ${f1(m.other)}  wall ${f1(m.wall)}` +
    (r.retries ? `  retries ${r.retries}` : "");
}

// Two tables: medians of every column, then the spread (min–max) of the ones that vary most.
function summary(results: Run[]) {
  const cols = ["in", "start", "wait", "ttft", "text", "model", "out", "tok/s", "tools", "other", "wall", "retry"] as const;
  const spread = ["wait", "ttft", "model", "wall"] as const;
  const key = { "tok/s": "tps", in: "input" } as Record<string, string>;
  const int = (c: string) => c === "in" || c === "out" || c === "retry";
  const fmt = (c: string, x: number) => (int(c) ? String(Math.round(x)) : f1(x));
  const median = (s: number[]) => (s.length % 2 ? s[s.length >> 1] : (s[(s.length >> 1) - 1] + s[s.length >> 1]) / 2);
  const medians = [["target", "ok", "via", ...cols]], ranges = [["target", ...spread.map((c) => `${c} min–max`)]];
  for (const t of targets) {
    const runs = results.filter((r) => r.target === t), good = runs.filter((r) => r.ok).map(metrics);
    const pick = (c: string) => good.map((m) => (m as any)[key[c] ?? c]).filter((x): x is number => typeof x === "number").sort((a, b) => a - b);
    const via = [...new Set(runs.map((r) => r.via).filter(Boolean))].join(",") || "–";
    medians.push([t, `${good.length}/${runs.length}`, via, ...cols.map((c) => { const s = pick(c); return s.length ? fmt(c, median(s)) : "–"; })]);
    ranges.push([t, ...spread.map((c) => { const s = pick(c); return s.length ? `${fmt(c, s[0])}–${fmt(c, s.at(-1)!)}` : "–"; })]);
  }
  const table = (rows: string[][]) => {
    const width = rows[0].map((_, i) => Math.max(...rows.map((r) => r[i].length)));
    return rows.map((r) => r.map((c, i) => c.padEnd(width[i])).join("  ").trimEnd()).join("\n");
  };
  console.log(`medians of ${opts.n} run(s), seconds\n${table(medians)}`);
  if (opts.n > 1) console.log(`\nspread\n${table(ranges)}`);
}

// ---- main ------------------------------------------------------------------------------------
console.error(`pi-bench: task ${opts.task}, thinking ${opts.thinking}, ${opts.n} run(s) of ${targets.join(", ")}${opts.context ? ", pi with context" : ""}`);
const results: Run[] = [];
for (let run = 1; run <= opts.n; run++) {
  for (const t of targets) {
    const r = t.startsWith("pi:") ? await runPi(t, run) : t.startsWith("vertex:") ? await runVertex(t, run)
      : t.startsWith("agy:") ? await runAgy(t, run) : await runCodex(t, run);
    results.push(r);
    console.error(line(r));
  }
}
console.log();
summary(results);
if (opts.out) {
  writeFileSync(opts.out, JSON.stringify({ at: new Date().toISOString(), opts, task, targets, results }, null, 1) + "\n");
  console.error(`pi-bench: runs written to ${opts.out}`);
}
process.exit(results.some((r) => !r.ok) ? 1 : 0);
