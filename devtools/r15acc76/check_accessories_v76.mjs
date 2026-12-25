// check_accessories_v76.mjs: headless gate for the 0.78.0 R15 Base Plus Accessories characters (all 61).
// Covers the 55 units (0.77.0) AND the 6 guardians (0.78.0 Guardian Accessories Pass).
//
// Proves that every converted character (units p1-01..p6-10 and guardians g1..g6, registry
// blender/r15_accessories_v78.json):
//   - has the standard Roblox R15 body: exactly the 16 R15 parts and 15 canonical Motor6D joints
//     (Root, Waist, Neck, LeftShoulder, LeftElbow, LeftWrist, RightShoulder, RightElbow, RightWrist,
//     LeftHip, LeftKnee, LeftAnkle, RightHip, RightKnee, RightAnkle) with canonical parents and C0/C1,
//     R15 part sizes and rest centres, Humanoid RigType R15, Animator and official idle/walk/run clips;
//   - has every accessory (Acc_*) as its own mesh, listed with a valid R15 host part, and welded to that
//     host by WeldConstraint in the module's spawn builder;
//   - has accessory-only triangles <= 3,000, body triangles = 16 plain R15 boxes (192), and build.json,
//     registry, module and GLB node facts that agree.
// The body itself is never sculpted: rig rows must be the plain canonical R15 parts.
//
// Usage (from devtools/):
//   node r15acc76/check_accessories_v76.mjs [--extracted dir] [--registry file] [--build-root dir]
// Exits 0 only when all checks pass. Prints one line per unit and a summary.

import { existsSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
	R15_ANIMATIONS,
	R15_BODY_PARTS,
	R15_BY_NAME,
	R15_JOINTS,
	R15_PARTS,
	R15_SIZES,
} from "../../tools/unitpipe/lib/r15_rig.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const REPO = resolve(DEVTOOLS, "..");

function flag(name, dflt) {
	const args = process.argv.slice(2);
	const i = args.indexOf(name);
	return i >= 0 && args[i + 1] ? args[i + 1] : dflt;
}
const EXTRACTED = resolve(DEVTOOLS, flag("--extracted", "extracted"));
const REGISTRY = resolve(REPO, flag("--registry", "blender/r15_accessories_v78.json"));
const BUILD_ROOT = resolve(REPO, flag("--build-root", "blender/units_v77"));
const BUILD_ROOT_V76 = resolve(REPO, "blender/units_v76");
const GUARDIAN_BUILD_ROOT = resolve(REPO, flag("--guardian-build-root", "guardians/out_v78"));
const GUARDIAN_BUILD_ROOT_OLD = resolve(REPO, "guardians/out");
// 0.98.0 Unit Looks Stage 2: the 10 re-uploaded units validate against the new model build facts.
const STAGE2_IDS_FILE = join(DEVTOOLS, "qcunitv81/asset_ids_v81_stage2.json");
const STAGE2_MODELS = resolve(REPO, flag("--stage2-models", "devtools/qcunitv81/models"));
const stage2ByCard = new Map();
const stage2GuardianByGid = new Map();
if (existsSync(STAGE2_IDS_FILE)) {
	const stage2 = JSON.parse(readFileSync(STAGE2_IDS_FILE, "utf8"));
	for (const item of stage2.items || []) stage2ByCard.set(item.id, String(item.modelAssetId));
	// 0.99.0 Guardian Looks Stage 2: g6 and g4 validate against their new guardian build facts.
	for (const item of stage2.guardianItems || []) stage2GuardianByGid.set(item.id, String(item.modelAssetId));
}
function findBuildFile(card, name, kind = "unit", rec = null) {
	if (kind === "guardian") {
		if (rec && stage2GuardianByGid.get(card) === String(rec.modelAssetId)) {
			return join(STAGE2_MODELS, card, name);
		}
		const primary = join(GUARDIAN_BUILD_ROOT, card, name);
		if (existsSync(primary)) return primary;
		return join(GUARDIAN_BUILD_ROOT_OLD, card, name);
	}
	if (rec && stage2ByCard.get(card) === String(rec.modelAssetId)) {
		const stage2File = join(STAGE2_MODELS, card, name);
		if (existsSync(stage2File)) return stage2File;
	}
	const primary = join(BUILD_ROOT, card, name);
	if (existsSync(primary)) return primary;
	return join(BUILD_ROOT_V76, card, name);
}

const failures = [];
function fail(label, msg) {
	failures.push(`${label}: ${msg}`);
}
function near(a, b, tol) {
	return Math.abs(a - b) <= tol;
}
function nearVec(a, b, tol) {
	return Array.isArray(a) && a.length === b.length && a.every((v, i) => near(v, b[i], tol));
}
function parseVec(text) {
	return text.split(",").map((v) => Number(v.trim()));
}

const CANON_PARENT = Object.fromEntries(R15_JOINTS.map((j) => [j.part1, j.part0]));
const CANON_JOINT = Object.fromEntries(R15_JOINTS.map((j) => [j.part1, j]));
const BODY_TRI_EXPECTED = 192; // 16 plain R15 boxes x 12 triangles
const BUDGET = 3000;

function readModule(file, label) {
	if (!existsSync(file)) {
		fail(label, `missing module ${file}`);
		return null;
	}
	const src = readFileSync(file, "utf8").replace(/\r/g, "");
	const rig = [];
	const rowRe = /^\t\{ name = "([^"]+)", parent = (nil|"[^"]+"), joint = (nil|"[^"]+"), size = \{ ([^}]+) \}, center = \{ ([^}]+) \}, pivot = \{ ([^}]+) \}, c0 = (nil|\{[^}]+\}), c1 = (nil|\{[^}]+\}) \},$/gm;
	let m;
	while ((m = rowRe.exec(src))) {
		rig.push({
			name: m[1],
			parent: m[2] === "nil" ? null : m[2].slice(1, -1),
			joint: m[3] === "nil" ? null : m[3].slice(1, -1),
			size: parseVec(m[4]),
			center: parseVec(m[5]),
			pivot: parseVec(m[6]),
			c0: m[7] === "nil" ? null : parseVec(m[7].slice(1, -1)),
			c1: m[8] === "nil" ? null : parseVec(m[8].slice(1, -1)),
		});
	}
	const accessories = [];
	const accRe = /^\t\{ name = "([^"]+)", host = "([^"]+)", size = \{ ([^}]+) \}, center = \{ ([^}]+) \} \},$/gm;
	while ((m = accRe.exec(src))) {
		accessories.push({ name: m[1], host: m[2], size: parseVec(m[3]), center: parseVec(m[4]) });
	}
	const scaleM = src.match(/^(?:Unit|Guardian)\.scale = ([\d.]+)$/m);
	const idM = src.match(/^(?:Unit|Guardian)\.modelAssetId = "(\d+)"$/m);
	const clipsM = src.match(/^(?:Unit|Guardian)\.animations = \{ idle = "(\d+)", walk = "(\d+)", run = "(\d+)" \}$/m);
	return {
		src,
		rig,
		accessories,
		scale: scaleM ? Number(scaleM[1]) : 1,
		modelAssetId: idM ? idM[1] : null,
		animations: clipsM ? { idle: clipsM[1], walk: clipsM[2], run: clipsM[3] } : null,
	};
}

function checkUnit(kind, card, rec, registry) {
	const label = `${card} (${rec.modelAssetId || "?"})`;
	const prefix = kind === "guardian" ? "Guardian" : "Unit";
	const modFile = join(EXTRACTED, `ServerStorage.${prefix}_${rec.modelAssetId}.luau`);
	const mod = readModule(modFile, label);
	if (!mod) return;

	// --- Standard R15 body: exactly 16 canonical parts, no extras, no popped-out body geometry ---
	const rigNames = mod.rig.map((p) => p.name);
	const unique = new Set(rigNames);
	if (mod.rig.length !== 16 || unique.size !== 16) fail(label, `body has ${mod.rig.length} rig rows (${unique.size} unique), expected 16 standard R15 parts`);
	for (const p of R15_PARTS) {
		if (!unique.has(p)) fail(label, `standard R15 part ${p} is missing from the body rig`);
	}
	for (const name of rigNames) {
		if (!R15_PARTS.includes(name)) fail(label, `non-R15 body part ${name} is in the body rig`);
	}
	const scale = mod.scale;
	for (const row of mod.rig) {
		if (!R15_PARTS.includes(row.name)) continue;
		const canonical = R15_BY_NAME[row.name];
		const expParent = CANON_PARENT[row.name] ?? null;
		const expJoint = CANON_JOINT[row.name] ?? null;
		if (row.parent !== expParent) fail(label, `${row.name} parent ${row.parent} != canonical ${expParent}`);
		if (row.joint !== (expJoint ? expJoint.name : null)) fail(label, `${row.name} joint ${row.joint} is not canonical ${expJoint ? expJoint.name : "nil"}`);
		if (expJoint) {
			const c0 = expJoint.c0.map((v) => v * scale);
			const c1 = expJoint.c1.map((v) => v * scale);
			if (!nearVec(row.c0, c0, 0.002 * Math.max(1, scale))) fail(label, `${row.name} ${expJoint.name} C0 ${JSON.stringify(row.c0)} != canonical ${JSON.stringify(c0)}`);
			if (!nearVec(row.c1, c1, 0.002 * Math.max(1, scale))) fail(label, `${row.name} ${expJoint.name} C1 ${JSON.stringify(row.c1)} != canonical ${JSON.stringify(c1)}`);
		}
		if (!nearVec(row.size, R15_SIZES[row.name].map((v) => v * scale), 0.002)) fail(label, `${row.name} body box size ${JSON.stringify(row.size)} != standard R15 size ${JSON.stringify(R15_SIZES[row.name])}`);
		if (!nearVec(row.center, canonical.center.map((v) => v * scale), 0.002)) fail(label, `${row.name} rest centre ${JSON.stringify(row.center)} != canonical ${JSON.stringify(canonical.center)}`);
	}

	// --- Untouched canonical joint names: every one of the 15 must be present exactly once ---
	const rowJoints = mod.rig.map((p) => p.joint).filter(Boolean);
	for (const j of R15_JOINTS) {
		const count = rowJoints.filter((n) => n === j.name).length;
		if (count !== 1) fail(label, `canonical joint ${j.name} appears ${count} time(s), expected 1`);
	}
	if (rowJoints.length !== 15) fail(label, `body has ${rowJoints.length} joints, expected 15 canonical Motor6D joints`);
	if (!mod.src.includes("motor.Name = p.joint")) fail(label, "module does not create Motor6D joints from the canonical rig rows");
	if (!mod.src.includes("humanoid.RigType = Enum.HumanoidRigType.R15")) fail(label, "Humanoid is not RigType R15");
	if (!mod.src.includes('Instance.new("Animator")')) fail(label, "Animator is missing");
	for (const clip of ["idle", "walk", "run"]) {
		if (!mod.animations || mod.animations[clip] !== R15_ANIMATIONS[clip]) fail(label, `official R15 ${clip} clip is not ${R15_ANIMATIONS[clip]}`);
	}
	if (!mod.src.includes('anim.AnimationId = "rbxassetid://" .. assetId')) fail(label, "official R15 animation ids are not played through the Animator");
	if (mod.modelAssetId !== String(rec.modelAssetId)) fail(label, `module modelAssetId ${mod.modelAssetId} != registry ${rec.modelAssetId}`);

	// --- Accessories: own mesh, valid R15 host, welded to that host ---
	const accNames = mod.accessories.map((a) => a.name);
	const accUnique = new Set(accNames);
	if (mod.accessories.length === 0) fail(label, "no Acc_* accessory meshes found");
	if (accUnique.size !== mod.accessories.length) fail(label, "duplicate accessory names in the accessory table");
	const accHostByName = {};
	for (const a of mod.accessories) {
		if (!a.name.startsWith("Acc_")) fail(label, `accessory ${a.name} is not named Acc_*`);
		if (!R15_PARTS.includes(a.host)) {
			fail(label, `accessory ${a.name} host ${a.host} is not a valid R15 part`);
		} else if (!rigNames.includes(a.host)) {
			fail(label, `accessory ${a.name} host ${a.host} is missing from the body rig`);
		}
		if (a.host === "HumanoidRootPart") fail(label, `accessory ${a.name} is welded to HumanoidRootPart; weld it to an R15 body part`);
		if (!accHostByName[a.name]) accHostByName[a.name] = a.host;
	}
	// Every accessory must be welded by WeldConstraint to its declared host inside the accessory loop.
	const weldBlock = mod.src.match(/-- Acc_\* accessory parts: welded to their host R15 part\.[\s\S]*?^end$/m);
	if (!weldBlock) {
		fail(label, "accessory weld builder block is missing");
	} else {
		const wb = weldBlock[0];
		const need = [
			["accessory loop", /for _, a in ipairs\((?:UNIT|GUARDIAN)\.accessories\) do/],
			["accessory mesh lookup", /local acc = accParts\[a\.name\]/],
			["host part lookup", /local host = parts\[a\.host\]/],
			["host guard", /if host then/],
			["WeldConstraint", /Instance\.new\("WeldConstraint"\)/],
			["WeldConstraint Part0 = host", /weld\.Part0 = host/],
			["WeldConstraint Part1 = acc", /weld\.Part1 = acc/],
			["WeldConstraint parent = acc", /weld\.Parent = acc/],
		];
		for (const [what, re] of need) {
			if (!re.test(wb)) fail(label, `accessory weld block does not weld every accessory to its host (${what} missing)`);
		}
		if (!/acc\.Name = a\.name/.test(wb)) fail(label, "accessory weld block does not attach the named accessory mesh");
		if (!/acc\.Anchored = false/.test(wb)) fail(label, "accessory weld block leaves accessories anchored");
	}
	if (!/for _, a in ipairs\((?:UNIT|GUARDIAN)\.accessories\) do\n\t\tlocal acc = accParts\[a\.name\]/.test(mod.src)) {
		fail(label, "accessory spawn loop is missing; accessories would not follow the R15 host joint");
	}

	// --- Registry + build.json + GLB facts and the accessory-only triangle budget ---
	if (rec.module !== `ServerStorage/${prefix}_${rec.modelAssetId}.lua`) fail(label, `registry module ${rec.module} is not the active module`);
	if (kind === "unit" && registry.converted?.length !== 55) fail(label, `registry lists ${registry.converted?.length} converted units, expected 55`);
	if (kind === "guardian" && registry.convertedGuardians?.length !== 6) fail(label, `registry lists ${registry.convertedGuardians?.length} converted guardians, expected 6`);
	const regAcc = rec.accessories || [];
	if (regAcc.length !== mod.accessories.length) fail(label, `registry lists ${regAcc.length} accessories, module has ${mod.accessories.length}`);
	for (const a of mod.accessories) {
		const ra = regAcc.find((x) => x.name === a.name);
		if (!ra) fail(label, `registry is missing accessory ${a.name}`);
		else if (ra.host !== a.host) fail(label, `registry host for ${a.name} is ${ra.host}, module says ${a.host}`);
	}
	const buildFile = findBuildFile(card, "build.json", kind, rec);
	if (!existsSync(buildFile)) {
		fail(label, `missing build.json ${buildFile}`);
	} else {
		const b = JSON.parse(readFileSync(buildFile, "utf8"));
		const accTris = Number(b.accessory_triangles);
		const bodyTris = Number(b.body_triangles);
		const totalTris = Number(b.triangles);
		if (!(accTris > 0) || accTris > BUDGET) fail(label, `accessory triangles ${accTris} exceed the ${BUDGET} budget`);
		if (bodyTris !== BODY_TRI_EXPECTED) fail(label, `body triangles ${bodyTris} != ${BODY_TRI_EXPECTED} (16 plain R15 boxes)`);
		if (totalTris !== accTris + bodyTris) fail(label, `total triangles ${totalTris} != accessory ${accTris} + body ${bodyTris}`);
		if (b.within_budget !== true) fail(label, "build.json does not say within_budget");
		if (b.accessory_budget !== BUDGET) fail(label, `build.json accessory_budget ${b.accessory_budget} != ${BUDGET}`);
		if (Number(rec.accessoryTriangles) !== accTris) fail(label, `registry accessoryTriangles ${rec.accessoryTriangles} != build.json ${accTris}`);
		if (Number(rec.bodyTriangles) !== bodyTris) fail(label, `registry bodyTriangles ${rec.bodyTriangles} != build.json ${bodyTris}`);
		if (Number(rec.accessoryTriangles) > BUDGET) fail(label, `registry accessoryTriangles ${rec.accessoryTriangles} exceed ${BUDGET}`);
		if (b.parts !== 16 || b.bones !== 15) fail(label, `build.json parts/bones ${b.parts}/${b.bones} != 16/15`);
		const bAccNames = (b.accessories || []).map((a) => a.name);
		if (bAccNames.length !== accNames.length || bAccNames.some((n) => !accUnique.has(n))) fail(label, "build.json accessories do not match the module accessory list");
		for (const a of b.accessories || []) {
			if (accHostByName[a.name] !== a.host) fail(label, `build.json host for ${a.name} is ${a.host}, module says ${accHostByName[a.name]}`);
		}
		const partTris = b.part_tris || {};
		const bodySum = R15_PARTS.reduce((s, n) => s + Number(partTris[n] || 0), 0);
		if (bodySum !== BODY_TRI_EXPECTED) fail(label, `sum of the 16 body part triangles is ${bodySum}, expected ${BODY_TRI_EXPECTED}`);
		const accSum = accNames.reduce((s, n) => s + Number(partTris[n] || 0), 0);
		if (accSum !== accTris) fail(label, `sum of accessory part triangles ${accSum} != accessory_triangles ${accTris}`);
		const glb = b.glb || {};
		if (glb.body_parts !== 16) fail(label, `GLB body_parts ${glb.body_parts} != 16`);
		if (glb.accessories !== accNames.length) fail(label, `GLB accessories ${glb.accessories} != ${accNames.length}`);
		if (glb.node_names_ok !== true || (glb.missing_nodes || []).length > 0) fail(label, "GLB is missing R15 or accessory nodes");
		const glbFile = findBuildFile(card, `${card}.glb`, kind, rec);
		if (!existsSync(glbFile)) fail(label, `missing converted GLB ${glbFile}`);
	}
	// The converted character must be the active asset in the extracted manifest too.
	if (kind === "unit") {
		const manFile = join(EXTRACTED, "ServerStorage.UnitManifest.luau");
		if (existsSync(manFile)) {
			const man = readFileSync(manFile, "utf8");
			const entry = man.match(new RegExp(`\\["${card}"\\] = \\{\\s*modelAssetId = "(\\d+)"`));
			if (!entry) fail(label, "unit is missing from ServerStorage.UnitManifest");
			else if (entry[1] !== String(rec.modelAssetId)) fail(label, `UnitManifest active id ${entry[1]} != registry ${rec.modelAssetId}`);
		} else {
			fail(label, `missing extracted manifest ${manFile}`);
		}
	} else {
		// Guardian manifest: active model id and per-guardian roar/chase/carry clip choice unchanged.
		const manFile = join(EXTRACTED, "ServerStorage.GuardianManifest.luau");
		if (!existsSync(manFile)) {
			fail(label, `missing extracted manifest ${manFile}`);
		} else {
			const man = readFileSync(manFile, "utf8");
			const pack = `p${card.slice(1)}`;
			const blockM = man.match(new RegExp(`\\n\\t${pack} = \\{([\\s\\S]*?)\\n\\t\\},`));
			if (!blockM) fail(label, `guardian is missing from ServerStorage.GuardianManifest (${pack})`);
			else {
				const block = blockM[1];
				const activeM = block.match(/guardian = \{\s*modelAssetId = "(\d+)"/);
				if (!activeM) fail(label, `GuardianManifest ${pack} has no active guardian modelAssetId`);
				else if (activeM[1] !== String(rec.modelAssetId)) fail(label, `GuardianManifest active id ${activeM[1]} != registry ${rec.modelAssetId}`);
				const allowedClips = new Set(["guardian_roar", "guardian_carry", "run_fast"]);
				for (const slot of ["roar", "chase", "carry"]) {
					const cm = block.match(new RegExp(`${slot} = \\{ clip = "([^"]+)", speed = ([\\d.]+) \\}`));
					const want = rec.anim?.[slot];
					if (!cm) fail(label, `GuardianManifest ${pack} is missing the ${slot} clip choice`);
					else if (!want || cm[1] !== want.clip || !near(Number(cm[2]), Number(want.speed), 0.001)) {
						fail(label, `GuardianManifest ${pack} ${slot} clip ${cm[1]}@${cm[2]} != registry ${want?.clip}@${want?.speed}`);
					}
					if (!allowedClips.has(cm[1])) fail(label, `guardian ${slot} clip ${cm[1]} is not guardian_roar, guardian_carry or run_fast`);
				}
			}
		}
	}
}

function main() {
	let registry;
	try {
		registry = JSON.parse(readFileSync(REGISTRY, "utf8"));
	} catch (err) {
		console.error(`R15 ACCESSORIES: FAIL (cannot read registry ${REGISTRY}: ${err.message})`);
		process.exit(1);
	}
	if (registry.version !== "0.78.0" || registry.rigType !== "R15") fail("registry", `expected version 0.78.0 rigType R15, got ${registry.version} ${registry.rigType}`);
	if (registry.accessoryBudget !== BUDGET) fail("registry", `accessoryBudget ${registry.accessoryBudget} != ${BUDGET}`);
	const converted = registry.converted || [];
	const expected = [];
	for (let pack = 1; pack <= 6; pack++) {
		const count = pack === 6 ? 10 : 9;
		for (let i = 1; i <= count; i++) expected.push(`p${pack}-${String(i).padStart(2, "0")}`);
	}
	if (converted.join(",") !== expected.join(",")) fail("registry", `converted list must be all 55 units p1-01..p6-10 in order`);
	// Clips that drive R15 unit rigs: official idle/walk/run and the shared R15 custom action clips.
	const animFile = join(EXTRACTED, "ServerStorage.AnimCatalog.luau");
	const hatchFile = join(EXTRACTED, "ServerScriptService.HatchServer.luau");
	if (!existsSync(animFile)) fail("clips", "missing ServerStorage.AnimCatalog in extracted");
	else {
		const anim = readFileSync(animFile, "utf8");
		for (const clip of ["celebrate", "carry_card", "struggle_pull"]) {
			if (!new RegExp(`\\b${clip} = \\{`).test(anim)) fail("clips", `custom R15 clip ${clip} missing from AnimCatalog`);
			if (!new RegExp(`"${clip}"`).test(anim)) fail("clips", `custom R15 clip ${clip} not listed in AnimCatalog`);
		}
		const unitClips = anim.match(/AnimCatalog\.UnitClips\s*=\s*\{([^}]*)\}/);
		if (!unitClips || !["idle_breathe", "idle_look", "walk_bouncy", "run_fast", "celebrate", "carry_card", "struggle_pull"].every((n) => unitClips[1].includes(`"${n}"`))) {
			fail("clips", "AnimCatalog.UnitClips must load idle, walk, run, celebrate, carry and struggle clips on R15 units");
		}
	}
	if (!existsSync(hatchFile)) fail("clips", "missing ServerScriptService.HatchServer in extracted");
	else {
		const hatch = readFileSync(hatchFile, "utf8");
		if (!hatch.includes("R15AnimClips.load, hum, AnimCatalog.UnitClips") && !hatch.includes("R15AnimClips.load, spawned.humanoid, AnimCatalog.UnitClips")) {
			fail("clips", "HatchServer does not load AnimCatalog.UnitClips on R15 unit rigs");
		}
	}
	let totalAccTris = 0;
	let maxAccTris = 0;
	let totalAccCount = 0;
	for (const card of converted) {
		const rec = registry.units?.[card];
		if (!rec) {
			fail(card, "missing from registry units");
			continue;
		}
		const before = failures.length;
		checkUnit("unit", card, rec, registry);
		totalAccTris += Number(rec.accessoryTriangles) || 0;
		maxAccTris = Math.max(maxAccTris, Number(rec.accessoryTriangles) || 0);
		totalAccCount += rec.accessoryCount || 0;
		if (failures.length === before) {
			console.log(`PASS ${card} ${rec.modelAssetId}: 16 R15 parts, 15 canonical joints, ${rec.accessoryCount} welded accessories, ${rec.accessoryTriangles} accessory tris (body 192, total ${rec.totalTriangles})`);
		}
	}
	// --- Guardians g1..g6 (0.78.0 Guardian Accessories Pass) ---
	const gConverted = registry.convertedGuardians || [];
	if (gConverted.join(",") !== "g1,g2,g3,g4,g5,g6") fail("registry", "convertedGuardians list must be g1..g6 in order");
	// Guardian clips: AnimCatalog + GameServer keep guardian_roar, guardian_carry and run_fast on the R15 rig.
	if (existsSync(animFile)) {
		const anim = readFileSync(animFile, "utf8");
		const gc = anim.match(/AnimCatalog\.GuardianClips\s*=\s*\{([^}]*)\}/);
		if (!gc || !["run_fast", "guardian_roar", "guardian_carry"].every((n) => gc[1].includes(`"${n}"`))) {
			fail("clips", "AnimCatalog.GuardianClips must load run_fast, guardian_roar and guardian_carry on guardian rigs");
		}
	}
	const gsFile = join(EXTRACTED, "ServerScriptService.GameServer.luau");
	if (!existsSync(gsFile)) fail("clips", "missing ServerScriptService.GameServer in extracted");
	else {
		const gs = readFileSync(gsFile, "utf8");
		if (!gs.includes("GuardianCatalog.guardianAnimFor")) fail("clips", "GameServer does not pick the per-guardian roar/chase/carry clip");
		if (!gs.includes("R15AnimClips.load, hum, AnimCatalog.GuardianClips")) fail("clips", "GameServer does not load AnimCatalog.GuardianClips on guardian rigs");
	}
	let totalGuardianAccTris = 0;
	let maxGuardianAccTris = 0;
	let totalGuardianAccCount = 0;
	for (const gid of gConverted) {
		const rec = registry.guardians?.[gid];
		if (!rec) {
			fail(gid, "missing from registry guardians");
			continue;
		}
		const before = failures.length;
		checkUnit("guardian", gid, rec, registry);
		totalGuardianAccTris += Number(rec.accessoryTriangles) || 0;
		maxGuardianAccTris = Math.max(maxGuardianAccTris, Number(rec.accessoryTriangles) || 0);
		totalGuardianAccCount += rec.accessoryCount || 0;
		if (failures.length === before) {
			console.log(`PASS ${gid} ${rec.modelAssetId}: 16 R15 parts, 15 canonical joints, ${rec.accessoryCount} welded accessories, ${rec.accessoryTriangles} accessory tris (body 192, total ${rec.totalTriangles})`);
		}
	}
	for (const f of failures) console.log(`FAIL ${f}`);
	if (failures.length) {
		console.log(`R15 ACCESSORIES: FAIL (${failures.length} failure(s) across ${converted.length} converted units and ${gConverted.length} guardians)`);
		process.exit(1);
	}
	console.log(`R15 ACCESSORIES: PASS (${converted.length} converted units + ${gConverted.length} guardians = ${converted.length + gConverted.length} characters, 61 standard R15 bodies, units ${totalAccCount} accessories max ${maxAccTris}/${BUDGET}, guardians ${totalGuardianAccCount} accessories max ${maxGuardianAccTris}/${BUDGET} tris ${totalGuardianAccTris})`);
}

main();
