// r15acc_v76_negative_test.mjs: proves the 0.78.0 R15 Accessories gate (61 characters) can fail.
// Copies all 55 unit + 6 guardian modules, registry, build.json and GLBs into a scratch folder,
// proves the clean copy passes, then injects one broken character at a time (unit and guardian):
//   1. canonical joint renamed (Neck)
//   2. canonical joint C0 changed
//   3. Humanoid RigType changed from R15 to R6
//   4. standard R15 body part removed (Head)
//   5. accessory host is not a valid R15 part (Spine)
//   6. accessory is welded to HumanoidRootPart
//   7. accessory weld WeldConstraint is replaced (not welded)
//   8. accessory triangle count over the 3,000 accessory-only budget
//   9. module swaps the accessory weld target away from the declared host
//   14..18. guardian failures: renamed joint, over-budget accessory, missing guardian_roar clip,
//            bad accessory host and replaced accessory weld
// Run from devtools/: node tests/r15acc_v76_negative_test.mjs
import { spawnSync } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const REPO = resolve(DEVTOOLS, "..");
const CHECKER = join(DEVTOOLS, "r15acc76", "check_accessories_v76.mjs");
const REGISTRY_SRC = join(REPO, "blender", "r15_accessories_v78.json");
const EXTRACTED_SRC = join(DEVTOOLS, "extracted");
const BUILD_ROOTS = [join(REPO, "blender", "units_v77"), join(REPO, "blender", "units_v76")];
const GUARDIAN_BUILD_ROOT = join(REPO, "guardians", "out_v78");
const STAGE2_IDS_SRC = join(REPO, "devtools", "qcunitv81", "asset_ids_v81_stage2.json");
const STAGE2_MODELS_SRC = join(REPO, "devtools", "qcunitv81", "models");

let passed = 0;
let failed = 0;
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
function assert(cond, msg) {
	if (!cond) throw new Error(msg);
}

const registry = JSON.parse(readFileSync(REGISTRY_SRC, "utf8"));
const cards = registry.converted;
const guardianIds = registry.convertedGuardians;
const stage2Ids = JSON.parse(readFileSync(STAGE2_IDS_SRC, "utf8"));
const stage2GuardianIds = new Set((stage2Ids.guardianItems || []).map((item) => item.id));

function makeFixture() {
	const root = mkdtempSync(join(tmpdir(), "r15acc76-"));
	const extracted = join(root, "extracted");
	const build = join(root, "units_v76");
	const guardianBuild = join(root, "guardians_v78");
	const stage2Models = join(root, "stage2_models");
	mkdirSync(extracted, { recursive: true });
	mkdirSync(stage2Models, { recursive: true });
	for (const item of [...(stage2Ids.items || []), ...(stage2Ids.guardianItems || [])]) {
		const srcDir = join(STAGE2_MODELS_SRC, item.id);
		if (!existsSync(srcDir)) continue;
		mkdirSync(join(stage2Models, item.id), { recursive: true });
		for (const name of ["build.json", `${item.id}.glb`]) {
			if (existsSync(join(srcDir, name))) copyFileSync(join(srcDir, name), join(stage2Models, item.id, name));
		}
	}
	for (const name of ["ServerStorage.UnitManifest.luau", "ServerStorage.AnimCatalog.luau", "ServerScriptService.HatchServer.luau", "ServerStorage.GuardianManifest.luau", "ServerScriptService.GameServer.luau", "ReplicatedStorage.GuardianCatalog.luau"]) {
		copyFileSync(join(EXTRACTED_SRC, name), join(extracted, name));
	}
	for (const card of cards) {
		const rec = registry.units[card];
		const modName = `ServerStorage.Unit_${rec.modelAssetId}.luau`;
		copyFileSync(join(EXTRACTED_SRC, modName), join(extracted, modName));
		const buildSrc = BUILD_ROOTS.find((root) => existsSync(join(root, card, "build.json")));
		assert(buildSrc, `missing build dir for ${card}`);
		mkdirSync(join(build, card), { recursive: true });
		copyFileSync(join(buildSrc, card, "build.json"), join(build, card, "build.json"));
		if (existsSync(join(buildSrc, card, `${card}.glb`))) {
			copyFileSync(join(buildSrc, card, `${card}.glb`), join(build, card, `${card}.glb`));
		}
	}
	for (const gid of guardianIds) {
		const rec = registry.guardians[gid];
		const modName = `ServerStorage.Guardian_${rec.modelAssetId}.luau`;
		copyFileSync(join(EXTRACTED_SRC, modName), join(extracted, modName));
		mkdirSync(join(guardianBuild, gid), { recursive: true });
		copyFileSync(join(GUARDIAN_BUILD_ROOT, gid, "build.json"), join(guardianBuild, gid, "build.json"));
		copyFileSync(join(GUARDIAN_BUILD_ROOT, gid, `${gid}.glb`), join(guardianBuild, gid, `${gid}.glb`));
	}
	const regFile = join(root, "registry.json");
	writeFileSync(regFile, JSON.stringify(registry, null, 2));
	return { root, extracted, build, guardianBuild, stage2Models, regFile };
}

function runChecker(fx) {
	const res = spawnSync(
		process.execPath,
		[CHECKER, "--extracted", fx.extracted, "--registry", fx.regFile, "--build-root", fx.build, "--guardian-build-root", fx.guardianBuild, "--stage2-models", fx.stage2Models],
		{ cwd: DEVTOOLS, encoding: "utf8", timeout: 60_000, maxBuffer: 8 * 1024 * 1024 }
	);
	return { status: res.status, out: `${res.stdout || ""}\n${res.stderr || ""}` };
}

function mutate(card, fn, file = null) {
	const fx = makeFixture();
	const rec = registry.units[card];
	const modFile = join(fx.extracted, `ServerStorage.Unit_${rec.modelAssetId}.luau`);
	const target = file === "build" ? join(fx.build, card, "build.json") : file === "registry" ? fx.regFile : file === "anim" ? join(fx.extracted, "ServerStorage.AnimCatalog.luau") : modFile;
	const text = readFileSync(target, "utf8");
	const next = fn(text, fx, card, rec);
	assert(next !== text, `mutation did not change ${target}`);
	writeFileSync(target, next);
	return fx;
}

function mutateGuardian(gid, fn, file = "module") {
	const fx = makeFixture();
	const rec = registry.guardians[gid];
	const target = file === "build" ? join(stage2GuardianIds.has(gid) ? fx.stage2Models : fx.guardianBuild, gid, "build.json") : file === "manifest" ? join(fx.extracted, "ServerStorage.GuardianManifest.luau") : file === "registry" ? fx.regFile : join(fx.extracted, `ServerStorage.Guardian_${rec.modelAssetId}.luau`);
	const text = readFileSync(target, "utf8");
	const next = fn(text, fx, gid, rec);
	assert(next !== text, `mutation did not change ${target}`);
	writeFileSync(target, next);
	return fx;
}

function expectFail(fx, needle, label) {
	const res = runChecker(fx);
	try {
		assert(res.status === 1, `expected exit 1, got ${res.status}; output: ${res.out.trim().split("\n").slice(-3).join(" | ")}`);
		assert(res.out.includes("R15 ACCESSORIES: FAIL"), "expected R15 ACCESSORIES: FAIL summary");
		assert(res.out.includes(needle), `expected failure to name "${needle}"; output: ${res.out.trim().split("\n").slice(-5).join(" | ")}`);
	} finally {
		rmSync(fx.root, { recursive: true, force: true });
	}
}

const clean = makeFixture();
test("clean copy of all 61 characters (55 units + 6 guardians) passes the gate", () => {
	const res = runChecker(clean);
	assert(res.status === 0, `clean fixture failed: ${res.out.trim().split("\n").slice(-4).join(" | ")}`);
	assert(/R15 ACCESSORIES: PASS \(55 converted units \+ 6 guardians = 61 characters/.test(res.out), "expected PASS summary for 61 characters");
});
rmSync(clean.root, { recursive: true, force: true });

test("negative 1: renamed canonical joint fails", () => {
	const fx = mutate("p1-01", (t) => t.replace('joint = "Neck"', 'joint = "NeckRenamed"'));
	expectFail(fx, "not canonical Neck", "renamed joint");
});

test("negative 2: changed canonical joint C0 fails", () => {
	const fx = mutate("p1-02", (t) => t.replace(/(joint = "Neck"[^\n]*c0 = \{ 0, )0\.849/, "$10.9"));
	expectFail(fx, "C0", "changed C0");
});

test("negative 3: Humanoid RigType R6 fails", () => {
	const fx = mutate("p1-03", (t) => t.replace("Enum.HumanoidRigType.R15", "Enum.HumanoidRigType.R6"));
	expectFail(fx, "Humanoid is not RigType R15", "R6 rig");
});

test("negative 4: missing standard R15 Head part fails", () => {
	const fx = mutate("p1-04", (t) => t.replace(/^\t\{ name = "Head",.*\n/m, ""));
	expectFail(fx, "standard R15 part Head is missing", "missing Head");
});

test("negative 5: accessory host not a valid R15 part fails", () => {
	const fx = mutate("p1-05", (t) => t.replace('{ name = "Acc_Head_Hair", host = "Head",', '{ name = "Acc_Head_Hair", host = "Spine",'));
	expectFail(fx, "host Spine is not a valid R15 part", "bad host");
});

test("negative 6: accessory welded to HumanoidRootPart fails", () => {
	const fx = mutate("p1-06", (t) => t.replace('{ name = "Acc_Head_Face", host = "Head",', '{ name = "Acc_Head_Face", host = "HumanoidRootPart",'));
	expectFail(fx, "welded to HumanoidRootPart", "root weld");
});

test("negative 7: accessory not welded with WeldConstraint fails", () => {
	const fx = mutate("p1-07", (t) => t.replace('Instance.new("WeldConstraint")', 'Instance.new("ManualWeld")'));
	expectFail(fx, "WeldConstraint", "no WeldConstraint");
});

test("negative 8: accessory triangle count over 3,000 fails", () => {
	const fx = mutate(
		"p1-08",
		(t) => {
			const b = JSON.parse(t);
			b.accessory_triangles = 3001;
			b.triangles = 3001 + b.body_triangles;
			return JSON.stringify(b, null, 2);
		},
		"build"
	);
	expectFail(fx, "exceed the 3000 budget", "over budget");
});

test("negative 9: weld target not driven by declared host fails", () => {
	const fx = mutate("p1-09", (t) => t.replace("local host = parts[a.host]", "local host = parts.Head"));
	expectFail(fx, "host part lookup missing", "host weld target");
});

test("negative 10: missing custom R15 clip celebrate fails", () => {
	const fx = mutate("p2-01", (t) => t.replace("\tcelebrate = {", "\tcelebrate_missing = {"), "anim");
	expectFail(fx, "custom R15 clip celebrate", "missing celebrate clip");
});

test("negative 11: pack 4 unit renamed joint is checked, not only p1", () => {
	const fx = mutate("p4-09", (t) => t.replace('joint = "Neck"', 'joint = "NeckRenamed"'));
	expectFail(fx, "not canonical Neck", "pack 4 renamed joint");
});

test("negative 12: pack 6 accessory bad host is checked, not only p1", () => {
	const fx = mutate("p6-10", (t) => t.replace('{ name = "Acc_Head_Hair", host = "Head",', '{ name = "Acc_Head_Hair", host = "Spine",'));
	expectFail(fx, "host Spine is not a valid R15 part", "pack 6 bad host");
});

test("negative 14: guardian g2 renamed canonical joint fails", () => {
	const fx = mutateGuardian("g2", (t) => t.replace('joint = "Neck"', 'joint = "NeckRenamed"'));
	expectFail(fx, "not canonical Neck", "guardian renamed joint");
});

test("negative 15: guardian g4 accessory triangles over 3,000 fails", () => {
	const fx = mutateGuardian(
		"g4",
		(t) => {
			const b = JSON.parse(t);
			b.accessory_triangles = 3001;
			b.triangles = 3001 + b.body_triangles;
			return JSON.stringify(b, null, 2);
		},
		"build"
	);
	expectFail(fx, "exceed the 3000 budget", "guardian over budget");
});

test("negative 16: guardian g1 missing guardian_roar clip choice fails", () => {
	const fx = mutateGuardian("g1", (t) => t.replace("guardian_roar", "guardian_roar_missing"), "manifest");
	expectFail(fx, "guardian_roar", "guardian roar clip");
});

test("negative 17: guardian g6 bad accessory host fails", () => {
	const fx = mutateGuardian("g6", (t) => t.replace('{ name = "Acc_Head_Extras", host = "Head",', '{ name = "Acc_Head_Extras", host = "Spine",'));
	expectFail(fx, "host Spine is not a valid R15 part", "guardian bad host");
});

test("negative 18: guardian g5 accessory weld replaced fails", () => {
	const fx = mutateGuardian("g5", (t) => t.replace('Instance.new("WeldConstraint")', 'Instance.new("ManualWeld")'));
	expectFail(fx, "WeldConstraint", "guardian no WeldConstraint");
});

console.log(`\nR15ACC76 NEGATIVE TESTS: ${passed} passed, ${failed} failed, ${passed + failed} total`);
process.exit(failed === 0 ? 0 : 1);
