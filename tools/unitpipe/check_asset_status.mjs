#!/usr/bin/env node
// check_asset_status.mjs: every unit and guardian id (current low-poly model, legacy full-detail
// R15 model and old custom-rig fallback) must resolve to an Approved Model asset in group 5809182.
// Reads blender/r15_asset_ids.json and blender/guardians/asset_ids.json, calls the Open Cloud
// Assets API with ROBLOX_API_KEY (env only), and checks moderationState = Approved + state Active.
// Usage: node tools/unitpipe/check_asset_status.mjs [--limit N]

import { readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(HERE, '..', '..');
const KEY = process.env.ROBLOX_API_KEY;
const API = 'https://apis.roblox.com/assets/v1/assets/';
if (!KEY) {
  console.error('ERROR: ROBLOX_API_KEY is not set.');
  process.exit(1);
}

const r15 = JSON.parse(readFileSync(join(ROOT, 'blender', 'r15_asset_ids.json'), 'utf8'));
const guards = JSON.parse(readFileSync(join(ROOT, 'blender', 'guardians', 'asset_ids.json'), 'utf8'));

const wanted = new Map();
const want = (id, label) => {
  if (!/^\d+$/.test(String(id))) throw new Error(`bad asset id for ${label}: ${id}`);
  if (!wanted.has(String(id))) wanted.set(String(id), []);
  wanted.get(String(id)).push(label);
};

for (const [card, rec] of Object.entries(r15.units ?? {})) {
  want(rec.modelAssetId, `unit ${card} current`);
  want(rec.legacy?.modelAssetId, `unit ${card} legacy R15`);
  want(rec.fallback?.modelAssetId, `unit ${card} custom fallback`);
}
for (const [gid, rec] of Object.entries(r15.guardians ?? {})) {
  want(rec.modelAssetId, `guardian ${gid} current`);
  want(rec.legacy?.modelAssetId, `guardian ${gid} legacy R15`);
  want(rec.fallback?.modelAssetId, `guardian ${gid} custom fallback`);
}
for (const [gid, rec] of Object.entries(guards.guardians ?? {})) {
  want(rec.modelAssetId, `guardian ${gid} asset_ids current`);
  want(rec.legacy?.r15?.modelAssetId, `guardian ${gid} asset_ids legacy R15`);
  want(rec.legacy?.modelAssetId, `guardian ${gid} asset_ids custom fallback`);
}

const ids = [...wanted.keys()];
let failures = 0;
const stateCounts = {};
const concurrency = 6;
let next = 0;

async function checkOne(id) {
  const res = await fetch(API + id, { headers: { 'x-api-key': KEY } });
  if (!res.ok) {
    failures += 1;
    console.log(`FAIL ${id} (${wanted.get(id)[0]}): HTTP ${res.status}`);
    return;
  }
  const body = await res.json();
  const state = body.moderationResult?.moderationState ?? 'missing';
  stateCounts[state] = (stateCounts[state] ?? 0) + 1;
  const group = body.creationContext?.creator?.groupId;
  const ok = state === 'Approved' && body.assetType === 'Model' && body.state === 'Active' && String(group) === '5809182';
  if (!ok) {
    failures += 1;
    console.log(`FAIL ${id} (${wanted.get(id)[0]}): state=${state} assetType=${body.assetType} active=${body.state} group=${group}`);
  }
}

async function worker() {
  while (next < ids.length) {
    const id = ids[next++];
    try {
      await checkOne(id);
    } catch (err) {
      failures += 1;
      console.log(`FAIL ${id} (${wanted.get(id)[0]}): ${err.message}`);
    }
  }
}

await Promise.all(Array.from({ length: concurrency }, () => worker()));
console.log('');
console.log(
  `ASSET STATUS: ${ids.length} ids checked (${Object.entries(stateCounts).map(([k, v]) => `${k}=${v}`).join(', ') || 'none'}), ${failures} failed -> ${failures === 0 ? 'PASS' : 'FAIL'}`,
);
process.exit(failures === 0 ? 0 : 1);
