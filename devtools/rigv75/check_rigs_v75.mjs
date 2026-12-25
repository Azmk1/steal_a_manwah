#!/usr/bin/env node
// check_rigs_v75.mjs: 0.75.0 R15 rig audit gate check (headless, no Roblox Studio).
//
// Proves every character rig in Place1.rbxl is a standard Roblox R15 rig:
//   - 55 unit modules + 6 guardian modules from the place manifests, their legacy R15
//     modules, their fallback modules, the 3 Studio Assistant helper NPCs and every other
//     ServerStorage Unit_/Guardian_ module in the place scripts (fresh export of Place1.rbxl).
//   - Every module: Humanoid RigType R15, the 16 standard R15 part names (HumanoidRootPart +
//     15 body parts), the 15 canonical Motor6D joint names in the standard R15 parent -> child
//     hierarchy, Animator, no R6 body part names and no renamed joints. Generated R15 modules
//     also must have canonical C0/C1, sizes and rest centres at their rig scale.
//   - Saved instances in Place1.rbxl (Lune scan): no R6 Humanoid, no R6 six-part rig, no
//     non-standard joint, every saved Humanoid is R15 with the 16 R15 parts.
//   - Player character setup: AvatarSettings has no R6/PlayerChoice override (Roblox default
//     is R15), StarterCharacterScripts carries no non-R15 rig, no place script sets R6.
//
// Run from devtools/: node rigv75/check_rigs_v75.mjs
// Negative test:     node tests/rig_v75_negative_test.mjs
// Env/args: --extracted <dir> (default devtools/extracted), --scan <json> (default: Lune scan
// of Place1.rbxl), --place <rbxl> (for the Lune scan), --json (machine summary).

import { spawnSync } from "node:child_process";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
	R15_JOINTS,
	R15_PARTS,
	R15_ANIMATIONS,
	scaledRig,
} from "../../tools/unitpipe/lib/r15_rig.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const ROOT = resolve(DEVTOOLS, "..");

const R6_PART_NAMES = new Set(["Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg"]);
const R15_SET = new Set(R15_PARTS);
const EXPECTED_JOINTS = new Map(R15_JOINTS.map((j) => [j.part1, j]));
const CANONICAL_JOINT_NAMES = new Set(R15_JOINTS.map((j) => j.name));

function parseArgs(argv) {
	const opts = { extracted: join(DEVTOOLS, "extracted"), scan: null, place: join(ROOT, "Place1.rbxl"), json: false };
	for (let i = 0; i < argv.length; i++) {
		if (argv[i] === "--extracted" && argv[i + 1]) opts.extracted = resolve(argv[++i]);
		else if (argv[i] === "--scan" && argv[i + 1]) opts.scan = resolve(argv[++i]);
		else if (argv[i] === "--place" && argv[i + 1]) opts.place = resolve(argv[++i]);
		else if (argv[i] === "--json") opts.json = true;
	}
	return opts;
}

function parseVec(text) {
	return text.split(",").map((v) => Number(v.trim()));
}
const near = (a, b, tol) => Math.abs(a - b) <= tol;

function parseClips(text) {
	const clips = {};
	for (const part of text.split(",")) {
		const m = part.match(/(\w+)\s*=\s*"(\d+)"/);
		if (m) clips[m[1]] = m[2];
	}
	return clips;
}

export function readUnitEntries(src) {
	const out = [];
	const re = /\["(p\d+-\d+)"\] = \{\s*modelAssetId = "(\d+)",\s*rigType = "R15",\s*animations = \{([^}]*)\},\s*fallback = \{ modelAssetId = "(\d+)", animations = \{([^}]*)\} \},\s*(?:legacy = \{ modelAssetId = "(\d+)", rigType = "R15", animations = \{([^}]*)\} \},\s*)?\},/g;
	let m;
	while ((m = re.exec(src))) {
		out.push({
			card: m[1],
			modelAssetId: m[2],
			animations: parseClips(m[3]),
			fallbackId: m[4],
			fallbackAnims: parseClips(m[5]),
			legacyId: m[6] ?? null,
			legacyAnims: m[7] ? parseClips(m[7]) : null,
		});
	}
	return out;
}

export function readGuardianEntries(src) {
	const out = [];
	for (const m of src.matchAll(/\n\t(p\d) = \{\n([\s\S]*?)\n\t\},(?=\n)/g)) {
		const body = m[2];
		const g = body.match(/guardian = \{([\s\S]*?)\n\t\t\},\n\t\tpack = \{/);
		if (!g) continue;
		const gb = g[1];
		const id = gb.match(/modelAssetId = "(\d+)"/);
		const scaleM = gb.match(/scale = ([\d.]+)/);
		const anims = gb.match(/animations = \{([\s\S]*?)\}/);
		const fb = gb.match(/fallback = \{\s*modelAssetId = "(\d+)",\s*animations = \{([\s\S]*?)\},\s*\}/);
		const lg = gb.match(/legacy = \{\s*modelAssetId = "(\d+)",\s*rigType = "R15",\s*scale = [\d.]+,\s*animations = \{([\s\S]*?)\},\s*\}/);
		const zoneM = body.match(/zone = (\d+)/);
		const kindM = gb.match(/name = "([^"]+)"/) || body.match(/name = "([^"]+)"/);
		out.push({
			pack: m[1],
			zone: zoneM ? Number(zoneM[1]) : null,
			name: kindM ? kindM[1] : m[1],
			modelAssetId: id ? id[1] : null,
			scale: scaleM ? Number(scaleM[1]) : 1,
			animations: anims ? parseClips(anims[1]) : {},
			fallbackId: fb ? fb[1] : null,
			fallbackAnims: fb ? parseClips(fb[2]) : {},
			legacyId: lg ? lg[1] : null,
			legacyAnims: lg ? parseClips(lg[2]) : null,
			isR15: gb.includes('rigType = "R15"'),
		});
	}
	return out;
}

export function readHelperEntries(src) {
	const out = [];
	for (const m of src.matchAll(/helper_\w+ = \{([\s\S]*?)\n\t\},/g)) {
		const body = m[1];
		const nameM = body.match(/name = "([^"]+)"/);
		const idM = body.match(/modelAssetId = "(\d+)"/);
		const modM = body.match(/moduleName = "([^"]+)"/);
		const animsM = body.match(/animations = \{([^}]*)\}/);
		if (!idM) continue;
		out.push({
			key: m[0].split(" =")[0].trim(),
			name: nameM ? nameM[1] : m[0].split(" =")[0].trim(),
			modelAssetId: idM[1],
			moduleName: modM ? modM[1] : `Unit_${idM[1]}`,
			animations: animsM ? parseClips(animsM[1]) : {},
		});
	}
	return out;
}

// Parse one generated Unit_/Guardian_ module source. Returns parts, clips, format and errors.
export function inspectModuleSource(fileName, src) {
	const errors = [];
	const generated = src.includes("--r15") || src.includes("standard Roblox R15 rig");
	const unitpipeOld = src.includes("unitpipe/import_unit.mjs");
	const parts = [];
	const rowRe = /^\t+\{ name = "([^"]+)", parent = (nil|"[^"]+"), joint = (nil|"[^"]+"), size = \{ ([^}]+) \}, center = \{ ([^}]+) \}, pivot = \{ ([^}]+) \}(?:, c0 = (nil|\{[^}]+\}), c1 = (nil|\{[^}]+\}))? \},$/gm;
	let m;
	while ((m = rowRe.exec(src))) {
		const partsMatch = m[3] === "nil" ? null : m[3].slice(1, -1);
		parts.push({
			name: m[1],
			parent: m[2] === "nil" ? null : m[2].slice(1, -1),
			joint: partsMatch,
			size: parseVec(m[4]),
			center: parseVec(m[5]),
			pivot: parseVec(m[6]),
			c0: m[7] === undefined || m[7] === "nil" ? null : parseVec(m[7].slice(1, -1)),
			c1: m[8] === undefined || m[8] === "nil" ? null : parseVec(m[8].slice(1, -1)),
		});
	}
	if (!generated && !unitpipeOld) errors.push("unknown module format (neither generated R15 nor unitpipe)");
	if (parts.length !== R15_PARTS.length) errors.push(`${parts.length} body parts declared, expected ${R15_PARTS.length}`);
	const byName = new Map();
	for (const p of parts) {
		if (byName.has(p.name)) errors.push(`duplicate part ${p.name}`);
		byName.set(p.name, p);
		if (R6_PART_NAMES.has(p.name)) errors.push(`R6 part name left in rig: ${p.name}`);
		if (!R15_SET.has(p.name)) errors.push(`unexpected non-R15 part: ${p.name}`);
	}
	for (const name of R15_PARTS) {
		if (!byName.has(name)) errors.push(`missing R15 part ${name}`);
	}
	const seenJoints = new Set();
	for (const p of parts) {
		if (p.name === "HumanoidRootPart") {
			if (p.parent !== null || p.joint !== null) errors.push("HumanoidRootPart must have no parent or joint");
			continue;
		}
		const exp = EXPECTED_JOINTS.get(p.name);
		if (!exp) continue;
		if (p.parent !== exp.part0) errors.push(`${p.name} parent is ${p.parent}, expected ${exp.part0}`);
		if (p.joint !== exp.name) errors.push(`${p.name} joint is ${p.joint}, expected ${exp.name} (renamed or missing joint)`);
		seenJoints.add(p.joint);
		if (p.joint && !CANONICAL_JOINT_NAMES.has(p.joint)) errors.push(`non-standard joint name ${p.joint}`);
	}
	for (const j of R15_JOINTS) {
		if (!seenJoints.has(j.name)) errors.push(`missing R15 joint ${j.name}`);
	}
	if (seenJoints.size !== R15_JOINTS.length) errors.push(`${seenJoints.size} distinct R15 joints, expected ${R15_JOINTS.length}`);

	let scale = 1;
	const scaleM = src.match(/scale = ([\d.]+)/);
	if (scaleM) scale = Number(scaleM[1]);
	if (!src.includes("HumanoidRigType.R15")) errors.push("module does not set Humanoid.RigType = R15");
	if (/HumanoidRigType\.R6/.test(src)) errors.push("module sets Humanoid.RigType = R6");
	if (!src.includes('Instance.new("Animator")')) errors.push("module does not create an Animator");

	if (generated) {
		const expected = scaledRig(scale);
		const tol = 0.002 * scale + 1e-4;
		for (const exp of expected) {
			const p = byName.get(exp.name);
			if (!p) continue;
			if (!p.size.every((v, i) => near(v, exp.size[i], tol))) errors.push(`${exp.name} size ${JSON.stringify(p.size)} != standard R15 ${JSON.stringify(exp.size)}`);
			if (!p.center.every((v, i) => near(v, exp.center[i], tol))) errors.push(`${exp.name} centre ${JSON.stringify(p.center)} != standard R15 ${JSON.stringify(exp.center)}`);
			if (exp.c0) {
				if (!p.c0 || !p.c0.every((v, i) => near(v, exp.c0[i], tol))) errors.push(`${exp.name} ${exp.joint} C0 ${JSON.stringify(p.c0)} != canonical ${JSON.stringify(exp.c0)}`);
				if (!p.c1 || !p.c1.every((v, i) => near(v, exp.c1[i], tol))) errors.push(`${exp.name} ${exp.joint} C1 ${JSON.stringify(p.c1)} != canonical ${JSON.stringify(exp.c1)}`);
			}
		}
	}

	const clips = {};
	let cm;
	if (generated) {
		const animM = src.match(/animations = \{([^}]*)\}/);
		if (animM) Object.assign(clips, parseClips(animM[1]));
	} else {
		const clipRe = /(\w+) = \{ assetId = "(\d+)"/g;
		while ((cm = clipRe.exec(src))) clips[cm[1]] = cm[2];
	}
	return { fileName, generated, unitpipeOld, scale, parts, clips, errors };
}

export function scanPlace(placePath) {
	const lune = existsSync(join(process.env.HOME || "", ".rokit", "bin", "lune"))
		? join(process.env.HOME || "", ".rokit", "bin", "lune")
		: "lune";
	const res = spawnSync(lune, ["run", join("rigv75", "scan_place_rigs.luau"), placePath], {
		cwd: DEVTOOLS,
		env: { ...process.env, RIG_SCAN_PLACE: placePath },
		encoding: "utf8",
		timeout: 120_000,
		maxBuffer: 64 * 1024 * 1024,
	});
	if (res.error || res.status !== 0) {
		throw new Error(`Lune rig scan failed: ${res.error ? res.error.message : (res.stderr || `exit ${res.status}`).split("\n")[0]}`);
	}
	const line = (res.stdout || "").trim().split("\n").filter((l) => l.trim().startsWith("{")).pop();
	if (!line) throw new Error("Lune rig scan printed no JSON");
	return JSON.parse(line);
}

export function runAudit(opts) {
	const failures = [];
	const fail = (label, msg) => failures.push(`${label}: ${msg}`);
	const extracted = opts.extracted;
	const list = (name) => {
		const p = join(extracted, name);
		if (!existsSync(p)) {
			fail(name, "missing extracted file");
			return "";
		}
		return readFileSync(p, "utf8").replace(/\r/g, "");
	};

	const unitManifest = list("ServerStorage.UnitManifest.luau");
	const guardianManifest = list("ServerStorage.GuardianManifest.luau");
	const propManifest = list("ServerStorage.PropManifest.luau");
	const units = readUnitEntries(unitManifest);
	const guardians = readGuardianEntries(guardianManifest);
	const helpers = readHelperEntries(propManifest);
	if (units.length !== 55) fail("UnitManifest", `expected 55 R15 unit entries, found ${units.length}`);
	if (guardians.length !== 6) fail("GuardianManifest", `expected 6 R15 guardian entries, found ${guardians.length}`);
	if (helpers.length !== 3) fail("PropManifest", `expected 3 animated helper entries, found ${helpers.length}`);

	const roles = new Map();
	const addRole = (id, role) => {
		if (!id) return;
		if (!roles.has(id)) roles.set(id, []);
		if (!roles.get(id).includes(role)) roles.get(id).push(role);
	};
	for (const u of units) {
		addRole(u.modelAssetId, `${u.card}:active`);
		addRole(u.fallbackId, `${u.card}:fallback`);
		addRole(u.legacyId, `${u.card}:legacy`);
		if (!u.legacyId) fail(`unit ${u.card}`, "manifest legacy R15 model id missing");
		for (const clip of ["idle", "walk", "run"]) {
			if (u.animations[clip] !== R15_ANIMATIONS[clip]) fail(`unit ${u.card}`, `${clip} clip ${u.animations[clip]} != official R15 ${R15_ANIMATIONS[clip]}`);
		}
	}
	for (const g of guardians) {
		addRole(g.modelAssetId, `${g.pack}:guardian-active`);
		addRole(g.fallbackId, `${g.pack}:guardian-fallback`);
		addRole(g.legacyId, `${g.pack}:guardian-legacy`);
		for (const clip of ["idle", "walk", "run"]) {
			if (g.animations[clip] !== R15_ANIMATIONS[clip]) fail(`guardian ${g.pack}`, `${clip} clip ${g.animations[clip]} != official R15 ${R15_ANIMATIONS[clip]}`);
		}
		if (!g.isR15) fail(`guardian ${g.pack}`, "manifest entry is not rigType R15");
		if (!g.legacyId) fail(`guardian ${g.pack}`, "manifest legacy R15 model id missing");
	}
	for (const h of helpers) addRole(h.modelAssetId, "prop-helper");

	const files = readdirSync(extracted).filter((f) => /^ServerStorage\.(Unit|Guardian)_\d+\.luau$/.test(f)).sort();
	const modules = [];
	const moduleById = new Map();
	for (const f of files) {
		const src = readFileSync(join(extracted, f), "utf8").replace(/\r/g, "");
		const info = inspectModuleSource(f, src);
		const id = (f.match(/_(\d+)\.luau$/) || [])[1];
		info.id = id;
		info.fileName = f;
		info.roles = roles.get(id) || ["unreferenced"];
		modules.push(info);
		moduleById.set(id, info);
	}
	for (const info of modules) {
		if (info.errors.length) {
			const label = `${info.roles[0]} ${info.fileName}`;
			for (const e of info.errors.slice(0, 8)) fail(label, e);
			if (info.errors.length > 8) fail(label, `... and ${info.errors.length - 8} more R15 failures`);
		}
	}
	for (const u of units) {
		for (const [kind, id] of [["active", u.modelAssetId], ["fallback", u.fallbackId], ["legacy", u.legacyId]]) {
			if (!id) continue;
			if (!moduleById.has(id)) fail(`unit ${u.card}`, `missing ${kind} module Unit_${id} in Place1.rbxl scripts`);
		}
	}
	for (const g of guardians) {
		for (const [kind, id] of [["active", g.modelAssetId], ["fallback", g.fallbackId], ["legacy", g.legacyId]]) {
			if (!id) continue;
			if (!moduleById.has(id)) fail(`guardian ${g.pack}`, `missing ${kind} module Guardian_${id} in Place1.rbxl scripts`);
		}
	}
	for (const h of helpers) {
		if (!moduleById.has(h.modelAssetId)) fail(`helper ${h.name}`, `missing module ${h.moduleName} in Place1.rbxl scripts`);
	}

	// Saved instances in Place1.rbxl.
	const scan = opts.scan;
	if (!scan) fail("place scan", "no place scan data (Lune scan failed or fixture missing)");
	else {
		const savedRigs = Array.isArray(scan.savedRigs) ? scan.savedRigs : [];
		for (const rig of savedRigs) {
			const label = `saved rig ${rig.path || rig.name || "?"}`;
			if (!rig.hasHumanoid) fail(label, "model has R6/non-standard body parts or joints and no Humanoid");
			const rt = String(rig.rigType || "");
			if (!rt.includes("R15") || rt.includes("R6")) fail(label, `Humanoid RigType is ${rt || "missing"}, expected R15`);
			if (Number(rig.r6Parts || 0) > 0) fail(label, `has R6 body parts: ${(rig.r6PartNames || []).join(", ")}`);
			const names = Array.isArray(rig.r15PartNames) ? rig.r15PartNames : [];
			const unique = new Set(names);
			const missing = R15_PARTS.filter((n) => !unique.has(n));
			if (unique.size !== 16 || missing.length) fail(label, `R15 parts ${unique.size}/16${missing.length ? `, missing ${missing.join(", ")}` : ""}`);
			const joints = Array.isArray(rig.joints) ? rig.joints : [];
			const jointByChild = new Map(joints.map((j) => [j.part1, j]));
			for (const j of R15_JOINTS) {
				const got = jointByChild.get(j.part1);
				if (!got) fail(label, `missing Motor6D joint ${j.name} (${j.part0}->${j.part1})`);
				else if (got.name !== j.name || got.part0 !== j.part0) fail(label, `joint ${got.name} (${got.part0}->${got.part1}) is not standard ${j.name} (${j.part0}->${j.part1})`);
			}
			if (joints.length !== R15_JOINTS.length) fail(label, `${joints.length} joints, expected ${R15_JOINTS.length}`);
		}
		for (const h of Array.isArray(scan.savedHumanoids) ? scan.savedHumanoids : []) {
			const rt = String(h.rigType || "");
			if (!rt.includes("R15") || rt.includes("R6")) fail(`saved Humanoid ${h.path || "?"}`, `RigType is ${rt || "missing"}, expected R15`);
		}
		const av = scan.avatarSettings || {};
		const overrides = String(av.serializedOverrides || "");
		if (/R6|PlayerChoice/i.test(overrides)) fail("player character setup", `AvatarSettings overrides force a non-R15 choice: ${overrides.slice(0, 80)}`);
		const scs = scan.starterCharacterScripts || {};
		for (const h of Array.isArray(scs.humanoids) ? scs.humanoids : []) {
			const rt = String(h.rigType || "");
			if (!rt.includes("R15") || rt.includes("R6")) fail("player character setup", `StarterCharacterScripts Humanoid RigType is ${rt || "missing"}`);
		}
		const legacy = scan.legacyTemplate || {};
		if (legacy.present && Number(legacy.humanoidsR6 || 0) > 0) {
			fail("ServerStorage.LegacyTemplate", `still holds ${legacy.humanoidsR6} R6 Humanoid rigs`);
		}
	}

	// No place script may set an R6 rig.
	for (const f of readdirSync(extracted).filter((n) => n.endsWith(".luau")).sort()) {
		const src = readFileSync(join(extracted, f), "utf8");
		const lines = src.split(/\r?\n/);
		for (let i = 0; i < lines.length; i++) {
			const code = lines[i].replace(/--.*$/, "");
			if (/HumanoidRigType\.R6|GameAvatarType\.R6/.test(code)) {
				fail(`script ${f}`, `line ${i + 1} sets an R6 rig: ${code.trim().slice(0, 80)}`);
			}
			if (/(?:newPart|part)\(\s*"(?:Torso|Left Arm|Right Arm|Left Leg|Right Leg)"|joint\(\s*"RootJoint"/.test(code)) {
				fail(`script ${f}`, `line ${i + 1} builds an R6 part/joint: ${code.trim().slice(0, 80)}`);
			}
		}
	}

	return { failures, modules, units, guardians, helpers, scan };
}

const isMain = process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
	const opts = parseArgs(process.argv.slice(2));
	let scan = null;
	if (opts.scan && existsSync(opts.scan)) {
		scan = JSON.parse(readFileSync(opts.scan, "utf8"));
	} else if (!opts.scan) {
		try {
			scan = scanPlace(opts.place);
		} catch (err) {
			console.log(`FAIL place scan: ${err.message}`);
		}
	}
	const result = runAudit({ ...opts, scan });
	for (const f of result.failures) console.log(`FAIL ${f}`);
	const savedCount = scan && Array.isArray(scan.savedRigs) ? scan.savedRigs.length : 0;
	const r6Saved = scan && Array.isArray(scan.savedRigs) ? scan.savedRigs.filter((r) => String(r.rigType || "").includes("R6") || Number(r.r6Parts || 0) > 0).length : 0;
	if (opts.json) {
		console.log(JSON.stringify({
			failures: result.failures.length,
			modules: result.modules.length,
			units: result.units.length,
			guardians: result.guardians.length,
			helpers: result.helpers.length,
			savedRigs: savedCount,
			r6Saved,
			pass: result.failures.length === 0,
		}));
	}
	const pass = result.failures.length === 0;
	console.log(
		`RIG AUDIT V75: ${pass ? "PASS" : "FAIL"} modules=${result.modules.length} units=${result.units.length} guardians=${result.guardians.length} helpers=${result.helpers.length} savedRigs=${savedCount} r6Rigs=${r6Saved} failures=${result.failures.length}`,
	);
	process.exit(pass ? 0 : 1);
}
