// Standard Roblox R15 rig used by the unitpipe (units scale 1, guardians scale 1.4).
// Same numbers as blender/r15_spec.py, devtools/r15/R15Catalog.luau and the generated modules.
//
// 16 body parts: HumanoidRootPart + the 15 standard R15 parts, joined by 15 Motor6D joints
// with Roblox's canonical R15 C0/C1 values. Y is up, the character faces -Z, studs, feet at y = 0.
// center = rest center of the part, pivot = rest position of the joint that attaches it to its parent.

export const R15_JOINTS = [
  { name: 'Root', part0: 'HumanoidRootPart', part1: 'LowerTorso', c0: [0, -1, 0], c1: [0, -0.2, 0] },
  { name: 'Waist', part0: 'LowerTorso', part1: 'UpperTorso', c0: [0, 0.2, 0], c1: [0, -0.849, 0] },
  { name: 'Neck', part0: 'UpperTorso', part1: 'Head', c0: [0, 0.849, 0], c1: [0, -0.5758, 0] },
  { name: 'LeftShoulder', part0: 'UpperTorso', part1: 'LeftUpperArm', c0: [-0.9716, 0.5975, 0], c1: [0.5005, 0.4189, 0] },
  { name: 'LeftElbow', part0: 'LeftUpperArm', part1: 'LeftLowerArm', c0: [0.0005, -0.3549, 0], c1: [0.0005, 0.2748, 0] },
  { name: 'LeftWrist', part0: 'LeftLowerArm', part1: 'LeftHand', c0: [0.0005, -0.5322, 0], c1: [0.0005, 0.1316, 0] },
  { name: 'RightShoulder', part0: 'UpperTorso', part1: 'RightUpperArm', c0: [0.9716, 0.5975, 0], c1: [-0.5005, 0.4189, 0] },
  { name: 'RightElbow', part0: 'RightUpperArm', part1: 'RightLowerArm', c0: [0, -0.355, 0], c1: [0, 0.2747, 0] },
  { name: 'RightWrist', part0: 'RightLowerArm', part1: 'RightHand', c0: [0, -0.5322, 0], c1: [0, 0.1316, 0] },
  { name: 'LeftHip', part0: 'LowerTorso', part1: 'LeftUpperLeg', c0: [-0.5, -0.2, 0], c1: [0, 0.4714, 0] },
  { name: 'LeftKnee', part0: 'LeftUpperLeg', part1: 'LeftLowerLeg', c0: [0, -0.4493, 0], c1: [0, 0.4132, 0] },
  { name: 'LeftAnkle', part0: 'LeftLowerLeg', part1: 'LeftFoot', c0: [0, -0.5965, 0], c1: [0, 0.106, 0] },
  { name: 'RightHip', part0: 'LowerTorso', part1: 'RightUpperLeg', c0: [0.5, -0.2, 0], c1: [0, 0.4714, 0] },
  { name: 'RightKnee', part0: 'RightUpperLeg', part1: 'RightLowerLeg', c0: [0, -0.4492, 0], c1: [0, 0.4134, 0] },
  { name: 'RightAnkle', part0: 'RightLowerLeg', part1: 'RightFoot', c0: [0, -0.5965, 0], c1: [0, 0.106, 0] },
];

export const R15_SIZES = {
  HumanoidRootPart: [2, 2, 1],
  LowerTorso: [1.9914, 0.4007, 1.004],
  UpperTorso: [1.9432, 1.698, 1.004],
  Head: [1.159, 1.182, 1.1606],
  LeftUpperArm: [1.0011, 1.2416, 1.0019],
  LeftLowerArm: [1.0011, 1.1175, 1.0019],
  LeftHand: [0.9843, 0.3158, 1.0283],
  RightUpperArm: [1.0011, 1.2416, 1.0019],
  RightLowerArm: [1.0011, 1.1175, 1.0019],
  RightHand: [0.9843, 0.3158, 1.0283],
  LeftUpperLeg: [0.9928, 1.3629, 0.9727],
  LeftLowerLeg: [0.9928, 1.3007, 0.9728],
  LeftFoot: [1.0089, 0.312, 1.0011],
  RightUpperLeg: [0.9928, 1.3629, 0.9727],
  RightLowerLeg: [0.9928, 1.3007, 0.9728],
  RightFoot: [1.0089, 0.312, 1.0011],
};

export const R15_PARTS = [
  'HumanoidRootPart', 'LowerTorso', 'UpperTorso', 'Head',
  'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand',
  'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot',
];
export const R15_BODY_PARTS = R15_PARTS.filter((n) => n !== 'HumanoidRootPart');

// Standard Roblox R15 values.
export const R15_HIP_HEIGHT = 2.1924;
export const R15_ROOT_HEIGHT = 3.1924;
export const GUARDIAN_SCALE = 1.4;

// Official Roblox R15 animation asset ids (played through Animator).
export const R15_ANIMATIONS = { idle: '507766666', walk: '507777826', run: '507767714' };

const round4 = (v) => Math.round(v * 10000) / 10000;
const JOINT_BY_CHILD = Object.fromEntries(R15_JOINTS.map((j) => [j.part1, j]));

function deriveRest() {
  const center = { HumanoidRootPart: [0, R15_ROOT_HEIGHT, 0] };
  const pivot = { HumanoidRootPart: [0, R15_ROOT_HEIGHT, 0] };
  for (const j of R15_JOINTS) {
    const p = [center[j.part0][0] + j.c0[0], center[j.part0][1] + j.c0[1], center[j.part0][2] + j.c0[2]];
    pivot[j.part1] = p.map(round4);
    center[j.part1] = [round4(p[0] - j.c1[0]), round4(p[1] - j.c1[1]), round4(p[2] - j.c1[2])];
  }
  return { center, pivot };
}

const derived = deriveRest();

export const R15_RIG = R15_PARTS.map((name) => {
  const j = JOINT_BY_CHILD[name];
  return {
    name,
    parent: j ? j.part0 : null,
    joint: j ? j.name : null,
    size: [...R15_SIZES[name]],
    center: derived.center[name],
    pivot: derived.pivot[name],
    c0: j ? [...j.c0] : null,
    c1: j ? [...j.c1] : null,
  };
});

export const R15_BY_NAME = Object.fromEntries(R15_RIG.map((p) => [p.name, p]));
export const R15_CHILDREN = Object.fromEntries(
  R15_RIG.map((p) => [p.name, R15_RIG.filter((c) => c.parent === p.name).map((c) => c.name)]),
);

export const R15_HEIGHT = Math.max(...R15_RIG.map((p) => p.center[1] + p.size[1] / 2));
export const R15_FEET_Y = Math.min(...R15_RIG.map((p) => p.center[1] - p.size[1] / 2));

export function scaleVec(v, s) {
  return v.map((x) => Math.round(x * s * 100000) / 100000);
}

// Standard R15 rest rig scaled uniformly (units: 1, guardians: 1.4).
export function scaledRig(scale = 1) {
  return R15_RIG.map((p) => ({
    name: p.name,
    parent: p.parent,
    joint: p.joint,
    size: scaleVec(p.size, scale),
    center: scaleVec(p.center, scale),
    pivot: scaleVec(p.pivot, scale),
    c0: p.c0 ? scaleVec(p.c0, scale) : null,
    c1: p.c1 ? scaleVec(p.c1, scale) : null,
  }));
}

// Enum.AnimationPriority values.
export const ANIMATION_PRIORITY = { Idle: 0, Movement: 1, Action: 2, Action2: 3, Action3: 4, Action4: 5, Core: 1000 };
