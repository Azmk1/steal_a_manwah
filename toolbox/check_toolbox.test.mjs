// Tests for check_toolbox.mjs. Runs a local HTTP server, so no internet is needed.
//   node --test toolbox/check_toolbox.test.mjs
import test from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { createServer } from "node:http";
import { mkdtemp, mkdir, writeFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const CHECKER = path.join(path.dirname(fileURLToPath(import.meta.url)), "check_toolbox.mjs");
const JOBS = ["modeling", "animation", "vfx", "ui", "film", "qa"];

function makeEntry(url, overrides = {}) {
  const fields = {
    URL: url,
    Licence: "MIT",
    "What it does": "A small test tool.",
    Verdict: "keep",
    Tested: "2026-12-23 - ran --help - exit 0",
    Use: "`tool --help`",
    "Reach for it when": "Testing the checker.",
    ...overrides,
  };
  return (
    Object.entries(fields)
      .filter(([, value]) => value !== null && value !== undefined)
      .map(([key, value]) => `- ${key}: ${value}`)
      .join("\n") + "\n"
  );
}

function runChecker(args) {
  return new Promise((resolve) => {
    const child = spawn(process.execPath, [CHECKER, ...args], { stdio: ["ignore", "pipe", "pipe"] });
    let out = "";
    child.stdout.on("data", (d) => (out += d));
    child.stderr.on("data", (d) => (out += d));
    child.on("close", (code) => resolve({ code, out }));
  });
}

async function withShelf(override, fn) {
  const server = createServer((req, res) => {
    if (req.url === "/ok") {
      res.writeHead(200, { "content-type": "text/plain" });
      res.end("ok");
    } else {
      res.writeHead(404, { "content-type": "text/plain" });
      res.end("not found");
    }
  });
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const { port } = server.address();
  const base = `http://127.0.0.1:${port}`;
  const root = await mkdtemp(path.join(tmpdir(), "toolbox-test-"));
  try {
    for (const job of JOBS) {
      await mkdir(path.join(root, job), { recursive: true });
      await writeFile(
        path.join(root, job, "good.md"),
        `# Good tool\n\n${makeEntry(`${base}/ok`)}\n`,
      );
    }
    if (override) await override(root, base);
    return await fn(root, base);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    await rm(root, { recursive: true, force: true });
  }
}

test("passes a shelf where every entry is complete and live", async () => {
  await withShelf(null, async (root) => {
    const { code, out } = await runChecker(["--root", root]);
    assert.equal(code, 0, out);
    assert.match(out, /TOOLBOX CHECK: PASS \(6 entries, 0 problems\)/);
  });
});

test("fails on a missing field", async () => {
  await withShelf(
    (root, base) => writeFile(path.join(root, "qa", "bad.md"), makeEntry(`${base}/ok`, { Use: null })),
    async (root) => {
      const { code, out } = await runChecker(["--root", root]);
      assert.equal(code, 1);
      assert.match(out, /qa\/bad\.md: missing field "Use"/);
    },
  );
});

test("fails on a missing licence", async () => {
  await withShelf(
    (root, base) => writeFile(path.join(root, "vfx", "bad.md"), makeEntry(`${base}/ok`, { Licence: "" })),
    async (root) => {
      const { code, out } = await runChecker(["--root", root]);
      assert.equal(code, 1);
      assert.match(out, /vfx\/bad\.md: missing licence/);
    },
  );
});

test("fails on a dead URL", async () => {
  await withShelf(
    (root, base) => writeFile(path.join(root, "film", "bad.md"), makeEntry(`${base}/gone`)),
    async (root) => {
      const { code, out } = await runChecker(["--root", root]);
      assert.equal(code, 1);
      assert.match(out, /film\/bad\.md: dead URL \(HTTP 404\)/);
    },
  );
});

test("fails on an entry with no test result", async () => {
  await withShelf(
    (root, base) => writeFile(path.join(root, "modeling", "bad.md"), makeEntry(`${base}/ok`, { Tested: "-" })),
    async (root) => {
      const { code, out } = await runChecker(["--root", root]);
      assert.equal(code, 1);
      assert.match(out, /modeling\/bad\.md: no test result/);
    },
  );
});

test("fails on a bad verdict", async () => {
  await withShelf(
    (root, base) => writeFile(path.join(root, "ui", "bad.md"), makeEntry(`${base}/ok`, { Verdict: "maybe" })),
    async (root) => {
      const { code, out } = await runChecker(["--root", root]);
      assert.equal(code, 1);
      assert.match(out, /ui\/bad\.md: bad verdict "maybe"/);
    },
  );
});

test("fails when a job folder has no entries", async () => {
  await withShelf(
    async (root) => {
      await rm(path.join(root, "animation", "good.md"));
      await writeFile(path.join(root, "animation", "README.md"), "# not an entry\n");
    },
    async (root) => {
      const { code, out } = await runChecker(["--root", root]);
      assert.equal(code, 1);
      assert.match(out, /animation\/: no entries/);
    },
  );
});

test("--no-url-check skips the network and still finds field errors", async () => {
  await withShelf(
    (root, base) => writeFile(path.join(root, "qa", "bad.md"), makeEntry(`${base}/gone`, { Licence: "" })),
    async (root) => {
      const { code, out } = await runChecker(["--root", root, "--no-url-check"]);
      assert.equal(code, 1);
      assert.match(out, /qa\/bad\.md: missing licence/);
      assert.doesNotMatch(out, /dead URL/);
      assert.match(out, /URL check skipped/);
    },
  );
});
