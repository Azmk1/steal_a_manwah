#!/usr/bin/env node
// check_r15.mjs: static R15 rig check for all 55 units and 6 guardians.
//
// Reads the committed manifests (blender/ServerStorage/UnitManifest.lua,
// blender/guardians/ServerStorage/GuardianManifest.lua) and every generated R15 module, plus the
// built GLB (blender/units/<card>/<card>.glb, blender/guardians/out/gN/gN.glb) and clips JSON when
// they are on disk. For each model it confirms:
//   - all 16 standard R15 part names (HumanoidRootPart + the 15 body parts), no missing / extra body parts
//   - the 15 standard R15 Motor6D joints with Roblox's canonical parent -> child and C0/C1 values
//   - standard R15 part sizes and rest centres times the rig scale, height and feet at y = 0
//   - Humanoid RigType R15, Animator, HipHeight, official R15 idle/walk/run animation ids
//   - the Acc_* accessory parts, and the legacy custom-rig fallback module on disk
//   - GLB nodes: all 16 R15 part names and all Acc_* accessory names are present, plus the GLB height
// Prints one line per model with its height and any missing part/joint, then a summary. Exit 1 on failure.
//
// Usage: node tools/unitpipe/check_r15.mjs [--no-glb]

import { existsSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  GUARDIAN_SCALE,
  R15_ANIMATIONS,
  R15_FEET_Y,
  R15_HEIGHT,
  R15_JOINTS,
  R15_PARTS,
  R15_SIZES,
  scaledRig,
} from './lib/r15_rig.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(HERE, '..', '..');
const args = new Set(process.argv.slice(2));
const checkGlb = !args.has('--no-glb');

const UNIT_MANIFEST = join(ROOT, 'blender', 'ServerStorage', 'UnitManifest.lua');
const GUARD_MANIFEST = join(ROOT, 'blender', 'guardians', 'ServerStorage', 'GuardianManifest.lua');
const UNIT_DIR = join(ROOT, 'blender', 'ServerStorage');
const GUARD_DIR = join(ROOT, 'blender', 'guardians', 'ServerStorage');

let failures = 0;
const fail = (label, msg) => {
  failures += 1;
  console.log(`FAIL ${label}: ${msg}`);
};

function parseVec(text) {
  return text.split(',').map((v) => Number(v.trim()));
}
const near = (a, b, tol) => Math.abs(a - b) <= tol;

// ----- Manifest readers -----
function readUnitEntries() {
  const src = readFileSync(UNIT_MANIFEST, 'utf8');
  const out = [];
  const re = /\["(p\d+-\d+)"\] = \{\s*modelAssetId = "(\d+)",\s*rigType = "R15",\s*animations = \{([^}]*)\},\s*fallback = \{ modelAssetId = "(\d+)", animations = \{([^}]*)\} \},\s*(?:legacy = \{ modelAssetId = "(\d+)", rigType = "R15", animations = \{([^}]*)\} \},\s*)?\},/g;
  let m;
  while ((m = re.exec(src))) {
    out.push({ id: m[1], modelAssetId: m[2], animations: parseClips(m[3]), fallbackId: m[4], fallbackAnims: parseClips(m[5]), legacyId: m[6] ?? null, legacyAnims: m[7] ? parseClips(m[7]) : null });
  }
  return out;
}

function parseClips(text) {
  const clips = {};
  for (const part of text.split(',')) {
    const m = part.match(/(\w+)\s*=\s*"(\d+)"/);
    if (m) clips[m[1]] = m[2];
  }
  return clips;
}

function readGuardianEntries() {
  const src = readFileSync(GUARD_MANIFEST, 'utf8');
  const out = [];
  for (const m of src.matchAll(/\n\t(p\d) = \{\n([\s\S]*?)\n\t\},(?=\n)/g)) {
    const packId = m[1];
    const body = m[2];
    const g = body.match(/guardian = \{([\s\S]*?)\n\t\t\},\n\t\tpack = \{/);
    if (!g) continue;
    const gb = g[1];
    const id = gb.match(/modelAssetId = "(\d+)"/);
    const scaleM = gb.match(/scale = ([\d.]+)/);
    const anims = gb.match(/animations = \{([\s\S]*?)\}/);
    const fb = gb.match(/fallback = \{\s*modelAssetId = "(\d+)",\s*animations = \{([\s\S]*?)\},\s*\}/);
    const lg = gb.match(/legacy = \{\s*modelAssetId = "(\d+)",\s*rigType = "R15",\s*scale = [\d.]+,\s*animations = \{([\s\S]*?)\},\s*\}/);
    const pack = body.match(/pack = \{\s*modelAssetId = "(\d+)"/);
    const zoneM = body.match(/zone = (\d+)/);
    out.push({
      id: zoneM ? `g${zoneM[1]}` : packId,
      modelAssetId: id ? id[1] : null,
      scale: scaleM ? Number(scaleM[1]) : 1,
      animations: anims ? parseClips(anims[1]) : {},
      fallbackId: fb ? fb[1] : null,
      fallbackAnims: fb ? parseClips(fb[2]) : {},
      legacyId: lg ? lg[1] : null,
      legacyAnims: lg ? parseClips(lg[2]) : null,
      packId: pack ? pack[1] : null,
      isR15: gb.includes('rigType = "R15"'),
    });
  }
  return out;
}

// ----- Module reader: the generated module's static rig table -----
function readModule(file, label) {
  if (!existsSync(file)) {
    fail(label, `missing module ${file}`);
    return null;
  }
  const src = readFileSync(file, 'utf8');
  const parts = [];
  const rowRe = /^\t\{ name = "([^"]+)", parent = (nil|"[^"]+"), joint = (nil|"[^"]+"), size = \{ ([^}]+) \}, center = \{ ([^}]+) \}, pivot = \{ ([^}]+) \}, c0 = (nil|\{[^}]+\}), c1 = (nil|\{[^}]+\}) \},$/gm;
  let m;
  while ((m = rowRe.exec(src))) {
    parts.push({
      name: m[1],
      parent: m[2] === 'nil' ? null : m[2].slice(1, -1),
      joint: m[3] === 'nil' ? null : m[3].slice(1, -1),
      size: parseVec(m[4]),
      center: parseVec(m[5]),
      pivot: parseVec(m[6]),
      c0: m[7] === 'nil' ? null : parseVec(m[7].slice(1, -1)),
      c1: m[8] === 'nil' ? null : parseVec(m[8].slice(1, -1)),
    });
  }
  const accessories = [];
  const accRe = /^\t\{ name = "(Acc_[^"]+)", host = "([^"]+)", size = \{ ([^}]+) \}, center = \{ ([^}]+) \} \},$/gm;
  while ((m = accRe.exec(src))) {
    accessories.push({ name: m[1], host: m[2], size: parseVec(m[3]), center: parseVec(m[4]) });
  }
  return { src, parts, accessories };
}

// ----- GLB reader: node names, triangles and vertical bounds from the mesh accessors -----
function readGlb(file) {
  const buf = readFileSync(file);
  if (buf.length < 20 || buf.toString('ascii', 0, 4) !== 'glTF') throw new Error('not a GLB file');
  const jsonLen = buf.readUInt32LE(12);
  const json = JSON.parse(buf.toString('utf8', 20, 20 + jsonLen));
  const nodes = (json.nodes ?? []).map((n) => n.name).filter(Boolean);
  let triangles = 0;
  let minY = Infinity;
  let maxY = -Infinity;
  // Each part is a mesh node with the part centre as its translation (vertices are local to the part).
  for (const node of json.nodes ?? []) {
    if (node.mesh === undefined) continue;
    const ty = node.translation?.[1] ?? 0;
    const sy = node.scale?.[1] ?? 1;
    for (const prim of json.meshes?.[node.mesh]?.primitives ?? []) {
      const pos = json.accessors?.[prim.attributes?.POSITION];
      if (prim.indices !== undefined) triangles += Math.floor((json.accessors?.[prim.indices]?.count ?? 0) / 3);
      if (pos?.min && pos?.max) {
        minY = Math.min(minY, ty + pos.min[1] * sy);
        maxY = Math.max(maxY, ty + pos.max[1] * sy);
      }
    }
  }
  return { nodes, triangles, minY, maxY };
}

function verifyModel(kind, entry, file, scale, glbPath, clipsPath) {
  const label = `${kind} ${entry.id} (${entry.modelAssetId})`;
  const mod = readModule(file, label);
  if (!mod) return;
  const expected = scaledRig(scale);
  const expHeight = R15_HEIGHT * scale;
  const expFeet = R15_FEET_Y * scale;
  const tol = 0.002 * scale + 1e-4;

  if (entry.isR15 === false) fail(label, 'manifest entry is not rigType = "R15"');
  for (const clip of ['idle', 'walk', 'run']) {
    if (entry.animations[clip] !== R15_ANIMATIONS[clip]) {
      fail(label, `${clip} clip is ${entry.animations[clip]}, expected official R15 ${R15_ANIMATIONS[clip]}`);
    }
    if (entry.fallbackAnims[clip] === undefined) fail(label, `fallback is missing the ${clip} clip`);
  }
  if (!/^\d+$/.test(entry.fallbackId ?? '')) fail(label, 'manifest fallback model id missing');
  if (!/^\d+$/.test(entry.legacyId ?? '')) fail(label, 'manifest legacy R15 model id missing');
  if (entry.legacyId && entry.legacyId === entry.modelAssetId) fail(label, 'legacy R15 model id equals the current model id');
  if (entry.legacyId && entry.legacyId === entry.fallbackId) fail(label, 'legacy R15 model id equals the custom-rig fallback id');
  if (!entry.packId && kind === 'guardian') fail(label, 'pack model id missing');

  // Part names.
  const byName = new Map(mod.parts.map((p) => [p.name, p]));
  const missingParts = R15_PARTS.filter((n) => !byName.has(n));
  const extraParts = mod.parts.filter((p) => !R15_PARTS.includes(p.name)).map((p) => p.name);
  if (missingParts.length) fail(label, `missing R15 parts: ${missingParts.join(', ')}`);
  if (extraParts.length) fail(label, `unexpected non-R15 body parts: ${extraParts.join(', ')}`);

  // Sizes, centres, parents, joints, C0/C1.
  const missingJoints = [];
  for (const exp of expected) {
    const p = byName.get(exp.name);
    if (!p) continue;
    if (p.parent !== exp.parent) fail(label, `${exp.name} parent is ${p.parent}, expected ${exp.parent}`);
    if (p.joint !== exp.joint) fail(label, `${exp.name} joint is ${p.joint}, expected ${exp.joint}`);
    if (!p.size.every((v, i) => near(v, exp.size[i], tol))) fail(label, `${exp.name} size ${JSON.stringify(p.size)} != standard ${JSON.stringify(exp.size.map((v) => +v.toFixed(4)))}`);
    if (!p.center.every((v, i) => near(v, exp.center[i], tol))) fail(label, `${exp.name} centre ${JSON.stringify(p.center)} != ${JSON.stringify(exp.center.map((v) => +v.toFixed(4)))}`);
    if (exp.c0) {
      if (!p.c0 || !p.c0.every((v, i) => near(v, exp.c0[i], tol))) fail(label, `${exp.name} ${exp.joint} C0 ${JSON.stringify(p.c0)} != canonical ${JSON.stringify(exp.c0)}`);
      if (!p.c1 || !p.c1.every((v, i) => near(v, exp.c1[i], tol))) fail(label, `${exp.name} ${exp.joint} C1 ${JSON.stringify(p.c1)} != canonical ${JSON.stringify(exp.c1)}`);
    }
  }
  const declaredJoints = mod.parts.filter((p) => p.joint).map((p) => p.joint);
  for (const j of R15_JOINTS) {
    if (!declaredJoints.includes(j.name)) missingJoints.push(j.name);
  }
  if (missingJoints.length) fail(label, `missing R15 joints: ${missingJoints.join(', ')}`);
  if (declaredJoints.length !== R15_JOINTS.length) fail(label, `${declaredJoints.length} joints declared, expected ${R15_JOINTS.length}`);

  // Height and feet from the rig table.
  let height = -Infinity;
  let feet = Infinity;
  for (const p of mod.parts) {
    if (!byName.has(p.name)) continue;
    height = Math.max(height, p.center[1] + p.size[1] / 2);
    feet = Math.min(feet, p.center[1] - p.size[1] / 2);
  }
  if (!near(height, expHeight, 0.006 * scale)) fail(label, `height ${height.toFixed(4)} != expected ${expHeight.toFixed(4)}`);
  if (!near(feet, expFeet, 0.006 * scale)) fail(label, `feet y ${feet.toFixed(4)} != expected ${expFeet.toFixed(4)}`);

  // Module source facts: R15 Humanoid, Animator, official clips, HipHeight, accessory welds.
  const need = [
    ['HumanoidRigType.R15', 'Humanoid RigType R15'],
    ['Instance.new("Animator")', 'Animator'],
    [`rbxassetid://${R15_ANIMATIONS.idle}`, 'idle animation id'],
    [`rbxassetid://${R15_ANIMATIONS.walk}`, 'walk animation id'],
    [`rbxassetid://${R15_ANIMATIONS.run}`, 'run animation id'],
    ['WeldConstraint', 'accessory weld'],
    [kind === 'guardian' ? 'kind = "guardian"' : 'kind = "unit"', 'module kind'],
  ];
  for (const [needle, what] of need) {
    if (!mod.src.includes(needle)) fail(label, `module is missing ${what} (${needle})`);
  }
  const hip = Number((mod.src.match(/hipHeight = ([\d.]+)/) ?? [])[1]);
  const expHip = 2.1924 * scale;
  if (!near(hip, expHip, 0.002 * scale)) fail(label, `hipHeight ${hip} != ${expHip.toFixed(4)}`);

  // Accessories.
  if (mod.accessories.length === 0) fail(label, 'no Acc_* accessory parts found in the module');
  for (const a of mod.accessories) {
    if (!R15_PARTS.includes(a.host)) fail(label, `accessory ${a.name} has bad host ${a.host}`);
  }

  // Legacy fallback module + full-detail R15 legacy module on disk.
  const fbFile = join(kind === 'guardian' ? GUARD_DIR : UNIT_DIR, `${kind === 'guardian' ? 'Guardian' : 'Unit'}_${entry.fallbackId}.lua`);
  if (!existsSync(fbFile)) fail(label, `legacy fallback module missing: ${fbFile}`);
  const legacyFile = join(kind === 'guardian' ? GUARD_DIR : UNIT_DIR, `${kind === 'guardian' ? 'Guardian' : 'Unit'}_${entry.legacyId}.lua`);
  if (!existsSync(legacyFile)) fail(label, `legacy R15 module missing: ${legacyFile}`);
  if (entry.legacyAnims && ['idle', 'walk', 'run'].some((clip) => entry.legacyAnims[clip] !== R15_ANIMATIONS[clip])) {
    fail(label, 'legacy R15 clips are not the official R15 clips');
  }
  if (kind === 'guardian' && entry.packId) {
    const packFile = join(GUARD_DIR, `Pack_${entry.packId}.lua`);
    if (!existsSync(packFile)) fail(label, `pack module missing: ${packFile}`);
  }

  // Built GLB (optional: build output is not committed).
  let glbNote = 'glb=absent';
  if (checkGlb && glbPath && existsSync(glbPath)) {
    try {
      const glb = readGlb(glbPath);
      const nodeSet = new Set(glb.nodes);
      const missingNodes = [...R15_PARTS, ...mod.accessories.map((a) => a.name)].filter((n) => !nodeSet.has(n));
      if (missingNodes.length) fail(label, `GLB is missing nodes: ${missingNodes.join(', ')}`);
      // Overall GLB bounds = R15 body bounds plus any accessory that sticks out (hats, hair, weapons, packs).
      let expTop = expHeight;
      let expBottom = expFeet;
      for (const a of mod.accessories) {
        expTop = Math.max(expTop, a.center[1] + a.size[1] / 2);
        expBottom = Math.min(expBottom, a.center[1] - a.size[1] / 2);
      }
      if (!near(glb.maxY, expTop, 0.05 * scale)) {
        fail(label, `GLB top y ${glb.maxY.toFixed(4)} != expected ${expTop.toFixed(4)} (body height ${expHeight.toFixed(4)} + accessories)`);
      }
      if (!near(glb.minY, expBottom, 0.05 * scale)) {
        fail(label, `GLB bottom y ${glb.minY.toFixed(4)} != expected ${expBottom.toFixed(4)} (feet sit at y = 0)`);
      }
      let clipsNote = '';
      if (clipsPath && existsSync(clipsPath)) {
        const clips = JSON.parse(readFileSync(clipsPath, 'utf8'));
        const rest = clips.rest ?? {};
        const missingClips = R15_PARTS.filter((n) => !rest[n]);
        if (missingClips.length) fail(label, `clips JSON rest table is missing: ${missingClips.join(', ')}`);
        const accNames = new Set(mod.accessories.map((a) => a.name));
        const missingAcc = [...accNames].filter((n) => !nodeSet.has(n));
        if (missingAcc.length) fail(label, `clips/GLB accessories missing: ${missingAcc.join(', ')}`);
        clipsNote = ' clips=ok';
      }
      glbNote = `glb=ok(${glb.nodes.length} nodes, ${glb.triangles} tris, y ${glb.minY.toFixed(3)}..${glb.maxY.toFixed(3)})${clipsNote}`;
    } catch (err) {
      fail(label, `could not read GLB ${glbPath}: ${err.message}`);
    }
  }

  console.log(
    `OK   ${label.padEnd(40)} parts=${R15_PARTS.length - missingParts.length}/16 joints=${R15_JOINTS.length - missingJoints.length}/15 ` +
      `acc=${mod.accessories.length} height=${height.toFixed(4)} feet=${feet.toFixed(4)} ${glbNote} fallback=${entry.fallbackId}`,
  );
}

// ----- Run -----
const units = readUnitEntries();
if (units.length !== 55) fail('UnitManifest', `expected 55 R15 unit entries, found ${units.length}`);
for (const e of units) {
  verifyModel(
    'unit',
    e,
    join(UNIT_DIR, `Unit_${e.modelAssetId}.lua`),
    1,
    join(ROOT, 'blender', 'units', e.id, `${e.id}.glb`),
    join(ROOT, 'blender', 'units', e.id, `${e.id}.clips.json`),
  );
}
const guardians = readGuardianEntries();
if (guardians.length !== 6) fail('GuardianManifest', `expected 6 guardian entries, found ${guardians.length}`);
for (const e of guardians) {
  verifyModel(
    'guardian',
    e,
    join(GUARD_DIR, `Guardian_${e.modelAssetId}.lua`),
    e.scale || GUARDIAN_SCALE,
    join(ROOT, 'blender', 'guardians', 'out', e.id, `${e.id}.glb`),
    join(ROOT, 'blender', 'guardians', 'out', e.id, `${e.id}.clips.json`),
  );
}

console.log('');
console.log(
  `R15 CHECK: ${units.length} units + ${guardians.length} guardians, ` +
    `${R15_PARTS.length} standard R15 parts + ${R15_JOINTS.length} standard R15 joints each, ` +
    `unit height ${R15_HEIGHT} studs, guardian height ${(R15_HEIGHT * GUARDIAN_SCALE).toFixed(4)} studs, ` +
    `official clips ${R15_ANIMATIONS.idle}/${R15_ANIMATIONS.walk}/${R15_ANIMATIONS.run} -> ${failures === 0 ? 'PASS' : `${failures} FAILURES`}`,
);
process.exit(failures === 0 ? 0 : 1);
