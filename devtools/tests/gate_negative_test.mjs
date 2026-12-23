// gate_negative_test.mjs: proves the gate can fail.
// Deliberately breaks invariants (a script copy with a changed hash, a missing/extra copy,
// a new type error, a new unformatted file, and a skipped check) and asserts that the gate
// logic catches each one. A gate that cannot fail proves nothing.
// Run from devtools/: node tests/gate_negative_test.mjs

import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, unlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
	checkPlaybookSources,
	compareExports,
	compareFormat,
	compareTypeErrors,
	finalStatus,
	formatStaleReport,
	parseLuauDiagnostics,
	parseStyluaCheck,
	parseTypeBaseline,
	skippedNotPassed,
} from "../gate_lib.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const EXTRACTED = join(DEVTOOLS, "extracted");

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

const scratch = mkdtempSync(join(tmpdir(), "steam-gate-selftest-"));
try {
	const freshDir = join(scratch, "fresh");
	mkdirSync(freshDir);
	const extract = spawnSync("lune", ["run", "extract_scripts.luau", "../Place1.rbxl", freshDir], {
		cwd: DEVTOOLS,
		encoding: "utf8",
	});
	const freshFiles =
		extract.status === 0
			? readdirSync(freshDir)
					.filter((name) => name.endsWith(".luau"))
					.sort()
			: [];

	test("control: a fresh export matches an identical copy", () => {
		assert(extract.error === undefined, `lune could not run: ${extract.error ? extract.error.message : ""}`);
		assert(extract.status === 0, `lune extract failed: ${(extract.stderr || "").trim()}`);
		assert(freshFiles.length > 0, "extract wrote no scripts");
		const compare = compareExports(freshDir, freshDir);
		assert(compare.ok, "identical folders must compare clean");
		assert(finalStatus({ ran: true, pass: compare.ok }) === "PASS", "clean compare must be PASS");
	});

	test("negative: a script copy with a changed hash is caught as stale", () => {
		const tamperedDir = join(scratch, "tampered");
		cpSync(freshDir, tamperedDir, { recursive: true });
		assert(freshFiles.length > 0, "no scripts to tamper with");
		const victim = freshFiles.find((name) => name.includes("GameLogic")) || freshFiles[0];
		const victimPath = join(tamperedDir, victim);
		writeFileSync(victimPath, `${readFileSync(victimPath, "utf8")}\n-- negative test: changed hash\n`);
		const compare = compareExports(freshDir, tamperedDir);
		assert(!compare.ok, "a changed script copy must make the freshness check fail");
		assert(compare.changed.length === 1, `expected 1 changed script, got ${compare.changed.length}`);
		assert(compare.changed[0].name === victim, `changed script not named: ${compare.changed[0].name}`);
		const report = formatStaleReport(compare).join("\n");
		assert(report.includes("STALE") && report.includes(victim), "stale report must name the stale script");
		assert(report.includes("Place1.rbxl"), "stale report must name the place source");
		assert(finalStatus({ ran: true, pass: compare.ok }) === "FAIL", "gate status must be FAIL for a stale script");
	});

	test("negative: a missing script copy is caught", () => {
		const missingDir = join(scratch, "missing");
		cpSync(freshDir, missingDir, { recursive: true });
		assert(freshFiles.length > 0, "no scripts to remove");
		const victim = freshFiles[0];
		unlinkSync(join(missingDir, victim));
		const compare = compareExports(freshDir, missingDir);
		assert(!compare.ok, "a missing script copy must make the freshness check fail");
		assert(compare.missing.some((entry) => entry.name === victim), "missing script not named");
		assert(formatStaleReport(compare).some((line) => line.includes("MISSING") && line.includes(victim)), "missing report");
	});

	test("negative: an extra stale script copy is caught", () => {
		const extraDir = join(scratch, "extra");
		cpSync(freshDir, extraDir, { recursive: true });
		const ghost = "ReplicatedStorage.NegativeTestGhost.luau";
		writeFileSync(join(extraDir, ghost), "-- negative test: script is not in the place\n");
		const compare = compareExports(freshDir, extraDir);
		assert(!compare.ok, "an extra script copy must make the freshness check fail");
		assert(compare.extra.some((entry) => entry.name === ghost), "extra script not named");
		assert(formatStaleReport(compare).some((line) => line.includes("EXTRA") && line.includes(ghost)), "extra report");
	});

	test("negative: a skipped or unrun check is never a pass", () => {
		assert(finalStatus({ ran: false, pass: true }) === "FAIL", "ran=false, pass=true must be FAIL");
		assert(finalStatus({ ran: false, pass: false }) === "FAIL", "ran=false, pass=false must be FAIL");
		assert(finalStatus({ ran: true, pass: false }) === "FAIL", "ran=true, pass=false must be FAIL");
		assert(finalStatus({ ran: true, pass: true }) === "PASS", "ran=true, pass=true must be PASS");
		const message = skippedNotPassed("types", "luau-lsp not found");
		assert(message.includes("SKIPPED is not PASS"), "skip message must say skipped is not passed");
	});

	test("negative: a new type error is caught, warnings do not fail", () => {
		const sample = [
			"extracted/ReplicatedStorage.SaveLogic.luau(10,5): TypeError: Expected this to be 'number', but got 'string'",
			"extracted/ReplicatedStorage.SaveLogic.luau(12,3): LocalUnused: Variable 'unused' is never used; prefix with '_' to silence",
			"extracted/StarterGui.Hud.HudClient.luau(92,2): TypeError: Code is too complex to typecheck! Consider simplifying the code around this area",
			"extracted/ReplicatedStorage.GameLogic.luau(4,18): TypeError: Unknown require: game/ReplicatedStorage/CardData; ",
			"\t * key not found",
		].join("\n");
		const parsed = parseLuauDiagnostics(sample);
		assert(parsed.errors.length === 2, `expected 2 errors, got ${parsed.errors.length}`);
		assert(parsed.warnings.length === 1, `expected 1 warning, got ${parsed.warnings.length}`);
		assert(parsed.complexityNotes.length === 1, `expected 1 solver-limit note, got ${parsed.complexityNotes.length}`);
		const baseline = parseTypeBaseline(
			[
				JSON.stringify({ file: "ReplicatedStorage.SaveLogic.luau", kind: "TypeError", message: "Expected this to be 'number', but got 'string'" }),
				JSON.stringify({ file: "ReplicatedStorage.GameLogic.luau", kind: "TypeError", message: "Unknown require: game/ReplicatedStorage/CardData; * key not found" }),
			].join("\n"),
		);
		const compare = compareTypeErrors(parsed.errors, baseline);
		assert(compare.newErrors.length === 0, "known baseline errors must not fail");
		assert(compare.knownCount === 2, `expected 2 known errors, got ${compare.knownCount}`);
		const broken = parsed.errors.slice(0, 1).concat({
			file: "ReplicatedStorage.SaveLogic.luau",
			line: 99,
			column: 1,
			kind: "TypeError",
			message: "Expected this to be 'boolean', but got 'string'",
		});
		const brokenCompare = compareTypeErrors(broken, baseline);
		assert(brokenCompare.newErrors.length === 1, "a new type error must be caught");
		assert(finalStatus({ ran: true, pass: brokenCompare.newErrors.length === 0 }) === "FAIL", "new error must fail gate");
	});

	test("negative: a new unformatted file is caught, known files are listed", () => {
		const sample = [
			"Diff in extracted/ReplicatedStorage.GameLogic.luau:",
			"1 1 | local x = 1",
			"Diff in extracted/ReplicatedStorage.UnitCatalog.luau:",
			"1 1 | local y = 2",
		].join("\n");
		const parsed = parseStyluaCheck(sample);
		assert(parsed.files.length === 2, `expected 2 unformatted files, got ${parsed.files.length}`);
		assert(parsed.files.includes("ReplicatedStorage.UnitCatalog.luau"), "unformatted file not parsed");
		const baseline = new Set(["ReplicatedStorage.GameLogic.luau"]);
		const compare = compareFormat(parsed.files, baseline);
		assert(compare.newFiles.length === 1 && compare.newFiles[0] === "ReplicatedStorage.UnitCatalog.luau", "new unformatted file must be caught");
		assert(compare.fixedFiles.length === 0, "no fixed baseline files expected");
		assert(finalStatus({ ran: true, pass: compare.newFiles.length === 0 }) === "FAIL", "new unformatted file must fail gate");
	});

	test("control: a playbook rule with a source link passes", () => {
		const sample = [
			"## 1. Rules",
			"",
			"**AG-99 · A rule with a source.**",
			"- Why: because.",
			"- Source: [Example](https://example.com/docs)",
			"",
		].join("\n");
		const result = checkPlaybookSources(sample, DEVTOOLS);
		assert(result.count === 1, `expected 1 rule, got ${result.count}`);
		assert(result.missing.length === 0, "a rule with an https source link must pass");
	});

	test("negative: a playbook rule with no source line is caught", () => {
		const sample = [
			"## 1. Rules",
			"",
			"**AG-98 · A rule with no source.**",
			"- Why: because.",
			"",
			"**AG-99 · The next rule is fine.**",
			"- Source: [Example](https://example.com/docs)",
			"",
		].join("\n");
		const result = checkPlaybookSources(sample, DEVTOOLS);
		assert(result.count === 2, `expected 2 rules, got ${result.count}`);
		assert(result.missing.length === 1 && result.missing[0].id === "AG-98", "the unsourced rule must be caught");
	});

	test("negative: a source line with no link, or a dead local link, is caught", () => {
		const sample = [
			"**ART-97 · Prose is not a link.**",
			"- Source: trust me",
			"",
			"**ART-98 · A local source must exist.**",
			"- Source: [missing file](no_such_playbook_source_file.md)",
			"",
			"**ART-99 · An existing local source passes.**",
			"- Source: [playbook](ROBLOX_PLAYBOOK.md)",
			"",
		].join("\n");
		const result = checkPlaybookSources(sample, join(DEVTOOLS, "..", "docs"));
		assert(result.count === 3, `expected 3 rules, got ${result.count}`);
		assert(result.missing.length === 2, `expected 2 missing, got ${result.missing.length}`);
		assert(
			result.missing.some((rule) => rule.id === "ART-97") && result.missing.some((rule) => rule.id === "ART-98"),
			"both bad rules must be caught",
		);
		assert(!result.missing.some((rule) => rule.id === "ART-99"), "the existing local link must pass");
	});
} finally {
	rmSync(scratch, { recursive: true, force: true });
}

console.log(`GATE NEGATIVE TESTS: ${passed} passed, ${failed} failed, ${passed + failed} total`);
process.exit(failed === 0 && passed > 0 ? 0 : 1);
