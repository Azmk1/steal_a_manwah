"""Standard Roblox R15 rig spec: part sizes, joints, rest centres and pivots.

One source of truth for the Blender builders. The same numbers live in
tools/unitpipe/lib/r15_rig.mjs, devtools/r15/R15Catalog.luau and the generated
Unit_/Guardian_ modules.

World space: Y up, character faces -Z, left limbs at -X, studs, feet at y = 0.
The canonical C0/C1 values are Roblox's standard R15 Motor6D offsets (Studio's
R15 dummy rig). Rest centres and pivots are derived from them so every joint
sits exactly where the official R15 animations expect it.
"""
from mathutils import Vector

R15_PARTS = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
]
BODY_PARTS = [n for n in R15_PARTS if n != "HumanoidRootPart"]

# Standard R15 part sizes (x, y, z) in studs.
R15_SIZES = {
    "HumanoidRootPart": (2.0, 2.0, 1.0),
    "LowerTorso": (1.9914, 0.4007, 1.004),
    "UpperTorso": (1.9432, 1.698, 1.004),
    "Head": (1.159, 1.182, 1.1606),
    "LeftUpperArm": (1.0011, 1.2416, 1.0019),
    "LeftLowerArm": (1.0011, 1.1175, 1.0019),
    "LeftHand": (0.9843, 0.3158, 1.0283),
    "RightUpperArm": (1.0011, 1.2416, 1.0019),
    "RightLowerArm": (1.0011, 1.1175, 1.0019),
    "RightHand": (0.9843, 0.3158, 1.0283),
    "LeftUpperLeg": (0.9928, 1.3629, 0.9727),
    "LeftLowerLeg": (0.9928, 1.3007, 0.9728),
    "LeftFoot": (1.0089, 0.312, 1.0011),
    "RightUpperLeg": (0.9928, 1.3629, 0.9727),
    "RightLowerLeg": (0.9928, 1.3007, 0.9728),
    "RightFoot": (1.0089, 0.312, 1.0011),
}

# Standard R15 Motor6D joints: name, Part0 (parent), Part1 (child), C0, C1.
R15_JOINTS = [
    ("Root", "HumanoidRootPart", "LowerTorso", (0.0, -1.0, 0.0), (0.0, -0.2, 0.0)),
    ("Waist", "LowerTorso", "UpperTorso", (0.0, 0.2, 0.0), (0.0, -0.849, 0.0)),
    ("Neck", "UpperTorso", "Head", (0.0, 0.849, 0.0), (0.0, -0.5758, 0.0)),
    ("LeftShoulder", "UpperTorso", "LeftUpperArm", (-0.9716, 0.5975, 0.0), (0.5005, 0.4189, 0.0)),
    ("LeftElbow", "LeftUpperArm", "LeftLowerArm", (0.0005, -0.3549, 0.0), (0.0005, 0.2748, 0.0)),
    ("LeftWrist", "LeftLowerArm", "LeftHand", (0.0005, -0.5322, 0.0), (0.0005, 0.1316, 0.0)),
    ("RightShoulder", "UpperTorso", "RightUpperArm", (0.9716, 0.5975, 0.0), (-0.5005, 0.4189, 0.0)),
    ("RightElbow", "RightUpperArm", "RightLowerArm", (0.0, -0.355, 0.0), (0.0, 0.2747, 0.0)),
    ("RightWrist", "RightLowerArm", "RightHand", (0.0, -0.5322, 0.0), (0.0, 0.1316, 0.0)),
    ("LeftHip", "LowerTorso", "LeftUpperLeg", (-0.5, -0.2, 0.0), (0.0, 0.4714, 0.0)),
    ("LeftKnee", "LeftUpperLeg", "LeftLowerLeg", (0.0, -0.4493, 0.0), (0.0, 0.4132, 0.0)),
    ("LeftAnkle", "LeftLowerLeg", "LeftFoot", (0.0, -0.5965, 0.0), (0.0, 0.106, 0.0)),
    ("RightHip", "LowerTorso", "RightUpperLeg", (0.5, -0.2, 0.0), (0.0, 0.4714, 0.0)),
    ("RightKnee", "RightUpperLeg", "RightLowerLeg", (0.0, -0.4492, 0.0), (0.0, 0.4134, 0.0)),
    ("RightAnkle", "RightLowerLeg", "RightFoot", (0.0, -0.5965, 0.0), (0.0, 0.106, 0.0)),
]

# Default Roblox R15 HipHeight and HRP centre height above the feet.
R15_HIP_HEIGHT = 2.1924
R15_ROOT_HEIGHT = 3.1924
GUARDIAN_SCALE = 1.4

# Official Roblox R15 animation asset ids (played through Animator).
R15_ANIMATIONS = {
    "idle": "507766666",
    "walk": "507777826",
    "run": "507767714",
}

_HRP_CENTER = Vector((0.0, R15_ROOT_HEIGHT, 0.0))

C0_BY_JOINT = {j[0]: Vector(j[3]) for j in R15_JOINTS}
C1_BY_JOINT = {j[0]: Vector(j[4]) for j in R15_JOINTS}
JOINT_BY_CHILD = {j[2]: j[0] for j in R15_JOINTS}
JOINT_ROW = {j[0]: j for j in R15_JOINTS}


def _derive_rest():
    centers = {"HumanoidRootPart": _HRP_CENTER.copy()}
    pivots = {"HumanoidRootPart": _HRP_CENTER.copy()}
    for name, part0, part1, c0, c1 in R15_JOINTS:
        pivot = centers[part0] + Vector(c0)
        center = pivot - Vector(c1)
        centers[part1] = Vector((round(center.x, 4), round(center.y, 4), round(center.z, 4)))
        pivots[part1] = Vector((round(pivot.x, 4), round(pivot.y, 4), round(pivot.z, 4)))
    return centers, pivots


R15_CENTER, R15_PIVOT = _derive_rest()

# Parent part and joint for each part (same shape the Lua modules export).
R15_PARENT = {"HumanoidRootPart": None}
R15_JOINT_NAME = {"HumanoidRootPart": None}
for _n, _p0, _p1, _c0, _c1 in R15_JOINTS:
    R15_PARENT[_p1] = _p0
    R15_JOINT_NAME[_p1] = _n

R15_HEIGHT = max(R15_CENTER[n].y + R15_SIZES[n][1] / 2.0 for n in R15_PARTS)
R15_FEET_Y = min(R15_CENTER[n].y - R15_SIZES[n][1] / 2.0 for n in R15_PARTS)
