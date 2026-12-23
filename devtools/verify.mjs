// verify.mjs: one-command headless check for Steal a Manhwa Pack.
// Runs inspect_place.py, check_r15, check_spec_match, the Lune logic tests, and Selene on extracted sources.
// Prints a short summary and exits 0 on PASS, 1 on FAIL.

import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const DEVTOOLS = dirname(fileURLToPath(import.meta.url));
const isWin = process.platform === "win32";
const ROKIT_BIN = join(process.env.USERPROFILE || process.env.HOME || "", ".rokit", "bin");

const env = { ...process.env };
if (existsSync(ROKIT_BIN)) {
	const sep = isWin ? ";" : ":";
	const pathKey = Object.keys(env).find((k) => k.toLowerCase() === "path") || "PATH";
	env[pathKey] = ROKIT_BIN + sep + (env[pathKey] || "");
}

function run(cmd, args) {
	const res = spawnSync(cmd, args, {
		cwd: DEVTOOLS,
		env,
		encoding: "utf8",
		shell: isWin,
	});
	return {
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

// ----- 1. Place inspection -----
section("1/5  inspect_place.py  (read-only place report)");
const inspect = run(findPython(), ["inspect_place.py"]);
process.stdout.write(inspect.stdout);
if (inspect.stderr) process.stderr.write(inspect.stderr);

let inspectPass = inspect.status === 0;
const inspectSummary = { objects: "?", parts: "?", scripts: "?", suspicious: "?" };
if (inspectPass) {
	const grab = (re) => {
		const m = inspect.stdout.replace(/\r/g, "").match(re);
		return m ? m[1] : "?";
	};
	inspectSummary.objects = grab(/Objects\s*:\s*([\d,]+)/);
	inspectSummary.parts = grab(/Total base parts:\s*([\d,]+)/);
	inspectSummary.scripts = grab(/Total scripts:\s*([\d,]+)/);
	inspectSummary.zero = grab(/Scripts with 0 lines[^:]*:\s*(\d+)/);
	inspectSummary.nan = grab(/Parts with NaN or infinite size:\s*(\d+)/);
	inspectSummary.dups = grab(/Duplicate names in the same parent:\s*(\d+)/);
}

// ----- 2. R15 rig check (55 units + 6 guardians: part names, joints, sizes, height, GLB, fallback) -----
section("2/5  check_r15.mjs  (static R15 check for 55 units + 6 guardians)");
const r15 = run(process.execPath || "node", [join("..", "tools", "unitpipe", "check_r15.mjs")]);
const r15Out = (r15.stdout + "\n" + r15.stderr).replace(/\r/g, "");
for (const line of r15Out.split("\n")) {
	if (line.startsWith("FAIL") || line.startsWith("R15 CHECK:")) console.log(line);
}
const r15Pass = r15.status === 0 && /R15 CHECK:.*-> PASS/.test(r15Out);
if (!r15Pass && r15.error) console.log(`check_r15 could not run: ${r15.error.message}`);

// ----- 3. Spec match check (built models vs specs: colours + accessory lists) -----
section("3/5  check_spec_match.mjs  (spec colours + accessory lists vs built models)");
const specMatch = run(process.execPath || "node", [join("..", "tools", "unitpipe", "check_spec_match.mjs")]);
const specOut = (specMatch.stdout + "\n" + specMatch.stderr).replace(/\r/g, "");
for (const line of specOut.split("\n")) {
	if (line.startsWith("FAIL") || line.startsWith("SPEC MATCH:")) console.log(line);
}
const specMatchPass = specMatch.status === 0 && /SPEC MATCH:.*-> PASS/.test(specOut);
if (!specMatchPass && specMatch.error) console.log(`check_spec_match could not run: ${specMatch.error.message}`);

// ----- 4. Lune logic tests -----
section("4/5  Lune logic tests  (run_tests, movement_vfx_tests, audio_tests, gui_tests, guardian_tests, savedata_tests, r15_tests, balance_tests, propinsert_tests, perf_tests)");
const TEST_FILES = [
	join("tests", "run_tests.luau"),
	join("tests", "movement_vfx_tests.luau"),
	join("tests", "audio_tests.luau"),
	join("tests", "gui_tests.luau"),
	join("tests", "guardian_tests.luau"),
	join("tests", "savedata_tests.luau"),
	join("tests", "r15_tests.luau"),
	join("tests", "balance_tests.luau"),
	join("tests", "propinsert_tests.luau"),
	join("tests", "perf_tests.luau"),
];
let testsPass = true;
let passedTotal = 0;
let failedTotal = 0;
let countTotal = 0;
for (const file of TEST_FILES) {
	const res = run("lune", ["run", file]);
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
		testsPass = false;
	}
	if (res.status !== 0 || !m || Number(m[2]) !== 0) {
		testsPass = false;
	}
	if (res.status !== 0 && res.stderr) process.stderr.write(res.stderr);
}
if (countTotal !== passedTotal + failedTotal) {
	testsPass = false;
}
const testCounts = `${passedTotal} passed, ${failedTotal} failed, ${countTotal} total`;

// ----- 5. Selene -----
section("5/5  Selene  (extracted/ sources)");
const selene = run("selene", ["extracted"]);
const seleneOut = (selene.stdout + "\n" + selene.stderr).replace(/\r/g, "");
process.stdout.write(seleneOut.trimEnd() + "\n");
const errorsM = seleneOut.match(/(\d+) errors/);
const warningsM = seleneOut.match(/(\d+) warnings/);
const parseM = seleneOut.match(/(\d+) parse errors/);
const seleneErrors = errorsM ? Number(errorsM[1]) : selene.status === 0 ? 0 : 1;
const seleneWarnings = warningsM ? Number(warningsM[1]) : 0;
const seleneParse = parseM ? Number(parseM[1]) : 0;
const selenePass = seleneErrors === 0 && seleneParse === 0;

// ----- Summary -----
section("VERIFY SUMMARY");
function status(pass) {
	return pass ? "PASS" : "FAIL";
}
console.log(`inspect_place : ${status(inspectPass)}  objects=${inspectSummary.objects}, parts=${inspectSummary.parts}, scripts=${inspectSummary.scripts}`);
console.log(`  suspicious  : zero-line scripts=${inspectSummary.zero}, duplicate groups=${inspectSummary.dups}, NaN-size parts=${inspectSummary.nan}`);
console.log(`R15 rigs      : ${status(r15Pass)}  55 units + 6 guardians, 16 standard R15 parts + 15 joints each, official R15 clips`);
console.log(`Spec match    : ${status(specMatchPass)}  55 units + 6 guardians: spec colours (hair, skin, outfit, glow) and accessory lists match the built models`);
console.log(`Lune tests    : ${status(testsPass)}  ${testCounts}`);
console.log(`Selene        : ${status(selenePass)}  ${seleneErrors} errors, ${seleneWarnings} warnings, ${seleneParse} parse errors (place scripts are not rewritten)`);
const overall = inspectPass && r15Pass && specMatchPass && testsPass && selenePass;
console.log("");
console.log(`OVERALL: ${status(overall)}`);
process.exit(overall ? 0 : 1);
