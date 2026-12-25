// Upload the ANIM_V81 stage 1 clips (idle_heavy_v81, walk_heavy_v81) as Animation assets to
// creator group 5809182, wait for Approved, and record the ids in devtools/animv81/asset_ids.json.
// Usage: node devtools/animv81/upload_animv81.mjs (from repo root, with ROBLOX_API_KEY set)
// Idempotent: an entry already present in asset_ids.json by name is never uploaded again.
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = dirname(dirname(dirname(fileURLToPath(import.meta.url))));
const IDS_FILE = join(ROOT, 'devtools', 'animv81', 'asset_ids.json');
const RBXMX_DIR = join(ROOT, 'devtools', 'animv81', 'out', 'rbxmx');
const GROUP_ID = '5809182';
const API = 'https://apis.roblox.com';
const KEY = process.env.ROBLOX_API_KEY;
const redact = (s) => (KEY ? String(s).split(KEY).join('<REDACTED>') : String(s));

const CLIPS = [
  { name: 'idle_heavy_v81', length: 1, frames: 30, loop: true, priority: 'Idle', rig: 'unit', rigScale: 1, naturalSpeed: null,
    use: 'ANIM_V81 stage 1 heavy unit idle loop: lower resting stance, slow deep breath with an eased settle.' },
  { name: 'walk_heavy_v81', length: 0.8, frames: 24, loop: true, priority: 'Movement', rig: 'unit', rigScale: 1, naturalSpeed: 2.6,
    use: 'ANIM_V81 stage 1 heavy unit walk loop: contact, down, passing and up with a weighted dip and opposite arm swing.' },
];

if (!KEY) {
  console.error('ERROR: ROBLOX_API_KEY is not set.');
  process.exit(1);
}

function loadIds() {
  if (!existsSync(IDS_FILE)) return { schema: 1, group: GROUP_ID, rigType: 'R15', fps: 30, clips: [] };
  return JSON.parse(readFileSync(IDS_FILE, 'utf8'));
}

async function call(method, path, body) {
  const res = await fetch(`${API}${path}`, { method, headers: { 'x-api-key': KEY }, body });
  const text = redact(await res.text());
  let json;
  try { json = JSON.parse(text); } catch { json = undefined; }
  if (!res.ok && !(res.status === 200 && json)) {
    console.error(`HTTP ${res.status} ${res.statusText}: ${text}`);
    process.exit(1);
  }
  return json;
}

async function waitApproved(assetId, timeoutMs = 180000) {
  const started = Date.now();
  let meta;
  while (Date.now() - started < timeoutMs) {
    meta = await call('GET', `/assets/v1/assets/${assetId}`);
    const state = meta?.moderationResult?.moderationState;
    if (state === 'Approved' || state === 'Rejected') return { meta, state };
    await new Promise((r) => setTimeout(r, 3000));
  }
  return { meta, state: meta?.moderationResult?.moderationState ?? 'n/a' };
}

async function main() {
  const store = loadIds();
  const byName = new Map((store.clips ?? []).map((c) => [c.name, c]));
  let changed = false;
  for (const clip of CLIPS) {
    const prior = byName.get(clip.name);
    if (prior && prior.id) {
      console.log(`${clip.name}: already recorded as ${prior.id}, skipping upload`);
      continue;
    }
    const file = join(RBXMX_DIR, `${clip.name}.rbxmx`);
    if (!existsSync(file)) { console.error(`missing ${file}; run lune run animv81/export_rbxmx.luau first`); process.exit(1); }
    const data = readFileSync(file);
    const sha256 = createHash('sha256').update(data).digest('hex');
    const fd = new FormData();
    fd.append('request', JSON.stringify({
      assetType: 'Animation',
      displayName: clip.name,
      description: `Steal a Manhwa Pack R15 character animation ${clip.name}: ${clip.use}`,
      creationContext: { creator: { groupId: GROUP_ID } },
    }));
    fd.append('fileContent', new Blob([data], { type: 'model/x-rbxm' }), `${clip.name}.rbxmx`);
    console.log(`uploading Animation: ${clip.name} (${data.length} bytes, ${clip.frames} frames)`);
    const created = await call('POST', '/assets/v1/assets', fd);
    if (!created?.path) { console.error('No operation path returned.'); process.exit(1); }
    let asset;
    for (let i = 0; i < 72; i += 1) {
      const op = await call('GET', `/assets/v1/${created.path}`);
      if (op?.done) {
        if (op.error) { console.error('Upload failed:', JSON.stringify(op.error)); process.exit(1); }
        asset = op.response;
        break;
      }
      await new Promise((r) => setTimeout(r, 2500));
    }
    if (!asset) { console.error('Upload timed out.'); process.exit(1); }
    const assetId = String(asset.assetId);
    if (asset.assetType && asset.assetType !== 'Animation') {
      console.error(`asset ${assetId} has type ${asset.assetType}, expected Animation`);
      process.exit(1);
    }
    const checked = await waitApproved(assetId);
    if (checked.state !== 'Approved') {
      console.error(`${clip.name} did not reach Approved (state ${checked.state}); not recorded`);
      process.exit(1);
    }
    // Check again before recording so a parallel run cannot create a duplicate entry by name.
    const current = loadIds();
    if ((current.clips ?? []).some((c) => c.name === clip.name && c.id)) {
      console.log(`${clip.name}: already recorded after upload; keeping existing entry`);
      continue;
    }
    const record = {
      name: clip.name,
      id: assetId,
      assetId: `rbxassetid://${assetId}`,
      displayName: clip.name,
      assetType: 'Animation',
      length: clip.length,
      frames: clip.frames,
      loop: clip.loop,
      priority: clip.priority,
      rig: clip.rig,
      rigScale: clip.rigScale,
      naturalSpeed: clip.naturalSpeed,
      use: clip.use,
      groupId: GROUP_ID,
      moderationState: checked.state,
      uploadedAt: new Date().toISOString(),
      rbxmx: `devtools/animv81/out/rbxmx/${clip.name}.rbxmx`,
      rbxmxSha256: sha256,
    };
    current.schema = current.schema ?? 1;
    current.group = GROUP_ID;
    current.rigType = 'R15';
    current.fps = 30;
    current.note = 'ANIM_V81 stage 1 unit clips uploaded as Animation assets to creator group 5809182 with the Open Cloud Assets API. assetId is ready for Animation.AnimationId.';
    current.clips = [...(current.clips ?? []).filter((c) => c.name !== clip.name), record];
    writeFileSync(IDS_FILE, `${JSON.stringify(current, null, 2)}\n`);
    byName.set(clip.name, record);
    changed = true;
    console.log(`approved: ${clip.name} -> ${assetId}`);
  }
  if (!changed) console.log('asset_ids.json already has both clips; no uploads made');
}

main().catch((err) => {
  console.error(redact(err?.stack ?? err));
  process.exit(1);
});
