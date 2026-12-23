// Builds a stand-in humanoid test unit for the upload pipe:
//   test_unit.glb        16 named box parts (15 R15 body parts + HumanoidRootPart), vertex colors
//   test_unit.clips.json idle 1.000 s, walk 0.933 s, run 0.600 s at 30 fps
// Run: node tools/unitpipe/test/make_test_unit.mjs
import { writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { R15_RIG, R15_BY_NAME } from '../lib/r15_rig.mjs';
import { qFromAxisAngle, qMul, tCompose, tFromRot } from '../lib/math3d.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const FPS = 30;

// ---------- GLB writer (glTF 2.0 binary, no dependencies) ----------
const FACES = [
  { n: [1, 0, 0], u: [0, 0, -1], v: [0, 1, 0] }, { n: [-1, 0, 0], u: [0, 0, 1], v: [0, 1, 0] },
  { n: [0, 1, 0], u: [1, 0, 0], v: [0, 0, -1] }, { n: [0, -1, 0], u: [1, 0, 0], v: [0, 0, 1] },
  { n: [0, 0, 1], u: [1, 0, 0], v: [0, 1, 0] }, { n: [0, 0, -1], u: [-1, 0, 0], v: [0, 1, 0] },
];

function boxData(size, color) {
  const h = [size[0] / 2, size[1] / 2, size[2] / 2];
  const pos = [], nrm = [], col = [], idx = [];
  for (let f = 0; f < 6; f++) {
    const { n, u, v } = FACES[f];
    const base = f * 4;
    for (const [su, sv] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
      pos.push(su * u[0] * h[0] + sv * v[0] * h[1] + n[0] * h[2], su * u[1] * h[0] + sv * v[1] * h[1] + n[1] * h[2], su * u[2] * h[0] + sv * v[2] * h[1] + n[2] * h[2]);
      nrm.push(n[0], n[1], n[2]);
      col.push(color[0], color[1], color[2]);
    }
    idx.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  return { pos, nrm, col, idx };
}

function buildGlb() {
  const chunks = [];
  const bufferViews = [], accessors = [], meshes = [], nodes = [];
  let offset = 0;
  const push = (typedArray, target) => {
    const buf = Buffer.from(typedArray.buffer, typedArray.byteOffset, typedArray.byteLength);
    const pad = (4 - (offset % 4)) % 4;
    if (pad) { chunks.push(Buffer.alloc(pad)); offset += pad; }
    const view = { buffer: 0, byteOffset: offset, byteLength: buf.length };
    if (target) view.target = target;
    bufferViews.push(view);
    chunks.push(buf);
    offset += buf.length;
    return bufferViews.length - 1;
  };
  R15_RIG.forEach((part, i) => {
    const { pos, nrm, col, idx } = boxData(part.size, part.color);
    const p = new Float32Array(pos), n = new Float32Array(nrm), c = new Float32Array(col), ix = new Uint16Array(idx);
    const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
    for (let k = 0; k < p.length; k += 3) for (let a = 0; a < 3; a++) { min[a] = Math.min(min[a], p[k + a]); max[a] = Math.max(max[a], p[k + a]); }
    const vPos = push(p, 34962), vNrm = push(n, 34962), vCol = push(c, 34962), vIdx = push(ix, 34963);
    const aPos = accessors.push({ bufferView: vPos, componentType: 5126, count: p.length / 3, type: 'VEC3', min, max }) - 1;
    const aNrm = accessors.push({ bufferView: vNrm, componentType: 5126, count: n.length / 3, type: 'VEC3' }) - 1;
    const aCol = accessors.push({ bufferView: vCol, componentType: 5126, count: c.length / 3, type: 'VEC3' }) - 1;
    const aIdx = accessors.push({ bufferView: vIdx, componentType: 5123, count: ix.length, type: 'SCALAR' }) - 1;
    const mesh = meshes.push({ name: part.name, primitives: [{ attributes: { POSITION: aPos, NORMAL: aNrm, COLOR_0: aCol }, indices: aIdx, material: 0 }] }) - 1;
    nodes.push({ name: part.name, mesh, translation: part.center });
  });

  const bin = Buffer.concat(chunks);
  const gltf = {
    asset: { version: '2.0', generator: 'unitpipe-test-unit' },
    scene: 0,
    scenes: [{ name: 'TestUnit', nodes: nodes.map((_, i) => i) }],
    nodes, meshes,
    materials: [{ name: 'UnitVertexColor', pbrMetallicRoughness: { baseColorFactor: [1, 1, 1, 1], metallicFactor: 0, roughnessFactor: 0.85 } }],
    accessors, bufferViews,
    buffers: [{ byteLength: bin.length }],
  };
  let json = Buffer.from(JSON.stringify(gltf), 'utf8');
  const jpad = (4 - (json.length % 4)) % 4;
  if (jpad) json = Buffer.concat([json, Buffer.alloc(jpad, 0x20)]);
  const bpad = (4 - (bin.length % 4)) % 4;
  const binPadded = bpad ? Buffer.concat([bin, Buffer.alloc(bpad)]) : bin;
  const header = Buffer.alloc(12);
  header.writeUInt32LE(0x46546c67, 0); header.writeUInt32LE(2, 4);
  header.writeUInt32LE(12 + 8 + json.length + 8 + binPadded.length, 8);
  const jh = Buffer.alloc(8); jh.writeUInt32LE(json.length, 0); jh.writeUInt32LE(0x4e4f534a, 4);
  const bh = Buffer.alloc(8); bh.writeUInt32LE(binPadded.length, 0); bh.writeUInt32LE(0x004e4942, 4);
  return Buffer.concat([header, jh, json, bh, binPadded]);
}

// ---------- Animation clips ----------
const restWorld = Object.fromEntries(R15_RIG.map((p) => [p.name, tFromRot(p.center, [0, 0, 0, 1])]));
const restLocal = Object.fromEntries(R15_RIG.map((p) => [p.name, p.parent ? tCompose(tInv(restWorld[p.parent]), restWorld[p.name]) : restWorld[p.name]]));
function tInv(t) { return { p: [-t.p[0], -t.p[1], -t.p[2]], q: [-t.q[0], -t.q[1], -t.q[2], t.q[3]] }; }

// D(part) = T(pivot + offset) * R(q) * T(-pivot): rotates the part and its children around its joint pivot.
function deform(partName, pitch, offsetY = 0) {
  const pivot = R15_BY_NAME[partName].pivot;
  const T = (v) => ({ p: v, q: [0, 0, 0, 1] });
  const rotAboutPivot = { p: [pivot[0], pivot[1] + offsetY, pivot[2]], q: qFromAxisAngle([1, 0, 0], pitch) };
  return tCompose(rotAboutPivot, T([-pivot[0], -pivot[1], -pivot[2]]));
}

function poseAt(name, frame, frames) {
  const ph = (2 * Math.PI * frame) / frames;
  const s = Math.sin(ph), c = Math.cos(ph);
  const sw = (k, off = 0) => Math.sin(k * ph + off);
  switch (name) {
    case 'test_idle': {
      const d = {};
      d.UpperTorso = deform('UpperTorso', 0.025 * sw(1), 0.03 * sw(2));
      d.Head = deform('Head', -0.03 * sw(2));
      d.LeftUpperArm = deform('LeftUpperArm', 0.05 * sw(1));
      d.RightUpperArm = deform('RightUpperArm', 0.05 * sw(1, Math.PI));
      d.LeftLowerArm = deform('LeftLowerArm', -0.08 - 0.04 * sw(1));
      d.RightLowerArm = deform('RightLowerArm', -0.08 - 0.04 * sw(1));
      return d;
    }
    case 'test_walk': {
      const d = {};
      d.LowerTorso = deform('LowerTorso', 0, 0.05 * Math.abs(s) - 0.05);
      d.UpperTorso = deform('UpperTorso', 0.06);
      d.LeftUpperLeg = deform('LeftUpperLeg', 0.45 * s);
      d.RightUpperLeg = deform('RightUpperLeg', -0.45 * s);
      d.LeftLowerLeg = deform('LeftLowerLeg', 0.55 * Math.max(0, Math.sin(ph + 1.9)));
      d.RightLowerLeg = deform('RightLowerLeg', 0.55 * Math.max(0, Math.sin(ph + Math.PI + 1.9)));
      d.LeftUpperArm = deform('LeftUpperArm', -0.4 * s);
      d.RightUpperArm = deform('RightUpperArm', 0.4 * s);
      d.LeftLowerArm = deform('LeftLowerArm', -0.35 - 0.15 * s);
      d.RightLowerArm = deform('RightLowerArm', -0.35 + 0.15 * s);
      return d;
    }
    case 'test_run': {
      const d = {};
      d.LowerTorso = deform('LowerTorso', 0.1, 0.12 * Math.abs(s) - 0.06);
      d.UpperTorso = deform('UpperTorso', 0.18);
      d.Head = deform('Head', -0.12);
      d.LeftUpperLeg = deform('LeftUpperLeg', 0.8 * s);
      d.RightUpperLeg = deform('RightUpperLeg', -0.8 * s);
      d.LeftLowerLeg = deform('LeftLowerLeg', 1.1 * Math.max(0, Math.sin(ph + 1.7)));
      d.RightLowerLeg = deform('RightLowerLeg', 1.1 * Math.max(0, Math.sin(ph + Math.PI + 1.7)));
      d.LeftUpperArm = deform('LeftUpperArm', -0.75 * s);
      d.RightUpperArm = deform('RightUpperArm', 0.75 * s);
      d.LeftLowerArm = deform('LeftLowerArm', -1.3);
      d.RightLowerArm = deform('RightLowerArm', -1.3);
      return d;
    }
    default:
      throw new Error(`unknown clip ${name}`);
  }
}

function worldPose(name, frame, frames) {
  const d = poseAt(name, frame, frames);
  const cache = {};
  const visit = (partName) => {
    if (cache[partName]) return cache[partName];
    let base;
    if (partName === 'HumanoidRootPart') base = restWorld[partName];
    else base = tCompose(visit(R15_BY_NAME[partName].parent), restLocal[partName]);
    cache[partName] = d[partName] ? tCompose(d[partName], base) : base;
    return cache[partName];
  };
  return Object.fromEntries(R15_RIG.map((p) => [p.name, visit(p.name)]));
}

const CLIPS = [
  { name: 'test_idle', loop: true, priority: 'Core', frames: 30 },
  { name: 'test_walk', loop: true, priority: 'Movement', frames: 28 },
  { name: 'test_run', loop: true, priority: 'Movement', frames: 18 },
];

const clips = CLIPS.map((c) => {
  const keyframes = [];
  for (let f = 0; f <= c.frames; f++) {
    const w = worldPose(c.name, f, c.frames);
    for (const part of R15_RIG) {
      const t = w[part.name];
      keyframes.push({ bone: part.name, time: +(f / FPS).toFixed(6), position: t.p.map((v) => +v.toFixed(5)), rotation: t.q.map((v) => +v.toFixed(6)) });
    }
  }
  return { name: c.name, loop: c.loop, priority: c.priority, fps: FPS, duration: +(c.frames / FPS).toFixed(4), keyframes };
});

const rest = Object.fromEntries(R15_RIG.map((p) => [p.name, { position: p.center, rotation: [0, 0, 0, 1], pivot: p.pivot, size: p.size, parent: p.parent, joint: p.joint }]));

mkdirSync(join(HERE, 'test_unit'), { recursive: true });
writeFileSync(join(HERE, 'test_unit', 'test_unit.glb'), buildGlb());
writeFileSync(join(HERE, 'test_unit', 'test_unit.clips.json'), JSON.stringify({ unit: 'TestUnit', fps: FPS, rest, clips }, null, 1));
console.log('wrote test_unit.glb and test_unit.clips.json:', CLIPS.map((c) => `${c.name}=${(c.frames / FPS).toFixed(3)}s`).join(', '));
