#!/usr/bin/env node
// Checker for the Roblox tool shelf (toolbox/).
// Fails on: a missing field, a missing licence, a dead URL, a bad verdict,
// or an entry with no test result.
//
// Usage:
//   node toolbox/check_toolbox.mjs                 # check toolbox/ (URLs fetched)
//   node toolbox/check_toolbox.mjs --root <dir>    # check another shelf folder
//   node toolbox/check_toolbox.mjs --no-url-check  # skip the network check (offline)
import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

export const JOBS = ["modeling", "animation", "vfx", "ui", "film", "qa"];
export const REQUIRED_FIELDS = [
  "URL",
  "Licence",
  "What it does",
  "Verdict",
  "Tested",
  "Use",
  "Reach for it when",
];
export const VERDICTS = ["keep", "fix", "drop", "untested - needs PC"];

const FIELD_RE = /^-\s+(URL|Licence|What it does|Verdict|Tested|Use|Reach for it when):\s*(.*)$/;
const NO_RESULT_RE = /^(-|n\/a|none|todo|tbd|\?+|pending)$/i;
const URL_RE = /^https?:\/\/\S+$/;

export function parseEntry(text) {
  const fields = {};
  for (const line of text.split(/\r?\n/)) {
    const m = line.match(FIELD_RE);
    if (m) fields[m[1]] = m[2].trim();
  }
  return fields;
}

export async function checkUrl(url) {
  let lastError = "unknown";
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const res = await fetch(url, {
        method: "GET",
        redirect: "follow",
        signal: AbortSignal.timeout(15000),
        headers: { "user-agent": "toolbox-checker/1.0" },
      });
      try {
        await res.body?.cancel();
      } catch {
        // body already consumed or empty
      }
      if (res.status >= 200 && res.status < 400) return { ok: true, status: res.status };
      lastError = `HTTP ${res.status}`;
      // 404/410 are final; retry only 5xx and 429 once.
      if (res.status !== 429 && res.status < 500) return { ok: false, status: res.status, error: lastError };
    } catch (error) {
      lastError = error?.name === "TimeoutError" ? "timeout" : String(error?.message ?? error);
    }
    if (attempt === 0) await new Promise((r) => setTimeout(r, 500));
  }
  return { ok: false, status: 0, error: lastError };
}

export async function checkToolbox({ root, checkUrls = true, log = console.log } = {}) {
  const base = root ? path.resolve(root) : path.dirname(fileURLToPath(import.meta.url));
  const errors = [];
  const entries = [];

  for (const job of JOBS) {
    const dir = path.join(base, job);
    let files;
    try {
      files = (await readdir(dir))
        .filter((f) => f.toLowerCase().endsWith(".md") && f.toLowerCase() !== "readme.md")
        .sort();
    } catch {
      errors.push(`${job}/: missing job folder`);
      continue;
    }
    if (files.length === 0) {
      errors.push(`${job}/: no entries`);
      continue;
    }
    for (const file of files) {
      const rel = `${job}/${file}`;
      const fields = parseEntry(await readFile(path.join(dir, file), "utf8"));
      const before = errors.length;
      for (const field of REQUIRED_FIELDS) {
        const value = (fields[field] ?? "").trim();
        if (value === "") {
          errors.push(`${rel}: ${field === "Licence" ? "missing licence" : `missing field "${field}"`}`);
          continue;
        }
        if (field === "Verdict" && !VERDICTS.includes(value)) {
          errors.push(`${rel}: bad verdict "${value}" (use: ${VERDICTS.join(" / ")})`);
        }
        if (field === "Tested" && NO_RESULT_RE.test(value)) {
          errors.push(`${rel}: no test result`);
        }
        if (field === "URL" && !URL_RE.test(value)) {
          errors.push(`${rel}: URL is not an http(s) link: ${value}`);
        }
      }
      entries.push({ rel, fields, ok: errors.length === before });
    }
  }

  const toCheck = entries.filter((e) => URL_RE.test(e.fields.URL ?? ""));
  if (checkUrls && toCheck.length > 0) {
    const limit = 6;
    let next = 0;
    const workers = Array.from({ length: Math.min(limit, toCheck.length) }, async () => {
      while (next < toCheck.length) {
        const entry = toCheck[next++];
        const result = await checkUrl(entry.fields.URL);
        if (!result.ok) {
          errors.push(`${entry.rel}: dead URL (${result.error}) ${entry.fields.URL}`);
          entry.ok = false;
        }
      }
    });
    await Promise.all(workers);
  }

  const ok = errors.length === 0;
  for (const err of errors) log(`FAIL ${err}`);
  const urlNote = checkUrls ? "" : ", URL check skipped";
  log(
    `TOOLBOX CHECK: ${ok ? "PASS" : "FAIL"} (${entries.length} entries, ${errors.length} problems${urlNote})`,
  );
  return { ok, errors, entries };
}

function parseArgs(argv) {
  const args = { root: undefined, checkUrls: true };
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === "--root") args.root = argv[++i];
    else if (argv[i] === "--no-url-check") args.checkUrls = false;
    else if (argv[i] === "--help" || argv[i] === "-h") {
      console.log("Usage: node toolbox/check_toolbox.mjs [--root <dir>] [--no-url-check]");
      process.exit(0);
    } else {
      console.error(`Unknown argument: ${argv[i]}`);
      process.exit(2);
    }
  }
  return args;
}

const invokedDirectly =
  process.argv[1] && path.resolve(process.argv[1]) === path.resolve(fileURLToPath(import.meta.url));
if (invokedDirectly) {
  const { ok } = await checkToolbox(parseArgs(process.argv.slice(2)));
  process.exit(ok ? 0 : 1);
}
