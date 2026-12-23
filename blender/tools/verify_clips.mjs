// Verify a unit's clips JSON against the repo's unitpipe importer math (anim_to_rbxmx.mjs).
// Run: node blender/tools/verify_clips.mjs blender/units/p1-09/p1-09.clips.json
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join, basename } from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildRig, clipToRbxmx, posesAtTime } from '../game/tools/unitpipe/anim_to_rbxmx.mjs';
import { tFromRot } from '../game/tools/unitpipe/lib/math3d.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const file = process.argv[2];
if (!file) { console.error('usage: node verify_clips.mjs <unit.clips.json>'); process.exit(1); }
const data = JSON.parse(readFileSync(file, 'utf8'));
const rig = buildRig(data.rest ?? {});
const byName = Object.fromEntries(rig.map((p) => [p.name, p]));
const R15 = ['HumanoidRootPart', 'LowerTorso', 'UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand',
  'RightUpperArm', 'RightLowerArm', 'RightHand', 'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot'];
const EXPECT = { idle: 1.0, walk: 0.9, run: 0.6 };
const fails = [];
const restWorld = Object.fromEntries(rig.map((p) => [p.name, tFromRot(data.rest[p.name].position, data.rest[p.name].rotation)]));

if (data.fps !== 30) fails.push(`fps ${data.fps} != 30`);
for (const n of R15) {
  const r = data.rest?.[n];
  if (!r) { fails.push(`rest missing ${n}`); continue; }
  for (const key of ['position', 'pivot', 'size']) if (!Array.isArray(r[key]) || r[key].length !== 3) fails.push(`rest.${n}.${key} bad`);
  if (r.rotation.length !== 4) fails.push(`rest.${n}.rotation bad`);
}
console.log(`CLIPS unit=${data.unit} fps=${data.fps} rest_parts=${Object.keys(data.rest ?? {}).length} clips=${data.clips.map((c) => c.name).join(',')}`);
if (Object.keys(data.rest ?? {}).length !== 16) fails.push('rest must have 16 parts');

// total character height from the rest bounding boxes
let top = -Infinity, bottom = Infinity;
for (const p of rig) { top = Math.max(top, p.center[1] + p.size[1] / 2); bottom = Math.min(bottom, p.center[1] - p.size[1] / 2); }
console.log(`CLIPS height=${(top - bottom).toFixed(3)} studs = ${((top - bottom) * 0.28).toFixed(3)} m (Roblox)`);

for (const clip of data.clips) {
  const n = Math.round(clip.duration * 30);
  const exp = EXPECT[clip.name];
  if (exp === undefined) { fails.push(`unexpected clip ${clip.name}`); continue; }
  if (Math.abs(clip.duration - exp) > 0.02) fails.push(`${clip.name}: duration ${clip.duration} != ${exp}`);
  if (clip.keyframes.length !== (n + 1) * 16) fails.push(`${clip.name}: ${clip.keyframes.length} keyframes != ${(n + 1) * 16}`);
  const tracks = {};
  const times = new Set();
  for (const k of clip.keyframes) {
    if (!byName[k.bone]) fails.push(`${clip.name}: unknown bone ${k.bone}`);
    (tracks[k.bone] ??= []).push({ time: Number(k.time), t: tFromRot(k.position, k.rotation) });
    times.add(Math.round(Number(k.time) * 1e4) / 1e4);
  }
  for (const l of Object.values(tracks)) l.sort((a, b) => a.time - b.time);
  const sorted = [...times].sort((a, b) => a - b);
  const t0 = sorted[0], tN = sorted[sorted.length - 1];
  if (Math.abs(t0) > 1e-6 || Math.abs(tN - clip.duration) > 1e-3) fails.push(`${clip.name}: time range ${t0}..${tN} != 0..${clip.duration}`);
  // loop closure on the raw keys
  let loopPos = 0, loopRot = 0;
  for (const b of R15) {
    const a = tracks[b][0].t, z = tracks[b][tracks[b].length - 1].t;
    loopPos = Math.max(loopPos, Math.hypot(a.p[0] - z.p[0], a.p[1] - z.p[1], a.p[2] - z.p[2]));
    loopRot = Math.max(loopRot, 1 - Math.abs(a.q[0] * z.q[0] + a.q[1] * z.q[1] + a.q[2] * z.q[2] + a.q[3] * z.q[3]));
  }
  // joint deltas via the importer's own math
  const p0 = posesAtTime(rig, byName, restWorld, tracks, 0);
  const pN = posesAtTime(rig, byName, restWorld, tracks, tN);
  const pMid = posesAtTime(rig, byName, restWorld, tracks, clip.duration * 0.25);
  let loopDelta = 0, detErr = 0, maxJointMove = 0, rootBob = 0, maxRootSide = 0;
  for (const b of R15) {
    for (let i = 0; i < 12; i++) loopDelta = Math.max(loopDelta, Math.abs(p0[b][i] - pN[b][i]));
    const c = pMid[b];
    const det = c[3] * (c[7] * c[11] - c[8] * c[10]) - c[4] * (c[6] * c[11] - c[8] * c[9]) + c[5] * (c[6] * c[10] - c[7] * c[9]);
    detErr = Math.max(detErr, Math.abs(det - 1));
    const trans = Math.hypot(c[0], c[1], c[2]);
    maxJointMove = Math.max(maxJointMove, trans);
    if (b === 'LowerTorso') { rootBob = c[1]; maxRootSide = Math.hypot(c[0], c[2]); }
  }
  const hip = pMid.LeftUpperLeg, elbow = pMid.LeftLowerArm;
  // rotation angle of joint delta from matrix trace
  const ang = (c) => Math.acos(Math.min(1, Math.max(-1, (c[3] + c[7] + c[11] - 1) / 2))) * 180 / Math.PI;
  const xml = clipToRbxmx(clip, rig, data.rest);
  const kfCount = (xml.match(/<Item class="Keyframe"/g) ?? []).length;
  console.log(`CLIPS ${clip.name}: dur=${clip.duration}s frames=${n} keys=${clip.keyframes.length} loopPosErr=${loopPos.toExponential(2)} loopRotErr=${loopRot.toExponential(2)} jointLoopDelta=${loopDelta.toExponential(2)} detErr=${detErr.toExponential(2)} maxJointOffset=${maxJointMove.toFixed(3)} rootBobY=${rootBob.toFixed(3)} rootSideXZ=${maxRootSide.toFixed(3)} hipRot=${ang(hip).toFixed(1)}deg elbowRot=${ang(elbow).toFixed(1)}deg rbxmx=${xml.length}B keyframes=${kfCount}`);
  if (loopPos > 1e-5 || loopRot > 1e-6 || loopDelta > 1e-4) fails.push(`${clip.name}: loop is not seamless`);
  if (detErr > 1e-4) fails.push(`${clip.name}: joint matrices not orthonormal (${detErr})`);
  if (kfCount !== n + 1) fails.push(`${clip.name}: rbxmx has ${kfCount} keyframes != ${n + 1}`);
  if (maxJointMove > 0.6) fails.push(`${clip.name}: a joint delta translates by ${maxJointMove.toFixed(2)} studs (rig would come apart)`);
  if (maxRootSide > 0.08) fails.push(`${clip.name}: root joint drifts sideways ${maxRootSide.toFixed(3)} studs`);
  if (clip.name === 'idle' && Math.abs(rootBob) > 0.2) fails.push(`idle root bob ${rootBob.toFixed(3)} too large`);
  if (clip.name === 'walk' && (ang(hip) < 10 || ang(hip) > 45)) fails.push(`walk hip rotation ${ang(hip).toFixed(1)} deg out of range`);
  if (clip.name === 'run' && ang(hip) < 25) fails.push(`run hip rotation ${ang(hip).toFixed(1)} deg too small`);
  if (clip.name === 'idle' && ang(hip) > 10) fails.push(`idle hip rotation ${ang(hip).toFixed(1)} deg too large`);
  if (basename(file).startsWith('p')) {
    mkdirSync('/tmp/clips_check', { recursive: true });
    writeFileSync(join('/tmp/clips_check', `${data.unit}_${clip.name}.rbxmx`), xml);
  }
}
console.log(`CLIPS_CHECKS ${fails.length === 0 ? 'OK' : 'FAILED'}`);
for (const f of fails) console.log('  FAIL', f);
process.exit(fails.length === 0 ? 0 : 1);
