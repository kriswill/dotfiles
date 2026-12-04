#!/usr/bin/env -S bun --no-env-file
import { realpathSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { relative, resolve } from "node:path";

function fail(message: string): never {
  console.error(`codex-cognee: ${message}`);
  process.exit(1);
}

const root = resolve(realpathSync(import.meta.path), "../..");
const insideProject = (path: string) => {
  const fromRoot = relative(root, path);
  return fromRoot !== ".." && !fromRoot.startsWith("../");
};

const args = process.argv.slice(2);
for (let index = 0; index < args.length; index++) {
  const arg = args[index];
  if (arg === "--") break;
  if (arg === "--remote" || arg.startsWith("--remote=") ||
      arg === "remote-control" || arg === "app-server") {
    fail("start an interactive or exec session with a local Codex process");
  }

  const separate = arg === "-C" || arg === "--cd";
  const inline = arg.startsWith("--cd=") || arg.startsWith("-C");
  if (!separate && !inline) continue;
  const target = separate ? args[index + 1] : arg.replace(/^(--cd=|-C=?)/, "");
  if (!target || target.startsWith("-")) fail("--cd requires a directory");

  const path = resolve(target.replace(/^~(?=\/|$)/, homedir()));
  if (!statSync(path, { throwIfNoEntry: false })?.isDirectory()) fail("--cd requires an existing directory");
  const resolved = realpathSync(path);
  if (!insideProject(resolved)) fail("--cd must stay inside the dotfiles project");
  if (separate) args[++index] = resolved;
  else args[index] = `--cd=${resolved}`;
}
if (!insideProject(process.cwd())) process.chdir(root);

const config = Bun.TOML.parse(await Bun.file(`${root}/.codex/config.toml`).text()) as {
  shell_environment_policy?: { set?: Record<string, unknown> };
};
const projectEnv = config.shell_environment_policy?.set;
if (projectEnv?.COGNEE_CAPTURE !== "off" || !projectEnv.COGNEE_ENV_FILE) {
  fail("the project config must specify capture off and a Cognee env file");
}

// Hooks inherit the process environment. Codex applies the same table to tool shells.
const env = Object.fromEntries(Object.entries(process.env).filter(([key]) => !key.startsWith("COGNEE_")));
for (const [key, value] of Object.entries(projectEnv)) {
  if (!key.startsWith("COGNEE_")) continue;
  if (typeof value !== "string") fail(`${key} must be a string in .codex/config.toml`);
  env[key] = value;
}

const codex = Bun.which("codex");
if (!codex) fail("codex is missing from PATH");
process.execve(codex, [codex, "--no-daemon", "-c", "plugins.cognee@cognee.enabled=true", ...args], env);
