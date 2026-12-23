// Numeric check of the clip -> KeyframeSequence conversion.
// Builds the test clips' .rbxmx files and asserts that the poses in them are rest-relative joint deltas
// (rotation equals the keyed bone rotation, translation stays at the joint, never an armature position).
// Run: node tools/unitpipe/test/make_test_unit.mjs && node tools/unitpipe/test/test_pose.mjs
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { clipToRbxmx, buildRig } from '../anim_to_rbxmx.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const data = JSON.parse(readFileSync(join(HERE, 'test_unit', 'test_unit.clips.json'), 'utf8'));
const rig = buildRig(data.rest);

function posesOf(xml) {
  const kfs = xml.split('<Item class="Keyframe"').slice(1);
  return kfs.map((block) => {
    const time = +/<float name="Time">([^<]+)<\/float>/.exec(block)[1];
    const poses = {};
    for (const m of block.matchAll(/<Item class="Pose"[^>]*>\s*<Properties>([\s\S]*?)<\/Properties>/g)) {
      const props = m[1];
      const name = /<string name="Name">([^<]+)<\/string>/.exec(props)[1];
      const cf = /<CoordinateFrame name="CFrame">([\s\S]*?)<\/CoordinateFrame>/.exec(props)[1];
      poses[name] = Object.fromEntries([...cf.matchAll(/<(X|Y|Z|R\d\d)>([^<]+)<\/\1>/g)].map((x) => [x[1], +x[2]]));
    }
    return { time, poses };
  });
}

let failures = 0;
const near = (label, actual, expected, tol = 2e-3) => {
  if (Math.abs(actual - expected) > tol) { console.log(`FAIL ${label}: ${actual} != ${expected}`); failures++; }
};

for (const clip of data.clips) {
  const xml = clipToRbxmx(clip, rig, data.rest);
  const kfs = posesOf(xml);
  const frames = clip.keyframes.length / rig.length;
  if (kfs.length !== frames) { console.log(`FAIL ${clip.name}: ${kfs.length} keyframes != ${frames}`); failures++; }
  for (const { time, poses } of kfs) {
    const names = Object.keys(poses);
    if (names.length !== rig.length) { console.log(`FAIL ${clip.name}@${time}: ${names.length} poses != ${rig.length}`); failures++; break; }
    for (const p of rig) {
      const c = poses[p.name];
      // A joint pose only moves by the rotation offset around the joint: bounded by the limb, never an armature position.
      const mag = Math.hypot(c.X, c.Y, c.Z);
      const bound = Math.hypot(p.pivot[0] - p.center[0], p.pivot[1] - p.center[1], p.pivot[2] - p.center[2]) * 2 + 0.5;
      if (mag > bound) { console.log(`FAIL ${clip.name}@${time} ${p.name}: pose translation |${mag.toFixed(3)}| > ${bound.toFixed(2)} (looks like an absolute transform)`); failures++; }
      const det = c.R00 * (c.R11 * c.R22 - c.R12 * c.R21) - c.R01 * (c.R10 * c.R22 - c.R12 * c.R20) + c.R02 * (c.R10 * c.R21 - c.R11 * c.R20);
      near(`${clip.name}@${time} ${p.name} det`, det, 1, 5e-3);
    }
  }
  const at = (t) => kfs.find((k) => Math.abs(k.time - t) < 1e-3)?.poses;
  if (clip.name === 'test_idle') {
    const t0 = kfs[0].poses;
    near('idle@0 UpperTorso is rest (R12)', t0.UpperTorso.R12, 0, 3e-3);
    near('idle@0 UpperTorso is rest (Y)', t0.UpperTorso.Y, 0, 3e-3);
    near('idle@0 LeftLowerArm elbow R12', t0.LeftLowerArm.R12, -Math.sin(-0.08), 3e-3);
    const tq = at(0.2333).UpperTorso;
    const ph = (2 * Math.PI * 7) / 30;
    near('idle@0.2333 UpperTorso pitch R12', tq.R12, -Math.sin(0.025 * Math.sin(ph)), 3e-3);
  }
  if (clip.name === 'test_walk') {
    const t0 = kfs[0].poses;
    near('walk@0 LowerTorso bob Y', t0.LowerTorso.Y, -0.05, 3e-3);
    near('walk@0 UpperTorso pitch R12', t0.UpperTorso.R12, -Math.sin(0.06), 3e-3);
    near('walk@0 UpperTorso R22', t0.UpperTorso.R22, Math.cos(0.06), 3e-3);
    near('walk@0 LeftLowerLeg knee R12', t0.LeftLowerLeg.R12, -Math.sin(0.55 * Math.sin(1.9)), 3e-3);
    const tk = at(0.2667).LeftUpperLeg;
    const ph = (2 * Math.PI * 0.2667 * 30) / 28;
    near('walk@0.2667 LeftUpperLeg hip R12', tk.R12, -Math.sin(0.45 * Math.sin(ph)), 5e-3);
    near('walk@0.2667 LeftUpperLeg pose stays at the hip (X)', tk.X, 0, 5e-3);
  }
  if (clip.name === 'test_run') {
    const t0 = kfs[0].poses;
    const ph0 = 1.7;
    near('run@0 LeftLowerLeg knee R12', t0.LeftLowerLeg.R12, -Math.sin(1.1 * Math.max(0, Math.sin(ph0))), 3e-3);
    near('run@0 LeftLowerArm elbow R12', t0.LeftLowerArm.R12, -Math.sin(-1.3), 3e-3);
  }
  console.log(`${clip.name}: ${kfs.length} keyframes, ${rig.length} poses per keyframe, duration ${kfs[kfs.length - 1].time}s`);
  mkdirSync(join(HERE, 'test_unit', 'rbxmx'), { recursive: true });
  writeFileSync(join(HERE, 'test_unit', 'rbxmx', `${clip.name}.rbxmx`), xml);
}

console.log(failures === 0 ? 'ALL POSE CHECKS PASSED' : `${failures} POSE CHECK(S) FAILED`);
process.exit(failures === 0 ? 0 : 1);
