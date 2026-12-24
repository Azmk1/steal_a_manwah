// Upload promo/units_v4/units_still_atlas_256.png as a creator-group Image asset for SLOW MODE stills.
// Env: ROBLOX_API_KEY (asset:write, asset:read). Never prints the key.
import { readFileSync, writeFileSync, existsSync } from 'node:fs';

const API = 'https://apis.roblox.com';
const KEY = process.env.ROBLOX_API_KEY;
const GROUP = '5809182';
const FILE = new URL('../../promo/units_v4/units_still_atlas_256.png', import.meta.url).pathname;
const OUT = new URL('../../promo/units_v4/still_atlas_asset.json', import.meta.url).pathname;
if (!KEY) {
  console.error('ERROR: ROBLOX_API_KEY is not set.');
  process.exit(1);
}
const redact = (s) => String(s).split(KEY).join('<REDACTED>');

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

async function main() {
  if (existsSync(OUT)) {
    const prev = JSON.parse(readFileSync(OUT, 'utf8'));
    if (prev.assetId) {
      console.log(`already uploaded: ${prev.assetId}`);
      return;
    }
  }
  const data = readFileSync(FILE);
  const fd = new FormData();
  fd.append('request', JSON.stringify({
    assetType: 'Image',
    displayName: 'SAM Unit Still Atlas 55',
    description: 'Steal a Manhwa Pack SLOW MODE unit card stills: 55 real unit renders, 8x7 atlas, 256 px cells.',
    creationContext: { creator: { groupId: GROUP } },
  }));
  fd.append('fileContent', new Blob([data], { type: 'image/png' }), 'units_still_atlas_256.png');
  const created = await call('POST', '/assets/v1/assets', fd);
  if (!created?.path) {
    console.error('No operation path returned.');
    process.exit(1);
  }
  let asset;
  for (let i = 0; i < 72; i += 1) {
    const op = await call('GET', `/assets/v1/${created.path}`);
    if (op?.done) {
      if (op.error) {
        console.error('Upload failed:', JSON.stringify(op.error));
        process.exit(1);
      }
      asset = op.response;
      break;
    }
    await new Promise((r) => setTimeout(r, 2500));
  }
  if (!asset) {
    console.error('Upload timed out.');
    process.exit(1);
  }
  const record = {
    file: 'promo/units_v4/units_still_atlas_256.png',
    displayName: 'SAM Unit Still Atlas 55',
    assetType: asset.assetType,
    assetId: String(asset.assetId),
    rbxAssetId: `rbxassetid://${asset.assetId}`,
    moderation: asset.moderationResult?.moderationState ?? 'n/a',
    state: asset.state ?? 'n/a',
    groupId: GROUP,
    uploadedAt: new Date().toISOString(),
  };
  writeFileSync(OUT, `${JSON.stringify(record, null, 2)}\n`);
  console.log(JSON.stringify(record));
}

main().catch((err) => {
  console.error(redact(err?.stack ?? err));
  process.exit(1);
});
