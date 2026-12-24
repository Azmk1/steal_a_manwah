"""Pose specs for the custom R15 clips of Steal a Manhwa Pack.

Every clip is authored at 30 fps on the shared standard R15 skeleton:
  - FK key poses (Euler XYZ degrees in R space + root offsets) for torso, head, arms
  - two-bone leg IK for planted feet (stationary clips) and zero-slip gait cycles
  - looping clips are periodic (frame N == frame 0) or duplicate the first key
  - one-shot clips start and end on the same neutral standing pose

Unit clips use scale 1 (all 55 units); guardian clips use scale 1.4 (all 6 guardians).
Both are the same R15 skeleton: rotations are identical at any scale, and the root
offsets + foot targets are scaled for the 1.4 guardian rigs.

Run `python3 anim/check_poses.py` for the pure-Python FK check (no Blender needed)
and `blender/blender --background --python anim/build_animations.py` to bake the
actions, check the evaluated rig, export clips JSON and render previews.
"""
import math

from r15_kin import (
    FPS, GUARDIAN_SCALE, P, R15Rig, clamp, ease, lerp_pose, smoothstep,
)

TAU = 2.0 * math.pi


# ------------------------------------------------------------------ helpers
def _clone(pose):
    return {k: list(v) for k, v in pose.items()}


def keyed_pose(keys, frame):
    """keys: [(frame, pose, ease_to_next)]. Returns the interpolated pose dict."""
    if frame <= keys[0][0]:
        return _clone(keys[0][1])
    for i in range(len(keys) - 1):
        f0, p0, kind = keys[i]
        f1, p1, _ = keys[i + 1]
        if f0 <= frame <= f1:
            u = 0.0 if f1 == f0 else (frame - f0) / (f1 - f0)
            return lerp_pose(p0, p1, ease(u, kind))
    return _clone(keys[-1][1])


def keyed_pose_seg(keys, frame):
    """Interpolate inside one closed key list (used for the celebrate flight)."""
    f_first, f_last = keys[0][0], keys[-1][0]
    f = clamp(frame, f_first, f_last)
    return keyed_pose(keys, f)


def curve(keys, x):
    """Scalar key curve [(x, value)], smoothstep between keys (x ascending)."""
    if x <= keys[0][0]:
        return keys[0][1]
    for i in range(len(keys) - 1):
        x0, v0 = keys[i]
        x1, v1 = keys[i + 1]
        if x0 <= x <= x1:
            u = 0.0 if x1 == x0 else (x - x0) / (x1 - x0)
            return v0 + (v1 - v0) * smoothstep(u)
    return keys[-1][1]


def neutral_pose(ty=-0.035):
    """Relaxed standing pose (no leg bones; legs are solved with IK)."""
    return {
        "LowerTorso": P(-1.0, 0.0, 0.0, 0.0, ty, 0.0),
        "UpperTorso": P(0.5, 0.0, 0.0),
        "Head": P(0.0, 0.0, 0.0),
        "LeftUpperArm": P(2.0, 0.0, -8.0),
        "RightUpperArm": P(2.0, 0.0, 8.0),
        "LeftLowerArm": P(13.0, 0.0, 0.0),
        "RightLowerArm": P(13.0, 0.0, 0.0),
        "LeftHand": P(-6.0, 0.0, 0.0),
        "RightHand": P(-6.0, 0.0, 0.0),
    }


def _anchors(rig, z=0.0, y_off=0.0):
    ay = rig.pivot["LeftFoot"][1] + y_off
    return {"Left": (-0.5 * rig.scale, ay, z * rig.scale),
            "Right": (0.5 * rig.scale, ay, z * rig.scale)}


def _scale_root(rig, pose):
    """Scale the LowerTorso translation from scale-1 units to the rig scale."""
    out = _clone(pose)
    if "LowerTorso" in out:
        lt = out["LowerTorso"]
        lt[3] *= rig.scale
        lt[4] *= rig.scale
        lt[5] *= rig.scale
    return out


def _plant(rig, pose, z=0.0, y_off=0.0, pitch=None):
    """Scale root offsets, then solve planted feet at the rest anchors."""
    scaled = _scale_root(rig, pose)
    return rig.solve_legs(scaled, _anchors(rig, z, y_off), foot_pitch=pitch)


def _gait_legs(rig, pose, foot_targets, pitches):
    scaled = _scale_root(rig, pose)
    return rig.solve_legs(scaled, foot_targets, foot_pitch=pitches)


def _mirror_rz(left, right):
    return {"Left": -left, "Right": right}


# ------------------------------------------------------------------ clip specs
# Each entry: name, frames, loop, priority, rig, naturalSpeed, preview, use, fn
# fn(frame, rig) -> pose dict (complete, including solved leg bones).

def _pos(f, n):
    return (f % n) / n


# 1. idle_breathe: 2.0 s loop, soft breathing sway + small head turn, feet planted.
def _idle_breathe(f, rig):
    n = 60
    ph = TAU * (f % n) / n
    breath = math.sin(ph)
    pose = {
        "LowerTorso": P(-1.0 + 0.9 * breath, 0.0, 0.0,
                        0.0, -0.035 + 0.012 * breath, 0.0),
        "UpperTorso": P(-1.2 + 2.0 * breath, -1.4 * math.sin(ph + 0.8), 1.8 * math.sin(ph + 0.6)),
        "Head": P(1.2 + 1.0 * math.sin(ph + 0.3), 7.5 * math.sin(ph - 0.5), -1.0 * math.sin(ph + 0.2)),
        "LeftUpperArm": P(2.5 * math.sin(ph + 0.5), 0.0, -8.0 - 2.2 * breath),
        "RightUpperArm": P(2.5 * math.sin(ph + 0.5), 0.0, 8.0 + 2.2 * breath),
        "LeftLowerArm": P(12.5 + 3.0 * math.sin(ph + 0.7), 0.0, 0.0),
        "RightLowerArm": P(12.5 + 3.0 * math.sin(ph + 0.7), 0.0, 0.0),
        "LeftHand": P(-6.0 + 1.5 * math.sin(ph + 0.7), 0.0, 0.0),
        "RightHand": P(-6.0 + 1.5 * math.sin(ph + 0.7), 0.0, 0.0),
    }
    return _plant(rig, pose)


# 2. idle_look: 3.0 s loop, glance left, right, back to centre. Feet planted.
_IDLE_LOOK_KEYS = None


def _idle_look_keys():
    global _IDLE_LOOK_KEYS
    if _IDLE_LOOK_KEYS is not None:
        return _IDLE_LOOK_KEYS
    base = neutral_pose()

    def look(ry_head, ry_torso, rz_head, ry_arm=3.0):
        p = _clone(base)
        p["UpperTorso"] = P(0.5, ry_torso, 0.0)
        p["Head"] = P(-1.5, ry_head, rz_head)
        p["LeftUpperArm"] = P(2.5, 0.0, -8.5 - ry_arm)
        p["RightUpperArm"] = P(2.5, 0.0, 8.5 - ry_arm)
        p["LeftLowerArm"] = P(14.0 + ry_arm, 0.0, 0.0)
        p["RightLowerArm"] = P(14.0 + ry_arm, 0.0, 0.0)
        return p

    left = look(38.0, 8.0, 3.0)
    left_hold = look(35.0, 7.5, 2.5)
    right = look(-38.0, -8.0, -3.0)
    right_hold = look(-35.0, -7.5, -2.5)
    _IDLE_LOOK_KEYS = [
        (0, _clone(base), "smooth"),
        (10, _clone(base), "smooth"),
        (27, left, "smooth"),
        (36, left_hold, "smooth"),
        (52, right, "smooth"),
        (61, right_hold, "smooth"),
        (79, _clone(base), "smooth"),
        (90, _clone(base), "smooth"),
    ]
    return _IDLE_LOOK_KEYS


def _idle_look(f, rig):
    pose = keyed_pose(_idle_look_keys(), f)
    return _plant(rig, pose)


# 3. walk_bouncy: 1.0 s loop, confident walk, big shoulder swing, natural speed 3.2.
WALK_BOUNCY = {"frames": 30, "period": 1.0, "speed": 3.2, "duty": 0.60, "lift": 0.16, "toe": 10.0}


def _walk_bouncy(f, rig):
    n = WALK_BOUNCY["frames"]
    T = WALK_BOUNCY["period"]
    v = WALK_BOUNCY["speed"]
    duty = WALK_BOUNCY["duty"]
    half = v * T * duty * 0.5
    p = _pos(f, n)
    w = TAU * p
    bob = -0.195 - 0.125 * math.cos(2.0 * w - 0.6283)
    ut_ry = 16.0 * math.cos(w)
    pose = {
        "LowerTorso": P(-2.0 + 1.0 * math.cos(2.0 * w), 0.0, 0.0, 0.0, bob, 0.0),
        "UpperTorso": P(1.0 + 1.0 * math.cos(2.0 * w + 0.6), ut_ry, 3.5 * math.sin(w)),
        "Head": P(1.5 - 1.0 * math.cos(2.0 * w), -0.85 * ut_ry, -2.0 * math.sin(w)),
        "LeftUpperArm": P(2.0 - 38.0 * math.cos(w) + 2.0 * math.cos(2.0 * w), 0.0, -9.5 - 1.5 * math.cos(w)),
        "RightUpperArm": P(2.0 + 38.0 * math.cos(w) + 2.0 * math.cos(2.0 * w), 0.0, 9.5 + 1.5 * math.cos(w)),
        "LeftLowerArm": P(27.0 - 17.0 * math.cos(w), 0.0, 0.0),
        "RightLowerArm": P(27.0 + 17.0 * math.cos(w), 0.0, 0.0),
        "LeftHand": P(-8.0, 0.0, 0.0),
        "RightHand": P(-8.0, 0.0, 0.0),
    }
    targets, pitches = {}, {}
    for side, phase in (("Left", p), ("Right", (p + 0.5) % 1.0)):
        z, lift_y, pitch, _st, _u = rig.foot_cycle(phase, duty, half, WALK_BOUNCY["lift"],
                                                   WALK_BOUNCY["toe"], v, T)
        targets[side] = (((-0.5 if side == "Left" else 0.5) * rig.scale),
                         rig.pivot[f"{side}Foot"][1] + lift_y * rig.scale,
                         z * rig.scale)
        pitches[side] = pitch
    return _gait_legs(rig, pose, targets, pitches)


# 4. run_fast: 0.7 s loop, forward-leaning sprint, strong arm drive, natural speed 8.0.
RUN_FAST = {"frames": 21, "period": 0.7, "speed": 8.0, "duty": 0.28, "lift": 0.58, "toe": 22.0}
# Root height over one cycle: lowest at mid-stance, highest in flight.
_RUN_TY = [(0.0, -0.20), (0.10, -0.29), (0.20, -0.27), (0.286, -0.21), (0.38, -0.13),
           (0.44, -0.17), (0.50, -0.21), (0.60, -0.29), (0.70, -0.27), (0.786, -0.21),
           (0.88, -0.13), (0.94, -0.17), (1.0, -0.20)]


def _run_fast(f, rig):
    n = RUN_FAST["frames"]
    T = RUN_FAST["period"]
    v = RUN_FAST["speed"]
    duty = RUN_FAST["duty"]
    half = v * T * duty * 0.5
    p = _pos(f, n)
    w = TAU * p
    bob = curve(_RUN_TY, p)
    ut_ry = 18.0 * math.cos(w)
    pose = {
        "LowerTorso": P(-14.0 + 1.2 * math.cos(2.0 * w), 0.0, 0.0, 0.0, bob, 0.0),
        "UpperTorso": P(-9.0 + 1.0 * math.sin(2.0 * w), ut_ry, 4.0 * math.sin(w)),
        "Head": P(19.0 + 1.5 * math.cos(2.0 * w), -0.8 * ut_ry, -2.0 * math.sin(w)),
        "LeftUpperArm": P(4.0 - 54.0 * math.cos(w), 0.0, -15.0),
        "RightUpperArm": P(4.0 + 54.0 * math.cos(w), 0.0, 15.0),
        "LeftLowerArm": P(82.0 - 18.0 * math.cos(w), 0.0, 0.0),
        "RightLowerArm": P(82.0 + 18.0 * math.cos(w), 0.0, 0.0),
        "LeftHand": P(-12.0, 0.0, 0.0),
        "RightHand": P(-12.0, 0.0, 0.0),
    }
    targets, pitches = {}, {}
    for side, phase in (("Left", p), ("Right", (p + 0.5) % 1.0)):
        z, lift_y, pitch, _st, _u = rig.foot_cycle(phase, duty, half, RUN_FAST["lift"],
                                                   RUN_FAST["toe"], v, T)
        targets[side] = (((-0.5 if side == "Left" else 0.5) * rig.scale),
                         rig.pivot[f"{side}Foot"][1] + lift_y * rig.scale,
                         z * rig.scale)
        pitches[side] = pitch
    return _gait_legs(rig, pose, targets, pitches)


# 5. celebrate: 2.2 s one-shot, arms up, small hop, settle.
_CELEBRATE_GROUND_KEYS = None
_CELEBRATE_FLIGHT_KEYS = None


def _celebrate_keys():
    global _CELEBRATE_GROUND_KEYS, _CELEBRATE_FLIGHT_KEYS
    if _CELEBRATE_GROUND_KEYS is not None:
        return _CELEBRATE_GROUND_KEYS, _CELEBRATE_FLIGHT_KEYS

    def arms(pose, rx, rz_out, elb, wrist=-6.0):
        # Abduction sign flips once the arm is raised above horizontal: the same
        # Euler rz that swings a hanging arm outward swings a raised arm inward.
        left_rz = -rz_out if rx <= 90.0 else rz_out
        pose["LeftUpperArm"] = P(rx, 0.0, left_rz)
        pose["RightUpperArm"] = P(rx, 0.0, -left_rz)
        pose["LeftLowerArm"] = P(elb, 0.0, 0.0)
        pose["RightLowerArm"] = P(elb, 0.0, 0.0)
        pose["LeftHand"] = P(wrist, 0.0, 0.0)
        pose["RightHand"] = P(wrist, 0.0, 0.0)
        return pose

    neutral = neutral_pose(ty=-0.035)
    crouch = {
        "LowerTorso": P(-6.0, 0.0, 0.0, 0.0, -0.24, 0.0),
        "UpperTorso": P(-5.0, 0.0, 0.0), "Head": P(2.0, 0.0, 0.0),
    }
    arms(crouch, -38.0, 22.0, 24.0, wrist=-6.0)
    launch = {
        "LowerTorso": P(0.0, 0.0, 0.0, 0.0, -0.05, 0.0),
        "UpperTorso": P(2.0, 0.0, 0.0), "Head": P(4.0, 0.0, 0.0),
    }
    arms(launch, 82.0, 26.0, 28.0, wrist=-6.0)
    land = {
        "LowerTorso": P(-3.0, 0.0, 0.0, 0.0, -0.06, 0.0),
        "UpperTorso": P(-3.0, 0.0, 0.0), "Head": P(0.0, 0.0, 0.0),
    }
    arms(land, 92.0, 10.0, 30.0, wrist=-6.0)
    squash = {
        "LowerTorso": P(-7.0, 0.0, 0.0, 0.0, -0.28, 0.0),
        "UpperTorso": P(-5.0, 0.0, 0.0), "Head": P(2.0, 0.0, 0.0),
    }
    arms(squash, 45.0, 24.0, 36.0, wrist=-8.0)
    pump = {
        "LowerTorso": P(0.0, 0.0, 0.0, 0.0, -0.06, 0.0),
        "UpperTorso": P(2.0, 0.0, 0.0), "Head": P(6.0, 0.0, 0.0),
    }
    arms(pump, 118.0, 10.0, 46.0, wrist=-6.0)
    pump_down = {
        "LowerTorso": P(-1.0, 0.0, 0.0, 0.0, -0.07, 0.0),
        "UpperTorso": P(0.0, 0.0, 0.0), "Head": P(1.0, 0.0, 0.0),
    }
    arms(pump_down, 70.0, 20.0, 30.0, wrist=-6.0)
    settle = {
        "LowerTorso": P(-1.0, 0.0, 0.0, 0.0, -0.05, 0.0),
        "UpperTorso": P(0.0, 0.0, 0.0), "Head": P(0.0, 0.0, 0.0),
    }
    arms(settle, 14.0, 9.0, 16.0, wrist=-6.0)

    ground = [
        (0, neutral, "smooth"),
        (8, crouch, "smooth"),
        (11, launch, "smooth"),
        # grounded frames resume at 25 after the hop
        (25, land, "smooth"),
        (29, squash, "smooth"),
        (38, pump, "smooth"),
        (46, pump_down, "smooth"),
        (56, settle, "smooth"),
        (66, neutral, "smooth"),
    ]
    # Keys are split so the grounded interpolation never mixes in flight poses.
    ground_pre = [(0, neutral, "smooth"), (8, crouch, "smooth"), (11, launch, "smooth")]
    ground_post = [(25, land, "smooth"), (29, squash, "smooth"), (38, pump, "smooth"),
                   (46, pump_down, "smooth"), (56, settle, "smooth"), (66, neutral, "smooth")]

    takeoff = {
        "LowerTorso": P(1.0, 0.0, 0.0, 0.0, 0.10, 0.0),
        "UpperTorso": P(3.0, 0.0, 0.0), "Head": P(6.0, 0.0, 0.0),
        "LeftUpperLeg": P(2.0, 0.0, 0.0), "RightUpperLeg": P(2.0, 0.0, 0.0),
        "LeftLowerLeg": P(-4.0, 0.0, 0.0), "RightLowerLeg": P(-4.0, 0.0, 0.0),
        "LeftFoot": P(-8.0, 0.0, 0.0), "RightFoot": P(-8.0, 0.0, 0.0),
    }
    arms(takeoff, 110.0, 10.0, 26.0, wrist=-5.0)
    apex = {
        "LowerTorso": P(2.0, 0.0, 0.0, 0.0, 0.40, 0.0),
        "UpperTorso": P(4.0, 0.0, 0.0), "Head": P(12.0, 0.0, 0.0),
        "LeftUpperLeg": P(24.0, 0.0, 0.0), "RightUpperLeg": P(24.0, 0.0, 0.0),
        "LeftLowerLeg": P(-40.0, 0.0, 0.0), "RightLowerLeg": P(-40.0, 0.0, 0.0),
        "LeftFoot": P(-12.0, 0.0, 0.0), "RightFoot": P(-12.0, 0.0, 0.0),
    }
    arms(apex, 156.0, 10.0, 22.0, wrist=-4.0)
    descend = {
        "LowerTorso": P(0.0, 0.0, 0.0, 0.0, 0.18, 0.0),
        "UpperTorso": P(2.0, 0.0, 0.0), "Head": P(6.0, 0.0, 0.0),
        "LeftUpperLeg": P(8.0, 0.0, 0.0), "RightUpperLeg": P(8.0, 0.0, 0.0),
        "LeftLowerLeg": P(-12.0, 0.0, 0.0), "RightLowerLeg": P(-12.0, 0.0, 0.0),
        "LeftFoot": P(0.0, 0.0, 0.0), "RightFoot": P(0.0, 0.0, 0.0),
    }
    arms(descend, 132.0, 10.0, 24.0, wrist=-5.0)
    touchdown = {
        "LowerTorso": P(-1.0, 0.0, 0.0, 0.0, 0.07, 0.0),
        "UpperTorso": P(0.0, 0.0, 0.0), "Head": P(2.0, 0.0, 0.0),
        "LeftUpperLeg": P(5.0, 0.0, 0.0), "RightUpperLeg": P(5.0, 0.0, 0.0),
        "LeftLowerLeg": P(-8.0, 0.0, 0.0), "RightLowerLeg": P(-8.0, 0.0, 0.0),
        "LeftFoot": P(2.0, 0.0, 0.0), "RightFoot": P(2.0, 0.0, 0.0),
    }
    arms(touchdown, 108.0, 10.0, 28.0, wrist=-6.0)
    flight = [(12, takeoff, "out"), (17, apex, "smooth"), (22, descend, "in"), (24, touchdown, "linear")]
    _CELEBRATE_GROUND_KEYS = (ground_pre, ground_post)
    _CELEBRATE_FLIGHT_KEYS = flight
    return _CELEBRATE_GROUND_KEYS, _CELEBRATE_FLIGHT_KEYS


def _celebrate(f, rig):
    (ground_pre, ground_post), flight = _celebrate_keys()
    if f <= 11:
        pose = keyed_pose(ground_pre, f)
        return _plant(rig, pose)
    if f >= 25:
        pose = keyed_pose(ground_post, f)
        return _plant(rig, pose)
    # 12..24: airborne, explicit FK leg poses (feet must stay above the ground)
    pose = keyed_pose_seg(flight, clamp(f, 12, 24))
    return _scale_root(rig, pose)


# 6. carry_card: 1.0 s loop, card held in front of chest with both hands while moving.
CARRY_CARD = {"frames": 30, "period": 1.0, "speed": 3.0, "duty": 0.62, "lift": 0.14, "toe": 8.0}


def _carry_card(f, rig):
    n = CARRY_CARD["frames"]
    T = CARRY_CARD["period"]
    v = CARRY_CARD["speed"]
    duty = CARRY_CARD["duty"]
    half = v * T * duty * 0.5
    p = _pos(f, n)
    w = TAU * p
    bob = -0.20 - 0.10 * math.cos(2.0 * w - 0.7540)
    ut_ry = 4.0 * math.cos(w)
    stab = math.cos(2.0 * w)          # +1 at contact (lowest), -1 at passing (highest)
    pose = {
        "LowerTorso": P(-3.0 + 1.0 * math.cos(2.0 * w), 0.0, 0.0, 0.0, bob, 0.0),
        "UpperTorso": P(1.5 + 0.8 * math.cos(2.0 * w + 0.9), ut_ry, 1.5 * math.sin(w)),
        "Head": P(-2.0 + 1.0 * math.cos(2.0 * w + 0.8), -0.8 * ut_ry, -1.2 * math.sin(w)),
        # Both hands cup a card in front of the chest; arms counter-bob to keep it steady.
        "LeftUpperArm": P(50.0 + 2.5 * stab, -40.0 + 1.0 * math.sin(w), -40.0 - 1.5 * math.sin(w)),
        "RightUpperArm": P(50.0 + 2.5 * stab, 40.0 - 1.0 * math.sin(w), 40.0 + 1.5 * math.sin(w)),
        "LeftLowerArm": P(60.0 + 2.5 * math.cos(2.0 * w + 0.6), 0.0, 0.0),
        "RightLowerArm": P(60.0 + 2.5 * math.cos(2.0 * w + 0.6), 0.0, 0.0),
        "LeftHand": P(-10.0, 0.0, 0.0),
        "RightHand": P(-10.0, 0.0, 0.0),
    }
    targets, pitches = {}, {}
    for side, phase in (("Left", p), ("Right", (p + 0.5) % 1.0)):
        z, lift_y, pitch, _st, _u = rig.foot_cycle(phase, duty, half, CARRY_CARD["lift"],
                                                   CARRY_CARD["toe"], v, T)
        targets[side] = (((-0.5 if side == "Left" else 0.5) * rig.scale),
                         rig.pivot[f"{side}Foot"][1] + lift_y * rig.scale,
                         z * rig.scale)
        pitches[side] = pitch
    return _gait_legs(rig, pose, targets, pitches)


# 7. struggle_pull: 1.5 s loop, leaning back and tugging, feet planted.
_STRUGGLE_KEYS = None


def _struggle_keys():
    global _STRUGGLE_KEYS
    if _STRUGGLE_KEYS is not None:
        return _STRUGGLE_KEYS

    def s_pose(lt_rx, ty, tz, ut_rx, ut_ry, head_rx, ua_rx, ua_ry, ua_rz, elb, wrist):
        return {
            "LowerTorso": P(lt_rx, 0.0, 0.0, 0.0, ty, tz),
            "UpperTorso": P(ut_rx, ut_ry, 0.0),
            "Head": P(head_rx, -0.5 * ut_ry, 0.0),
            "LeftUpperArm": P(ua_rx, -ua_ry, -ua_rz),
            "RightUpperArm": P(ua_rx, ua_ry, ua_rz),
            "LeftLowerArm": P(elb, 0.0, 0.0),
            "RightLowerArm": P(elb, 0.0, 0.0),
            "LeftHand": P(wrist, 0.0, 0.0),
            "RightHand": P(wrist, 0.0, 0.0),
        }

    reach = s_pose(-3.0, -0.07, 0.00, -2.0, 0.0, -5.0, 42.0, 32.0, 22.0, 44.0, -8.0)
    grip = s_pose(0.0, -0.08, 0.02, 0.0, 0.0, -4.0, 36.0, 31.0, 21.0, 52.0, -10.0)
    pull = s_pose(13.0, -0.14, 0.14, 5.0, 0.0, -10.0, 23.0, 31.0, 21.0, 72.0, -14.0)
    strain = s_pose(15.0, -0.16, 0.16, 6.0, 3.0, -12.0, 20.0, 32.0, 22.0, 78.0, -16.0)
    strain2 = s_pose(14.0, -0.15, 0.15, 5.0, -3.0, -11.0, 22.0, 30.0, 20.0, 76.0, -15.0)
    release = s_pose(8.0, -0.10, 0.08, 2.0, 0.0, -8.0, 30.0, 31.0, 21.0, 62.0, -12.0)
    regrip = s_pose(0.0, -0.07, 0.02, -1.0, 0.0, -5.0, 38.0, 32.0, 22.0, 50.0, -8.0)
    _STRUGGLE_KEYS = [
        (0, reach, "smooth"),
        (8, grip, "in"),
        (18, pull, "smooth"),
        (24, strain, "smooth"),
        (29, strain2, "out"),
        (34, release, "smooth"),
        (39, regrip, "smooth"),
        (45, reach, "smooth"),
    ]
    return _STRUGGLE_KEYS


def _struggle_pull(f, rig):
    pose = keyed_pose(_struggle_keys(), f)
    return _plant(rig, pose)


# 8. guardian_roar: 1.8 s one-shot, chest out, arms wide, head back.
_ROAR_KEYS = None


def _roar_keys():
    global _ROAR_KEYS
    if _ROAR_KEYS is not None:
        return _ROAR_KEYS
    neutral = neutral_pose(ty=-0.04)

    def r_pose(lt_rx, ty, ut_rx, head_rx, ua_rx, ua_rz, elb, wrist=-8.0):
        return {
            "LowerTorso": P(lt_rx, 0.0, 0.0, 0.0, ty, 0.0),
            "UpperTorso": P(ut_rx, 0.0, 0.0),
            "Head": P(head_rx, 0.0, 0.0),
            "LeftUpperArm": P(ua_rx, 0.0, -ua_rz),
            "RightUpperArm": P(ua_rx, 0.0, ua_rz),
            "LeftLowerArm": P(elb, 0.0, 0.0),
            "RightLowerArm": P(elb, 0.0, 0.0),
            "LeftHand": P(wrist, 0.0, 0.0),
            "RightHand": P(wrist, 0.0, 0.0),
        }

    crouch = {
        "LowerTorso": P(-8.0, 0.0, 0.0, 0.0, -0.16, 0.0),
        "UpperTorso": P(-8.0, 0.0, 0.0),
        "Head": P(-14.0, 0.0, 0.0),
        "LeftUpperArm": P(42.0, -30.0, -24.0),
        "RightUpperArm": P(42.0, 30.0, 24.0),
        "LeftLowerArm": P(62.0, 0.0, 0.0),
        "RightLowerArm": P(62.0, 0.0, 0.0),
        "LeftHand": P(-10.0, 0.0, 0.0),
        "RightHand": P(-10.0, 0.0, 0.0),
    }
    burst = r_pose(4.0, -0.03, 12.0, 24.0, 6.0, 72.0, 22.0, -10.0)
    peak = r_pose(5.0, -0.02, 13.0, 21.0, 4.0, 78.0, 18.0, -12.0)
    hold = r_pose(5.0, -0.02, 12.5, 19.0, 5.0, 76.0, 20.0, -11.0)
    settle1 = r_pose(0.0, -0.08, 3.0, 4.0, 10.0, 35.0, 25.0, -8.0)
    settle2 = r_pose(-1.0, -0.05, 0.5, 0.0, 4.0, 14.0, 16.0, -6.0)
    _ROAR_KEYS = [
        (0, neutral, "smooth"),
        (10, crouch, "out"),
        (20, burst, "smooth"),
        (27, peak, "smooth"),
        (35, hold, "smooth"),
        (44, settle1, "smooth"),
        (50, settle2, "smooth"),
        (54, neutral, "smooth"),
    ]
    return _ROAR_KEYS


def _guardian_roar(f, rig):
    pose = keyed_pose(_roar_keys(), f)
    # Short throat/arm tremor while the roar is held (frames 22..35).
    if 22 <= f <= 35:
        env = math.sin(math.pi * (f - 22) / 13.0)
        tr = 1.6 * env * math.sin(TAU * 5.0 * (f - 22) / 30.0)
        pose["Head"][0] += tr
        pose["LeftUpperArm"][2] -= tr
        pose["RightUpperArm"][2] += tr
        pose["UpperTorso"][0] += 0.6 * env * math.sin(TAU * 5.0 * (f - 22) / 30.0 + 1.0)
    return _plant(rig, pose)


# 9. guardian_carry: 1.0 s loop, heavy walk with the card held low.
GUARDIAN_CARRY = {"frames": 30, "period": 1.0, "speed": 2.2, "duty": 0.66, "lift": 0.20, "toe": 8.0}


def _guardian_carry(f, rig):
    n = GUARDIAN_CARRY["frames"]
    T = GUARDIAN_CARRY["period"]
    v = GUARDIAN_CARRY["speed"]
    duty = GUARDIAN_CARRY["duty"]
    half = v * T * duty * 0.5
    p = _pos(f, n)
    w = TAU * p
    bob = -0.17 - 0.085 * math.cos(2.0 * w - 1.0472)
    ut_ry = 5.0 * math.cos(w)
    stab = math.cos(2.0 * w)
    pose = {
        "LowerTorso": P(-7.0 + 1.5 * math.cos(2.0 * w), 0.0, 0.0, 0.0, bob, 0.0),
        "UpperTorso": P(-3.0 + 1.2 * math.cos(2.0 * w + 0.5), ut_ry, 4.5 * math.sin(w)),
        "Head": P(4.0 - 1.0 * math.cos(2.0 * w), -0.75 * ut_ry, -2.5 * math.sin(w)),
        # Card held low in front of the belly; heavy shoulders sway with the stomp.
        "LeftUpperArm": P(32.0 + 2.0 * stab, -44.0 + 1.0 * math.sin(w), -36.0 - 1.5 * math.sin(w)),
        "RightUpperArm": P(32.0 + 2.0 * stab, 44.0 - 1.0 * math.sin(w), 36.0 + 1.5 * math.sin(w)),
        "LeftLowerArm": P(72.0 + 2.5 * math.cos(2.0 * w + 0.3), 0.0, 0.0),
        "RightLowerArm": P(72.0 + 2.5 * math.cos(2.0 * w + 0.3), 0.0, 0.0),
        "LeftHand": P(-12.0, 0.0, 0.0),
        "RightHand": P(-12.0, 0.0, 0.0),
    }
    targets, pitches = {}, {}
    for side, phase in (("Left", p), ("Right", (p + 0.5) % 1.0)):
        z, lift_y, pitch, _st, _u = rig.foot_cycle(phase, duty, half, GUARDIAN_CARRY["lift"],
                                                   GUARDIAN_CARRY["toe"], v, T)
        targets[side] = (((-0.5 if side == "Left" else 0.5) * rig.scale),
                         rig.pivot[f"{side}Foot"][1] + lift_y * rig.scale,
                         z * rig.scale)
        pitches[side] = pitch
    return _gait_legs(rig, pose, targets, pitches)


# ================================================================== player movement clips
# Six player-character clips for the movement states. All use standard scale 1 R15 rigs.
# Loops are periodic; one-shots start and end on neutral. No horizontal root motion.

PLAYER_SPRINT = {"frames": 15, "period": 0.5, "speed": 12.0, "duty": 0.26, "lift": 0.58, "toe": 22.0}
PLAYER_WALL_RUN = {"frames": 15, "period": 0.5, "speed": 12.0, "duty": 0.26, "lift": 0.54, "toe": 20.0}


def _player_sprint(f, rig):
    cfg = PLAYER_SPRINT
    n = cfg["frames"]
    T = cfg["period"]
    v = cfg["speed"]
    duty = cfg["duty"]
    half = v * T * duty * 0.5
    p = _pos(f, n)
    w = TAU * p
    bob = curve(_RUN_TY, p)
    ut_ry = 24.0 * math.cos(w)
    pose = {
        "LowerTorso": P(-18.0 + 1.5 * math.cos(2.0 * w), 0.0, 0.0, 0.0, bob, 0.0),
        "UpperTorso": P(-11.0 + 1.2 * math.sin(2.0 * w), ut_ry, 5.0 * math.sin(w)),
        "Head": P(27.0 + 1.8 * math.cos(2.0 * w), -0.8 * ut_ry, -2.5 * math.sin(w)),
        "LeftUpperArm": P(6.0 - 64.0 * math.cos(w), 0.0, -16.0),
        "RightUpperArm": P(6.0 + 64.0 * math.cos(w), 0.0, 16.0),
        "LeftLowerArm": P(96.0 - 20.0 * math.cos(w), 0.0, 0.0),
        "RightLowerArm": P(96.0 + 20.0 * math.cos(w), 0.0, 0.0),
        "LeftHand": P(-14.0, 0.0, 0.0),
        "RightHand": P(-14.0, 0.0, 0.0),
    }
    targets, pitches = {}, {}
    for side, phase in (("Left", p), ("Right", (p + 0.5) % 1.0)):
        z, lift_y, pitch, _st, _u = rig.foot_cycle(phase, duty, half, cfg["lift"],
                                                   cfg["toe"], v, T)
        targets[side] = (((-0.5 if side == "Left" else 0.5) * rig.scale),
                         rig.pivot[f"{side}Foot"][1] + lift_y * rig.scale,
                         z * rig.scale)
        pitches[side] = pitch
    return _gait_legs(rig, pose, targets, pitches)


def _player_slide(f, rig):
    n = 18
    w = TAU * _pos(f, n)
    ay = rig.pivot["LeftFoot"][1]
    pose = {
        "LowerTorso": P(9.0 + 1.2 * math.sin(2.0 * w), 0.0, 0.0,
                        0.0, -0.56 + 0.02 * math.cos(2.0 * w), 0.0),
        "UpperTorso": P(3.0 + 1.0 * math.sin(2.0 * w), -5.0 * math.sin(w), 2.5 * math.sin(w)),
        "Head": P(-11.0 - 1.0 * math.sin(2.0 * w), 4.0 * math.sin(w), -1.5 * math.sin(w)),
        "LeftUpperArm": P(-34.0 + 4.0 * math.sin(w), 0.0, -34.0),
        "RightUpperArm": P(-20.0 - 4.0 * math.sin(w), 0.0, 34.0),
        "LeftLowerArm": P(26.0, 0.0, 0.0),
        "RightLowerArm": P(38.0, 0.0, 0.0),
        "LeftHand": P(-8.0, 0.0, 0.0),
        "RightHand": P(-8.0, 0.0, 0.0),
    }
    targets = {
        "Left": (-0.5, ay, -0.70 + 0.025 * math.sin(w)),
        "Right": (0.5, ay, 0.34 - 0.02 * math.sin(w)),
    }
    return rig.solve_legs(_scale_root(rig, pose), targets,
                          foot_pitch={"Left": 0.0, "Right": 0.0})


_PLAYER_DODGE_KEYS = None


def _player_dodge_keys():
    global _PLAYER_DODGE_KEYS
    if _PLAYER_DODGE_KEYS is not None:
        return _PLAYER_DODGE_KEYS
    base = neutral_pose()

    def tuck(lt_rx, ut_rx, head_rx, ty, ua_rx, ua_rz, elb):
        return {
            "LowerTorso": P(lt_rx, 0.0, 0.0, 0.0, ty, 0.0),
            "UpperTorso": P(ut_rx, 0.0, 0.0),
            "Head": P(head_rx, 0.0, 0.0),
            "LeftUpperArm": P(ua_rx, 0.0, -ua_rz),
            "RightUpperArm": P(ua_rx, 0.0, ua_rz),
            "LeftLowerArm": P(elb, 0.0, 0.0),
            "RightLowerArm": P(elb, 0.0, 0.0),
            "LeftHand": P(-12.0, 0.0, 0.0),
            "RightHand": P(-12.0, 0.0, 0.0),
        }

    crouch = tuck(-10.0, -7.0, 10.0, -0.18, 28.0, 18.0, 42.0)
    roll = tuck(-26.0, -22.0, 30.0, -0.58, 68.0, 26.0, 58.0)
    hold = tuck(-24.0, -20.0, 27.0, -0.55, 64.0, 25.0, 56.0)
    rise = tuck(-10.0, -8.0, 11.0, -0.20, 30.0, 16.0, 34.0)
    _PLAYER_DODGE_KEYS = [
        (0, base, "smooth"),
        (2, crouch, "out"),
        (5, roll, "smooth"),
        (8, hold, "smooth"),
        (10, rise, "smooth"),
        (12, base, "smooth"),
    ]
    return _PLAYER_DODGE_KEYS


def _player_dodge_roll(f, rig):
    return _plant(rig, keyed_pose(_player_dodge_keys(), f))


_PLAYER_DOUBLE_JUMP_KEYS = None


def _player_double_jump_keys():
    global _PLAYER_DOUBLE_JUMP_KEYS
    if _PLAYER_DOUBLE_JUMP_KEYS is not None:
        return _PLAYER_DOUBLE_JUMP_KEYS
    base = neutral_pose(ty=0.07)
    for part in ("LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
                 "RightUpperLeg", "RightLowerLeg", "RightFoot"):
        base[part] = P()

    def jump_pose(lt_rx, ut_rx, head_rx, ty, ua_rx, ua_rz, elb,
                  l_hip, l_knee, l_foot, r_hip, r_knee, r_foot):
        return {
            "LowerTorso": P(lt_rx, 0.0, 0.0, 0.0, ty, 0.0),
            "UpperTorso": P(ut_rx, 0.0, 0.0),
            "Head": P(head_rx, 0.0, 0.0),
            "LeftUpperArm": P(ua_rx, 0.0, -ua_rz),
            "RightUpperArm": P(ua_rx, 0.0, ua_rz),
            "LeftLowerArm": P(elb, 0.0, 0.0),
            "RightLowerArm": P(elb, 0.0, 0.0),
            "LeftHand": P(-10.0, 0.0, 0.0),
            "RightHand": P(-10.0, 0.0, 0.0),
            "LeftUpperLeg": P(l_hip, 0.0, 0.0),
            "LeftLowerLeg": P(l_knee, 0.0, 0.0),
            "LeftFoot": P(l_foot, 0.0, 0.0),
            "RightUpperLeg": P(r_hip, 0.0, 0.0),
            "RightLowerLeg": P(r_knee, 0.0, 0.0),
            "RightFoot": P(r_foot, 0.0, 0.0),
        }

    dip = jump_pose(-8.0, -5.0, 8.0, -0.12, -18.0, 20.0, 30.0,
                    28.0, -56.0, 28.0, 28.0, -56.0, 28.0)
    tuck = jump_pose(-10.0, -7.0, 14.0, 0.12, 42.0, 52.0, 38.0,
                     64.0, -108.0, 44.0, 42.0, -90.0, 48.0)
    hang = jump_pose(-8.0, -5.0, 11.0, 0.06, 34.0, 48.0, 34.0,
                     56.0, -98.0, 42.0, 36.0, -80.0, 44.0)
    extend = jump_pose(-4.0, -2.0, 4.0, -0.03, 18.0, 28.0, 22.0,
                       18.0, -34.0, 16.0, 16.0, -30.0, 14.0)
    _PLAYER_DOUBLE_JUMP_KEYS = [
        (0, base, "smooth"),
        (2, dip, "out"),
        (5, tuck, "smooth"),
        (8, hang, "smooth"),
        (10, extend, "smooth"),
        (12, base, "smooth"),
    ]
    return _PLAYER_DOUBLE_JUMP_KEYS


def _player_double_jump(f, rig):
    return _scale_root(rig, keyed_pose(_player_double_jump_keys(), f))


_PLAYER_LAND_KEYS = None


def _player_land_keys():
    global _PLAYER_LAND_KEYS
    if _PLAYER_LAND_KEYS is not None:
        return _PLAYER_LAND_KEYS
    base = neutral_pose()

    def land_pose(lt_rx, ut_rx, head_rx, ty, ua_rx, ua_rz, elb):
        return {
            "LowerTorso": P(lt_rx, 0.0, 0.0, 0.0, ty, 0.0),
            "UpperTorso": P(ut_rx, 0.0, 0.0),
            "Head": P(head_rx, 0.0, 0.0),
            "LeftUpperArm": P(ua_rx, 0.0, -ua_rz),
            "RightUpperArm": P(ua_rx, 0.0, ua_rz),
            "LeftLowerArm": P(elb, 0.0, 0.0),
            "RightLowerArm": P(elb, 0.0, 0.0),
            "LeftHand": P(-8.0, 0.0, 0.0),
            "RightHand": P(-8.0, 0.0, 0.0),
        }

    brace = land_pose(-6.0, -4.0, 6.0, -0.16, 24.0, 26.0, 34.0)
    deep = land_pose(-15.0, -11.0, 13.0, -0.58, 34.0, 38.0, 48.0)
    hold = land_pose(-13.0, -9.0, 11.0, -0.48, 30.0, 34.0, 44.0)
    rise = land_pose(-5.0, -3.0, 5.0, -0.16, 16.0, 18.0, 24.0)
    _PLAYER_LAND_KEYS = [
        (0, base, "smooth"),
        (3, brace, "out"),
        (6, deep, "smooth"),
        (8, hold, "smooth"),
        (10, rise, "smooth"),
        (12, base, "smooth"),
    ]
    return _PLAYER_LAND_KEYS


def _player_land(f, rig):
    return _plant(rig, keyed_pose(_player_land_keys(), f))


def _player_wall_run(f, rig):
    cfg = PLAYER_WALL_RUN
    n = cfg["frames"]
    T = cfg["period"]
    v = cfg["speed"]
    duty = cfg["duty"]
    half = v * T * duty * 0.5
    p = _pos(f, n)
    w = TAU * p
    bob = curve(_RUN_TY, p)
    ut_ry = 14.0 * math.cos(w)
    pose = {
        "LowerTorso": P(-12.0 + 1.3 * math.cos(2.0 * w), 0.0, 0.0, 0.0, bob, 0.0),
        "UpperTorso": P(-8.0 + 1.0 * math.sin(2.0 * w), ut_ry, 13.0),
        "Head": P(19.0 + 1.5 * math.cos(2.0 * w), -0.7 * ut_ry, -9.0),
        # Left arm reaches out toward the wall; right arm drives like a run.
        "LeftUpperArm": P(12.0 + 8.0 * math.sin(w), 0.0, -94.0 - 5.0 * math.sin(w)),
        "LeftLowerArm": P(24.0 + 4.0 * math.sin(w), 0.0, 0.0),
        "RightUpperArm": P(6.0 + 56.0 * math.cos(w), 0.0, 18.0),
        "RightLowerArm": P(86.0 + 18.0 * math.cos(w), 0.0, 0.0),
        "LeftHand": P(-8.0, 0.0, 0.0),
        "RightHand": P(-14.0, 0.0, 0.0),
    }
    targets, pitches = {}, {}
    for side, phase in (("Left", p), ("Right", (p + 0.5) % 1.0)):
        z, lift_y, pitch, _st, _u = rig.foot_cycle(phase, duty, half, cfg["lift"],
                                                   cfg["toe"], v, T)
        targets[side] = (((-0.5 if side == "Left" else 0.5) * rig.scale),
                         rig.pivot[f"{side}Foot"][1] + lift_y * rig.scale,
                         z * rig.scale)
        pitches[side] = pitch
    return _gait_legs(rig, pose, targets, pitches)


# ------------------------------------------------------------------ registry
CLIP_SPECS = [
    {
        "name": "idle_breathe", "frames": 60, "loop": True, "priority": "Idle",
        "rig": "unit", "naturalSpeed": None, "preview": [15, 30, 45],
        "use": "Default standing idle for all R15 units: soft breathing sway with a small head turn.",
        "fn": _idle_breathe,
    },
    {
        "name": "idle_look", "frames": 90, "loop": True, "priority": "Idle",
        "rig": "unit", "naturalSpeed": None, "preview": [31, 58, 82],
        "use": "Second standing idle: the character glances left, right, then back to centre.",
        "fn": _idle_look,
    },
    {
        "name": "walk_bouncy", "frames": 30, "loop": True, "priority": "Movement",
        "rig": "unit", "naturalSpeed": WALK_BOUNCY["speed"], "preview": [0, 8, 15],
        "use": "Confident unit walk loop with a bouncy step and more shoulder movement than the stock walk; "
               "sync playback speed to ground speed.",
        "fn": _walk_bouncy,
        "gait": {"duty": WALK_BOUNCY["duty"], "speed": WALK_BOUNCY["speed"], "period": 1.0},
    },
    {
        "name": "run_fast", "frames": 21, "loop": True, "priority": "Movement",
        "rig": "unit", "naturalSpeed": RUN_FAST["speed"], "preview": [0, 3, 8],
        "use": "Forward-leaning unit sprint loop with a strong arm drive and a flight phase; "
               "sync playback speed to ground speed.",
        "fn": _run_fast,
        "gait": {"duty": RUN_FAST["duty"], "speed": RUN_FAST["speed"], "period": 0.7},
    },
    {
        "name": "celebrate", "frames": 66, "loop": False, "priority": "Action",
        "rig": "unit", "naturalSpeed": None, "preview": [9, 19, 31],
        "use": "One-shot hatch celebration for a Rare or better card: arms up, small hop, settle back to neutral.",
        "fn": _celebrate,
    },
    {
        "name": "carry_card", "frames": 30, "loop": True, "priority": "Movement",
        "rig": "unit", "naturalSpeed": CARRY_CARD["speed"], "preview": [0, 8, 15],
        "use": "Unit carry walk loop: both hands hold the card in front of the chest while moving; "
               "sync playback speed to ground speed.",
        "fn": _carry_card,
        "gait": {"duty": CARRY_CARD["duty"], "speed": CARRY_CARD["speed"], "period": 1.0},
    },
    {
        "name": "struggle_pull", "frames": 45, "loop": True, "priority": "Action",
        "rig": "unit", "naturalSpeed": None, "preview": [0, 22, 40],
        "use": "Loop for pulling a buried card out of the ground: the character leans back and tugs with both feet planted.",
        "fn": _struggle_pull,
    },
    {
        "name": "guardian_roar", "frames": 54, "loop": False, "priority": "Action",
        "rig": "guardian", "naturalSpeed": None, "preview": [10, 24, 44],
        "use": "One-shot guardian wake-up roar: crouch, then chest out, arms wide, head back, and settle.",
        "fn": _guardian_roar,
    },
    {
        "name": "guardian_carry", "frames": 30, "loop": True, "priority": "Movement",
        "rig": "guardian", "naturalSpeed": round(GUARDIAN_CARRY["speed"] * GUARDIAN_SCALE, 3),
        "preview": [0, 8, 15],
        "use": "Guardian heavy walk loop with the card held low; sync playback speed to ground speed.",
        "fn": _guardian_carry,
        "gait": {"duty": GUARDIAN_CARRY["duty"], "speed": GUARDIAN_CARRY["speed"], "period": 1.0},
    },
    {
        "name": "player_sprint", "frames": 15, "loop": True, "priority": "Action",
        "rig": "player", "naturalSpeed": PLAYER_SPRINT["speed"], "preview": [0, 3, 7],
        "use": "Player sprint loop: forward-leaning fast run with strong arm drive; sync playback speed to sprint speed.",
        "fn": _player_sprint,
        "gait": {"duty": PLAYER_SPRINT["duty"], "speed": PLAYER_SPRINT["speed"], "period": PLAYER_SPRINT["period"]},
    },
    {
        "name": "player_slide", "frames": 18, "loop": True, "priority": "Action",
        "rig": "player", "naturalSpeed": None, "preview": [0, 6, 12],
        "use": "Player slide loop: low lean-back slide with one leg forward and arms trailing; holds for the slide length.",
        "fn": _player_slide, "freeFeet": True,
    },
    {
        "name": "player_dodge_roll", "frames": 12, "loop": False, "priority": "Action",
        "rig": "player", "naturalSpeed": None, "preview": [2, 5, 9],
        "use": "Player dodge roll one-shot: quick crouch-and-tuck spin pose that returns to neutral.",
        "fn": _player_dodge_roll,
    },
    {
        "name": "player_wall_run", "frames": 15, "loop": True, "priority": "Action",
        "rig": "player", "naturalSpeed": PLAYER_WALL_RUN["speed"], "preview": [0, 3, 7],
        "use": "Player wall run loop: tilted run cycle with the left arm reaching toward the wall; sync playback speed to wall run speed.",
        "fn": _player_wall_run,
        "gait": {"duty": PLAYER_WALL_RUN["duty"], "speed": PLAYER_WALL_RUN["speed"], "period": PLAYER_WALL_RUN["period"]},
    },
    {
        "name": "player_double_jump", "frames": 12, "loop": False, "priority": "Action",
        "rig": "player", "naturalSpeed": None, "preview": [2, 5, 9],
        "use": "Player double jump one-shot: quick knee tuck and arm spread for the second jump, settling to neutral.",
        "fn": _player_double_jump, "freeFeet": True,
    },
    {
        "name": "player_land", "frames": 12, "loop": False, "priority": "Action",
        "rig": "player", "naturalSpeed": None, "preview": [3, 6, 10],
        "use": "Player land recovery one-shot: short crouch on touchdown with arms out for balance, back to neutral.",
        "fn": _player_land,
    },
]

CLIPS_BY_NAME = {c["name"]: c for c in CLIP_SPECS}


def build_pose(clip_name, frame, scale):
    """Evaluate one clip pose at a frame for a rig scale (1.0 unit or 1.4 guardian)."""
    spec = CLIPS_BY_NAME[clip_name]
    rig = R15Rig(scale)
    return spec["fn"](frame, rig)
