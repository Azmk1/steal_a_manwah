// Upload the 45 UI panel art PNGs (assets/ui_v81/*.png) as Image assets to creator group
// 5809182 with the Roblox Open Cloud Assets API, wait for Approved, and record the ids in
// devtools/uiv81/asset_ids.json.
//
// Usage (from repo root, with ROBLOX_API_KEY set):
//   node devtools/uiv81/upload_uiv81.mjs                 upload every image not yet Approved
//   node devtools/uiv81/upload_uiv81.mjs --range 0:15    only a small batch (start:end, 0-based)
//   node devtools/uiv81/upload_uiv81.mjs --only pack,units
//   node devtools/uiv81/upload_uiv81.mjs --refresh       only re-check moderation of recorded ids
//   node devtools/uiv81/upload_uiv81.mjs --dry-run       print the plan without uploading
//
// Idempotent: an image with an Approved id in asset_ids.json is never uploaded again. If an
// upload returns an id but is still Pending, the id is saved at once and a retry polls that id
// instead of creating a duplicate asset. Display name is the exact PNG file stem.
import { existsSync, readFileSync, writeFileSync, renameSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = dirname(dirname(dirname(fileURLToPath(import.meta.url))));
const ASSET_DIR = join(ROOT, 'assets', 'ui_v81');
const IDS_FILE = join(ROOT, 'devtools', 'uiv81', 'asset_ids.json');
const GROUP_ID = '5809182';
const API = 'https://apis.roblox.com';
const KEY = process.env.ROBLOX_API_KEY;
const redact = (s) => (KEY ? String(s).split(KEY).join('<REDACTED>') : String(s));

// Same key order as GuiTheme.Art.AssetIds: 21 nine-slice frames, then 24 icons.
const ORDER = [
  // 9-slice frames
  'panel_frame', 'panel_header',
  'list_item', 'list_item_selected', 'list_item_locked',
  'button_primary', 'button_primary_pressed',
  'button_secondary', 'button_secondary_pressed', 'button_disabled',
  'tab_normal', 'tab_active',
  'inset_well', 'empty_well', 'chip',
  'bar_track', 'bar_fill', 'toggle_off', 'toggle_on',
  'accent_bar', 'scrollbar_thumb',
  // icons
  'pack', 'units', 'shop', 'rebirth', 'settings', 'daily', 'ranks',
  'close', 'chevron', 'lock', 'check', 'plus', 'eye', 'coin', 'speed',
  'info', 'star', 'bag', 'cardlist', 'trails', 'summon', 'music', 'effects', 'ambience',
];

const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run');
const refreshOnly = args.includes('--refresh');
let only = null;
let range = null;
for (let i = 0; i < args.length; i += 1) {
  if (args[i] === '--only' && args[i + 1]) only = new Set(args[i + 1].split(',').map((s) => s.trim()).filter(Boolean));
  if (args[i] === '--range' && args[i + 1]) {
    const [a, b] = args[i + 1].split(':').map(Number);
    if (Number.isInteger(a) && Number.isInteger(b) && a >= 0 && b > a) range = [a, b];
  }
}
if (!ORDER.length || new Set(ORDER).size !== ORDER.length) {
  console.error('ORDER has duplicate or missing names');
  process.exit(1);
}
if (!dryRun && !KEY) {
  console.error('ERROR: ROBLOX_API_KEY is not set.');
  process.exit(1);
}

function loadDoc() {
  if (!existsSync(IDS_FILE)) {
    return {
      schema: 1,
      group: GROUP_ID,
      assetType: 'Image',
      note: 'UI panel art V81 (45 PNGs) uploaded as Image assets to creator group 5809182 with the Roblox Open Cloud Assets API. The id is ready for rbxassetid:// in GuiTheme.Art.AssetIds; moderationState Approved means it passed moderation.',
      assets: {},
    };
  }
  const doc = JSON.parse(readFileSync(IDS_FILE, 'utf8'));
  if (!doc.assets || typeof doc.assets !== 'object') doc.assets = {};
  doc.schema = doc.schema ?? 1;
  doc.group = GROUP_ID;
  doc.assetType = 'Image';
  return doc;
}

function saveDoc(doc) {
  doc.count = Object.keys(doc.assets).length;
  doc.updatedAt = new Date().toISOString();
  const tmp = `${IDS_FILE}.tmp`;
  writeFileSync(tmp, `${JSON.stringify(doc, null, 2)}\n`);
  renameSync(tmp, IDS_FILE);
}

function pngFacts(name) {
  const file = join(ASSET_DIR, `${name}.png`);
  if (!existsSync(file)) throw new Error(`missing ${file}`);
  const data = readFileSync(file);
  if (data.length < 24 || data.subarray(0, 8).toString('hex') !== '89504e470d0a1a0a') {
    throw new Error(`${name}.png is not a PNG`);
  }
  return {
    file: `assets/ui_v81/${name}.png`,
    bytes: data.length,
    width: data.readUInt32BE(16),
    height: data.readUInt32BE(20),
    sha256: createHash('sha256').update(data).digest('hex'),
    data,
  };
}

async function call(method, path, body) {
  const res = await fetch(`${API}${path}`, { method, headers: { 'x-api-key': KEY }, body });
  const text = redact(await res.text());
  let json;
  try { json = JSON.parse(text); } catch { json = undefined; }
  if (!res.ok && !(res.status === 200 && json)) {
    throw new Error(`HTTP ${res.status} ${res.statusText}: ${text}`);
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
    await new Promise((r) => setTimeout(r, 2500));
  }
  return { meta, state: meta?.moderationResult?.moderationState ?? 'Pending' };
}

async function uploadOne(doc, name, facts) {
  const fd = new FormData();
  fd.append('request', JSON.stringify({
    assetType: 'Image',
    displayName: name,
    description: `Steal a Manhwa Pack UI panel art: ${name}`,
    creationContext: { creator: { groupId: GROUP_ID } },
  }));
  fd.append('fileContent', new Blob([facts.data], { type: 'image/png' }), `${name}.png`);
  console.log(`uploading Image: ${name} (${facts.bytes} bytes, ${facts.width}x${facts.height})`);
  const created = await call('POST', '/assets/v1/assets', fd);
  if (!created?.path) throw new Error('No operation path returned.');
  let asset;
  for (let i = 0; i < 72; i += 1) {
    const op = await call('GET', `/assets/v1/${created.path}`);
    if (op?.done) {
      if (op.error) throw new Error(`Upload failed: ${JSON.stringify(op.error)}`);
      asset = op.response;
      break;
    }
    await new Promise((r) => setTimeout(r, 2000));
  }
  if (!asset) throw new Error('Upload timed out.');
  const assetId = String(asset.assetId);
  if (asset.assetType && asset.assetType !== 'Image') {
    throw new Error(`asset ${assetId} has type ${asset.assetType}, expected Image`);
  }
  const record = {
    name,
    id: assetId,
    assetId: `rbxassetid://${assetId}`,
    displayName: name,
    assetType: 'Image',
    file: facts.file,
    bytes: facts.bytes,
    width: facts.width,
    height: facts.height,
    sha256: facts.sha256,
    groupId: GROUP_ID,
    moderationState: 'Pending',
    uploadedAt: new Date().toISOString(),
  };
  // Save the id immediately so a retry polls this asset instead of uploading a duplicate.
  doc.assets[name] = record;
  saveDoc(doc);
  return record;
}

async function main() {
  if (only) {
    for (const name of only) if (!ORDER.includes(name)) throw new Error(`unknown image ${name}`);
  }
  const selected = ORDER.filter((name, index) => {
    if (only && !only.has(name)) return false;
    if (range && (index < range[0] || index >= range[1])) return false;
    return true;
  });
  const doc = loadDoc();
  let uploaded = 0;
  let refreshed = 0;
  let already = 0;
  let pending = 0;
  for (const name of selected) {
    const prior = doc.assets[name];
    const facts = pngFacts(name);
    if (prior?.id && prior.moderationState === 'Approved') {
      if (prior.displayName !== name || prior.assetId !== `rbxassetid://${prior.id}`) {
        throw new Error(`${name}: recorded id/displayName mismatch in asset_ids.json`);
      }
      already += 1;
      console.log(`${name}: already Approved as ${prior.id}, skipping`);
      continue;
    }
    if (dryRun) {
      console.log(`${name}: would ${prior?.id ? `re-check recorded id ${prior.id}` : 'upload'} (${facts.bytes} bytes)`);
      continue;
    }
    if (refreshOnly && !prior?.id) {
      console.log(`${name}: no recorded id yet, skipping in --refresh`);
      continue;
    }
    let record = prior;
    if (!record?.id) {
      record = await uploadOne(doc, name, facts);
      uploaded += 1;
    } else {
      refreshed += 1;
    }
    const checked = await waitApproved(record.id);
    const state = checked.state;
    record.moderationState = state;
    record.displayName = checked.meta?.displayName ?? record.displayName;
    record.assetType = checked.meta?.assetType ?? record.assetType;
    if (record.displayName !== name) {
      saveDoc(doc);
      throw new Error(`${name}: displayName is ${JSON.stringify(record.displayName)}, expected exact ${JSON.stringify(name)}`);
    }
    if (record.assetType !== 'Image') {
      saveDoc(doc);
      throw new Error(`${name}: assetType is ${JSON.stringify(record.assetType)}, expected Image`);
    }
    saveDoc(doc);
    if (state !== 'Approved') {
      pending += 1;
      console.error(`${name}: did not reach Approved (state ${state}); id ${record.id} saved for retry`);
      process.exit(1);
    }
    console.log(`approved: ${name} -> ${record.id}`);
  }
  const approvedTotal = Object.values(doc.assets).filter((a) => a.moderationState === 'Approved').length;
  console.log(`done: uploaded ${uploaded}, refreshed ${refreshed}, already Approved ${already}, Pending ${pending}, total Approved ${approvedTotal}/${ORDER.length}`);
}

main().catch((err) => {
  console.error(redact(err?.stack ?? err));
  process.exit(1);
});
