// Converts Blender-style animation clips (JSON keyframes: bone, time, position, rotation)
// into Roblox KeyframeSequence .rbxmx files that use the 15 R15 part names.
//
// Input JSON shape:
//   { "fps": 30,
//     "rest": { "<R15 part name>": { "position": [x,y,z], "rotation": [x,y,z,w], "pivot"?: [x,y,z], "parent"?: name, "size"?: [x,y,z], "joint"?: name } },
//     "clips": [ { "name": "walk", "loop": true, "priority": "Movement", // Idle|Movement|Action..|Core
//                  "keyframes": [ { "bone": "LeftUpperLeg", "time": 0.0, "position": [x,y,z], "rotation": [x,y,z,w] }, ... ] } ] }
//
// Keyframe position/rotation are armature-space (world of the character at the origin), Y up,
// studs (1 glTF/Blender meter = 1 stud), same as pose_bone.matrix in Blender after axis conversion.
// Any bone without a key at time t holds its rest transform. Poses in the output are the
// joint deltas the Roblox Animator applies to each Motor6D (rest-pose relative, pivot based).
//
// CLI: node tools/unitpipe/anim_to_rbxmx.mjs --clips <file> [--outdir tools/unitpipe/out/rbxmx] [--only name]
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { R15_RIG, R15_BY_NAME, ANIMATION_PRIORITY } from './lib/r15_rig.mjs';
import { tCompose, tInv, tLerp, tFromRot, toCframeArray } from './lib/math3d.mjs';

const XML_HEADER = '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">';
const CF_FIELDS = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22'];
const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const fmt = (x) => {
  const r = Math.round(x * 1e7) / 1e7;
  return Object.is(r, -0) ? '0' : String(r);
};

// Merge rig overrides from the clips file onto the canonical R15 rig.
export function buildRig(rest = {}) {
  return R15_RIG.map((base) => {
    const o = rest[base.name] ?? {};
    return {
      ...base,
      parent: o.parent !== undefined ? o.parent : base.parent,
      joint: o.joint !== undefined ? o.joint : base.joint,
      pivot: o.pivot ?? base.pivot,
      center: o.position ?? base.center,
      size: o.size ?? base.size,
    };
  });
}

function restWorldOf(rig, rest) {
  return Object.fromEntries(rig.map((p) => [p.name, tFromRot(rest[p.name]?.position ?? p.center, rest[p.name]?.rotation ?? [0, 0, 0, 1])]));
}

function worldAt(part, world) {
  return world[part.name] ?? null;
}

// Interpolate the armature-space transform of one bone from its sorted keys at time t.
function sampleBone(keys, t, restT) {
  if (!keys || keys.length === 0) return restT;
  if (t <= keys[0].time) return keys[0].t;
  if (t >= keys[keys.length - 1].time) return keys[keys.length - 1].t;
  let lo = 0, hi = keys.length - 1;
  while (hi - lo > 1) { const mid = (lo + hi) >> 1; if (keys[mid].time <= t) lo = mid; else hi = mid; }
  const a = keys[lo], b = keys[hi];
  const span = b.time - a.time;
  return span <= 0 ? a.t : tLerp(a.t, b.t, (t - a.time) / span);
}

// Compute the pose CFrame (12 numbers) for every part at time t.
export function posesAtTime(rig, byName, restWorld, tracks, t) {
  const worlds = {};
  const worldOf = (name) => {
    if (worlds[name]) return worlds[name];
    const part = byName[name];
    const base = part.parent ? tCompose(worldOf(part.parent), tCompose(tInv(restWorld[part.parent]), restWorld[name])) : restWorld[name];
    const keyed = sampleBone(tracks[name], t, restWorld[name]);
    worlds[name] = keyed === restWorld[name] ? base : keyed;
    return worlds[name];
  };
  // Where the joint pivot sits for a part at time t (origin at the joint, orientation of the part).
  const pivotFrame = (name) => {
    const part = byName[name];
    const w = worldOf(name);
    const off = [part.pivot[0] - part.center[0], part.pivot[1] - part.center[1], part.pivot[2] - part.center[2]];
    const r = rotate(w.q, off);
    return { p: [w.p[0] + r[0], w.p[1] + r[1], w.p[2] + r[2]], q: w.q };
  };
  const poses = {};
  for (const part of rig) {
    if (!byName[part.name]) continue;
    const cur = pivotFrame(part.name);
    let restJointLocal;
    let curLocal;
    if (!part.parent) {
      restJointLocal = { p: [0, 0, 0], q: [0, 0, 0, 1] };
      curLocal = tCompose(tInv({ p: part.pivot, q: [0, 0, 0, 1] }), cur);
    } else {
      const parentPivot = byName[part.parent].pivot;
      restJointLocal = { p: [part.pivot[0] - parentPivot[0], part.pivot[1] - parentPivot[1], part.pivot[2] - parentPivot[2]], q: [0, 0, 0, 1] };
      curLocal = tCompose(tInv(pivotFrame(part.parent)), cur);
    }
    poses[part.name] = toCframeArray(tCompose(tInv(restJointLocal), curLocal));
  }
  return poses;
}

function rotate(q, v) {
  const [x, y, z, w] = q;
  const ix = w * v[0] + y * v[2] - z * v[1];
  const iy = w * v[1] + z * v[0] - x * v[2];
  const iz = w * v[2] + x * v[1] - y * v[0];
  const iw = -x * v[0] - y * v[1] - z * v[2];
  return [ix * w + iw * -x + iy * -z - iz * -y, iy * w + iw * -y + iz * -x - ix * -z, iz * w + iw * -z + ix * -y - iy * -x];
}

export function clipToRbxmx(clip, rig, rest) {
  const byName = Object.fromEntries(rig.map((p) => [p.name, p]));
  const restWorld = restWorldOf(rig, rest);
  const tracks = {};
  const times = new Set();
  for (const k of clip.keyframes) {
    if (!byName[k.bone]) throw new Error(`keyframe bone "${k.bone}" is not a rig part`);
    (tracks[k.bone] ??= []).push({ time: Number(k.time), t: tFromRot(k.position, k.rotation) });
    times.add(Math.round(Number(k.time) * 1e4) / 1e4);
  }
  for (const list of Object.values(tracks)) list.sort((a, b) => a.time - b.time);
  const sortedTimes = [...times].sort((a, b) => a - b);
  if (sortedTimes.length === 0) throw new Error(`clip ${clip.name} has no keyframes`);
  const priority = typeof clip.priority === 'number' ? clip.priority : (ANIMATION_PRIORITY[clip.priority ?? 'Core'] ?? 1000);

  let ref = 0;
  const nextRef = () => `RBX${(ref++).toString(16).toUpperCase().padStart(8, '0')}`;
  const lines = [];
  const ind = (n) => '\t'.repeat(n);
  const prop = (n, tag, name, text) => lines.push(`${ind(n)}<${tag} name="${name}">${esc(text)}</${tag}>`);

  lines.push(XML_HEADER);
  lines.push(`\t<Item class="KeyframeSequence" referent="${nextRef()}">`);
  lines.push('\t\t<Properties>');
  prop(3, 'bool', 'Loop', clip.loop ? 'true' : 'false');
  prop(3, 'string', 'Name', clip.name);
  prop(3, 'token', 'Priority', priority);
  lines.push('\t\t</Properties>');

  const emitPose = (partName, poses, level) => {
    lines.push(`${ind(level)}<Item class="Pose" referent="${nextRef()}">`);
    lines.push(`${ind(level + 1)}<Properties>`);
    const cf = poses[partName];
    lines.push(`${ind(level + 2)}<CoordinateFrame name="CFrame">`);
    CF_FIELDS.forEach((f, i) => lines.push(`${ind(level + 3)}<${f}>${fmt(cf[i])}</${f}>`));
    lines.push(`${ind(level + 2)}</CoordinateFrame>`);
    prop(level + 2, 'token', 'EasingDirection', 0);
    prop(level + 2, 'token', 'EasingStyle', 0);
    prop(level + 2, 'float', 'MaskWeight', 0);
    prop(level + 2, 'string', 'Name', partName);
    prop(level + 2, 'float', 'Weight', 1);
    lines.push(`${ind(level + 1)}</Properties>`);
    for (const child of rig) if (child.parent === partName) emitPose(child.name, poses, level + 1);
    lines.push(`${ind(level)}</Item>`);
  };

  const rootParts = rig.filter((p) => !p.parent);
  for (const t of sortedTimes) {
    const poses = posesAtTime(rig, byName, restWorld, tracks, t);
    lines.push(`\t\t<Item class="Keyframe" referent="${nextRef()}">`);
    lines.push('\t\t\t<Properties>');
    prop(4, 'string', 'Name', 'Keyframe');
    prop(4, 'float', 'Time', fmt(t));
    lines.push('\t\t\t</Properties>');
    for (const r of rootParts) emitPose(r.name, poses, 3);
    lines.push('\t\t</Item>');
  }
  lines.push('\t</Item>');
  lines.push('</roblox>');
  return lines.join('\n') + '\n';
}

// ---------- CLI ----------
if (process.argv[1] && import.meta.url === new URL(`file://${process.argv[1]}`).href) {
  const args = process.argv.slice(2);
  const get = (flag, dflt) => { const i = args.indexOf(flag); return i >= 0 ? args[i + 1] : dflt; };
  const clipsPath = get('--clips');
  if (!clipsPath) { console.error('usage: node tools/unitpipe/anim_to_rbxmx.mjs --clips <file.json> [--outdir dir] [--only clipName]'); process.exit(1); }
  const outdir = get('--outdir', join(dirname(new URL(import.meta.url).pathname), 'out', 'rbxmx'));
  const only = get('--only');
  const data = JSON.parse(readFileSync(clipsPath, 'utf8'));
  const rig = buildRig(data.rest ?? {});
  mkdirSync(outdir, { recursive: true });
  for (const clip of data.clips) {
    if (only && clip.name !== only) continue;
    const xml = clipToRbxmx(clip, rig, data.rest ?? {});
    const file = join(outdir, `${clip.name}.rbxmx`);
    writeFileSync(file, xml);
    console.log(`wrote ${file} (${clip.keyframes.length} keyframes, ${xml.length} bytes)`);
  }
}
