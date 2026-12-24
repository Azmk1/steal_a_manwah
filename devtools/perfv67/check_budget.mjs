// check_budget.mjs: 0.67.0 phone perf budget gate.
// Fails (exit 1) when parts, draw-call proxies, per-frame loops or per-player bytes go over the
// stated caps in perfv67/budget.json. By default it measures the real Place1.rbxl with
// perfv67/measure_v67.luau; --metrics <file> checks a saved JSON instead (used by the
// over-budget fixture test).
// Run from devtools/: node perfv67/check_budget.mjs [--metrics <metrics.json>] [--budget <budget.json>]

import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");

function argValue(flag) {
	const i = process.argv.indexOf(flag);
	return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : null;
}

export function evaluate(metrics, budget) {
	const values = (metrics && metrics.budgetMetrics) || {};
	const rows = [];
	for (const [name, spec] of Object.entries(budget.caps || {})) {
		const value = typeof values[name] === "number" ? values[name] : null;
		const pass = value !== null && value <= spec.cap;
		rows.push({
			name,
			label: spec.label,
			value,
			cap: spec.cap,
			unit: spec.unit || "",
			pass,
		});
	}
	return { rows, pass: rows.length > 0 && rows.every((r) => r.pass) };
}

function main() {
	const budgetPath = argValue("--budget") || join(HERE, "budget.json");
	const budget = JSON.parse(readFileSync(budgetPath, "utf8"));
	const metricsPath = argValue("--metrics");
	let metrics;
	if (metricsPath) {
		metrics = JSON.parse(readFileSync(metricsPath, "utf8"));
	} else {
		const res = spawnSync("lune", ["run", "perfv67/measure_v67.luau", "--json"], {
			cwd: DEVTOOLS,
			encoding: "utf8",
			maxBuffer: 64 * 1024 * 1024,
		});
		if (res.error || res.status !== 0) {
			console.log(`PERF BUDGET: FAIL (measurement failed: ${res.error ? res.error.message : res.stderr})`);
			process.exit(1);
		}
		// The JSON is the last non-empty line (lune can print a blank first line).
		const lines = res.stdout.split(/\r?\n/).filter((line) => line.trim().startsWith("{"));
		if (lines.length === 0) {
			console.log("PERF BUDGET: FAIL (measurement printed no JSON)");
			process.exit(1);
		}
		metrics = JSON.parse(lines[lines.length - 1]);
	}
	const result = evaluate(metrics, budget);
	for (const row of result.rows) {
		const shown = row.value === null ? "missing" : `${row.value} ${row.unit}`.trim();
		const verdict = row.pass ? "PASS" : "FAIL";
		console.log(`${verdict} ${row.name}: ${shown} (cap ${row.cap} ${row.unit})  ${row.label}`);
	}
	const over = result.rows.filter((r) => !r.pass).map((r) => r.name);
	const within = result.rows.length - over.length;
	if (result.pass) {
		console.log(`PERF BUDGET: PASS (${within}/${result.rows.length} within cap)`);
		process.exit(0);
	}
	console.log(`PERF BUDGET: FAIL (${within}/${result.rows.length} within cap; over cap: ${over.join(", ")})`);
	process.exit(1);
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	main();
}
