// Builds the R15 clip .rbxmx files and uploads each clip as a Roblox Animation asset
// to group 5809182 through the Open Cloud Assets API, then writes animation_ids.json.
//
// Usage:
//   node anim/upload_animations.mjs [--dry-run] [--only a,b] [--force]
// Env:
//   ROBLOX_API_KEY (required unless --dry-run)
//
// Idempotent: clips that already have an id in animation_ids.json are skipped unless --force.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildRig, clipToRbxmx } from '../tools/unitpipe/anim_to_rbxmx.mjs';

const ROOT = dirname(dirname(fileURLToPath(import.meta.url)));
const CLIP_FILES = ['anim/clips/unit_animations.clips.json', 'anim/clips/guardian_animations.clips.json', 'anim/clips/player_animations.clips.json'];
const IDS_FILE = join(ROOT, 'animation_ids.json');
const RBXMX_DIR = join(ROOT, 'anim', 'out', 'rbxmx');
const GROUP_ID = '5809182';
const API = 'https://apis.roblox.com';
const ORDER = [
  'idle_breathe', 'idle_look', 'walk_bouncy', 'run_fast', 'celebrate',
  'carry_card', 'struggle_pull', 'guardian_roar', 'guardian_carry',
  'player_sprint', 'player_slide', 'player_dodge_roll', 'player_wall_run',
  'player_double_jump', 'player_land',
];
// Stock R15 fallback ids if a player clip is rejected by moderation.
const STOCK_FALLBACK = {
  player_sprint: '507767714',
  player_slide: '507767714',
  player_dodge_roll: '507765000',
  player_wall_run: '507767714',
  player_double_jump: '507765000',
  player_land: '507765000',
};

const args = process.argv.slice(2);
const has = (name) => args.includes(name);
const flag = (name, dflt = undefined) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : dflt; };
const dryRun = has('--dry-run');
const force = has('--force');
const onlyArg = flag('--only');
const only = onlyArg ? new Set(onlyArg.split(',').map((s) => s.trim()).filter(Boolean)) : null;

const KEY = process.env.ROBLOX_API_KEY;
const redact = (s) => (KEY ? String(s).split(KEY).join('<REDACTED>') : String(s));

function usage(msg) {
  if (msg) console.error(`error: ${msg}`);
  console.error('usage: node anim/upload_animations.mjs [--dry-run] [--only a,b] [--force]');
  process.exit(1);
}

function loadLocalClips() {
  const map = new Map();
  for (const rel of CLIP_FILES) {
    const file = join(ROOT, rel);
    const data = JSON.parse(readFileSync(file, 'utf8'));
    const rig = buildRig(data.rest ?? {});
    for (const clip of data.clips) {
      if (map.has(clip.name)) throw new Error(`clip ${clip.name} appears twice`);
      map.set(clip.name, { clip, rig, rest: data.rest ?? {}, clipsJson: rel });
    }
  }
  for (const name of ORDER) if (!map.has(name)) throw new Error(`missing local clip ${name}`);
  return map;
}

async function call(label, method, path, body) {
  const res = await fetch(`${API}${path}`, { method, headers: { 'x-api-key': KEY }, body });
  const text = redact(await res.text());
  let json;
  try { json = JSON.parse(text); } catch { json = undefined; }
  if (!res.ok && !(res.status === 200 && json)) {
    console.error(`\n[${label}] HTTP ${res.status} ${res.statusText}`);
    console.error(text);
  }
  return { status: res.status, ok: res.ok, text, json };
}

function multipart(displayName, description, file) {
  const fd = new FormData();
  fd.append('request', JSON.stringify({
    assetType: 'Animation',
    displayName,
    description,
    creationContext: { creator: { groupId: GROUP_ID } },
  }));
  fd.append('fileContent', new Blob([file.data], { type: 'model/x-rbxm' }), file.filename);
  return fd;
}

async function waitOperation(label, operationPath, timeoutMs = 180000) {
  const started = Date.now();
  let last;
  while (Date.now() - started < timeoutMs) {
    last = await call(label, 'GET', `/assets/v1/${operationPath}`);
    if (last.status === 401 || last.status === 403) return { ok: false, status: last.status, body: last.text };
    if (last.json?.done) {
      if (last.json.error) return { ok: false, error: last.json.error };
      return { ok: true, asset: last.json.response };
    }
    await new Promise((r) => setTimeout(r, 2500));
  }
  return { ok: false, error: { message: `operation not done after ${timeoutMs} ms`, last: last?.json ?? last?.text } };
}

async function uploadAnimation(label, displayName, description, file) {
  console.log(`uploading Animation: ${displayName} (${file.filename}, ${file.data.length} bytes)`);
  const created = await call(label, 'POST', '/assets/v1/assets', multipart(displayName, description, file));
  if (created.status === 401 || created.status === 403) return { ok: false, status: created.status, body: created.text };
  if (!created.ok || !created.json?.path) return { ok: false, status: created.status, body: created.text };
  const done = await waitOperation(label, created.json.path);
  if (!done.ok) return done;
  console.log(`  -> asset ${done.asset.assetId} (${done.asset.assetType}, moderation ${done.asset.moderationResult?.moderationState ?? 'n/a'})`);
  return { ok: true, asset: done.asset };
}

async function readMetadata(id) {
  const got = await call(`metadata ${id}`, 'GET', `/assets/v1/assets/${id}`);
  return got.ok && got.json?.assetId ? got.json : null;
}

function clipEntry(local, assetId, asset, fallback = false) {
  const { clip, clipsJson } = local;
  const id = fallback ? STOCK_FALLBACK[clip.name] : String(assetId);
  return {
    name: clip.name,
    id,
    assetId: `rbxassetid://${id}`,
    length: clip.duration,
    frames: clip.frames,
    loop: clip.loop === true,
    priority: clip.priority,
    use: clip.use,
    rig: clip.rig,
    rigScale: clip.rigScale,
    naturalSpeed: clip.naturalSpeed ?? null,
    displayName: asset?.displayName ?? `SaMP R15 ${clip.name}`,
    moderationState: fallback ? 'RejectedFallback' : (asset?.moderationResult?.moderationState ?? null),
    fallback: fallback || undefined,
    clipsJson,
    rbxmx: `anim/out/rbxmx/${clip.name}.rbxmx`,
  };
}

async function waitApproved(label, assetId, upAsset, timeoutMs = 120000) {
  const started = Date.now();
  let meta = await readMetadata(assetId);
  let state = meta?.moderationResult?.moderationState ?? upAsset?.moderationResult?.moderationState;
  while (state !== 'Approved' && state !== 'Rejected' && Date.now() - started < timeoutMs) {
    await new Promise((r) => setTimeout(r, 3000));
    meta = (await readMetadata(assetId)) ?? meta;
    state = meta?.moderationResult?.moderationState ?? state;
  }
  console.log(`  -> ${label} moderation ${state ?? 'n/a'}`);
  return { meta: meta ?? upAsset, state };
}

async function main() {
  if (!dryRun && !KEY) usage('ROBLOX_API_KEY is not set');
  const local = loadLocalClips();
  const selected = ORDER.filter((name) => !only || only.has(name));
  if (selected.length === 0) usage('no clips selected');
  if (only) for (const name of only) if (!local.has(name)) usage(`unknown clip ${name}`);

  // 1. Build every selected .rbxmx locally first (fail fast before any upload).
  mkdirSync(RBXMX_DIR, { recursive: true });
  const prepared = [];
  for (const name of selected) {
    const l = local.get(name);
    const xml = clipToRbxmx(l.clip, l.rig, l.rest);
    const file = join(RBXMX_DIR, `${name}.rbxmx`);
    writeFileSync(file, xml);
    prepared.push({ ...l, file, name });
    console.log(`built ${l.clipsJson} -> anim/out/rbxmx/${name}.rbxmx (${xml.length} bytes, ${l.clip.duration}s, ${l.clip.loop ? 'loop' : 'one-shot'})`);
  }

  // 2. Load existing ids so the script is idempotent.
  let existing = { schema: 1, group: GROUP_ID, rigType: 'R15', fps: 30, clips: [] };
  if (existsSync(IDS_FILE)) existing = JSON.parse(readFileSync(IDS_FILE, 'utf8'));
  const byName = new Map((existing.clips ?? []).map((c) => [c.name, c]));

  if (dryRun) {
    console.log(`dry run: no uploads made (${prepared.length} clip(s) prepared, ${byName.size} id(s) recorded)`);
    return;
  }

  // 3. Upload each clip that has no id yet (or all selected with --force).
  for (const p of prepared) {
    const prior = byName.get(p.name);
    if (prior?.id && !force) {
      if (prior.length !== p.clip.duration || prior.loop !== (p.clip.loop === true)) {
        usage(`${p.name} id ${prior.id} exists but metadata differs from the local clip; rerun with --force after checking`);
      }
      console.log(`${p.name}: already uploaded as ${prior.id}, skipping`);
      continue;
    }
    const displayName = `SaMP R15 ${p.name}`;
    const description = `Steal a Manhwa Pack R15 character animation ${p.name}: ${p.clip.use}`;
    const up = await uploadAnimation(`Animation ${p.name}`, displayName, description, {
      filename: `${p.name}.rbxmx`,
      data: readFileSync(p.file),
    });
    if (!up.ok) {
      console.error(`animation upload failed for ${p.name}: ${JSON.stringify(up)}`);
      // Persist whatever succeeded so a rerun does not upload the same clip twice.
      writeIds(existing, byName);
      process.exit(3);
    }
    const assetId = String(up.asset.assetId);
    const checked = await waitApproved(`Animation ${p.name}`, assetId, up.asset);
    const meta = checked.meta;
    if (meta && meta.assetType && meta.assetType !== 'Animation') {
      console.error(`asset ${assetId} has type ${meta.assetType}, expected Animation`);
      process.exit(4);
    }
    if (checked.state === 'Rejected') {
      if (!STOCK_FALLBACK[p.name]) {
        console.error(`animation ${p.name} was rejected and has no stock fallback`);
        process.exit(5);
      }
      console.warn(`animation ${p.name} was rejected; recording stock fallback ${STOCK_FALLBACK[p.name]}`);
      // Remove the rejected id from the public catalog; the client uses the stock fallback.
      byName.set(p.name, clipEntry(p, assetId, meta, true));
    } else {
      byName.set(p.name, clipEntry(p, assetId, meta));
    }
    writeIds(existing, byName);
  }
  writeIds(existing, byName);

  const missing = ORDER.filter((name) => !byName.has(name));
  console.log(`done: ${ORDER.length - missing.length}/${ORDER.length} clips have ids${missing.length ? ` (missing: ${missing.join(', ')})` : ''}`);
}

function writeIds(existing, byName) {
  const clips = ORDER.map((name) => byName.get(name)).filter(Boolean);
  const out = {
    schema: existing.schema ?? 1,
    group: GROUP_ID,
    rigType: 'R15',
    fps: existing.fps ?? 30,
    updatedAt: new Date().toISOString(),
    note: 'Steal a Manhwa Pack shared R15 character animations (30 fps). Uploaded as Animation assets to creator group 5809182 with the Open Cloud Assets API. assetId is ready for Animation.AnimationId; length is in seconds, loop marks looping clips, use is the intended gameplay use.',
    clips,
  };
  writeFileSync(IDS_FILE, JSON.stringify(out, null, 2) + '\n');
}

main().catch((err) => {
  console.error(redact(err?.stack ?? err));
  process.exit(1);
});
