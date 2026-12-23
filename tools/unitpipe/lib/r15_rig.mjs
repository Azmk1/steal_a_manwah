// Canonical R15-style rig used by the whole pipe.
// 15 body parts + HumanoidRootPart. Y is up, the character faces -Z, units are studs.
// center = rest center of the part, pivot = rest position of the joint that attaches it to its parent.
// joint = Motor6D name (Roblox R15 naming). Animations and KeyframeSequence poses are keyed by PART name.

export const R15_RIG = [
  { name: 'HumanoidRootPart', parent: null, joint: null, size: [2, 2, 1], center: [0, 3.0, 0], pivot: [0, 3.0, 0], color: [0.45, 0.45, 0.5] },
  { name: 'LowerTorso', parent: 'HumanoidRootPart', joint: 'Root', size: [2, 1.5, 1], center: [0, 2.75, 0], pivot: [0, 2.0, 0], color: [0.2, 0.35, 0.75] },
  { name: 'UpperTorso', parent: 'LowerTorso', joint: 'Waist', size: [2, 1.5, 1], center: [0, 4.25, 0], pivot: [0, 3.5, 0], color: [0.25, 0.45, 0.85] },
  { name: 'Head', parent: 'UpperTorso', joint: 'Neck', size: [1.2, 1.2, 1.2], center: [0, 5.6, 0], pivot: [0, 5.0, 0], color: [0.95, 0.8, 0.65] },
  { name: 'LeftUpperArm', parent: 'UpperTorso', joint: 'LeftShoulder', size: [1, 1, 1], center: [-1.5, 4.5, 0], pivot: [-1.0, 4.9, 0], color: [0.25, 0.45, 0.85] },
  { name: 'LeftLowerArm', parent: 'LeftUpperArm', joint: 'LeftElbow', size: [1, 1, 1], center: [-1.5, 3.5, 0], pivot: [-1.5, 4.0, 0], color: [0.95, 0.8, 0.65] },
  { name: 'LeftHand', parent: 'LeftLowerArm', joint: 'LeftWrist', size: [0.8, 0.4, 0.9], center: [-1.5, 2.8, 0], pivot: [-1.5, 3.0, 0], color: [0.95, 0.8, 0.65] },
  { name: 'RightUpperArm', parent: 'UpperTorso', joint: 'RightShoulder', size: [1, 1, 1], center: [1.5, 4.5, 0], pivot: [1.0, 4.9, 0], color: [0.25, 0.45, 0.85] },
  { name: 'RightLowerArm', parent: 'RightUpperArm', joint: 'RightElbow', size: [1, 1, 1], center: [1.5, 3.5, 0], pivot: [1.5, 4.0, 0], color: [0.95, 0.8, 0.65] },
  { name: 'RightHand', parent: 'RightLowerArm', joint: 'RightWrist', size: [0.8, 0.4, 0.9], center: [1.5, 2.8, 0], pivot: [1.5, 3.0, 0], color: [0.95, 0.8, 0.65] },
  { name: 'LeftUpperLeg', parent: 'LowerTorso', joint: 'LeftHip', size: [0.9, 1.2, 0.9], center: [-0.5, 1.6, 0], pivot: [-0.5, 2.2, 0], color: [0.2, 0.25, 0.45] },
  { name: 'LeftLowerLeg', parent: 'LeftUpperLeg', joint: 'LeftKnee', size: [0.9, 1.0, 0.9], center: [-0.5, 0.7, 0], pivot: [-0.5, 1.2, 0], color: [0.2, 0.25, 0.45] },
  { name: 'LeftFoot', parent: 'LeftLowerLeg', joint: 'LeftAnkle', size: [0.9, 0.2, 1.4], center: [-0.5, 0.1, -0.25], pivot: [-0.5, 0.2, 0.0], color: [0.15, 0.15, 0.15] },
  { name: 'RightUpperLeg', parent: 'LowerTorso', joint: 'RightHip', size: [0.9, 1.2, 0.9], center: [0.5, 1.6, 0], pivot: [0.5, 2.2, 0], color: [0.2, 0.25, 0.45] },
  { name: 'RightLowerLeg', parent: 'RightUpperLeg', joint: 'RightKnee', size: [0.9, 1.0, 0.9], center: [0.5, 0.7, 0], pivot: [0.5, 1.2, 0], color: [0.2, 0.25, 0.45] },
  { name: 'RightFoot', parent: 'RightLowerLeg', joint: 'RightAnkle', size: [0.9, 0.2, 1.4], center: [0.5, 0.1, -0.25], pivot: [0.5, 0.2, 0.0], color: [0.15, 0.15, 0.15] },
];

export const R15_BY_NAME = Object.fromEntries(R15_RIG.map((p) => [p.name, p]));
export const R15_CHILDREN = Object.fromEntries(
  R15_RIG.map((p) => [p.name, R15_RIG.filter((c) => c.parent === p.name).map((c) => c.name)]),
);

// Enum.AnimationPriority values.
export const ANIMATION_PRIORITY = { Idle: 0, Movement: 1, Action: 2, Action2: 3, Action3: 4, Action4: 5, Core: 1000 };
