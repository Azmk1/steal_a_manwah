// save_soak_negative_test.mjs: proves the save soak gate really fails when a save/load fault exists.
// Runs the real soak harness with --inject for each modelled fault and expects a failure,
// then runs the clean control and expects a pass. Run from devtools/:
//   node tests/save_soak_negative_test.mjs
import { spawnSync } from "node:child_process";

const SOAK = "soakv69/soak_v69.luau";
const FAULTS = [
	"lost-field",
	"type-change",
	"drop-units",
	"dupe-coins",
	"neg-speed",
	"pack-overcap",
	"treadmill-drop",
	"helper-drop",
	"rebirth-drop",
	"summon-lock",
	"daily-reset",
];

let passed = 0;
let failed = 0;
const failures = [];

function runSoak(args) {
	const res = spawnSync("lune", ["run", SOAK, ...args], {
		cwd: process.cwd(),
		encoding: "utf8",
		timeout: 60_000,
	});
	return {
		status: res.status,
		out: `${res.stdout || ""}\n${res.stderr || ""}`.replace(/\r/g, ""),
		error: res.error,
	};
}

function check(name, cond, detail) {
	if (cond) {
		passed += 1;
		console.log(`PASS  ${name}`);
	} else {
		failed += 1;
		failures.push(`${name}: ${detail}`);
		console.log(`FAIL  ${name}: ${detail}`);
	}
}

const control = runSoak(["--sessions", "4", "--seed", "690069", "--quiet"]);
check(
	"control: clean soak passes",
	control.status === 0 && /SAVE SOAK: PASS sessions=4\b/.test(control.out),
	`exit ${control.status}, ${control.error ? control.error.message : control.out.trim().split("\n").slice(-1)[0]}`,
);

for (const fault of FAULTS) {
	const run = runSoak(["--sessions", "4", "--seed", "690069", "--quiet", "--inject", fault]);
	check(
		`fault caught: ${fault}`,
		run.status !== 0 && run.out.includes("SOAK FAULT:") && run.out.includes("SAVE SOAK: FAIL"),
		`exit ${run.status}, expected SOAK FAULT and SAVE SOAK: FAIL (${run.error ? run.error.message : run.out.trim().split("\n").slice(-1)[0]})`,
	);
}

const total = passed + failed;
console.log(`SAVE SOAK TESTS: ${passed} passed, ${failed} failed, ${total} total`);
if (failed > 0) {
	for (const f of failures) console.log(`  FAILED: ${f}`);
	process.exit(1);
}
