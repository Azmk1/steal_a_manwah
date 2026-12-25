// rig_v75_negative_test.mjs: proves the 0.75.0 R15 rig audit check can fail.
// Copies devtools/extracted to a scratch folder with a clean place-scan fixture, proves the
// clean copy passes, then injects one broken rig at a time (renamed joint, R6 Humanoid saved
// in the place, missing R15 part, RigType R6 in a module, R6 part builder in a script, player
// R6 override, dormant LegacyTemplate R6 rigs) and asserts the check fails and names it.
// Run from devtools/: node tests/rig_v75_negative_test.mjs
import { spawnSync } from "node:child_process";
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const CHECKER = join("rigv75", "check_rigs_v75.mjs");
const SRC_EXTRACTED = join(DEVTOOLS, "extracted");

function cleanScan() {
	return {
		place: "fixture.rbxl",
		totalInstances: 100,
		savedRigs: [],
		savedHumanoids: [],
		avatarSettings: { serializedOverrides: "" },
		starterCharacterScripts: { children: 0, humanoids: [] },
		legacyTemplate: { present: false, descendants: 0, humanoidsR6: 0, humanoidsR15: 0 },
	};
}

function runChecker(extracted, scanPath) {
	// Test fixture scan: no Lune needed, so this also proves the check is a plain file check.
	const res = spawnSync(process.execPath, [CHECKER, "--extracted", extracted, "--scan", scanPath], {
		cwd: DEVTOOLS,
		encoding: "utf8",
		timeout: 60_000,
		maxBuffer: 16 * 1024 * 1024,
	});
	return { status: res.status, out: `${res.stdout || ""}\n${res.stderr || ""}` };
}

let passed = 0;
let failed = 0;
let total = 0;
const failures = [];
function check(name, cond, detail) {
	total += 1;
	if (cond) {
		passed += 1;
		console.log(`PASS ${name}`);
	} else {
		failed += 1;
		failures.push(name);
		console.log(`FAIL ${name}${detail ? `: ${detail}` : ""}`);
	}
}

const root = mkdtempSync(join(tmpdir(), "rig-v75-neg-"));
try {
	const extracted = join(root, "extracted");
	cpSync(SRC_EXTRACTED, extracted, { recursive: true });
	const scanPath = join(root, "scan.json");
	const writeScan = (scan) => writeFileSync(scanPath, JSON.stringify(scan));
	const unitManifest = readFileSync(join(extracted, "ServerStorage.UnitManifest.luau"), "utf8");
	const activeId = unitManifest.match(/\["p1-01"\] = \{\s*modelAssetId = "(\d+)"/)?.[1];
	const activeFile = join(extracted, `ServerStorage.Unit_${activeId}.luau`);

	// Control: clean copy passes.
	writeScan(cleanScan());
	let res = runChecker(extracted, scanPath);
	check("clean fixture passes", res.status === 0 && /RIG AUDIT V75: PASS/.test(res.out), res.out.slice(-300));

	// 1. Renamed joint in an active unit module.
	const originalUnit = readFileSync(activeFile, "utf8");
	writeFileSync(activeFile, originalUnit.replace('joint = "Root"', 'joint = "RootJoint"'));
	res = runChecker(extracted, scanPath);
	check(
		"renamed joint fails the audit",
		res.status !== 0 && /FAIL/.test(res.out) && /RootJoint|Root/.test(res.out),
		res.out.slice(-400),
	);
	writeFileSync(activeFile, originalUnit);

	// 2. R6 Humanoid rig saved in the place.
	const scanR6 = cleanScan();
	scanR6.savedRigs.push({
		path: "Workspace.BrokenR6Rig",
		name: "BrokenR6Rig",
		hasHumanoid: true,
		rigType: "Enum.HumanoidRigType.R6",
		r15Parts: 0,
		r6Parts: 5,
		r15PartNames: [],
		r6PartNames: ["Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg"],
		joints: [{ name: "RootJoint", part0: "HumanoidRootPart", part1: "Torso" }],
	});
	scanR6.savedHumanoids.push({ path: "Workspace.BrokenR6Rig.Humanoid", rigType: "Enum.HumanoidRigType.R6" });
	writeScan(scanR6);
	res = runChecker(extracted, scanPath);
	check(
		"R6 saved rig fails the audit",
		res.status !== 0 && /Enum\.HumanoidRigType\.R6/.test(res.out) && /BrokenR6Rig/.test(res.out),
		res.out.slice(-400),
	);

	// 3. Missing R15 part (Head renamed to R6 Torso).
	writeScan(cleanScan());
	writeFileSync(activeFile, originalUnit.replace('name = "Head"', 'name = "Torso"'));
	res = runChecker(extracted, scanPath);
	check(
		"missing R15 part and R6 part name fails",
		res.status !== 0 && /missing R15 part Head/.test(res.out) && /R6 part name left in rig: Torso/.test(res.out),
		res.out.slice(-400),
	);
	writeFileSync(activeFile, originalUnit);

	// 4. Module sets Humanoid RigType R6.
	writeFileSync(activeFile, originalUnit.replace("HumanoidRigType.R15", "HumanoidRigType.R6"));
	res = runChecker(extracted, scanPath);
	check(
		"module RigType R6 fails",
		res.status !== 0 && /HumanoidRigType\.R6|RigType = R6/.test(res.out),
		res.out.slice(-400),
	);
	writeFileSync(activeFile, originalUnit);

	// 5. Script builds an R6 part/joint rig.
	const scriptFile = join(extracted, "ServerScriptService.HatchServer.luau");
	const originalScript = readFileSync(scriptFile, "utf8");
	writeFileSync(scriptFile, `${originalScript}\nlocal function newPart(name, a, b, c, d) end\nnewPart("Torso")\n`);
	res = runChecker(extracted, scanPath);
	check(
		"R6 part builder in a script fails",
		res.status !== 0 && /builds an R6 part\/joint/.test(res.out),
		res.out.slice(-400),
	);
	writeFileSync(scriptFile, originalScript);

	// 6. Player setup forces R6.
	const scanPlayer = cleanScan();
	scanPlayer.avatarSettings.serializedOverrides = '{"AvatarBodyRules":{"AvatarType":"GameAvatarType.R6"}}';
	writeScan(scanPlayer);
	res = runChecker(extracted, scanPath);
	check(
		"player R6 override fails",
		res.status !== 0 && /player character setup/.test(res.out),
		res.out.slice(-400),
	);

	// 7. Dormant LegacyTemplate still holds R6 rigs.
	const scanLegacy = cleanScan();
	scanLegacy.legacyTemplate = { present: true, descendants: 100, humanoidsR6: 31, humanoidsR15: 20 };
	writeScan(scanLegacy);
	res = runChecker(extracted, scanPath);
	check(
		"LegacyTemplate R6 rigs fail",
		res.status !== 0 && /ServerStorage\.LegacyTemplate/.test(res.out),
		res.out.slice(-400),
	);
} finally {
	rmSync(root, { recursive: true, force: true });
}

console.log(`RIG AUDIT V75 NEGATIVE: ${failed === 0 ? "PASS" : "FAIL"} ${passed} passed, ${failed} failed, ${total} total`);
if (failed > 0) {
	console.log(`FAILED: ${failures.join(", ")}`);
	process.exit(1);
}
