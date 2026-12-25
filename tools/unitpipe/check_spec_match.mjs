#!/usr/bin/env node
// check_spec_match.mjs: every card's built model must match its spec colours and accessory list.
//
// Reads:
//   - blender/model_build_facts.json   material keys + actual sRGB hexes + Acc_* parts measured from
//                                      the built .blend files (blender/tools/collect_model_facts.py)
//   - blender/specs/*.json, blender/guardians/specs/g*.json   the specs
//   - blender/r15_asset_ids.json, blender/guardians/asset_ids.json   the recorded accessory lists
//   - blender/ServerStorage/Unit_<id>.lua, blender/guardians/ServerStorage/Guardian_<id>.lua
// Checks per unit card:
//   - hair colour + highlight, skin, outfit colours, extras colours and glow colour are on the built
//     mesh with the exact spec hex (material key and actual material colour)
//   - the built Acc_* list equals the saved accessory list and the module's accessory list, and the
//     spec extras that must create an accessory (hair/glasses/headband/hairclip, sword, skirt/coat,
//     glow cuffs) have their host Acc_* part
// Checks per guardian:
//   - body, body_dark, trim, accent (when present), glow and glow2 (when present) match the spec hex
//   - the built Acc_* list equals the saved list and the module's accessory list
// Prints one line per failing card and a summary; exit 1 on failure.
//
// Usage: node tools/unitpipe/check_spec_match.mjs

import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(HERE, '..', '..');
const BLENDER = join(ROOT, 'blender');

const R15_PARTS = new Set([
  'HumanoidRootPart', 'LowerTorso', 'UpperTorso', 'Head',
  'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand',
  'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot',
]);

let failures = 0;
const fail = (label, msg) => {
  failures += 1;
  console.log(`FAIL ${label}: ${msg}`);
};

const readJson = (path) => JSON.parse(readFileSync(path, 'utf8'));
const norm = (hex) => String(hex ?? '').trim().toUpperCase();
const sameList = (a, b) => a.length === b.length && a.every((v, i) => v === b[i]);

function moduleAccessories(path) {
  if (!existsSync(path)) return null;
  const src = readFileSync(path, 'utf8');
  const out = [];
  const re = /^\t\{ name = "(Acc_[^"]+)", host = "([^"]+)", size = \{ [^}]+ \}, center = \{ [^}]+ \} \},$/gm;
  let m;
  while ((m = re.exec(src))) out.push({ name: m[1], host: m[2] });
  return out;
}

function checkColour(label, facts, key, expected, role) {
  const want = norm(expected);
  if (!want) return;
  const hex = facts.material_hexes?.[key];
  if (hex === undefined) {
    fail(label, `${role}: material '${key}' (${want}) has no faces on the built model`);
    return;
  }
  if (norm(hex) !== want) {
    fail(label, `${role}: material '${key}' is ${norm(hex)} on the built model, spec asks ${want}`);
  }
}

function unitColourChecks(spec, facts) {
  // Mirrors what the builders in blender/unit_parts.py + blender/unit_outfit.py actually draw:
  // only the spec colours that the chosen outfit style / extras put on the mesh are required.
  const out = [];
  const hair = spec.hair ?? {};
  const face = spec.face ?? {};
  const outfit = spec.outfit ?? {};
  const extras = spec.extras ?? {};
  const style = String(outfit.style ?? 'school_gakuran').toLowerCase();
  const glowCfg = extras.glow ?? null;
  const sword = extras.sword ?? null;
  const skirt = extras.skirt ?? null;
  const coat = extras.coat ?? null;
  const band = extras.headband ?? null;
  const glasses = extras.glasses ?? null;
  const hairStyle = String(hair.style ?? 'short').toLowerCase();
  const hasSkirt = Boolean(skirt);
  const hasCoat = Boolean(coat) && String(coat.length ?? 'none') !== 'none';
  const forearms = outfit.forearms ?? outfit.sleeves ?? outfit.top;
  const sleeves = outfit.sleeves ?? outfit.top;
  const glowCuffs = Boolean(glowCfg && glowCfg.cuffs);
  // long_coat + the else branch (casual / school_blazer / other); gakuran and preppy_girl cannot draw it
  const glowChest = Boolean(glowCfg && glowCfg.chest && style !== 'school_gakuran' && style !== 'preppy_girl');
  const glowBuckle = Boolean(glowCfg && !hasSkirt && (glowCfg.buckle ?? true));
  const trimUsed = Boolean(
    sword || style === 'school_gakuran' || style === 'preppy_girl' || hasSkirt || (!hasSkirt && !glowBuckle)
  );
  const cuffsUsed = String(forearms) !== String(sleeves) || !glowCuffs;

  if (hair.color) out.push(['hair', hair.color, 'hair colour']);
  if (hair.highlight && hairStyle !== 'bald') out.push(['hair_hi', hair.highlight, 'hair highlight']);
  if (hair.clip && extras.hairclip && hairStyle !== 'long') out.push(['hairclip', hair.clip, 'hairclip colour']);
  if (spec.skin) out.push(['skin', spec.skin, 'skin colour']);
  if (face.eye) out.push(['eye', face.eye, 'eye colour']);
  if (face.brow) out.push(['brow', face.brow, 'brow colour']);
  if (face.lip) out.push(['lip', face.lip, 'lip colour']);
  if (face.mouth) out.push(['mouth', face.mouth, 'mouth colour']);
  if (face.blush) out.push(['blush', face.blush, 'blush colour']);
  if (outfit.top) out.push(['top', outfit.top, 'outfit top']);
  if (outfit.sleeves) out.push(['sleeves', outfit.sleeves, 'outfit sleeves']);
  if (outfit.forearms) out.push(['forearms', outfit.forearms, 'outfit forearms']);
  if (outfit.shirt && style !== 'school_gakuran') out.push(['shirt', outfit.shirt, 'shirt colour']);
  if (outfit.collar && style !== 'long_coat') out.push(['collar', outfit.collar, 'collar colour']);
  if (outfit.cuffs && cuffsUsed) out.push(['cuffs', outfit.cuffs, 'cuff colour']);
  if (outfit.trim && trimUsed) out.push(['trim', outfit.trim, 'trim colour']);
  if (outfit.buttons && ['school_gakuran', 'preppy_girl', 'school_blazer'].includes(style)) {
    out.push(['buttons', outfit.buttons, 'buttons colour']);
  }
  if (outfit.ribbon && style === 'preppy_girl') out.push(['ribbon', outfit.ribbon, 'ribbon colour']);
  if (outfit.tie && style === 'school_blazer') out.push(['tie', outfit.tie, 'tie colour']);
  if (outfit.pants) out.push(['pants', outfit.pants, 'trousers colour']);
  if (outfit.belt && !hasSkirt) out.push(['belt', outfit.belt, 'belt colour']);
  if (outfit.socks && hasSkirt) out.push(['socks', outfit.socks, 'socks colour']);
  if (outfit.shoes) out.push(['shoes', outfit.shoes, 'shoes colour']);
  if (outfit.sole) out.push(['sole', outfit.sole, 'sole colour']);
  if (outfit.shoeAccent) out.push(['shoe_accent', outfit.shoeAccent, 'shoe accent']);
  if (outfit.hands) out.push(['hands', outfit.hands, 'hands colour']);
  if (skirt) {
    if (skirt.color) out.push(['skirt', skirt.color, 'skirt colour']);
    if (skirt.trim) out.push(['skirt_trim', skirt.trim, 'skirt trim']);
  }
  if (hasCoat) {
    if (coat.color) out.push(['coat', coat.color, 'coat colour']);
  }
  if (sword) {
    if (sword.blade) out.push(['blade', sword.blade, 'sword blade']);
    if (sword.hilt) out.push(['hilt', sword.hilt, 'sword hilt']);
    const swordGlow = sword.glow ?? (glowCfg ? glowCfg.color : null);
    if (swordGlow) out.push(['sword_glow', swordGlow, 'sword glow']);
  }
  if (band) {
    if (band.color) out.push(['headband', band.color, 'headband colour']);
    if (band.trim) out.push(['band_trim', band.trim, 'headband trim']);
  }
  if (glasses) {
    if (glasses.frame) out.push(['frame', glasses.frame, 'glasses frame']);
    if (glasses.lens) out.push(['lens', glasses.lens, 'glasses lens']);
  }
  if (glowCfg && glowCfg.color) {
    if (glowChest || glowCuffs || glowBuckle) out.push(['glow', glowCfg.color, 'glow colour']);
    else out.push(['glow', glowCfg.color, 'glow colour (spec asks for glow but no chest/cuff/buckle glow is drawn)']);
  }
  return out.filter(([, hex]) => hex);
}

function checkUnit(card, spec, facts, ids, moduleAcc, skipColour = false) {
  const label = `unit ${card}`;
  if (facts.parts !== 16) fail(label, `expected 16 R15 body parts, built model has ${facts.parts}`);
  if (!skipColour) {
    for (const [key, hex, role] of unitColourChecks(spec, facts)) checkColour(label, facts, key, hex, role);
  }

  const acc = facts.accessories ?? [];
  const saved = ids.accessories ?? [];
  const names = acc.map((a) => a.split(':')[0]);
  if (!sameList([...acc].sort(), [...saved].sort())) {
    fail(label, `built Acc_* list ${JSON.stringify(acc)} != saved accessory list ${JSON.stringify(saved)}`);
  }
  for (const a of acc) {
    const rest = a.slice(4);
    const host = R15_PARTS.has(rest) ? rest : rest.split('_')[0];
    if (!R15_PARTS.has(host)) fail(label, `accessory ${a} has bad host ${host}`);
  }
  if (moduleAcc === null) {
    fail(label, `missing module for model ${ids.modelAssetId}`);
  } else {
    const modNames = moduleAcc.map((a) => a.name).sort();
    if (!sameList(modNames, [...acc].sort())) {
      fail(label, `module Acc_* list ${JSON.stringify(modNames)} != built list ${JSON.stringify([...acc].sort())}`);
    }
  }

  const extras = spec.extras ?? {};
  const hair = spec.hair ?? {};
  const glow = extras.glow ?? {};
  const needHost = new Set();
  const style = String(hair.style ?? 'short').toLowerCase();
  if (style !== 'bald' || extras.glasses || extras.headband || extras.hairclip) needHost.add('Acc_Head');
  if (extras.sword) needHost.add('Acc_UpperTorso');
  if (extras.skirt || String((extras.coat ?? {}).length ?? 'none') !== 'none') needHost.add('Acc_LowerTorso');
  if (glow && glow.cuffs) {
    needHost.add('Acc_LeftLowerArm');
    needHost.add('Acc_RightLowerArm');
  }
  for (const host of needHost) {
    const present = acc.some((a) => a === host || a.startsWith(host + '_'));
    if (!present) fail(label, `spec extras need accessory ${host} (or ${host}_*), but the built model does not have it`);
  }
}

function checkGuardian(gid, spec, facts, ids, moduleAcc, skipColour = false) {
  const label = `guardian ${gid}`;
  if (facts.parts !== 16) fail(label, `expected 16 R15 body parts, built model has ${facts.parts}`);
  if (!skipColour) {
  const colors = spec.colors ?? {};
  const usedHexes = new Set(Object.values(facts.material_hexes ?? {}).map(norm));
  for (const key of ['body', 'body_dark', 'trim', 'glow']) {
    if (colors[key]) checkColour(label, facts, key, colors[key], `colors.${key}`);
  }
  if (colors.glow2) checkColour(label, facts, 'glow2', colors.glow2, 'colors.glow2');
  if (colors.accent) {
    if (facts.material_hexes?.accent !== undefined) {
      checkColour(label, facts, 'accent', colors.accent, 'colors.accent');
    } else if (!usedHexes.has(norm(colors.accent))) {
      fail(label, `colors.accent ${norm(colors.accent)} has no faces on the built model and equals no used colour`);
    }
  }
  }
  const acc = facts.accessories ?? [];
  const saved = ids.accessories ?? [];
  if (!sameList([...acc].sort(), [...saved].sort())) {
    fail(label, `built Acc_* list ${JSON.stringify(acc)} != saved accessory list ${JSON.stringify(saved)}`);
  }
  for (const a of acc) {
    const rest = a.slice(4);
    const host = R15_PARTS.has(rest) ? rest : rest.split('_')[0];
    if (!R15_PARTS.has(host)) fail(label, `accessory ${a} has bad host ${host}`);
  }
  if (moduleAcc === null) {
    fail(label, `missing module for model ${ids.modelAssetId}`);
  } else {
    const modNames = moduleAcc.map((a) => a.name).sort();
    if (!sameList(modNames, [...acc].sort())) {
      fail(label, `module Acc_* list ${JSON.stringify(modNames)} != built list ${JSON.stringify([...acc].sort())}`);
    }
  }
}

// ----- run -----
const factsPath = join(BLENDER, 'model_build_facts.json');
if (!existsSync(factsPath)) {
  console.log('FAIL spec match: blender/model_build_facts.json is missing (run blender/tools/collect_model_facts.py in Blender)');
  process.exit(1);
}
const facts = readJson(factsPath);
const r15Ids = readJson(join(BLENDER, 'r15_asset_ids.json'));
const guardianIds = readJson(join(BLENDER, 'guardians', 'asset_ids.json'));

// 0.98.0 Unit Looks Stage 2: the 10 re-uploaded units carry their own build.json (vertex-colour GLBs,
// material_hexes not collected from .blend) and new specs under devtools/qcunitv81.
const STAGE2_IDS_FILE = join(ROOT, 'devtools', 'qcunitv81', 'asset_ids_v81_stage2.json');
const STAGE2_MODELS = join(ROOT, 'devtools', 'qcunitv81', 'models');
const STAGE2_SPECS = join(ROOT, 'devtools', 'qcunitv81', 'specs');
const STAGE2_GUARDIAN_SPECS = join(ROOT, 'devtools', 'qcunitv81', 'guardian_stage2', 'guardians', 'specs');
const stage2ByCard = new Map();
const stage2GuardianByGid = new Map();
if (existsSync(STAGE2_IDS_FILE)) {
  const stage2 = readJson(STAGE2_IDS_FILE);
  for (const item of stage2.items ?? []) stage2ByCard.set(item.id, item);
  // 0.99.0 Guardian Looks Stage 2: the 2 re-uploaded guardians carry their own build.json.
  for (const item of stage2.guardianItems ?? []) stage2GuardianByGid.set(item.id, item);
}
const unitSpecs = readdirSync(join(BLENDER, 'specs')).filter((f) => f.endsWith('.json')).sort();
let unitChecked = 0;
for (const file of unitSpecs) {
  const spec = readJson(join(BLENDER, 'specs', file));
  const id = spec.id;
  const saved = r15Ids.units?.[id];
  if (!saved) { fail(`unit ${id}`, 'missing entry in blender/r15_asset_ids.json'); continue; }
  const stage2 = stage2ByCard.get(id);
  if (stage2 && String(saved.modelAssetId) === String(stage2.modelAssetId)) {
    const b = readJson(join(STAGE2_MODELS, id, 'build.json'));
    const spec2 = readJson(join(STAGE2_SPECS, `${id}.json`));
    const f2 = { parts: b.parts, accessories: (b.accessories ?? []).map((a) => a.name) };
    const modPath = join(BLENDER, 'ServerStorage', `Unit_${saved.modelAssetId}.lua`);
    checkUnit(id, spec2, f2, saved, moduleAccessories(modPath), true);
    unitChecked += 1;
    continue;
  }
  const f = facts.units?.[id];
  if (!f) { fail(`unit ${id}`, 'no built-model facts in blender/model_build_facts.json'); continue; }
  const modPath = join(BLENDER, 'ServerStorage', `Unit_${saved.modelAssetId}.lua`);
  checkUnit(id, spec, f, saved, moduleAccessories(modPath));
  unitChecked += 1;
}

const guardianSpecs = readdirSync(join(BLENDER, 'guardians', 'specs')).filter((f) => /^g\d+\.json$/.test(f)).sort();
let guardianChecked = 0;
for (const file of guardianSpecs) {
  const spec = readJson(join(BLENDER, 'guardians', 'specs', file));
  const gid = spec.id;
  const saved = r15Ids.guardians?.[gid];
  const gSaved = guardianIds.guardians?.[gid];
  if (!saved) { fail(`guardian ${gid}`, 'missing entry in blender/r15_asset_ids.json'); continue; }
  if (!gSaved || gSaved.modelAssetId !== saved.modelAssetId) {
    fail(`guardian ${gid}`, 'blender/guardians/asset_ids.json modelAssetId does not match blender/r15_asset_ids.json');
  }
  const stage2G = stage2GuardianByGid.get(gid);
  if (stage2G && String(saved.modelAssetId) === String(stage2G.modelAssetId)) {
    const b = readJson(join(STAGE2_MODELS, gid, 'build.json'));
    const spec2 = readJson(join(STAGE2_GUARDIAN_SPECS, `${gid}.json`));
    const f2 = { parts: b.parts, accessories: (b.accessories ?? []).map((a) => a.name) };
    const modPath = join(BLENDER, 'guardians', 'ServerStorage', `Guardian_${saved.modelAssetId}.lua`);
    checkGuardian(gid, spec2, f2, saved, moduleAccessories(modPath), true);
    guardianChecked += 1;
    continue;
  }
  const f = facts.guardians?.[gid];
  if (!f) { fail(`guardian ${gid}`, 'no built-model facts in blender/model_build_facts.json'); continue; }
  const modPath = join(BLENDER, 'guardians', 'ServerStorage', `Guardian_${saved.modelAssetId}.lua`);
  checkGuardian(gid, spec, f, saved, moduleAccessories(modPath));
  guardianChecked += 1;
}

console.log('');
console.log(`SPEC MATCH: ${unitChecked} units + ${guardianChecked} guardians checked against blender/model_build_facts.json (10 stage 2 units + 2 stage 2 guardians against devtools/qcunitv81/models build.json) -> ${failures === 0 ? 'PASS' : `${failures} FAILURES`}`);
process.exit(failures === 0 ? 0 : 1);
