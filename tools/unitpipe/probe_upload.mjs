// Real HTTP probes of the Roblox Open Cloud Assets API for this project's key.
// Records every request shape and the exact HTTP status + body to tools/unitpipe/out/probe-log.json.
// Run: node tools/unitpipe/probe_upload.mjs (needs ROBLOX_API_KEY, ROBLOX_UNIVERSE_ID; run test/make_test_unit.mjs and test/test_pose.mjs first)
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = dirname(fileURLToPath(import.meta.url));
const KEY = process.env.ROBLOX_API_KEY;
const UNIVERSE = process.env.ROBLOX_UNIVERSE_ID;
const BASE = 'https://apis.roblox.com';
const log = { when: new Date().toISOString(), universeId: UNIVERSE, steps: [] };

function redact(text) {
  return KEY ? String(text).split(KEY).join('<REDACTED>') : String(text);
}

async function request(label, method, url, { headers = {}, form } = {}) {
  const step = { label, method, url, requestShape: form ? Object.fromEntries(Object.entries(form).map(([k, v]) => [k, v.file ? `file:${v.filename} (${v.type}, ${v.data.length} bytes)` : v.value.slice(0, 300)])) : undefined };
  const res = await fetch(url, { method, headers: { 'x-api-key': KEY, ...headers }, body: form ? buildForm(form) : undefined });
  const text = redact(await res.text());
  step.status = res.status;
  step.body = text.length > 4000 ? text.slice(0, 4000) + '…' : text;
  try { step.json = JSON.parse(text); } catch { /* not json */ }
  log.steps.push(step);
  console.log(`\n[${label}] ${res.status} ${res.statusText}\n  req: ${step.requestShape ? JSON.stringify(step.requestShape).slice(0, 400) : '(no body)'}\n  res: ${step.body.slice(0, 600)}`);
  return step;
}

function buildForm(fields) {
  const fd = new FormData();
  for (const [k, v] of Object.entries(fields)) {
    if (v.file) fd.append(k, new Blob([v.data], { type: v.type }), v.filename);
    else fd.append(k, v.value);
  }
  return fd;
}

async function poll(operationPath, maxMs = 120000) {
  const start = Date.now();
  let step;
  while (Date.now() - start < maxMs) {
    step = await request('poll operation', 'GET', `${BASE}/assets/v1/${operationPath}`);
    if (step.json?.done) return step;
    await new Promise((r) => setTimeout(r, 2500));
  }
  return step;
}

// Group id: this universe belongs to a group; assets must be created under that group.
async function findCreator() {
  const r = await fetch(`${BASE}/cloud/v2/universes/${UNIVERSE}`, { headers: { 'x-api-key': KEY } });
  const j = await r.json();
  const g = j.group ? String(j.group).replace('groups/', '') : null;
  const creator = g ? { groupId: g } : null;
  log.creator = creator ?? { error: 'universe has no group; pass --userId', universe: j };
  console.log('creator:', JSON.stringify(log.creator));
  return creator;
}

async function createAsset(label, assetType, { filename, type, data }, creator, displayName, description) {
  return request(label, 'POST', `${BASE}/assets/v1/assets`, {
    form: {
      request: { value: JSON.stringify({ assetType, displayName, description, creationContext: { creator } }) },
      fileContent: { file: true, filename, type, data },
    },
  });
}

const creator = await findCreator();
const glb = readFileSync(join(ROOT, 'test', 'test_unit', 'test_unit.glb'));
const rbxmx = readFileSync(join(ROOT, 'test', 'test_unit', 'rbxmx', 'test_walk.rbxmx'));
const tag = `unitpipe probe ${Date.now()}`;

if (creator?.groupId) {
  // 1a. Model from GLB
  const model = await createAsset('Model from GLB (model/gltf-binary)', 'Model', { filename: 'test_unit.glb', type: 'model/gltf-binary', data: glb }, creator, `${tag} model`, 'unitpipe test character (stand-in humanoid)');
  if (model.status === 200 && model.json?.path) { const p = await poll(model.json.path); log.modelOperation = p.json; }
  else log.modelOperation = { rejectedAtCreate: model.json ?? model.body };

  // 1b. Mesh from GLB (expected to fail: Mesh only takes Roblox mesh data)
  await createAsset('Mesh from GLB (model/gltf-binary)', 'Mesh', { filename: 'test_unit.glb', type: 'model/gltf-binary', data: glb }, creator, `${tag} mesh`, 'unitpipe mesh probe');

  // 1c. Mesh from GLB with the documented content type for Mesh
  await createAsset('Mesh from GLB (model/x-file-mesh-data)', 'Mesh', { filename: 'test_unit.glb', type: 'model/x-file-mesh-data', data: glb }, creator, `${tag} mesh 2`, 'unitpipe mesh probe 2');

  // 2. Animation from KeyframeSequence rbxmx
  const anim = await createAsset('Animation from rbxmx (model/x-rbxm)', 'Animation', { filename: 'test_walk.rbxmx', type: 'model/x-rbxm', data: rbxmx }, creator, `${tag} walk`, 'unitpipe test walk animation');
  if (anim.status === 200 && anim.json?.path) { const p = await poll(anim.json.path); log.animationOperation = p.json; }
  else log.animationOperation = { rejectedAtCreate: anim.json ?? anim.body };

  // Extra evidence: rbxmx sent as model/x-rbxmx (the MIME the docs print for .rbxmx)
  await createAsset('Animation from rbxmx (model/x-rbxmx)', 'Animation', { filename: 'test_walk.rbxmx', type: 'model/x-rbxmx', data: rbxmx }, creator, `${tag} walk 2`, 'unitpipe mime probe');
}

mkdirSync(join(ROOT, 'out'), { recursive: true });
writeFileSync(join(ROOT, 'out', 'probe-log.json'), JSON.stringify(log, null, 2));
console.log('\nwrote tools/unitpipe/out/probe-log.json');
