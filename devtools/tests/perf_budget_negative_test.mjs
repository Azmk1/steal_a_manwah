// perf_budget_negative_test.mjs: proves the 0.67.0 perf budget gate can fail.
// 1. clean fixture (inside every cap) -> exit 0, PASS.
// 2. over-budget fixture (all 8 metrics over) -> exit 1, every category named.
// 3. parts-only over-budget fixture -> exit 1, only partsTotal reported.
// 4. the real Place1.rbxl measurement -> exit 0, PASS.
// Run from devtools/: node tests/perf_budget_negative_test.mjs

import { spawnSync } from "node:child_process";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const CHECK = join(DEVTOOLS, "perfv67", "check_budget.mjs");

let passed = 0;
let failed = 0;

function assert(cond, message) {
	if (!cond) throw new Error(message);
}

function test(name, fn) {
	try {
		fn();
		passed += 1;
		console.log(`PASS ${name}`);
	} catch (err) {
		failed += 1;
		console.log(`FAIL ${name}: ${err && err.message ? err.message : String(err)}`);
	}
}

function runCheck(extraArgs) {
	const res = spawnSync(process.execPath || "node", [CHECK, ...extraArgs], {
		cwd: DEVTOOLS,
		encoding: "utf8",
		maxBuffer: 64 * 1024 * 1024,
	});
	return { status: res.status, out: `${res.stdout || ""}\n${res.stderr || ""}` };
}

test("clean fixture passes the budget gate", () => {
	const r = runCheck(["--metrics", join("perfv67", "fixtures", "clean.json")]);
	assert(r.status === 0, `expected exit 0, got ${r.status}`);
	assert(/PERF BUDGET: PASS \(8\/8 within cap\)/.test(r.out), "missing PASS summary");
});

test("over-budget fixture fails on parts, draw calls, per-frame loops and per-player bytes", () => {
	const r = runCheck(["--metrics", join("perfv67", "fixtures", "over_budget.json")]);
	assert(r.status === 1, `expected exit 1, got ${r.status}`);
	const overLine = r.out.split("\n").find((line) => line.startsWith("PERF BUDGET: FAIL")) || "";
	assert(overLine.length > 0, "missing FAIL summary");
	for (const name of [
		"partsTotal",
		"drawCallProxies",
		"perFrameScripts",
		"perPlayerBytesPerSecond",
		"perPlayerBytesAt8Players",
		"viewportFramesLive",
		"particleEmittersPeak",
		"trainingAttrWritesPerSecond",
	]) {
		assert(r.out.includes(`FAIL ${name}:`), `category ${name} not reported over cap`);
		assert(overLine.includes(name), `summary does not list ${name}`);
	}
	assert(r.out.includes("0/8 within cap"), "expected 0 of 8 within cap");
});

test("a single over-budget metric fails the gate alone", () => {
	const r = runCheck(["--metrics", join("perfv67", "fixtures", "over_parts_only.json")]);
	assert(r.status === 1, `expected exit 1, got ${r.status}`);
	const fails = r.out.split("\n").filter((line) => line.startsWith("FAIL "));
	assert(fails.length === 1 && fails[0].startsWith("FAIL partsTotal:"), `expected only partsTotal to fail, got: ${fails.join(" | ")}`);
});

test("the live Place1.rbxl measurement is within every stated cap", () => {
	const r = runCheck([]);
	assert(r.status === 0, `expected exit 0, got ${r.status}: ${r.out.split("\n").filter((l) => l.startsWith("FAIL")).join(" | ")}`);
	assert(/PERF BUDGET: PASS \(8\/8 within cap\)/.test(r.out), "missing PASS summary for live measurement");
});

console.log(`PERF BUDGET TESTS: ${passed} passed, ${failed} failed, ${passed + failed} total`);
process.exit(failed === 0 && passed > 0 ? 0 : 1);
