// Small 3D math helpers shared by the test-character generator and the animation converter.
// Transforms are { p: [x,y,z], q: [x,y,z,w] }. Units are Roblox studs. Y is up.

export const IDENTITY = Object.freeze({ p: Object.freeze([0, 0, 0]), q: Object.freeze([0, 0, 0, 1]) });

export function qFromAxisAngle(axis, angle) {
  const h = angle / 2;
  const s = Math.sin(h);
  const n = Math.hypot(axis[0], axis[1], axis[2]) || 1;
  return [(axis[0] / n) * s, (axis[1] / n) * s, (axis[2] / n) * s, Math.cos(h)];
}

export function qFromEulerXYZ(e) {
  const cx = Math.cos(e[0] / 2), sx = Math.sin(e[0] / 2);
  const cy = Math.cos(e[1] / 2), sy = Math.sin(e[1] / 2);
  const cz = Math.cos(e[2] / 2), sz = Math.sin(e[2] / 2);
  return [
    sx * cy * cz + cx * sy * sz,
    cx * sy * cz - sx * cy * sz,
    cx * cy * sz + sx * sy * cz,
    cx * cy * cz - sx * sy * sz,
  ];
}

export function qMul(a, b) {
  const [ax, ay, az, aw] = a;
  const [bx, by, bz, bw] = b;
  return [
    aw * bx + ax * bw + ay * bz - az * by,
    aw * by - ax * bz + ay * bw + az * bx,
    aw * bz + ax * by - ay * bx + az * bw,
    aw * bw - ax * bx - ay * by - az * bz,
  ];
}

export function qInv(q) {
  return [-q[0], -q[1], -q[2], q[3]];
}

export function qRotate(q, v) {
  const [x, y, z, w] = q;
  const [vx, vy, vz] = v;
  const ix = w * vx + y * vz - z * vy;
  const iy = w * vy + z * vx - x * vz;
  const iz = w * vz + x * vy - y * vx;
  const iw = -x * vx - y * vy - z * vz;
  return [
    ix * w + iw * -x + iy * -z - iz * -y,
    iy * w + iw * -y + iz * -x - ix * -z,
    iz * w + iw * -z + ix * -y - iy * -x,
  ];
}

export function qNormalize(q) {
  const n = Math.hypot(q[0], q[1], q[2], q[3]) || 1;
  return [q[0] / n, q[1] / n, q[2] / n, q[3] / n];
}

export function qSlerp(a, b, t) {
  let [bx, by, bz, bw] = b;
  let dot = a[0] * bx + a[1] * by + a[2] * bz + a[3] * bw;
  if (dot < 0) { dot = -dot; bx = -bx; by = -by; bz = -bz; bw = -bw; }
  if (dot > 0.9995) return qNormalize([a[0] + (bx - a[0]) * t, a[1] + (by - a[1]) * t, a[2] + (bz - a[2]) * t, a[3] + (bw - a[3]) * t]);
  const th = Math.acos(Math.min(1, Math.max(-1, dot)));
  const s = Math.sin(th);
  const wa = Math.sin((1 - t) * th) / s;
  const wb = Math.sin(t * th) / s;
  return [a[0] * wa + bx * wb, a[1] * wa + by * wb, a[2] * wa + bz * wb, a[3] * wa + bw * wb];
}

// Rotation matrix from quaternion, row-major: [R00,R01,R02,R10,R11,R12,R20,R21,R22].
// Matches Roblox CFrame component order.
export function qToMatrix3(q) {
  const [x, y, z, w] = qNormalize(q);
  return [
    1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w),
    2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
    2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y),
  ];
}

export function tCompose(a, b) {
  const r = qRotate(a.q, b.p);
  return { p: [a.p[0] + r[0], a.p[1] + r[1], a.p[2] + r[2]], q: qMul(a.q, b.q) };
}

export function tInv(a) {
  const qi = qInv(a.q);
  const r = qRotate(qi, a.p);
  return { p: [-r[0], -r[1], -r[2]], q: qi };
}

export function tLerp(a, b, t) {
  return {
    p: [a.p[0] + (b.p[0] - a.p[0]) * t, a.p[1] + (b.p[1] - a.p[1]) * t, a.p[2] + (b.p[2] - a.p[2]) * t],
    q: qSlerp(a.q, b.q, t),
  };
}

export function tFromRot(pos, quat) {
  return { p: [...pos], q: qNormalize(quat) };
}

// CFrame-like array [x,y,z, r00..r22] from a transform.
export function toCframeArray(t) {
  const m = qToMatrix3(t.q);
  return [t.p[0], t.p[1], t.p[2], ...m];
}
