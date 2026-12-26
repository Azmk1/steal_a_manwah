// verify.mjs: one-command headless gate for Steal a Manhwa Pack.
// Checks, in order:
//   1. fresh-export : re-extract Place1.rbxl to a temp folder, compare sha256 with devtools/extracted/
//   2. inspection   : inspect_place.py (read-only place report)
//   3. r15          : tools/unitpipe/check_r15.mjs (55 units + 6 guardians)
//   3c. accessories-v76 : devtools/r15acc76/check_accessories_v76.mjs + negative test
//   3b. rig-audit   : rigv75/check_rigs_v75.mjs + tests/rig_v75_negative_test.mjs (every character rig in the place is standard R15)
//   4. spec-match   : tools/unitpipe/check_spec_match.mjs (built models vs specs)
//   5. lune-tests   : all devtools/tests/*_tests.luau files (listed test files)
//   6. gate-self-test: negative test that deliberately breaks invariants and proves the gate fails
//   5c. perf-budget  : perfv67/check_budget.mjs (parts, draw-call proxies, per-frame loops, per-player bytes)
//                     plus tests/perf_budget_negative_test.mjs (over-budget fixture must fail the gate)
//   5d. save-soak    : soakv69/soak_v69.luau (40 sessions, fixed seed 690069) on the real save/load modules
//                     plus tests/save_soak_negative_test.mjs (each modelled save fault must fail the soak)
//   5e. pacing-gate  : tests/pacing_v70_test.mjs runs pacing_sim.mjs (live numbers, 4 seeds, 24 h cap) and
//                     guards the first 30 minutes, stalls over 15 min and the own-everything ceiling band
//   5f. price-sweep  : pricesweep71/check_prices.mjs reads the live numbers out of Place1.rbxl and greps the
//                     place scripts, docs, promo text, refsheet manifests and asset_ids for a drifted price
//                     plus tests/price_sweep_negative_test.mjs (a deliberately wrong price must fail it)
//   6. gate-self-test: negative test that deliberately breaks invariants and proves the gate fails
//   7. agent-rules  : tests/agent_rules_test.mjs (AGENTS.md, .agents/skills, eval briefs/rubric/history)
//   8. selene       : lint on extracted/ (errors fail, warnings reported)
//   9. luau-types   : rojo sourcemap + luau-lsp analyze on extracted/ against Roblox definitions
//                     (errors enforced via a baseline of known debt; warnings reported only)
//  10. stylua       : stylua --check extracted (lists unformatted files; NEW ones fail)
//  11. playbook-sources: every rule in docs/ROBLOX_PLAYBOOK.md has a valid Source link
// A check that cannot run is a FAIL ("skipped is not passed").
// Flags: --fix re-extracts Place1.rbxl into devtools/extracted/; --only a,b runs selected checks.
// Exits 0 on PASS, 1 on FAIL. Prints one summary block with each check, result, time and reproduce command.

import { spawnSync } from "node:child_process";
import {
	copyFileSync,
	existsSync,
	mkdirSync,
	mkdtempSync,
	readdirSync,
	readFileSync,
	rmSync,
	unlinkSync,
	writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import {
	buildRojoProject,
	checkPlaybookSources,
	compareExports,
	compareFormat,
	compareTypeErrors,
	finalStatus,
	formatStaleReport,
	listLuauFiles,
	parseLuauDiagnostics,
	parseNameBaseline,
	parseStyluaCheck,
	parseTypeBaseline,
	skippedNotPassed,
} from "./gate_lib.mjs";

const DEVTOOLS = dirname(fileURLToPath(import.meta.url));
const EXTRACTED = join(DEVTOOLS, "extracted");
const isWin = process.platform === "win32";
const ROKIT_BIN = join(process.env.USERPROFILE || process.env.HOME || "", ".rokit", "bin");
const TYPE_BASELINE = join(DEVTOOLS, "typecheck-baseline.jsonl");
const FORMAT_BASELINE = join(DEVTOOLS, "stylua-baseline.txt");
const DEFS_FILE = join(DEVTOOLS, "globalTypes.d.luau");

const env = { ...process.env };
if (existsSync(ROKIT_BIN)) {
	const sep = isWin ? ";" : ":";
	const pathKey = Object.keys(env).find((k) => k.toLowerCase() === "path") || "PATH";
	env[pathKey] = ROKIT_BIN + sep + (env[pathKey] || "");
}

const rawArgs = process.argv.slice(2);
const FIX = rawArgs.includes("--fix");
let ONLY = null;
for (let i = 0; i < rawArgs.length; i++) {
	if (rawArgs[i].startsWith("--only=")) {
		ONLY = rawArgs[i].slice("--only=".length).split(",").filter(Boolean);
	} else if (rawArgs[i] === "--only" && rawArgs[i + 1]) {
		ONLY = rawArgs[++i].split(",").filter(Boolean);
	}
}

function run(cmd, args) {
	const res = spawnSync(cmd, args, {
		cwd: DEVTOOLS,
		env,
		encoding: "utf8",
		shell: isWin,
		maxBuffer: 32 * 1024 * 1024,
	});
	return {
		ran: !res.error && res.status !== null,
		status: res.status === null ? 1 : res.status,
		stdout: res.stdout || "",
		stderr: res.stderr || "",
		error: res.error,
	};
}

function findPython() {
	const candidates = isWin
		? [join(DEVTOOLS, ".venv", "Scripts", "python.exe")]
		: [join(DEVTOOLS, ".venv", "bin", "python")];
	for (const c of candidates) {
		if (existsSync(c)) return c;
	}
	return isWin ? "python" : "python3";
}

function section(title) {
	console.log("\n" + "=".repeat(60));
	console.log(title);
	console.log("=".repeat(60));
}

// ----- 1. Fresh export: Place1.rbxl vs devtools/extracted (sha256) -----
function runFreshness() {
	const tmp = mkdtempSync(join(tmpdir(), "steam-gate-export-"));
	try {
		const extract = run("lune", ["run", "extract_scripts.luau", "../Place1.rbxl", tmp]);
		const freshFiles = extract.ran && extract.status === 0 ? listLuauFiles(tmp) : [];
		if (!extract.ran || extract.status !== 0 || freshFiles.length === 0) {
			const reason = extract.error
				? `lune not found or failed to start: ${extract.error.message}`
				: extract.status !== 0
					? `lune extract_scripts.luau exited ${extract.status}`
					: "extract wrote no scripts";
			if (extract.stderr) process.stderr.write(extract.stderr);
			console.log(skippedNotPassed("fresh-export", reason));
			return {
				id: "fresh",
				label: "Fresh export",
				ran: false,
				pass: false,
				detail: `could not extract Place1.rbxl (${reason})`,
				reproduce: "cd devtools && lune run extract_scripts.luau",
			};
		}

		let compare = compareExports(tmp, EXTRACTED);
		let fixedNote = "";
		if (!compare.ok && FIX) {
			mkdirSync(EXTRACTED, { recursive: true });
			for (const entry of compare.extra) {
				unlinkSync(join(EXTRACTED, entry.name));
			}
			for (const name of freshFiles) {
				copyFileSync(join(tmp, name), join(EXTRACTED, name));
			}
			fixedNote = ` [--fix re-extracted ${freshFiles.length} scripts: ${compare.changed.length} updated, ${compare.missing.length} added, ${compare.extra.length} removed]`;
			compare = compareExports(tmp, EXTRACTED);
		}

		if (!compare.ok) {
			const lines = formatStaleReport(compare);
			for (const line of lines) console.log(line);
			console.log(
				`Fresh export FAILED: ${compare.changed.length} stale (changed), ${compare.missing.length} missing, ${compare.extra.length} extra.`,
			);
			console.log("Fix: cd devtools && lune run extract_scripts.luau   (or: cd devtools && ./verify.sh --fix)");
			const names = [
				...compare.changed.map((e) => e.name),
				...compare.missing.map((e) => e.name),
				...compare.extra.map((e) => e.name),
			];
			return {
				id: "fresh",
				label: "Fresh export",
				ran: true,
				pass: false,
				detail: `${compare.changed.length} changed, ${compare.missing.length} missing, ${compare.extra.length} extra (${names.slice(0, 3).join(", ")}${names.length > 3 ? ", ..." : ""})`,
				reproduce: "cd devtools && lune run extract_scripts.luau   (or: ./verify.sh --fix)",
			};
		}

		console.log(
			`OK: ${freshFiles.length} scripts in devtools/extracted/ match Place1.rbxl exactly (sha256, no stale copies).${fixedNote}`,
		);
		return {
			id: "fresh",
			label: "Fresh export",
			ran: true,
			pass: true,
			detail: `${freshFiles.length} scripts match Place1.rbxl (sha256)${fixedNote ? " (fixed with --fix)" : ""}`,
			reproduce: "cd devtools && ./verify.sh --fix",
		};
	} finally {
		rmSync(tmp, { recursive: true, force: true });
	}
}

// ----- 2. Place inspection -----
function runInspect() {
	const inspect = run(findPython(), ["inspect_place.py"]);
	process.stdout.write(inspect.stdout);
	if (inspect.stderr) process.stderr.write(inspect.stderr);
	if (!inspect.ran) {
		const reason = inspect.error ? inspect.error.message : "inspect_place.py did not start";
		console.log(skippedNotPassed("inspect", reason));
		return {
			id: "inspect",
			label: "Place inspection",
			ran: false,
			pass: false,
			detail: `could not run inspect_place.py (${reason})`,
			reproduce: "cd devtools && python3 inspect_place.py",
		};
	}
	const pass = inspect.status === 0;
	if (!pass) console.log(`inspect_place.py exited ${inspect.status} (python or lune failed)`);
	const grab = (re) => {
		const m = inspect.stdout.replace(/\r/g, "").match(re);
		return m ? m[1] : "?";
	};
	const objects = pass ? grab(/Objects\s*:\s*([\d,]+)/) : "?";
	const parts = pass ? grab(/Total base parts:\s*([\d,]+)/) : "?";
	const scripts = pass ? grab(/Total scripts:\s*([\d,]+)/) : "?";
	const zero = pass ? grab(/Scripts with 0 lines[^:]*:\s*(\d+)/) : "?";
	const nan = pass ? grab(/Parts with NaN or infinite size:\s*(\d+)/) : "?";
	const dups = pass ? grab(/Duplicate names in the same parent:\s*(\d+)/) : "?";
	return {
		id: "inspect",
		label: "Place inspection",
		ran: true,
		pass,
		detail: `objects=${objects}, parts=${parts}, scripts=${scripts}; zero-line=${zero}, duplicate groups=${dups}, NaN-size parts=${nan}`,
		reproduce: "cd devtools && python3 inspect_place.py",
	};
}

// ----- 3. R15 rig check (55 units + 6 guardians) -----
function runR15() {
	const r15 = run(process.execPath || "node", [join("..", "tools", "unitpipe", "check_r15.mjs")]);
	const r15Out = (r15.stdout + "\n" + r15.stderr).replace(/\r/g, "");
	for (const line of r15Out.split("\n")) {
		if (line.startsWith("FAIL") || line.startsWith("R15 CHECK:")) console.log(line);
	}
	if (!r15.ran) {
		const reason = r15.error ? r15.error.message : "node did not start";
		console.log(skippedNotPassed("r15", reason));
		return {
			id: "r15",
			label: "R15 rig check",
			ran: false,
			pass: false,
			detail: `could not run check_r15.mjs (${reason})`,
			reproduce: "cd devtools && node ../tools/unitpipe/check_r15.mjs",
		};
	}
	const summaryLine = r15Out.split("\n").find((line) => line.startsWith("R15 CHECK:"));
	const hasPassSummary = Boolean(summaryLine && /R15 CHECK:.*-> PASS/.test(summaryLine));
	const pass = r15.status === 0 && hasPassSummary;
	if (!pass && !summaryLine) {
		console.log(skippedNotPassed("r15", "check_r15.mjs printed no R15 CHECK summary"));
	}
	return {
		id: "r15",
		label: "R15 rig check",
		ran: Boolean(summaryLine),
		pass,
		detail: summaryLine ? summaryLine.replace(/^R15 CHECK:\s*/, "") : "no R15 CHECK summary",
		reproduce: "cd devtools && node ../tools/unitpipe/check_r15.mjs",
	};
}

// ----- 3b. R15 rig audit (0.75.0): every character rig in Place1.rbxl is standard R15 -----
function runRigAudit() {
	const reproduce = "cd devtools && node rigv75/check_rigs_v75.mjs && node tests/rig_v75_negative_test.mjs";
	const checker = run(process.execPath || "node", [join("rigv75", "check_rigs_v75.mjs")]);
	const checkOut = ((checker.stdout || "") + "\n" + (checker.stderr || "")).replace(/\r/g, "");
	for (const line of checkOut.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("RIG AUDIT V75:")) console.log(line);
	}
	const checkSummary = checkOut.split("\n").find((line) => line.startsWith("RIG AUDIT V75: PASS") || line.startsWith("RIG AUDIT V75: FAIL"));
	const neg = run(process.execPath || "node", [join("tests", "rig_v75_negative_test.mjs")]);
	const negOut = ((neg.stdout || "") + "\n" + (neg.stderr || "")).replace(/\r/g, "");
	for (const line of negOut.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("RIG AUDIT V75 NEGATIVE:")) console.log(line);
	}
	const negSummary = negOut.split("\n").find((line) => line.startsWith("RIG AUDIT V75 NEGATIVE: PASS") || line.startsWith("RIG AUDIT V75 NEGATIVE: FAIL"));
	if (!checker.ran || !checkSummary || !neg.ran || !negSummary) {
		const reason = !checker.ran || !neg.ran
			? (checker.error || neg.error || { message: "node did not start" }).message
			: "rig audit or its negative test printed no summary";
		console.log(skippedNotPassed("rig-audit", reason));
		return {
			id: "rig-audit",
			label: "R15 rig audit",
			ran: false,
			pass: false,
			detail: `could not run rig audit (${reason})`,
			reproduce,
		};
	}
	const pass = checker.status === 0 && /RIG AUDIT V75: PASS/.test(checkSummary) && neg.status === 0 && /RIG AUDIT V75 NEGATIVE: PASS/.test(negSummary);
	return {
		id: "rig-audit",
		label: "R15 rig audit",
		ran: true,
		pass,
		detail: `${checkSummary.replace(/^RIG AUDIT V75:\s*/, "")}; negative: ${negSummary.replace(/^RIG AUDIT V75 NEGATIVE:\s*/, "")}`,
		reproduce,
	};
}

// ----- 3c. R15 accessories (0.77.0): all 55 units, standard R15 body + welded accessories + clips -----
function runAccessoriesV76() {
	const reproduce = "cd devtools && node r15acc76/check_accessories_v76.mjs && node tests/r15acc_v76_negative_test.mjs";
	const checker = run(process.execPath || "node", [join("r15acc76", "check_accessories_v76.mjs")]);
	const checkOut = ((checker.stdout || "") + "\n" + (checker.stderr || "")).replace(/\r/g, "");
	for (const line of checkOut.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("R15 ACCESSORIES:")) console.log(line);
	}
	const checkSummary = checkOut.split("\n").find((line) => line.startsWith("R15 ACCESSORIES: PASS") || line.startsWith("R15 ACCESSORIES: FAIL"));
	const neg = run(process.execPath || "node", [join("tests", "r15acc_v76_negative_test.mjs")]);
	const negOut = ((neg.stdout || "") + "\n" + (neg.stderr || "")).replace(/\r/g, "");
	for (const line of negOut.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("R15ACC76 NEGATIVE TESTS:")) console.log(line);
	}
	const negSummary = negOut.split("\n").find((line) => line.startsWith("R15ACC76 NEGATIVE TESTS:"));
	if (!checker.ran || !checkSummary || !neg.ran || !negSummary) {
		const reason = !checker.ran || !neg.ran
			? (checker.error || neg.error || { message: "node did not start" }).message
			: "accessories gate or its negative test printed no summary";
		console.log(skippedNotPassed("accessories-v76", reason));
		return {
			id: "accessories-v76",
			label: "R15 accessories 0.77.0",
			ran: false,
			pass: false,
			detail: `could not run accessories gate (${reason})`,
			reproduce,
		};
	}
	const pass = checker.status === 0 && /R15 ACCESSORIES: PASS/.test(checkSummary) && neg.status === 0 && /R15ACC76 NEGATIVE TESTS:.* 0 failed/.test(negSummary);
	return {
		id: "accessories-v76",
		label: "R15 accessories 0.77.0",
		ran: true,
		pass,
		detail: `${checkSummary.replace(/^R15 ACCESSORIES:\s*/, "")}; negative: ${negSummary.replace(/^R15ACC76 NEGATIVE TESTS:\s*/, "")}`,
		reproduce,
	};
}

// ----- 4. Spec match check (built models vs specs: colours + accessory lists) -----
function runSpecMatch() {
	const specMatch = run(process.execPath || "node", [join("..", "tools", "unitpipe", "check_spec_match.mjs")]);
	const specOut = (specMatch.stdout + "\n" + specMatch.stderr).replace(/\r/g, "");
	for (const line of specOut.split("\n")) {
		if (line.startsWith("FAIL") || line.startsWith("SPEC MATCH:")) console.log(line);
	}
	if (!specMatch.ran) {
		const reason = specMatch.error ? specMatch.error.message : "node did not start";
		console.log(skippedNotPassed("spec-match", reason));
		return {
			id: "spec-match",
			label: "Spec match check",
			ran: false,
			pass: false,
			detail: `could not run check_spec_match.mjs (${reason})`,
			reproduce: "cd devtools && node ../tools/unitpipe/check_spec_match.mjs",
		};
	}
	const summaryLine = specOut.split("\n").find((line) => line.startsWith("SPEC MATCH:"));
	const hasPassSummary = Boolean(summaryLine && /SPEC MATCH:.*-> PASS/.test(summaryLine));
	const pass = specMatch.status === 0 && hasPassSummary;
	if (!pass && !summaryLine) {
		console.log(skippedNotPassed("spec-match", "check_spec_match.mjs printed no SPEC MATCH summary"));
	}
	return {
		id: "spec-match",
		label: "Spec match check",
		ran: Boolean(summaryLine),
		pass,
		detail: summaryLine ? summaryLine.replace(/^SPEC MATCH:\s*/, "") : "no SPEC MATCH summary",
		reproduce: "cd devtools && node ../tools/unitpipe/check_spec_match.mjs",
	};
}

// ----- 5. Lune logic tests -----
const TEST_FILES = [
	join("tests", "run_tests.luau"),
	join("tests", "movement_vfx_tests.luau"),
	join("tests", "audio_tests.luau"),
	join("tests", "gui_tests.luau"),
	join("tests", "guardian_tests.luau"),
	join("tests", "savedata_tests.luau"),
	join("tests", "r15_tests.luau"),
	join("tests", "asset_ids_tests.luau"),
	join("tests", "balance_tests.luau"),
	join("tests", "propinsert_tests.luau"),
	join("tests", "tuning_tests.luau"),
	join("tests", "perf_tests.luau"),
	join("tests", "phone_layout_tests.luau"),
	join("tests", "slowmode_tests.luau"),
	join("tests", "animation_tests.luau"),
	join("tests", "perffix_tests.luau"),
	join("tests", "version_tests.luau"),
	join("tests", "vfx_catalog_tests.luau"),
	join("tests", "wireart_tests.luau"),
	join("tests", "firsthelp_tests.luau"),
	join("tests", "launchkit_tests.luau"),
	join("tests", "rc_fixes_tests.luau"),
	join("tests", "feel_tests.luau"),
	join("tests", "zonedetail_tests.luau"),
	join("tests", "perfv44_tests.luau"),
	join("tests", "audiov45_tests.luau"),
	join("tests", "dailyv46_tests.luau"),
	join("tests", "launchv47_tests.luau"),
	join("tests", "playerv48_tests.luau"),
			join("tests", "unitsv49_tests.luau"),
		join("tests", "socialv50_tests.luau"),
		join("tests", "plotmachinesv51_tests.luau"),
		join("tests", "trailsv52_tests.luau"),
		join("tests", "summonsv53_tests.luau"),
		join("tests", "rc2v54_tests.luau"),
	join("tests", "v55_tests.luau"),
	join("tests", "review60_tests.luau"),
	join("tests", "costlabel_v63_tests.luau"),
	join("tests", "unitsv65_tests.luau"),
	join("tests", "perfv67_tests.luau"),
	join("tests", "fairplayv68_tests.luau"),
	join("tests", "savev69_tests.luau"),
	join("tests", "pacingv70_tests.luau"),
	join("tests", "musicv73_tests.luau"),
	join("tests", "fairplayv74_tests.luau"),
	join("tests", "movementv79_tests.luau"),
	join("tests", "terrain_v78_tests.luau"),
	join("tests", "sectionsv78_tests.luau"),
	join("uitxtv80", "uitxtv80_tests.luau"),
	join("scalev80", "scalev80_tests.luau"),
	join("tests", "zonedressv80_tests.luau"),
	join("stationsv80", "stationsv80_tests.luau"),
	join("tests", "qctreesv80_tests.luau"),
	join("tests", "qctreesv80_s3_tests.luau"),
	join("tests", "perfv81_tests.luau"),
	join("tests", "qcmovev81_tests.luau"),
	join("tests", "qcaudiov81_tests.luau"),
	join("tests", "qcunitv81_tests.luau"),
	join("tests", "qcguardv81_tests.luau"),
	join("tests", "qcguardianv81_s3_tests.luau"),
	join("tests", "qcterrainv81_tests.luau"),
	join("tests", "qcterrainv81s2_tests.luau"),
	join("tests", "qchelpersv81_tests.luau"),
	join("tests", "qchelpersv81_s2_tests.luau"),
	join("tests", "qcstationsv81_tests.luau"),
	join("tests", "qcstationsv81_s2_tests.luau"),
	join("tests", "qcstationsv81_s3_tests.luau"),
	join("tests", "qcppackv81_tests.luau"),
	join("tests", "qcpickupv81_tests.luau"),
	join("tests", "stealv114_tests.luau"),
	join("tests", "deeperchasev121_tests.luau"),
	join("tests", "first2minv115_tests.luau"),
	join("tests", "first2minv116_tests.luau"),
	join("tests", "first2minv117_tests.luau"),
	join("tests", "min2to12v118_tests.luau"),
	join("tests", "min2to12v119_tests.luau"),
	join("tests", "min2to12v120_tests.luau"),
	join("tests", "afterrebirthv122_tests.luau"),
	join("tests", "afterrebirthv123_tests.luau"),
	join("tests", "firstsessionv124_tests.luau"),
	join("tests", "firstsessionv125_tests.luau"),
];

function runLuneTests() {
	let testsPass = true;
	let ranAll = true;
	let passedTotal = 0;
	let failedTotal = 0;
	let countTotal = 0;
	let failingFile = null;
	for (const file of TEST_FILES) {
		const res = run("lune", ["run", file]);
		if (!res.ran) {
			const reason = res.error ? res.error.message : "lune did not start";
			console.log(skippedNotPassed("lune-tests", `${file}: ${reason}`));
			testsPass = false;
			ranAll = false;
			failingFile = failingFile || file;
			break;
		}
		const out = res.stdout.replace(/\r/g, "");
		const lines = out.split("\n");
		const failedLines = lines.filter((l) => l.startsWith("FAIL") || l.startsWith("  FAILED"));
		for (const l of failedLines) console.log(`[${file}] ${l}`);
		const m = out.match(/LUNE TESTS:\s*(\d+) passed,\s*(\d+) failed,\s*(\d+) total/);
		if (m) {
			passedTotal += Number(m[1]);
			failedTotal += Number(m[2]);
			countTotal += Number(m[3]);
			console.log(`${file}: ${m[1]} passed, ${m[2]} failed, ${m[3]} total`);
		} else {
			console.log(`${file}: no LUNE TESTS summary`);
			console.log(skippedNotPassed("lune-tests", `${file} printed no LUNE TESTS summary (exit ${res.status})`));
			testsPass = false;
			ranAll = false;
			failingFile = failingFile || file;
		}
		if (res.status !== 0 || !m || Number(m[2]) !== 0) {
			testsPass = false;
			failingFile = failingFile || file;
			if (res.status !== 0 && res.stderr) process.stderr.write(res.stderr);
		}
	}
	if (ranAll && countTotal !== passedTotal + failedTotal) {
		testsPass = false;
		console.log(`Lune test count mismatch: ${passedTotal} passed + ${failedTotal} failed != ${countTotal} total`);
	}
	if (failingFile) console.log(`Reproduce failing test: cd devtools && lune run ${failingFile}`);
	return {
		id: "tests",
		label: "Lune tests",
		ran: ranAll,
		pass: testsPass,
		detail: `${passedTotal} passed, ${failedTotal} failed, ${countTotal} total`,
		reproduce: "cd devtools && lune run tests/run_tests.luau   (all test files are listed in verify.mjs)",
	};
}

// ----- 5b. Launch check: the 15 launch-day checks from LAUNCH_PLAN.md section 5 -----
function runLaunchCheck() {
	const res = run(process.execPath || "node", ["launch_check.mjs"]);
	const out = (res.stdout + "\n" + res.stderr).replace(/\r/g, "");
	for (const line of out.split("\n")) {
		if (line.startsWith("FAIL") || line.startsWith("LAUNCH CHECK:")) console.log(line);
	}
	if (!res.ran) {
		const reason = res.error ? res.error.message : "node did not start";
		console.log(skippedNotPassed("launch-check", reason));
		return {
			id: "launch-check",
			label: "Launch check",
			ran: false,
			pass: false,
			detail: `could not run launch_check.mjs (${reason})`,
			reproduce: "cd devtools && node launch_check.mjs",
		};
	}
	const summaryLine = out.split("\n").find((line) => line.startsWith("LAUNCH CHECK:"));
	const pass = res.status === 0 && Boolean(summaryLine && /LAUNCH CHECK: PASS/.test(summaryLine));
	if (!pass && !summaryLine) console.log(skippedNotPassed("launch-check", "launch_check.mjs printed no LAUNCH CHECK summary"));
	return {
		id: "launch-check",
		label: "Launch check",
		ran: Boolean(summaryLine),
		pass,
		detail: summaryLine ? summaryLine.replace(/^LAUNCH CHECK:\s*/, "") : "no LAUNCH CHECK summary",
		reproduce: "cd devtools && node launch_check.mjs",
	};
}

// ----- 5c. Perf budget gate: parts, draw-call proxies, per-frame loops and per-player bytes -----
function runPerfBudget() {
	const reproduce = "cd devtools && node perfv67/check_budget.mjs && node tests/perf_budget_negative_test.mjs";
	const gate = run(process.execPath || "node", [join("perfv67", "check_budget.mjs")]);
	const gateOut = ((gate.stdout || "") + "\n" + (gate.stderr || "")).replace(/\r/g, "");
	for (const line of gateOut.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("PERF BUDGET:")) console.log(line);
	}
	const neg = run(process.execPath || "node", [join("tests", "perf_budget_negative_test.mjs")]);
	const negOut = ((neg.stdout || "") + "\n" + (neg.stderr || "")).replace(/\r/g, "");
	for (const line of negOut.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("PERF BUDGET TESTS:")) console.log(line);
	}
	const gateSummary = gateOut.split("\n").find((line) => line.startsWith("PERF BUDGET:"));
	const negMatch = negOut.match(/PERF BUDGET TESTS:\s*(\d+) passed,\s*(\d+) failed,\s*(\d+) total/);
	if (!gate.ran || !gateSummary || !neg.ran || !negMatch) {
		const reason = !gate.ran
			? gate.error
				? gate.error.message
				: "node did not start"
			: !gateSummary
				? "check_budget.mjs printed no PERF BUDGET summary"
				: !neg.ran
					? "negative test did not start"
					: "no PERF BUDGET TESTS summary";
		console.log(skippedNotPassed("perf-budget", reason));
		return {
			id: "perf-budget",
			label: "Perf budget",
			ran: false,
			pass: false,
			detail: `could not run perf budget gate (${reason})`,
			reproduce,
		};
	}
	const gatePass = gate.status === 0 && /PERF BUDGET: PASS/.test(gateSummary);
	const negPass = neg.status === 0 && Number(negMatch[2]) === 0 && Number(negMatch[1]) > 0;
	const pass = gatePass && negPass;
	return {
		id: "perf-budget",
		label: "Perf budget",
		ran: true,
		pass,
		detail: `${gateSummary.replace(/^PERF BUDGET:\s*/, "")}; over-budget fixture test ${negMatch[1]} passed, ${negMatch[2]} failed`,
		reproduce,
	};
}

// ----- 5d. Save soak gate: real save/load code over seeded sessions plus the fault-injection test -----
function runSaveSoak() {
	const reproduce =
		"cd devtools && lune run soakv69/soak_v69.luau --sessions 40 --seed 690069 && node tests/save_soak_negative_test.mjs";
	const gate = run("lune", ["run", join("soakv69", "soak_v69.luau"), "--sessions", "40", "--seed", "690069", "--quiet"]);
	const gateOut = ((gate.stdout || "") + "\n" + (gate.stderr || "")).replace(/\r/g, "");
	for (const line of gateOut.split("\n")) {
		if (line.startsWith("SOAK FAULT") || line.startsWith("SAVE SOAK:")) console.log(line);
	}
	const neg = run(process.execPath || "node", [join("tests", "save_soak_negative_test.mjs")]);
	const negOut = ((neg.stdout || "") + "\n" + (neg.stderr || "")).replace(/\r/g, "");
	for (const line of negOut.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("SAVE SOAK TESTS:")) console.log(line);
	}
	const gateSummary = gateOut.split("\n").find((line) => line.startsWith("SAVE SOAK:"));
	const negMatch = negOut.match(/SAVE SOAK TESTS:\s*(\d+) passed,\s*(\d+) failed,\s*(\d+) total/);
	if (!gate.ran || !gateSummary || !neg.ran || !negMatch) {
		const reason = !gate.ran
			? gate.error
				? gate.error.message
				: "lune did not start"
			: !gateSummary
				? "soak printed no SAVE SOAK summary"
				: !neg.ran
					? "negative test did not start"
					: "no SAVE SOAK TESTS summary";
		console.log(skippedNotPassed("save-soak", reason));
		return {
			id: "save-soak",
			label: "Save soak",
			ran: false,
			pass: false,
			detail: `could not run save soak gate (${reason})`,
			reproduce,
		};
	}
	const gatePass = gate.status === 0 && /SAVE SOAK: PASS sessions=40\b/.test(gateSummary);
	const negPass = neg.status === 0 && Number(negMatch[2]) === 0 && Number(negMatch[1]) > 0;
	const pass = gatePass && negPass;
	return {
		id: "save-soak",
		label: "Save soak",
		ran: true,
		pass,
		detail: `${gateSummary.replace(/^SAVE SOAK:\s*/, "")}; fault-injection test ${negMatch[1]} passed, ${negMatch[2]} failed`,
		reproduce,
	};
}

// ----- 5e. Pacing gate: the 0.70.0 simulation guards early pacing, stalls and the content ceiling -----
function runPacingGate() {
	const reproduce = "cd devtools && node pacing_sim.mjs && node tests/pacing_v70_test.mjs";
	const res = run(process.execPath || "node", [join("tests", "pacing_v70_test.mjs")]);
	const out = ((res.stdout || "") + "\n" + (res.stderr || "")).replace(/\r/g, "");
	for (const line of out.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("PACING GATE:")) console.log(line);
	}
	const summaryLine = out.split("\n").find((line) => line.startsWith("PACING GATE: PASS") || line.startsWith("PACING GATE: FAIL"));
	if (!res.ran || !summaryLine) {
		const reason = !res.ran
			? res.error
				? res.error.message
				: "node did not start"
			: "pacing_v70_test.mjs printed no PACING GATE summary";
		console.log(skippedNotPassed("pacing-gate", reason));
		return {
			id: "pacing-gate",
			label: "Pacing gate",
			ran: false,
			pass: false,
			detail: `could not run pacing gate (${reason})`,
			reproduce,
		};
	}
	const pass = res.status === 0 && /PACING GATE: PASS/.test(summaryLine);
	return {
		id: "pacing-gate",
		label: "Pacing gate",
		ran: true,
		pass,
		detail: summaryLine.replace(/^PACING GATE:\s*/, ""),
		reproduce,
	};
}

// ----- 5f. Price sweep: the 0.71.0 checker guards every shown price and odds line against the live config -----
function runPriceSweep() {
	const reproduce = "cd devtools && node pricesweep71/check_prices.mjs && node tests/price_sweep_negative_test.mjs";
	const checker = run(process.execPath || "node", [join("pricesweep71", "check_prices.mjs")]);
	const checkOut = ((checker.stdout || "") + "\n" + (checker.stderr || "")).replace(/\r/g, "");
	for (const line of checkOut.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("PRICE SWEEP:")) console.log(line);
	}
	const checkSummary = checkOut.split("\n").find((line) => line.startsWith("PRICE SWEEP: PASS") || line.startsWith("PRICE SWEEP: FAIL"));
	const neg = run(process.execPath || "node", [join("tests", "price_sweep_negative_test.mjs")]);
	const negOut = ((neg.stdout || "") + "\n" + (neg.stderr || "")).replace(/\r/g, "");
	for (const line of negOut.split("\n")) {
		if (line.startsWith("FAIL ") || line.startsWith("PRICE SWEEP NEGATIVE:")) console.log(line);
	}
	const negSummary = negOut.split("\n").find((line) => line.startsWith("PRICE SWEEP NEGATIVE: PASS") || line.startsWith("PRICE SWEEP NEGATIVE: FAIL"));
	if (!checker.ran || !checkSummary || !neg.ran || !negSummary) {
		const reason = !checker.ran || !neg.ran
			? (checker.error || neg.error || { message: "node did not start" }).message
			: "price sweep or its negative test printed no summary";
		console.log(skippedNotPassed("price-sweep", reason));
		return {
			id: "price-sweep",
			label: "Price sweep",
			ran: false,
			pass: false,
			detail: `could not run price sweep (${reason})`,
			reproduce,
		};
	}
	const pass = checker.status === 0 && /PRICE SWEEP: PASS/.test(checkSummary) && neg.status === 0 && /PRICE SWEEP NEGATIVE: PASS/.test(negSummary);
	const negPart = negSummary.replace(/^PRICE SWEEP NEGATIVE:\s*/, "");
	return {
		id: "price-sweep",
		label: "Price sweep",
		ran: true,
		pass,
		detail: `${checkSummary.replace(/^PRICE SWEEP:\s*/, "")}; negative: ${negPart}`,
		reproduce,
	};
}

// ----- 5. Gate negative test: proves the gate can fail -----
function runSelfTest() {
	const res = run(process.execPath || "node", [join("tests", "gate_negative_test.mjs")]);
	const out = (res.stdout + "\n" + res.stderr).replace(/\r/g, "");
	const m = out.match(/GATE NEGATIVE TESTS:\s*(\d+) passed,\s*(\d+) failed,\s*(\d+) total/);
	for (const line of out.split("\n")) {
		if (line.startsWith("PASS ") || line.startsWith("FAIL ") || line.startsWith("GATE NEGATIVE TESTS:")) {
			console.log(line);
		}
	}
	if (!res.ran || !m) {
		const reason = !res.ran
			? res.error
				? res.error.message
				: "node did not start"
			: "no GATE NEGATIVE TESTS summary";
		if (out) process.stderr.write(out.endsWith("\n") ? "" : "\n");
		console.log(skippedNotPassed("gate-self-test", reason));
		return {
			id: "self-test",
			label: "Gate negative test",
			ran: false,
			pass: false,
			detail: `could not run tests/gate_negative_test.mjs (${reason})`,
			reproduce: "cd devtools && node tests/gate_negative_test.mjs",
		};
	}
	const passedN = Number(m[1]);
	const failedN = Number(m[2]);
	const totalN = Number(m[3]);
	const pass = res.status === 0 && failedN === 0 && passedN > 0 && passedN + failedN === totalN;
	return {
		id: "self-test",
		label: "Gate negative test",
		ran: true,
		pass,
		detail: `${passedN} passed, ${failedN} failed, ${totalN} total (broken invariants are caught)`,
		reproduce: "cd devtools && node tests/gate_negative_test.mjs",
	};
}

// ----- 7. Agent rules test: AGENTS.md, skill folders, eval briefs and rubric format -----
function runAgentRules() {
	const res = run(process.execPath || "node", [join("tests", "agent_rules_test.mjs")]);
	const out = (res.stdout + "\n" + res.stderr).replace(/\r/g, "");
	const m = out.match(/AGENT RULES TESTS:\s*(\d+) passed,\s*(\d+) failed,\s*(\d+) total/);
	for (const line of out.split("\n")) {
		if (line.startsWith("PASS ") || line.startsWith("FAIL ") || line.startsWith("AGENT RULES TESTS:")) {
			console.log(line);
		}
	}
	if (!res.ran || !m) {
		const reason = !res.ran
			? res.error
				? res.error.message
				: "node did not start"
			: "no AGENT RULES TESTS summary";
		if (out) process.stderr.write(out.endsWith("\n") ? "" : "\n");
		console.log(skippedNotPassed("agent-rules", reason));
		return {
			id: "agent-rules",
			label: "Agent rules test",
			ran: false,
			pass: false,
			detail: `could not run tests/agent_rules_test.mjs (${reason})`,
			reproduce: "cd devtools && node tests/agent_rules_test.mjs",
		};
	}
	const passedN = Number(m[1]);
	const failedN = Number(m[2]);
	const totalN = Number(m[3]);
	const pass = res.status === 0 && failedN === 0 && passedN > 0 && passedN + failedN === totalN;
	return {
		id: "agent-rules",
		label: "Agent rules test",
		ran: true,
		pass,
		detail: `${passedN} passed, ${failedN} failed, ${totalN} total (AGENTS.md, skills, eval briefs and rubric format)`,
		reproduce: "cd devtools && node tests/agent_rules_test.mjs",
	};
}

// ----- 8. Selene (0 errors and 0 parse errors required; warnings reported) -----
function runSelene() {
	const selene = run("selene", ["extracted"]);
	const seleneOut = (selene.stdout + "\n" + selene.stderr).replace(/\r/g, "");
	process.stdout.write(seleneOut.trimEnd() + "\n");
	if (!selene.ran) {
		const reason = selene.error ? selene.error.message : "selene did not start";
		console.log(skippedNotPassed("selene", reason));
		return {
			id: "selene",
			label: "Selene",
			ran: false,
			pass: false,
			detail: `could not run selene (${reason})`,
			reproduce: "cd devtools && selene extracted",
		};
	}
	const errorsM = seleneOut.match(/(\d+) errors/);
	const warningsM = seleneOut.match(/(\d+) warnings/);
	const parseM = seleneOut.match(/(\d+) parse errors/);
	const haveSummary = Boolean(errorsM && warningsM && parseM);
	if (!haveSummary) {
		console.log(skippedNotPassed("selene", `selene exited ${selene.status} without a result summary`));
	}
	const errors = errorsM ? Number(errorsM[1]) : 0;
	const warnings = warningsM ? Number(warningsM[1]) : 0;
	const parseErrors = parseM ? Number(parseM[1]) : 0;
	// Selene exits non-zero when there are warnings too; only errors and parse errors fail the gate.
	const pass = haveSummary && errors === 0 && parseErrors === 0;
	return {
		id: "selene",
		label: "Selene",
		ran: haveSummary,
		pass,
		detail: `${errors} errors, ${warnings} warnings, ${parseErrors} parse errors (warnings reported, not enforced)`,
		reproduce: "cd devtools && selene extracted",
	};
}

// ----- 7. Luau type check: rojo sourcemap + luau-lsp analyze against Roblox definitions -----
function runTypeCheck() {
	const projectFile = `.gate-extracted-${process.pid}.project.json`;
	const sourcemapFile = `.gate-sourcemap-${process.pid}.json`;
	const projectPath = join(DEVTOOLS, projectFile);
	const sourcemapPath = join(DEVTOOLS, sourcemapFile);
	const failResult = (detail, ran) => ({
		id: "types",
		label: "Luau type check",
		ran,
		pass: false,
		detail,
		reproduce: "cd devtools && ./verify.sh --only types",
	});
	try {
		const files = listLuauFiles(EXTRACTED);
		if (files.length === 0) {
			console.log(skippedNotPassed("types", "no extracted scripts to analyze"));
			return failResult("could not run: no extracted scripts", false);
		}
		if (!existsSync(DEFS_FILE)) {
			console.log(skippedNotPassed("types", "missing Roblox definitions devtools/globalTypes.d.luau"));
			return failResult("could not run: missing devtools/globalTypes.d.luau", false);
		}
		writeFileSync(projectPath, buildRojoProject(files));
		const rojo = run("rojo", ["sourcemap", projectFile, "-o", sourcemapFile]);
		if (!rojo.ran || rojo.status !== 0 || !existsSync(sourcemapPath)) {
			if (rojo.stdout) process.stdout.write(rojo.stdout);
			if (rojo.stderr) process.stderr.write(rojo.stderr);
			const reason = !rojo.ran
				? rojo.error
					? rojo.error.message
					: "rojo did not start"
				: `rojo sourcemap exited ${rojo.status}${existsSync(sourcemapPath) ? "" : " (no sourcemap file)"}`;
			console.log(skippedNotPassed("types", reason));
			return failResult(`could not build sourcemap (${reason})`, false);
		}
		const lspArgs = [
			"analyze",
			`--sourcemap=${sourcemapFile}`,
			`--definitions=${basename(DEFS_FILE)}`,
			...files.map((name) => `extracted/${name}`),
		];
		const lsp = run("luau-lsp", lspArgs);
		const out = (lsp.stdout + "\n" + lsp.stderr).replace(/\r/g, "");
		if (!lsp.ran || /\[ERROR/.test(out) || (lsp.status !== 0 && lsp.status !== 1)) {
			process.stdout.write(out.trimEnd() + "\n");
			const reason = !lsp.ran
				? lsp.error
					? lsp.error.message
					: "luau-lsp did not start"
				: `luau-lsp analyze exited ${lsp.status}`;
			console.log(skippedNotPassed("types", reason));
			return failResult(`could not run luau-lsp (${reason})`, false);
		}
		const parsed = parseLuauDiagnostics(out);
		if (parsed.diagnostics.length === 0 && lsp.status !== 0) {
			process.stdout.write(out.trimEnd() + "\n");
			console.log(skippedNotPassed("types", `luau-lsp exited ${lsp.status} with no diagnostics`));
			return failResult(`could not run luau-lsp (exit ${lsp.status}, no diagnostics)`, false);
		}
		const baselineText = existsSync(TYPE_BASELINE) ? readFileSync(TYPE_BASELINE, "utf8") : "";
		const baseline = parseTypeBaseline(baselineText);
		const compare = compareTypeErrors(parsed.errors, baseline);
		const knownCount = compare.knownCount;
		console.log(
			`luau-lsp analyze: ${files.length} scripts, ${parsed.errors.length} errors (${knownCount} known baseline, ${compare.newErrors.length} new), ${parsed.warnings.length} warnings, ${parsed.complexityNotes.length} solver-limit notes`,
		);
		console.log("Enforcement: errors only (new type errors fail; warnings and solver-limit notes are reported, not enforced).");
		if (!existsSync(TYPE_BASELINE)) {
			console.log("WARN: devtools/typecheck-baseline.jsonl is missing, so every error counts as new.");
		}
		if (compare.staleBaseline > 0) {
			console.log(`Baseline note: ${compare.staleBaseline} baselined error(s) are no longer reported (safe to remove).`);
		}
		if (parsed.warnings.length > 0) {
			const byKind = {};
			for (const w of parsed.warnings) byKind[w.kind] = (byKind[w.kind] || 0) + 1;
			const parts = Object.entries(byKind)
				.sort((a, b) => b[1] - a[1])
				.map(([kind, n]) => `${kind} x${n}`);
			console.log(`Warnings (not enforced): ${parts.join(", ")}`);
		}
		if (compare.newErrors.length > 0) {
			console.log(`NEW TYPE ERRORS (${compare.newErrors.length}):`);
			for (const err of compare.newErrors.slice(0, 50)) {
				console.log(`  ${err.file}(${err.line},${err.column}): ${err.kind}: ${err.message}`);
			}
			if (compare.newErrors.length > 50) console.log(`  ... and ${compare.newErrors.length - 50} more`);
		}
		const pass = compare.newErrors.length === 0;
		return {
			id: "types",
			label: "Luau type check",
			ran: true,
			pass,
			detail: `${parsed.errors.length} errors (${knownCount} known baseline, ${compare.newErrors.length} new), ${parsed.warnings.length} warnings, ${parsed.complexityNotes.length} solver-limit notes (warnings not enforced)`,
			reproduce: "cd devtools && ./verify.sh --only types",
		};
	} finally {
		for (const path of [projectPath, sourcemapPath]) {
			try {
				if (existsSync(path)) unlinkSync(path);
			} catch {
				// best-effort cleanup of temp files
			}
		}
	}
}

// ----- 8. StyLua format check (lists unformatted files; NEW ones fail) -----
function runFormat() {
	const stylua = run("stylua", ["--check", "extracted"]);
	const out = (stylua.stdout + "\n" + stylua.stderr).replace(/\r/g, "");
	if (!stylua.ran) {
		const reason = stylua.error ? stylua.error.message : "stylua did not start";
		console.log(skippedNotPassed("format", reason));
		return {
			id: "format",
			label: "StyLua format check",
			ran: false,
			pass: false,
			detail: `could not run stylua (${reason})`,
			reproduce: "cd devtools && stylua --check extracted",
		};
	}
	if (stylua.status !== 0 && stylua.status !== 1) {
		process.stdout.write(out.trimEnd() + "\n");
		const reason = `stylua --check exited ${stylua.status}`;
		console.log(skippedNotPassed("format", reason));
		return {
			id: "format",
			label: "StyLua format check",
			ran: false,
			pass: false,
			detail: `could not check formatting (${reason})`,
			reproduce: "cd devtools && stylua --check extracted",
		};
	}
	const parsed = parseStyluaCheck(out);
	if (stylua.status === 1 && parsed.files.length === 0) {
		process.stdout.write(out.trimEnd() + "\n");
		const reason = "stylua --check exited 1 but listed no files";
		console.log(skippedNotPassed("format", reason));
		return {
			id: "format",
			label: "StyLua format check",
			ran: false,
			pass: false,
			detail: `could not read stylua output (${reason})`,
			reproduce: "cd devtools && stylua --check extracted",
		};
	}
	const baselineText = existsSync(FORMAT_BASELINE) ? readFileSync(FORMAT_BASELINE, "utf8") : "";
	const baseline = parseNameBaseline(baselineText);
	const compare = compareFormat(parsed.files, baseline);
	const knownUnformatted = parsed.files.length - compare.newFiles.length;
	console.log(
		`stylua --check extracted: ${parsed.files.length} unformatted files (${knownUnformatted} known baseline, ${compare.newFiles.length} new)`,
	);
	console.log("Enforcement: NEW unformatted files fail; the known unformatted files below are listed but stay non-blocking today.");
	if (!existsSync(FORMAT_BASELINE)) {
		console.log("WARN: devtools/stylua-baseline.txt is missing, so every unformatted file counts as new.");
	}
	if (compare.fixedFiles.length > 0) {
		console.log(`Baseline note: ${compare.fixedFiles.length} baselined file(s) are now formatted (safe to remove from stylua-baseline.txt):`);
		for (const name of compare.fixedFiles) console.log(`  fixed: extracted/${name}`);
	}
	if (parsed.files.length > 0) {
		console.log(`Unformatted files (${parsed.files.length}):`);
		for (const name of parsed.files) console.log(`  extracted/${name}`);
	}
	if (compare.newFiles.length > 0) {
		console.log(`NEW UNFORMATTED FILES (${compare.newFiles.length}) - FAIL:`);
		for (const name of compare.newFiles) console.log(`  extracted/${name}`);
	}
	const pass = compare.newFiles.length === 0;
	return {
		id: "format",
		label: "StyLua format check",
		ran: true,
		pass,
		detail: `${parsed.files.length} unformatted files (${knownUnformatted} known baseline, ${compare.newFiles.length} new)`,
		reproduce: "cd devtools && stylua --check extracted",
	};
}

// ----- 11. Playbook source links (every rule must name a valid source) -----
function runPlaybookSources() {
	const docsDir = join(DEVTOOLS, "..", "docs");
	const playbookPath = join(docsDir, "ROBLOX_PLAYBOOK.md");
	const reproduce = "cd devtools && node check_playbook_sources.mjs";
	let markdown = "";
	try {
		markdown = readFileSync(playbookPath, "utf8");
	} catch (err) {
		const reason = `cannot read docs/ROBLOX_PLAYBOOK.md (${err.message})`;
		console.log(skippedNotPassed("playbook-sources", reason));
		return { id: "playbook-sources", label: "Playbook source links", ran: false, pass: false, detail: reason, reproduce };
	}
	const result = checkPlaybookSources(markdown, docsDir);
	if (result.count === 0) {
		const reason = "no rules parsed (expected **ID · Title** headings)";
		console.log(skippedNotPassed("playbook-sources", reason));
		return { id: "playbook-sources", label: "Playbook source links", ran: false, pass: false, detail: reason, reproduce };
	}
	for (const rule of result.missing) {
		console.log(`MISSING SOURCE ${rule.id} (line ${rule.line}): ${rule.title}`);
	}
	const pass = result.missing.length === 0;
	console.log(
		`docs/ROBLOX_PLAYBOOK.md: ${result.count} rules, ${result.count - result.missing.length} with a valid source link, ${result.missing.length} missing`,
	);
	return {
		id: "playbook-sources",
		label: "Playbook source links",
		ran: true,
		pass,
		detail: `${result.count} rules, ${result.missing.length} missing source link(s)`,
		reproduce,
	};
}

function runAtmosCheck() {
	const res = run("lune", ["run", "atmosv78/check_atmos.luau"]);
	const out = (res.stdout + "\n" + res.stderr).replace(/\r/g, "");
	const m = out.match(/ATMOS V78 CHECK:\s*(\d+) passed,\s*(\d+) failed/);
	for (const line of out.split("\n")) {
		if (line.startsWith("ATMOS V78 CHECK:") || line.startsWith("FAIL ")) {
			console.log(line);
		}
	}
	const reproduce = "cd devtools && lune run atmosv78/check_atmos.luau";
	if (!res.ran || !m) {
		const reason = !res.ran ? (res.error ? res.error.message : "lune did not start") : "no ATMOS V78 CHECK summary";
		console.log(skippedNotPassed("atmos-check", reason));
		return { id: "atmos-check", label: "Atmosphere catalog check", ran: false, pass: false, detail: `could not run atmosv78/check_atmos.luau (${reason})`, reproduce };
	}
	const passedN = Number(m[1]);
	const failedN = Number(m[2]);
	const pass = res.status === 0 && failedN === 0 && passedN === 394;
	return { id: "atmos-check", label: "Atmosphere catalog check", ran: true, pass, detail: `${passedN} passed, ${failedN} failed`, reproduce };
}

function runHelpersS2() {
	const res = run("lune", ["run", "qchelpersv81/s2/check_helpers_s2.luau"]);
	const out = (res.stdout + "\n" + res.stderr).replace(/\r/g, "");
	const m = out.match(/HELPERS S2 CHECK:\s*(?:PASS|FAIL)\s*\((\d+) passed,\s*(\d+) failed/);
	for (const line of out.split("\n")) {
		if (line.startsWith("HELPERS S2 CHECK:") || line.startsWith("FAIL ")) {
			console.log(line);
		}
	}
	const reproduce = "cd devtools && lune run qchelpersv81/s2/check_helpers_s2.luau";
	if (!res.ran || !m) {
		const reason = !res.ran ? (res.error ? res.error.message : "lune did not start") : "no HELPERS S2 CHECK summary";
		console.log(skippedNotPassed("helpers-s2", reason));
		return { id: "helpers-s2", label: "Helper stage 2 models", ran: false, pass: false, detail: `could not run qchelpersv81/s2/check_helpers_s2.luau (${reason})`, reproduce };
	}
	const passedN = Number(m[1]);
	const failedN = Number(m[2]);
	const pass = res.status === 0 && failedN === 0 && passedN === 13;
	return { id: "helpers-s2", label: "Helper stage 2 models", ran: true, pass, detail: `${passedN} passed, ${failedN} failed`, reproduce };
}

const CHECKS = [
	{ id: "fresh", run: runFreshness },
	{ id: "inspect", run: runInspect },
	{ id: "r15", run: runR15 },
	{ id: "rig-audit", run: runRigAudit },
	{ id: "accessories-v76", run: runAccessoriesV76 },
	{ id: "spec-match", run: runSpecMatch },
	{ id: "tests", run: runLuneTests },
	{ id: "atmos-check", run: runAtmosCheck },
	{ id: "launch-check", run: runLaunchCheck },
	{ id: "perf-budget", run: runPerfBudget },
	{ id: "save-soak", run: runSaveSoak },
	{ id: "pacing-gate", run: runPacingGate },
	{ id: "price-sweep", run: runPriceSweep },
	{ id: "self-test", run: runSelfTest },
	{ id: "agent-rules", run: runAgentRules },
	{ id: "selene", run: runSelene },
	{ id: "types", run: runTypeCheck },
	{ id: "format", run: runFormat },
	{ id: "playbook-sources", run: runPlaybookSources },
	{ id: "helpers-s2", run: runHelpersS2 },
];
const selected = ONLY ? CHECKS.filter((check) => ONLY.includes(check.id)) : CHECKS;
if (selected.length === 0) {
	console.error(`No matching checks for --only ${ONLY ? ONLY.join(",") : ""}. Known: ${CHECKS.map((c) => c.id).join(", ")}`);
	process.exit(1);
}

const gateStart = Date.now();
const results = [];
for (let i = 0; i < selected.length; i++) {
	const check = selected[i];
	section(`${i + 1}/${selected.length}  ${check.id}`);
	const start = Date.now();
	const result = check.run();
	const seconds = (Date.now() - start) / 1000;
	results.push({ ...result, seconds });
}

// ----- Single summary block -----
const totalSeconds = (Date.now() - gateStart) / 1000;
const passedCount = results.filter((r) => finalStatus(r) === "PASS").length;
const overall = passedCount === results.length;
const labelWidth = Math.max(5, ...results.map((r) => r.label.length));
const timeWidth = Math.max(4, ...results.map((r) => `${r.seconds.toFixed(1)}s`.length));

section("VERIFY SUMMARY");
console.log(`${"CHECK".padEnd(labelWidth)}  ${"RESULT".padEnd(6)}  ${"TIME".padEnd(timeWidth)}  DETAIL`);
for (const r of results) {
	const status = finalStatus(r);
	const detail = r.ran === false ? `SKIPPED (not passed): ${r.detail}` : r.detail;
	console.log(`${r.label.padEnd(labelWidth)}  ${status.padEnd(6)}  ${`${r.seconds.toFixed(1)}s`.padEnd(timeWidth)}  ${detail}`);
}
console.log("-".repeat(60));
console.log(`OVERALL: ${overall ? "PASS" : "FAIL"}  (${passedCount}/${results.length} checks passed, ${totalSeconds.toFixed(1)}s total)`);
if (!overall) {
	const failed = results.filter((r) => finalStatus(r) !== "PASS");
	console.log(`FAILED CHECKS: ${failed.map((r) => r.label).join(", ")}`);
}
console.log("Reproduce a failure (one command per check):");
for (const r of results) {
	console.log(`  ${r.label.padEnd(labelWidth)} : ${r.reproduce}`);
}
console.log("=".repeat(60));
process.exit(overall ? 0 : 1);
