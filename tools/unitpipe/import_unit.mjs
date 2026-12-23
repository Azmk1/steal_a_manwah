// unitpipe - Open Cloud importer for Blender-built Roblox characters.
// Given a GLB (humanoid with R15-named parts) and a JSON of animation clips, it:
//   1. uploads the GLB as a Roblox Model asset (Model package of MeshParts)
//   2. converts each clip to a KeyframeSequence .rbxmx and uploads it as an Animation asset
//   3. writes out/<modelAssetId>.json (all asset ids), out/Unit_<modelAssetId>.lua (rig + NPC loader ModuleScript),
//      and updates out/manifest.json + out/UnitManifest.lua with every unit imported so far.
//
// Usage:
//   node tools/unitpipe/import_unit.mjs --glb <file.glb> --clips <file.clips.json> [--name unit_name]
//        [--out tools/unitpipe/out] [--groupId <id> | --userId <id>] [--only-clips a,b] [--model-id existingId] [--dry-run]
//        [--static]   upload a static prop model only (clips JSON holds a rest table, no clips; writes Pack_<id>.lua)
//        [--r15]      standard Roblox R15 rig: upload the GLB only (16 R15 body parts + Acc_* accessories) and write
//                     Unit_<id>.lua / Guardian_<id>.lua with standard R15 joints + official R15 animation ids.
//                     [--kind unit|guardian] [--scale 1|1.4]; needs a clips JSON with rest + accessories.
// Env: ROBLOX_API_KEY (required), ROBLOX_UNIVERSE_ID (optional, used to auto-detect the owning group).
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { dirname, join, basename, extname, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildRig, clipToRbxmx } from './anim_to_rbxmx.mjs';
import { buildUnitModule, buildManifestModule, buildPackModule, buildR15Module } from './lib/unit_lua.mjs';
import { GUARDIAN_SCALE, R15_ANIMATIONS, R15_HEIGHT, R15_HIP_HEIGHT, R15_JOINTS, R15_PARTS, R15_ROOT_HEIGHT, R15_SIZES, scaledRig } from './lib/r15_rig.mjs';

const ROOT = dirname(fileURLToPath(import.meta.url));
const PROJECT = dirname(ROOT);
const API = 'https://apis.roblox.com';
const KEY = process.env.ROBLOX_API_KEY;

const args = process.argv.slice(2);
const flag = (name, dflt = undefined) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : dflt; };
const has = (name) => args.includes(name);

function usage(msg) {
  if (msg) console.error(`error: ${msg}`);
  console.error('usage: node tools/unitpipe/import_unit.mjs --glb <file.glb> --clips <file.clips.json> [--name unit] [--out dir] [--groupId id | --userId id] [--only-clips a,b] [--model-id existingId] [--dry-run] [--static] [--r15 [--kind unit|guardian] [--scale 1.4]]');
  process.exit(1);
}

const redact = (s) => (KEY ? String(s).split(KEY).join('<REDACTED>') : String(s));

// Prints the full error body for auth failures so the missing scope is visible (never prints the key).
async function call(label, method, path, body) {
  const res = await fetch(`${API}${path}`, { method, headers: { 'x-api-key': KEY }, body });
  const text = redact(await res.text());
  let json;
  try { json = JSON.parse(text); } catch { json = undefined; }
  if (!res.ok && !(res.status === 200 && json)) {
    console.error(`\n[${label}] HTTP ${res.status} ${res.statusText}`);
    console.error(text);
    if (res.status === 401 || res.status === 403) {
      console.error('AUTH FAILURE: add/replace the missing scope on the ROBLOX_API_KEY (Create API Key -> Access Permissions). Needed scopes for this pipe: asset:write (create assets), asset:read (optional, read back asset info).');
    }
  }
  return { status: res.status, ok: res.ok, text, json };
}

function multipart(assetType, displayName, description, creator, file) {
  const fd = new FormData();
  fd.append('request', JSON.stringify({ assetType, displayName, description, creationContext: { creator } }));
  fd.append('fileContent', new Blob([file.data], { type: file.type }), file.filename);
  return fd;
}

async function waitOperation(label, operationPath, timeoutMs = 180000) {
  const started = Date.now();
  let last;
  while (Date.now() - started < timeoutMs) {
    last = await call(label, 'GET', `/assets/v1/${operationPath}`);
    if (last.status === 401 || last.status === 403) return { ok: false, status: last.status, body: last.text };
    if (last.json?.done) {
      if (last.json.error) return { ok: false, status: 200, error: last.json.error };
      return { ok: true, asset: last.json.response };
    }
    await new Promise((r) => setTimeout(r, 2500));
  }
  return { ok: false, error: { message: `operation not done after ${timeoutMs} ms`, last: last?.json ?? last?.text } };
}

async function uploadAsset(label, assetType, displayName, description, creator, file) {
  console.log(`uploading ${assetType}: ${displayName} (${file.filename}, ${file.data.length} bytes, ${file.type})`);
  const created = await call(label, 'POST', '/assets/v1/assets', multipart(assetType, displayName, description, creator, file));
  if (created.status === 401 || created.status === 403) {
    return { ok: false, status: created.status, body: created.text };
  }
  if (!created.ok || !created.json?.path) {
    return { ok: false, status: created.status, body: created.text };
  }
  const done = await waitOperation(label, created.json.path);
  if (!done.ok) return done;
  console.log(`  -> asset ${done.asset.assetId} (${done.asset.assetType}, moderation ${done.asset.moderationResult?.moderationState ?? 'n/a'})`);
  return { ok: true, asset: done.asset };
}

async function resolveCreator() {
  const groupArg = flag('--groupId');
  const userArg = flag('--userId');
  if (groupArg) return { groupId: String(groupArg) };
  if (userArg) return { userId: String(userArg) };
  if (!process.env.ROBLOX_UNIVERSE_ID) usage('pass --groupId <id> or --userId <id> (or set ROBLOX_UNIVERSE_ID so the owning group can be read)');
  const r = await fetch(`${API}/cloud/v2/universes/${process.env.ROBLOX_UNIVERSE_ID}`, { headers: { 'x-api-key': KEY } });
  const t = redact(await r.text());
  if (!r.ok) {
    console.error(`[read universe] HTTP ${r.status}\n${t}`);
    usage('could not read the universe to find its creator; pass --groupId <id> or --userId <id>');
  }
  const j = JSON.parse(t);
  if (j.group) return { groupId: String(j.group).replace('groups/', '') };
  usage('this universe is not group-owned; pass --userId <your Roblox user id>');
}

async function main() {
  if (!KEY) usage('ROBLOX_API_KEY is not set');
  const glbPath = flag('--glb');
  const clipsPath = flag('--clips');
  if (!glbPath || !clipsPath) usage('--glb and --clips are required');
  const unitName = flag('--name', basename(glbPath, extname(glbPath)));
  const outDir = flag('--out', join(ROOT, 'out'));
  const dryRun = has('--dry-run');
  const onlyClips = flag('--only-clips')?.split(',').map((s) => s.trim()).filter(Boolean);
  mkdirSync(outDir, { recursive: true });

  const glb = readFileSync(glbPath);
  const clipData = JSON.parse(readFileSync(clipsPath, 'utf8'));
  const isStatic = has('--static');
  const isR15 = has('--r15');
  const kind = flag('--kind', 'unit') === 'guardian' ? 'guardian' : 'unit';
  const scale = Number(flag('--scale', kind === 'guardian' ? String(GUARDIAN_SCALE) : '1')) || 1;
  let rig;
  let clips;
  let prepared;
  let accessories = [];
  if (isR15) {
    // Standard R15 rig: 16 body parts with exact standard sizes (x scale) + Acc_* accessory parts.
    const rest = clipData.rest ?? {};
    const acc = clipData.accessories ?? [];
    const missing = R15_PARTS.filter((n) => !rest[n]);
    if (missing.length) usage(`--r15 clips JSON is missing R15 parts: ${missing.join(', ')}`);
    const jointByChild = new Map((clipData.joints ?? []).map((j) => [j.part1, j]));
    const missingJoints = R15_JOINTS.filter((j) => !jointByChild.has(j.part1)).map((j) => j.name);
    if (missingJoints.length) usage(`--r15 clips JSON is missing R15 joints: ${missingJoints.join(', ')}`);
    const expected = scaledRig(scale);
    const bad = [];
    const tl = 0.002 * Math.max(1, scale);
    rig = R15_PARTS.map((name) => {
      const r = rest[name];
      const exp = expected.find((e) => e.name === name);
      const okSize = Array.isArray(r.size) && r.size.every((v, i) => Math.abs(v - exp.size[i]) <= tl);
      if (!okSize) bad.push(`${name} size ${JSON.stringify(r.size)} != ${JSON.stringify(exp.size.map((v) => Math.round(v * 10000) / 10000))}`);
      if (!Array.isArray(r.position) || !r.position.every((v, i) => Math.abs(v - exp.center[i]) <= tl)) {
        bad.push(`${name} centre ${JSON.stringify(r.position)} != ${JSON.stringify(exp.center.map((v) => Math.round(v * 10000) / 10000))}`);
      }
      const j = jointByChild.get(name) ?? null;
      if (exp.joint) {
        if (!j) {
          bad.push(`${name} has no joint entry`);
        } else {
          if (j.name !== exp.joint || j.part0 !== exp.parent) bad.push(`${name} joint ${j.name} (${j.part0} -> ${j.part1}) != ${exp.joint} (${exp.parent} -> ${name})`);
          if (!j.c0.every((v, i) => Math.abs(v - exp.c0[i]) <= tl)) bad.push(`${name} ${exp.joint} C0 ${JSON.stringify(j.c0)} != canonical ${JSON.stringify(exp.c0)}`);
          if (!j.c1.every((v, i) => Math.abs(v - exp.c1[i]) <= tl)) bad.push(`${name} ${exp.joint} C1 ${JSON.stringify(j.c1)} != canonical ${JSON.stringify(exp.c1)}`);
        }
      }
      return {
        name,
        parent: r.parent ?? null,
        joint: j ? j.name : null,
        c0: j ? j.c0 : null,
        c1: j ? j.c1 : null,
        size: r.size,
        center: r.position,
        pivot: r.pivot,
      };
    });
    if (bad.length) usage(`--r15 model is not a standard R15 rig: ${bad.join('; ')}`);
    accessories = acc.map((a) => ({ name: a.name, host: a.host, size: a.size, center: a.center }));
    for (const a of accessories) {
      if (!a.name || !R15_PARTS.includes(a.host) || !rest[a.host]) usage(`--r15 accessory ${JSON.stringify(a.name)} has a bad host ${JSON.stringify(a.host)}`);
    }
    clips = [];
    prepared = [];
    console.log(`r15 model: 16 standard R15 parts, ${accessories.length} accessory parts, scale ${scale}`);
  } else if (isStatic) {
    // Static prop (buried card pack): the clips JSON carries only a rest table of named parts.
    rig = Object.entries(clipData.rest ?? {}).map(([name, r]) => ({
      name, size: r.size, center: r.position, material: r.material, transparency: r.transparency,
    }));
    if (rig.length === 0 || rig.some((p) => !Array.isArray(p.size) || !Array.isArray(p.center))) {
      usage('static upload needs rest entries with position and size');
    }
    clips = [];
    prepared = [];
    console.log(`static model: ${rig.length} parts, no clips`);
  } else {
    rig = buildRig(clipData.rest ?? {});
    clips = clipData.clips.filter((c) => !onlyClips || onlyClips.includes(c.name));
    if (clips.length === 0) usage('no clips selected');

    // 1. Build every .rbxmx locally first (fail fast before any upload).
    const rbxDir = join(outDir, 'rbxmx', unitName);
    mkdirSync(rbxDir, { recursive: true });
    prepared = clips.map((clip) => {
      const xml = clipToRbxmx(clip, rig, clipData.rest ?? {});
      const file = join(rbxDir, `${clip.name}.rbxmx`);
      writeFileSync(file, xml);
      const times = clip.keyframes.map((k) => Number(k.time));
      return { clip, file, length: Math.round(Math.max(...times) * 1000) / 1000, loop: clip.loop !== false, priority: typeof clip.priority === 'number' ? clip.priority : (clip.priority ?? 'Core') };
    });
    console.log(`prepared ${prepared.length} animation(s) in ${relative(PROJECT, rbxDir)}: ${prepared.map((p) => `${p.clip.name} (${p.length}s)`).join(', ')}`);
  }

  if (dryRun) {
    console.log('dry run: no uploads made');
    return;
  }

  const creator = await resolveCreator();
  console.log(`creator: ${JSON.stringify(creator)}`);
  const stamp = new Date().toISOString();

  // 2. Upload the GLB as a Model asset (or reuse an existing model asset with --model-id).
  let model;
  const existingModelId = flag('--model-id');
  if (existingModelId) {
    const got = await call('Model (existing)', 'GET', `/assets/v1/assets/${existingModelId}`);
    model = got.ok && got.json?.assetId ? { ok: true, asset: got.json } : { ok: false, status: got.status, body: got.text };
    if (model.ok) console.log(`reusing Model asset ${existingModelId}`);
  } else {
    const r15Label = kind === 'guardian' ? `R15 Guardian ${unitName}` : `R15 Unit ${unitName}`;
    const r15Desc = `standard Roblox R15 rig (R15 body parts, 15 R15 joints, official R15 animations) for ${unitName}`;
    model = await uploadAsset('Model (GLB)', 'Model', isR15 ? r15Label : isStatic ? `Pack ${unitName}` : `Unit ${unitName}`, isR15 ? r15Desc : isStatic ? `unitpipe static prop model for ${unitName}` : `unitpipe character model for ${unitName}`, creator, { filename: basename(glbPath), type: 'model/gltf-binary', data: glb });
  }
  if (!model.ok) {
    console.error(`model upload failed: ${JSON.stringify(model)}`);
    process.exit(2);
  }
  const modelId = String(model.asset.assetId);

  // 3. Upload each animation as an Animation asset (R15 rigs use the official Roblox R15 clips: none to upload).
  const animations = {};
  if (isR15) {
    for (const clip of ['idle', 'walk', 'run']) {
      animations[clip] = { assetId: R15_ANIMATIONS[clip], official: true, loop: true, priority: clip === 'idle' ? 'Idle' : 'Movement' };
    }
  }
  for (const p of prepared) {
    const up = await uploadAsset(`Animation ${p.clip.name}`, 'Animation', `Unit ${unitName} ${p.clip.name}`, `unitpipe ${p.clip.name} animation for ${unitName}`, creator, { filename: basename(p.file), type: 'model/x-rbxm', data: readFileSync(p.file) });
    if (!up.ok) {
      console.error(`animation upload failed for ${p.clip.name}: ${JSON.stringify(up)}`);
      process.exit(3);
    }
    animations[p.clip.name] = {
      assetId: String(up.asset.assetId),
      length: p.length,
      loop: p.loop,
      priority: p.priority,
      moderationState: up.asset.moderationResult?.moderationState ?? null,
      rbxmx: relative(PROJECT, p.file),
    };
  }

  // 4. Outputs.
  const jsonFile = join(outDir, `${modelId}.json`);
  const prefix = isStatic ? 'Pack_' : kind === 'guardian' ? 'Guardian_' : 'Unit_';
  const luaFile = join(outDir, `${prefix}${modelId}.lua`);
  const r15Info = isR15
    ? {
        rigType: 'R15',
        kind,
        scale,
        hipHeight: Math.round(R15_HIP_HEIGHT * scale * 10000) / 10000,
        rootHeight: Math.round(R15_ROOT_HEIGHT * scale * 10000) / 10000,
        heightStuds: Math.round(R15_HEIGHT * scale * 10000) / 10000,
        bodyParts: R15_PARTS.length,
        accessories: accessories.map((a) => a.name),
      }
    : null;
  const result = {
    unit: unitName,
    createdAt: stamp,
    universeId: process.env.ROBLOX_UNIVERSE_ID ?? null,
    creator,
    model: {
      assetId: modelId,
      assetType: model.asset.assetType,
      displayName: model.asset.displayName,
      revisionId: model.asset.revisionId ?? null,
      moderationState: model.asset.moderationResult?.moderationState ?? null,
      sourceGlb: relative(PROJECT, glbPath),
    },
    animations,
    static: isStatic,
    r15: r15Info,
    rig: isStatic ? rig : rig.map((p) => ({ name: p.name, parent: p.parent, joint: p.joint, size: p.size, center: p.center, pivot: p.pivot })),
    luaFile: relative(PROJECT, luaFile),
    jsonFile: relative(PROJECT, jsonFile),
  };
  writeFileSync(jsonFile, JSON.stringify(result, null, 2));
  const luaSource = isR15
    ? buildR15Module({
        name: unitName,
        kind,
        modelAssetId: modelId,
        rig,
        accessories,
        scale,
        animations: Object.fromEntries(Object.entries(animations).map(([n, a]) => [n, a.assetId])),
        hipHeight: r15Info.hipHeight,
        rootHeight: r15Info.rootHeight,
        heightStuds: r15Info.heightStuds,
      })
    : isStatic
      ? buildPackModule({ packName: unitName, modelAssetId: modelId, parts: rig })
      : buildUnitModule({ unitName, modelAssetId: modelId, animations, rig });
  writeFileSync(luaFile, luaSource);

  // 5. Manifest of all imported units.
  const manifestFile = join(outDir, 'manifest.json');
  const manifest = existsSync(manifestFile) ? JSON.parse(readFileSync(manifestFile, 'utf8')) : { updatedAt: stamp, units: {} };
  manifest.updatedAt = stamp;
  manifest.units[unitName] = {
    modelAssetId: modelId,
    static: isStatic,
    r15: r15Info,
    animations: Object.fromEntries(Object.entries(animations).map(([n, a]) => [n, a.assetId])),
    jsonFile: relative(PROJECT, jsonFile),
    luaFile: relative(PROJECT, luaFile),
  };
  writeFileSync(manifestFile, JSON.stringify(manifest, null, 2));
  if (isR15) {
    // R15 manifests with fallback ids are assembled by blender/tools/assemble_r15.py.
  } else {
    writeFileSync(join(outDir, 'UnitManifest.lua'), buildManifestModule(manifest));
  }

  console.log(`\nDONE ${unitName}: model ${modelId}; animations ${Object.entries(animations).map(([n, a]) => `${n}=${a.assetId}`).join(', ')}`);
  console.log(`wrote ${relative(PROJECT, jsonFile)}, ${relative(PROJECT, luaFile)}, ${relative(PROJECT, manifestFile)}`);
}

main().catch((err) => { console.error(redact(err?.stack ?? err)); process.exit(1); });
