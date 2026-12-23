// verify.mjs: one-command headless check for Steal a Manhwa Pack.
// Runs inspect_place.py, the Lune logic tests, and Selene on extracted sources.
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
section("1/3  inspect_place.py  (read-only place report)");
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

// ----- 2. Lune logic tests -----
section("2/3  Lune logic tests  (tests/run_tests.luau)");
const tests = run("lune", ["run", join("tests", "run_tests.luau")]);
if (tests.stdout) {
	// Keep the log readable: show failures and the last summary lines.
	const lines = tests.stdout.replace(/\r/g, "").split("\n");
	const failedLines = lines.filter((l) => l.startsWith("FAIL") || l.startsWith("  FAILED"));
	for (const l of failedLines) console.log(l);
	console.log(`(${lines.filter((l) => l.startsWith("PASS")).length} PASS lines omitted)`);
	for (const l of lines.filter((l) => l.startsWith("LUNE TESTS"))) console.log(l);
}
if (tests.stderr) process.stderr.write(tests.stderr);

const testsPass = tests.status === 0;
let testCounts = "?";
const tm = tests.stdout.replace(/\r/g, "").match(/LUNE TESTS:\s*(\d+ passed,\s*\d+ failed,\s*\d+ total)/);
if (tm) testCounts = tm[1];

// ----- 3. Selene -----
section("3/3  Selene  (extracted/ sources)");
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
console.log(`Lune tests    : ${status(testsPass)}  ${testCounts}`);
console.log(`Selene        : ${status(selenePass)}  ${seleneErrors} errors, ${seleneWarnings} warnings, ${seleneParse} parse errors (place scripts are not rewritten)`);
const overall = inspectPass && testsPass && selenePass;
console.log("");
console.log(`OVERALL: ${status(overall)}`);
process.exit(overall ? 0 : 1);
