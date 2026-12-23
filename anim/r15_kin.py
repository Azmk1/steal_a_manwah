"""Pure-Python R15 kinematics for the custom Steal a Manhwa Pack animations.

No Blender imports: this module is used by both the headless Blender builder and
lightweight pose design/self-checks outside Blender. The numbers are the standard
R15 part sizes and Motor6D C0/C1 values (same as blender/r15_spec.py and
tools/unitpipe/lib/r15_rig.mjs).

R space: X = character's right (left limbs at -X), Y = up, -Z = forward, studs.
All rotations use R-space axes with Euler XYZ order: R = Rz(rz) @ Ry(ry) @ Rx(rx),
applied X first, then Y, then Z. Sign conventions:
  - vertical bones (torso, head): -rx leans forward, +rx leans back,
    +ry turns left, +rz tilts left
  - hanging limbs: +rx swings forward, +rz swings toward +X
    (left arm: -rz abducts out, right arm: +rz abducts out)
  - knees: lower leg rx is <= 0 (flexion); elbows: lower arm rx is >= 0 (flexion)
"""
import math

FPS = 30
R15_PARTS = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
]
BODY_PARTS = [p for p in R15_PARTS if p != "HumanoidRootPart"]

# (joint name, part0, part1, C0, C1) - canonical Roblox R15 values, scale 1.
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

R15_HIP_HEIGHT = 2.1924
R15_ROOT_HEIGHT = 3.1924
R15_FEET_Y = -0.0001
R15_HEIGHT = 5.4572
GUARDIAN_SCALE = 1.4

R15_PARENT = {"HumanoidRootPart": None}
R15_JOINT = {"HumanoidRootPart": None}
for _n, _p0, _p1, _c0, _c1 in R15_JOINTS:
    R15_PARENT[_p1] = _p0
    R15_JOINT[_p1] = _n

JOINT_BY_CHILD = {j[2]: j for j in R15_JOINTS}
JOINT_NAMES = [j[0] for j in R15_JOINTS]

# Which body parts are limbs with a two-bone sagittal chain.
LEG_CHAINS = {
    "Left": ("LeftUpperLeg", "LeftLowerLeg", "LeftFoot"),
    "Right": ("RightUpperLeg", "RightLowerLeg", "RightFoot"),
}
ARM_CHAINS = {
    "Left": ("LeftUpperArm", "LeftLowerArm", "LeftHand"),
    "Right": ("RightUpperArm", "RightLowerArm", "RightHand"),
}


def _derive_rest():
    centers = {"HumanoidRootPart": (0.0, R15_ROOT_HEIGHT, 0.0)}
    pivots = {"HumanoidRootPart": (0.0, R15_ROOT_HEIGHT, 0.0)}
    for _name, part0, part1, c0, c1 in R15_JOINTS:
        p = tuple(centers[part0][i] + c0[i] for i in range(3))
        pivots[part1] = tuple(round(v, 4) for v in p)
        c = tuple(p[i] - c1[i] for i in range(3))
        centers[part1] = tuple(round(v, 4) for v in c)
    return centers, pivots


R15_CENTER, R15_PIVOT = _derive_rest()


# ------------------------------------------------------------------ math helpers
def v_add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def v_sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def v_mul(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def v_dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def v_len(a):
    return math.sqrt(v_dot(a, a))


def v_lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def mat_identity():
    return ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))


def mat_mul(a, b):
    return tuple(
        tuple(a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j] for j in range(3))
        for i in range(3)
    )


def mat_vec(a, v):
    return (
        a[0][0] * v[0] + a[0][1] * v[1] + a[0][2] * v[2],
        a[1][0] * v[0] + a[1][1] * v[1] + a[1][2] * v[2],
        a[2][0] * v[0] + a[2][1] * v[1] + a[2][2] * v[2],
    )


def mat_transpose(a):
    return tuple(tuple(a[j][i] for j in range(3)) for i in range(3))


def mat_trans_vec(a, v):
    return (
        a[0][0] * v[0] + a[1][0] * v[1] + a[2][0] * v[2],
        a[0][1] * v[0] + a[1][1] * v[1] + a[2][1] * v[2],
        a[0][2] * v[0] + a[1][2] * v[1] + a[2][2] * v[2],
    )


def rot_x(deg):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return ((1.0, 0.0, 0.0), (0.0, c, -s), (0.0, s, c))


def rot_y(deg):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return ((c, 0.0, s), (0.0, 1.0, 0.0), (-s, 0.0, c))


def rot_z(deg):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return ((c, -s, 0.0), (s, c, 0.0), (0.0, 0.0, 1.0))


def euler_xyz(rx, ry, rz):
    """R = Rz(rz) @ Ry(ry) @ Rx(rx), degrees."""
    return mat_mul(rot_z(rz), mat_mul(rot_y(ry), rot_x(rx)))


def clamp(x, lo, hi):
    return max(lo, min(hi, x))


def smoothstep(u):
    u = clamp(u, 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


def ease(u, kind):
    u = clamp(u, 0.0, 1.0)
    if kind == "linear":
        return u
    if kind == "in":
        return u * u
    if kind == "out":
        return 1.0 - (1.0 - u) * (1.0 - u)
    if kind == "smoother":
        return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
    return smoothstep(u)


# ------------------------------------------------------------------ pose helpers
def P(rx=0.0, ry=0.0, rz=0.0, tx=0.0, ty=0.0, tz=0.0):
    """One bone entry: R-space Euler XYZ degrees + R-axis translation (studs, scale 1)."""
    return [float(rx), float(ry), float(rz), float(tx), float(ty), float(tz)]


def lerp_bone(a, b, t):
    return [a[i] + (b[i] - a[i]) * t for i in range(6)]


def lerp_pose(a, b, t):
    out = {}
    for k in set(a) | set(b):
        out[k] = lerp_bone(a.get(k, P()), b.get(k, P()), t)
    return out


def scale_pose_translation(pose, k):
    """Scale only the translation part of a pose (R space) by k."""
    out = {}
    for name, v in pose.items():
        out[name] = [v[0], v[1], v[2], v[3] * k, v[4] * k, v[5] * k]
    return out


# ------------------------------------------------------------------ FK
class R15Rig:
    """Forward kinematics + foot/arm IK helpers for the standard R15 skeleton."""

    def __init__(self, scale=1.0):
        self.scale = float(scale)
        self.center = {n: v_mul(R15_CENTER[n], scale) for n in R15_PARTS}
        self.pivot = {n: v_mul(R15_PIVOT[n], scale) for n in R15_PARTS}
        self.size = {n: v_mul(R15_SIZES[n], scale) for n in R15_PARTS}
        self.root_center = self.center["HumanoidRootPart"]

    # -- rest tables for the clips JSON
    def rest_table(self):
        rest = {}
        for n in R15_PARTS:
            rest[n] = {
                "position": [round(x, 5) for x in self.center[n]],
                "rotation": [0.0, 0.0, 0.0, 1.0],
                "pivot": [round(x, 5) for x in self.pivot[n]],
                "size": [round(x, 5) for x in self.size[n]],
                "parent": R15_PARENT[n],
                "joint": R15_JOINT[n],
            }
        return rest

    def joints_table(self):
        k = self.scale
        return [
            {"name": n, "part0": p0, "part1": p1,
             "c0": [round(x * k, 5) for x in c0], "c1": [round(x * k, 5) for x in c1]}
            for n, p0, p1, c0, c1 in R15_JOINTS
        ]

    def world(self, pose):
        """Return {bone: (pivot_world, R_world)} for the 15 body bones."""
        out = {}
        for name in BODY_PARTS:
            rx, ry, rz, tx, ty, tz = pose.get(name, P())
            R_local = euler_xyz(rx, ry, rz)
            t = (tx, ty, tz)
            parent = R15_PARENT[name]
            if parent == "HumanoidRootPart":
                R_w = R_local
                piv_w = v_add(self.pivot[name], t)
            else:
                p_piv, p_R = out[parent]
                offset = v_sub(self.pivot[name], self.pivot[parent])
                piv_w = v_add(p_piv, mat_vec(p_R, v_add(offset, t)))
                R_w = mat_mul(p_R, R_local)
            out[name] = (piv_w, R_w)
        return out

    def part_center(self, pose, name, worlds=None):
        if name == "HumanoidRootPart":
            return self.root_center, mat_identity()
        worlds = worlds or self.world(pose)
        piv, R = worlds[name]
        off = v_sub(self.center[name], self.pivot[name])
        return v_add(piv, mat_vec(R, off)), R

    def obb(self, pose, name, worlds=None):
        c, R = self.part_center(pose, name, worlds)
        h = v_mul(self.size[name], 0.5)
        return c, R, h

    @staticmethod
    def obb_corners(c, R, h):
        pts = []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    v = (sx * h[0], sy * h[1], sz * h[2])
                    pts.append(v_add(c, mat_vec(R, v)))
        return pts

    def foot_lowest(self, pose, side, worlds=None):
        c, R, h = self.obb(pose, f"{side}Foot", worlds)
        return min(p[1] for p in self.obb_corners(c, R, h))

    def foot_points(self, pose, side, worlds=None):
        c, R, h = self.obb(pose, f"{side}Foot", worlds)
        return c, self.obb_corners(c, R, h)

    # -- sagittal two-bone leg IK (hip pivot -> ankle pivot), exact foot plant
    def leg_ik(self, worlds, side, ankle_target, foot_pitch=0.0):
        """Solve hip/knee/foot rx (degrees) so the ankle pivot hits ankle_target.

        LowerTorso must have rz=0 (rx pitch and ry yaw are supported). Returns
        (hip_rx, knee_rx, foot_rx) or raises ValueError if the target is out of reach.
        """
        name = f"{side}UpperLeg"
        lower_name = f"{side}LowerLeg"
        foot_name = f"{side}Foot"
        p_piv, p_R = worlds["LowerTorso"]
        hip_off = v_sub(self.pivot[name], self.pivot["LowerTorso"])
        hip_world = v_add(p_piv, mat_vec(p_R, hip_off))
        local = mat_trans_vec(p_R, v_sub(ankle_target, hip_world))
        f = -local[2]  # forward distance (character faces -Z)
        d = -local[1]  # down distance
        if abs(local[0]) > 1e-4:
            raise ValueError(f"{side} leg target has lateral offset {local[0]:.4f}")
        L1 = self.pivot[name][1] - self.pivot[lower_name][1]
        L2 = self.pivot[lower_name][1] - self.pivot[foot_name][1]
        r = math.hypot(f, d)
        # tiny tolerance because rest lengths are rounded to 0.1 mm
        if r > L1 + L2 + 1e-3:
            raise ValueError(f"{side} leg target out of reach: r={r:.4f} > {L1 + L2:.4f}")
        r = clamp(r, abs(L1 - L2) + 1e-4, L1 + L2 - 1e-4)
        alpha = math.atan2(f, d)
        cos_beta = clamp((L1 * L1 + r * r - L2 * L2) / (2.0 * L1 * r), -1.0, 1.0)
        beta = math.acos(cos_beta)
        hip_rx = math.degrees(alpha + beta)
        cos_knee = clamp((L1 * L1 + L2 * L2 - r * r) / (2.0 * L1 * L2), -1.0, 1.0)
        knee_bend = math.pi - math.acos(cos_knee)
        knee_rx = -math.degrees(knee_bend)
        # LowerTorso rx pitch: foot flat (world pitch = foot_pitch)
        torso_pitch = math.degrees(math.atan2(p_R[2][1], p_R[1][1]))  # R = Ry(yaw) Rx(pitch)
        foot_rx = foot_pitch - (torso_pitch + hip_rx + knee_rx)
        return hip_rx, knee_rx, foot_rx

    def solve_legs(self, pose, foot_targets, foot_pitch=None):
        """Fill both legs with a planted-foot IK solution.

        pose: dict with LowerTorso (rx/ry/ty/tz) and any upper-body bones.
        foot_targets: {"Left": (x,y,z ankle target), "Right": (...)} in R space.
        """
        out = {k: list(v) for k, v in pose.items()}
        worlds = self.world(out)
        for side in ("Left", "Right"):
            target = foot_targets[side]
            pitch = 0.0 if foot_pitch is None else foot_pitch.get(side, 0.0)
            hip, knee, foot = self.leg_ik(worlds, side, target, pitch)
            out[f"{side}UpperLeg"] = P(hip, 0, 0)
            out[f"{side}LowerLeg"] = P(knee, 0, 0)
            out[f"{side}Foot"] = P(foot, 0, 0)
        return out

    # -- arm helpers
    def arm_chain_points(self, pose, side, worlds=None):
        """Return (shoulder pivot, elbow pivot, wrist pivot, hand centre) in world."""
        worlds = worlds or self.world(pose)
        up, low, hand = ARM_CHAINS[side]
        out = []
        for name in (up, low, hand):
            c, R = self.part_center(pose, name, worlds)
            out.append((worlds[name][0], c, R))
        # hand centre at chain end; wrist pivot is hand pivot
        return [worlds[up][0], worlds[low][0], worlds[hand][0], out[2][1]]

    def solve_arm(self, pose, side, hand_target, elbow_pref=0.0, wrist_rx=0.0, init=None):
        """Numeric IK: find (upper rx, ry, rz, elbow rx) putting the hand centre at target.

        pose only needs the torso bones (LowerTorso/UpperTorso) for the shoulder frame.
        Returns (rx, ry, rz, elbow_rx) in degrees.
        """
        worlds = self.world({k: v for k, v in pose.items() if k in ("LowerTorso", "UpperTorso")})
        up, low, hand = ARM_CHAINS[side]
        S = v_add(worlds["UpperTorso"][0], mat_vec(worlds["UpperTorso"][1],
                                                  v_sub(self.pivot[up], self.pivot["UpperTorso"])))
        R_ut = worlds["UpperTorso"][1]
        E_rest = v_sub(self.pivot[low], self.pivot[up])
        H_rest = v_sub(self.center[hand], self.pivot[low])
        # wrist_rx folds into the hand offset direction
        H_rest = mat_vec(rot_x(wrist_rx), H_rest)

        def hand_pos(v):
            rx, ry, rz, erx = v
            R_u = euler_xyz(rx, ry, rz)
            E = v_add(S, mat_vec(R_ut, mat_vec(R_u, E_rest)))
            H = v_add(E, mat_vec(R_ut, mat_vec(R_u, mat_vec(rot_x(erx), H_rest))))
            return H

        target = hand_target
        lo = [-170.0, -100.0, -160.0, -5.0]
        hi = [170.0, 100.0, 160.0, 145.0]

        def cost(v):
            H = hand_pos(v)
            d = v_sub(H, target)
            c = v_dot(d, d)
            # keep elbows in the sane hinge range and prefer a bit of bend
            if v[3] < 5.0:
                c += (5.0 - v[3]) ** 2 * 0.001
            if abs(v[3]) > 145.0:
                c += (abs(v[3]) - 145.0) ** 2 * 0.01
            if elbow_pref:
                c += 1e-5 * (v[3] - elbow_pref) ** 2
            return c

        if init is None:
            init = [55.0, 0.0, (25.0 if side == "Left" else -25.0), 60.0]
        best = [clamp(init[i], lo[i], hi[i]) for i in range(4)]
        best_c = cost(best)
        step = 24.0
        for _ in range(140):
            improved = False
            for i in range(4):
                for sgn in (-1.0, 1.0):
                    cand = list(best)
                    cand[i] = clamp(cand[i] + sgn * step, lo[i], hi[i])
                    cc = cost(cand)
                    if cc < best_c - 1e-12:
                        best, best_c, improved = cand, cc, True
            if not improved:
                step *= 0.55
                if step < 0.002:
                    break
        return tuple(best), math.sqrt(best_c)

    # -- collision / clearances
    def obb_overlap(self, pose, a_name, b_name, worlds=None):
        """Exact OBB-vs-OBB penetration depth (separating axis theorem).

        Returns 0.0 when the boxes are separated or just touching, otherwise the
        minimum overlap over the 15 separating axes (an upper bound on MTD).
        """
        worlds = worlds or self.world(pose)
        ca, Ra, ha = self.obb(pose, a_name, worlds)
        cb, Rb, hb = self.obb(pose, b_name, worlds)
        t = v_sub(cb, ca)
        A = [(Ra[0][i], Ra[1][i], Ra[2][i]) for i in range(3)]
        B = [(Rb[0][i], Rb[1][i], Rb[2][i]) for i in range(3)]
        axes = list(A) + list(B)
        for a in A:
            for b in B:
                c = (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
                ln = v_len(c)
                if ln > 1e-6:
                    axes.append((c[0] / ln, c[1] / ln, c[2] / ln))
        min_ov = 1e9
        for L in axes:
            rA = sum(abs(v_dot(L, A[i])) * ha[i] for i in range(3))
            rB = sum(abs(v_dot(L, B[i])) * hb[i] for i in range(3))
            dist = abs(v_dot(t, L))
            if dist >= rA + rB:
                return 0.0
            min_ov = min(min_ov, rA + rB - dist)
        return max(0.0, min_ov)

    def point_in_box(self, point, center, R, half, margin=0.0):
        local = mat_trans_vec(R, v_sub(point, center))
        return (abs(local[0]) <= half[0] + margin and abs(local[1]) <= half[1] + margin
                and abs(local[2]) <= half[2] + margin)

    def box_penetration(self, pose, a_name, b_name, samples=3, margin=0.0, worlds=None):
        """Largest penetration depth (studs) of box a's sample grid into box b; 0 if clear."""
        worlds = worlds or self.world(pose)
        ca, Ra, ha = self.obb(pose, a_name, worlds)
        cb, Rb, hb = self.obb(pose, b_name, worlds)
        worst = 0.0
        for ix in range(samples):
            for iy in range(samples):
                for iz in range(samples):
                    fx = -1.0 + 2.0 * ix / (samples - 1)
                    fy = -1.0 + 2.0 * iy / (samples - 1)
                    fz = -1.0 + 2.0 * iz / (samples - 1)
                    p = v_add(ca, mat_vec(Ra, (fx * ha[0], fy * ha[1], fz * ha[2])))
                    local = mat_trans_vec(Rb, v_sub(p, cb))
                    dx = hb[0] + margin - abs(local[0])
                    dy = hb[1] + margin - abs(local[1])
                    dz = hb[2] + margin - abs(local[2])
                    if dx > 0 and dy > 0 and dz > 0:
                        worst = max(worst, min(dx, dy, dz))
        return worst

    # -- foot trajectories for locomotion loops
    @staticmethod
    def foot_cycle(p, duty, half, lift, toe_down, natural_speed, period, scale=1.0):
        """In-place gait foot trajectory for cycle phase p in [0, 1).

        Stance: foot flat on the ground moving backward (+Z) at natural_speed so the
        character moves forward (-Z) at natural_speed with zero slip.
        Swing: cubic Hermite from back to front with matching end velocities (the foot
        keeps moving backward at toe-off and is already moving backward at touchdown),
        plus a sine lift and toe-down pitch that both reach zero at the transitions.

        Returns (z_rel, lift_y, pitch_deg, in_stance, u).
        """
        p = p % 1.0
        if p < duty:
            u = p / duty
            z = -half + 2.0 * half * u  # front (-Z) to back (+Z) at constant speed
            return z, 0.0, 0.0, True, u
        u = (p - duty) / (1.0 - duty)
        # Hermite: z(0)=+half, z(1)=-half, slopes dz/du = natural_speed * swing_seconds
        m = natural_speed * period * (1.0 - duty)
        h00 = 2 * u ** 3 - 3 * u ** 2 + 1
        h10 = u ** 3 - 2 * u ** 2 + u
        h01 = -2 * u ** 3 + 3 * u ** 2
        h11 = u ** 3 - u ** 2
        z = h00 * half + h10 * m + h01 * (-half) + h11 * m
        arc = math.sin(math.pi * u)
        y = lift * scale * arc
        pitch = -toe_down * arc
        return z, y, pitch, False, u
