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
// Env: ROBLOX_API_KEY (required), ROBLOX_UNIVERSE_ID (optional, used to auto-detect the owning group).
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { dirname, join, basename, extname, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildRig, clipToRbxmx } from './anim_to_rbxmx.mjs';
import { buildUnitModule, buildManifestModule, buildPackModule } from './lib/unit_lua.mjs';

const ROOT = dirname(fileURLToPath(import.meta.url));
const PROJECT = dirname(ROOT);
const API = 'https://apis.roblox.com';
const KEY = process.env.ROBLOX_API_KEY;

const args = process.argv.slice(2);
const flag = (name, dflt = undefined) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : dflt; };
const has = (name) => args.includes(name);

function usage(msg) {
  if (msg) console.error(`error: ${msg}`);
  console.error('usage: node tools/unitpipe/import_unit.mjs --glb <file.glb> --clips <file.clips.json> [--name unit] [--out dir] [--groupId id | --userId id] [--only-clips a,b] [--model-id existingId] [--dry-run] [--static]');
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
  let rig;
  let clips;
  let prepared;
  if (isStatic) {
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
    model = await uploadAsset('Model (GLB)', 'Model', isStatic ? `Pack ${unitName}` : `Unit ${unitName}`, isStatic ? `unitpipe static prop model for ${unitName}` : `unitpipe character model for ${unitName}`, creator, { filename: basename(glbPath), type: 'model/gltf-binary', data: glb });
  }
  if (!model.ok) {
    console.error(`model upload failed: ${JSON.stringify(model)}`);
    process.exit(2);
  }
  const modelId = String(model.asset.assetId);

  // 3. Upload each animation as an Animation asset.
  const animations = {};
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
  const luaFile = join(outDir, isStatic ? `Pack_${modelId}.lua` : `Unit_${modelId}.lua`);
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
    rig: isStatic ? rig : rig.map((p) => ({ name: p.name, parent: p.parent, joint: p.joint, size: p.size, center: p.center, pivot: p.pivot })),
    luaFile: relative(PROJECT, luaFile),
    jsonFile: relative(PROJECT, jsonFile),
  };
  writeFileSync(jsonFile, JSON.stringify(result, null, 2));
  writeFileSync(
    luaFile,
    isStatic
      ? buildPackModule({ packName: unitName, modelAssetId: modelId, parts: rig })
      : buildUnitModule({ unitName, modelAssetId: modelId, animations, rig }),
  );

  // 5. Manifest of all imported units.
  const manifestFile = join(outDir, 'manifest.json');
  const manifest = existsSync(manifestFile) ? JSON.parse(readFileSync(manifestFile, 'utf8')) : { updatedAt: stamp, units: {} };
  manifest.updatedAt = stamp;
  manifest.units[unitName] = {
    modelAssetId: modelId,
    static: isStatic,
    animations: Object.fromEntries(Object.entries(animations).map(([n, a]) => [n, a.assetId])),
    jsonFile: relative(PROJECT, jsonFile),
    luaFile: relative(PROJECT, luaFile),
  };
  writeFileSync(manifestFile, JSON.stringify(manifest, null, 2));
  writeFileSync(join(outDir, 'UnitManifest.lua'), buildManifestModule(manifest));

  console.log(`\nDONE ${unitName}: model ${modelId}; animations ${Object.entries(animations).map(([n, a]) => `${n}=${a.assetId}`).join(', ')}`);
  console.log(`wrote ${relative(PROJECT, jsonFile)}, ${relative(PROJECT, luaFile)}, ${relative(PROJECT, manifestFile)}, ${relative(PROJECT, join(outDir, 'UnitManifest.lua'))}`);
}

main().catch((err) => { console.error(redact(err?.stack ?? err)); process.exit(1); });
