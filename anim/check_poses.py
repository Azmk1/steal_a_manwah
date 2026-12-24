#!/usr/bin/env python3
"""Pure-Python FK self-check for the custom R15 clips (no Blender needed).

Checks every frame of every clip in anim/r15_pose_specs.py:
  - joint limits and hinge directions (knees never bend forward, elbows never backward)
  - ground contact: no foot below the floor, planted feet do not slide,
    gait stance feet move backward at the declared natural speed (zero slip)
  - hands and lower arms do not pass through the torso or head
  - looping clips close exactly; one-shots start and end on the same pose
Run: python3 anim/check_poses.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from r15_kin import (  # noqa: E402
    GUARDIAN_SCALE, R15_JOINTS, R15Rig, euler_xyz, v_len, v_sub,
)
from r15_pose_specs import CLIP_SPECS  # noqa: E402

# Sane joint limits (degrees) - same table as the Lune validator.
LIMITS = {
    "Root": 35.0, "Waist": 45.0, "Neck": 60.0,
    "LeftShoulder": 175.0, "RightShoulder": 175.0,
    "LeftElbow": 150.0, "RightElbow": 150.0,
    "LeftWrist": 70.0, "RightWrist": 70.0,
    "LeftHip": 125.0, "RightHip": 125.0,
    "LeftKnee": 150.0, "RightKnee": 150.0,
    "LeftAnkle": 60.0, "RightAnkle": 60.0,
}
PART_JOINT = {j[2]: j[0] for j in R15_JOINTS}


def total_angle_deg(rx, ry, rz):
    R = euler_xyz(rx, ry, rz)
    tr = R[0][0] + R[1][1] + R[2][2]
    return math.degrees(math.acos(max(-1.0, min(1.0, (tr - 1.0) / 2.0))))


def main():
    fails = []
    for spec in CLIP_SPECS:
        name = spec["name"]
        scale = GUARDIAN_SCALE if spec["rig"] == "guardian" else 1.0
        rig = R15Rig(scale)
        n = spec["frames"]
        clip_fails = []
        max_angle = (0.0, "")
        max_hand_pen = 0.0
        stance_speeds = []
        poses = []
        for f in range(n + 1):
            try:
                poses.append(spec["fn"](f, rig))
            except Exception as exc:  # IK out of reach, etc.
                clip_fails.append(f"frame {f}: pose error: {exc}")
                poses.append(None)
        if any(p is None for p in poses):
            print(f"FAIL {name}: " + "; ".join(clip_fails))
            fails.extend(f"{name}: {x}" for x in clip_fails)
            continue

        # Loop closure / one-shot ends on start
        if spec["loop"]:
            for bone in poses[0]:
                pn = poses[n].get(bone, [0.0] * 6)
                for i in range(6):
                    if abs(poses[0][bone][i] - pn[i]) > 1e-6:
                        clip_fails.append(f"loop: {bone}[{i}] {poses[0][bone][i]:.5f} != {pn[i]:.5f}")
                        break
            w0, wN = rig.world(poses[0]), rig.world(poses[n])
            for part in ("Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"):
                c0 = rig.part_center(poses[0], part, w0)[0]
                cN = rig.part_center(poses[n], part, wN)[0]
                if v_len(v_sub(c0, cN)) > 1e-5:
                    clip_fails.append(f"loop: {part} moves {v_len(v_sub(c0, cN)):.6f} between frame 0 and {n}")
        else:
            w0, wN = rig.world(poses[0]), rig.world(poses[n])
            d = max(v_len(v_sub(rig.part_center(poses[0], p, w0)[0], rig.part_center(poses[n], p, wN)[0]))
                    for p in ("Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"))
            if d > 1e-4:
                clip_fails.append(f"one-shot does not end on the start pose (max part delta {d:.4f})")

        foot_low_y = {"Left": [], "Right": []}
        foot_center = {"Left": [], "Right": []}
        for f, pose in enumerate(poses):
            worlds = rig.world(pose)
            for part, joint in PART_JOINT.items():
                rx, ry, rz = pose[part][0], pose[part][1], pose[part][2]
                ang = total_angle_deg(rx, ry, rz)
                if ang > max_angle[0]:
                    max_angle = (ang, f"{joint}@{f}")
                if ang > LIMITS[joint] + 0.5:
                    clip_fails.append(f"frame {f}: {joint} rotates {ang:.1f} deg (limit {LIMITS[joint]})")
                if part.endswith("LowerLeg"):
                    if rx > 0.6:
                        clip_fails.append(f"frame {f}: {joint} bends forward (rx={rx:.2f})")
                    if abs(ry) > 1.0 or abs(rz) > 1.0:
                        clip_fails.append(f"frame {f}: {joint} side bend (ry={ry:.2f}, rz={rz:.2f})")
                if part.endswith("LowerArm"):
                    if rx < -0.6:
                        clip_fails.append(f"frame {f}: {joint} bends backward (rx={rx:.2f})")
                    if abs(ry) > 12.0 or abs(rz) > 12.0:
                        clip_fails.append(f"frame {f}: {joint} off-axis (ry={ry:.2f}, rz={rz:.2f})")
                if part.endswith("Hand"):
                    if abs(rx) > 45.0 or abs(ry) > 12.0 or abs(rz) > 12.0:
                        clip_fails.append(f"frame {f}: {joint} wrist extreme ({rx:.1f},{ry:.1f},{rz:.1f})")
            # Hands must stay clear of the body. Lower arms fold in front of the
            # blocky R15 torso when holding something, so only gross overlap counts;
            # the upper arm always overlaps the torso corner at the shoulder joint.
            for side in ("Left", "Right"):
                for body in ("UpperTorso", "LowerTorso", "Head"):
                    pen_h = rig.obb_overlap(pose, f"{side}Hand", body, worlds=worlds)
                    max_hand_pen = max(max_hand_pen, pen_h)
                    if pen_h > 0.04 * scale:
                        clip_fails.append(f"frame {f}: {side}Hand passes {pen_h:.3f} studs into {body}")
                    pen_l = rig.obb_overlap(pose, f"{side}LowerArm", body, worlds=worlds)
                    if pen_l > 0.30 * scale:
                        clip_fails.append(f"frame {f}: {side}LowerArm passes {pen_l:.3f} studs into {body}")
            # feet
            for side in ("Left", "Right"):
                c, _R, _h = rig.obb(pose, f"{side}Foot", worlds)
                low = rig.foot_lowest(pose, side, worlds)
                foot_low_y[side].append(low)
                foot_center[side].append(c)
                if low < -0.012 * scale:
                    clip_fails.append(f"frame {f}: {side}Foot below ground ({low:.4f})")

        # Ground / stance checks
        gait = spec.get("gait")
        if gait:
            duty = gait["duty"]
            v = spec["naturalSpeed"]  # world studs/s for this rig (already scaled)
            dt = 1.0 / 30.0
            for side, off in (("Left", 0.0), ("Right", 0.5)):
                for f in range(n):
                    p = ((f / n) + off) % 1.0
                    p_next = ((f + 1) / n + off) % 1.0
                    low = foot_low_y[side][f]
                    if p < duty:
                        if abs(low) > 0.012 * scale:
                            clip_fails.append(f"frame {f}: {side} stance foot not on ground (low={low:.4f})")
                        if p + 1.0 / n < duty:  # whole next frame is still stance
                            c0 = foot_center[side][f]
                            c1 = foot_center[side][f + 1]
                            dz = c1[2] - c0[2]
                            dx = c1[0] - c0[0]
                            want = v * dt
                            if abs(dz - want) > 0.12 * want + 0.004:
                                clip_fails.append(f"frame {f}: {side} stance foot slide dz={dz:.4f} want {want:.4f}")
                            if abs(dx) > 0.004:
                                clip_fails.append(f"frame {f}: {side} stance foot drifts x {dx:.4f}")
                            stance_speeds.append(dz / dt)
                    else:
                        u = (p - duty) / (1.0 - duty)
                        if 0.15 < u < 0.85 and low < 0.03 * scale:
                            clip_fails.append(f"frame {f}: {side} swing foot scrapes ground (low={low:.4f}, u={u:.2f})")
        elif spec.get("freeFeet"):
            # Non-planted player states (slide, double jump): the feet may move, but
            # the floor check above still applies every frame.
            pass
        else:
            grounded = [True] * (n + 1)
            if name == "celebrate":
                grounded = [(f <= 11 or f >= 25) for f in range(n + 1)]
            rest_c = {s: rig.part_center({}, f"{s}Foot")[0] for s in ("Left", "Right")}
            for f in range(n + 1):
                if not grounded[f]:
                    continue
                for side in ("Left", "Right"):
                    low = foot_low_y[side][f]
                    c = foot_center[side][f]
                    rc = rest_c[side]
                    if abs(low) > 0.012 * scale:
                        clip_fails.append(f"frame {f}: {side} planted foot not on ground (low={low:.4f})")
                    if abs(c[0] - rc[0]) > 0.004 or abs(c[2] - rc[2]) > 0.004:
                        clip_fails.append(f"frame {f}: {side} planted foot slides dx={c[0]-rc[0]:.4f} dz={c[2]-rc[2]:.4f}")
            if name == "celebrate":
                hop = max(min(foot_low_y["Left"][f], foot_low_y["Right"][f]) for f in range(12, 24))
                if hop < 0.08:
                    clip_fails.append(f"hop too low ({hop:.3f} studs)")

        status = "OK" if not clip_fails else f"FAIL ({len(clip_fails)})"
        speed_txt = ""
        if gait:
            speed_txt = f" stanceSpeed={sum(stance_speeds)/len(stance_speeds):.3f}/{spec['naturalSpeed']:.3f}"
        print(f"{status:10s} {name:15s} frames={n:2d} rig={spec['rig']:8s} maxJoint={max_angle[0]:5.1f} ({max_angle[1]})"
              f" maxHandPen={max_hand_pen:.3f} footLowMin={min(min(foot_low_y[s]) for s in ('Left','Right')):.3f}{speed_txt}")
        for msg in clip_fails[:10]:
            print("    ", msg)
        if len(clip_fails) > 10:
            print(f"     ... and {len(clip_fails) - 10} more")
        fails.extend(f"{name}: {m}" for m in clip_fails)
    print(f"POSE CHECK: {'PASS' if not fails else 'FAIL'} ({len(fails)} issues)")
    return 0 if not fails else 1


if __name__ == "__main__":
    sys.exit(main())
