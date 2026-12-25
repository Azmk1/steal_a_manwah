"""Poses, 15-bone R15 armature, weights and action/clip export for build_unit.py."""
import math

import bpy
from mathutils import Euler, Quaternion, Vector

from unit_geom import C_B2R, C_R2B, r2b
from unit_parts import BONES, PARENT, R15

FPS = 30
CLIPS = [("idle", 30, "Idle"), ("walk", 27, "Movement"), ("run", 18, "Movement")]
CLIP_FRAMES = {name: frames for name, frames, _ in CLIPS}
ZERO = (0.0, 0.0, 0.0)


def _clamp(x, lo, hi):
    return max(lo, min(hi, x))


def _pose_idle(ph, k):
    s = math.sin(ph)
    P = {}
    P["LowerTorso"] = (-1.5 + 1.2 * s, 2.5 * s, 1.2 * s, (0.0, 0.03 * k * s, 0.0))
    P["UpperTorso"] = (-2.0 + 1.6 * math.sin(ph + 0.5), 3.0 * s, 1.0 * s, ZERO)
    P["Head"] = (2.0 * math.sin(ph + 0.9), -4.0 * s, -1.0 * s, ZERO)
    P["LeftUpperArm"] = (4.0 * math.sin(ph + 0.4), 0.0, -7.5 - 2.0 * s, ZERO)
    P["RightUpperArm"] = (4.0 * math.sin(ph + 0.4), 0.0, 7.5 + 2.0 * s, ZERO)
    P["LeftLowerArm"] = (14.0 + 4.0 * math.sin(ph + 0.8), 0.0, 0.0, ZERO)
    P["RightLowerArm"] = (14.0 + 4.0 * math.sin(ph + 0.8), 0.0, 0.0, ZERO)
    P["LeftHand"] = (-6.0, 0.0, 0.0, ZERO)
    P["RightHand"] = (-6.0, 0.0, 0.0, ZERO)
    P["LeftUpperLeg"] = (1.0 * s, 0.0, -2.0, ZERO)
    P["RightUpperLeg"] = (-1.0 * s, 0.0, 2.0, ZERO)
    P["LeftLowerLeg"] = (-2.0, 0.0, 0.0, ZERO)
    P["RightLowerLeg"] = (-2.0, 0.0, 0.0, ZERO)
    P["LeftFoot"] = (2.0, 0.0, 2.0, ZERO)
    P["RightFoot"] = (2.0, 0.0, -2.0, ZERO)
    return P


def _legs(P, ph, k, hip_amp, hip_bias, knee_base, knee_amp, knee_off, knee_pow, foot_k, foot_lo, foot_hi, splay):
    s = math.sin(ph)
    for side, sign, off in (("Left", 1.0, 0.0), ("Right", -1.0, math.pi)):
        hip = sign * hip_amp * s + hip_bias
        knee = knee_base + knee_amp * max(0.0, math.cos(ph + off + knee_off)) ** knee_pow
        lower = -knee
        foot = _clamp(-foot_k * (hip + lower), foot_lo, foot_hi)
        sxn = -1.0 if side == "Left" else 1.0
        P[f"{side}UpperLeg"] = (hip, 0.0, sxn * splay, ZERO)
        P[f"{side}LowerLeg"] = (lower, 0.0, 0.0, ZERO)
        P[f"{side}Foot"] = (foot, 0.0, -sxn * splay, ZERO)


def _pose_walk(ph, k):
    s, c = math.sin(ph), math.cos(ph)
    P = {}
    bob = 0.04 * math.cos(2 * ph) - 0.02
    P["LowerTorso"] = (-2.5, -6.5 * s, -3.0 * c, (0.0, bob * k, 0.0))
    P["UpperTorso"] = (-5.0 - 1.2 * math.cos(2 * ph), 9.0 * s, 2.6 * c, ZERO)
    P["Head"] = (2.0 + 1.2 * math.cos(2 * ph), -4.0 * s, -1.4 * c, ZERO)
    _legs(P, ph, k, 26.0, 2.0, 5.0, 52.0, 0.22, 1.6, 0.85, -28.0, 38.0, 2.0)
    P["LeftUpperArm"] = (-25.0 * s - 2.0, 0.0, -6.5, ZERO)
    P["RightUpperArm"] = (25.0 * s - 2.0, 0.0, 6.5, ZERO)
    P["LeftLowerArm"] = (22.0 - 10.0 * s, 0.0, 0.0, ZERO)
    P["RightLowerArm"] = (22.0 + 10.0 * s, 0.0, 0.0, ZERO)
    P["LeftHand"] = (-6.0, 0.0, 0.0, ZERO)
    P["RightHand"] = (-6.0, 0.0, 0.0, ZERO)
    return P


def _pose_run(ph, k):
    s, c = math.sin(ph), math.cos(ph)
    P = {}
    bob = 0.10 * math.cos(2 * ph) - 0.03
    P["LowerTorso"] = (-6.0, -10.0 * s, -3.0 * c, (0.0, bob * k, 0.0))
    P["UpperTorso"] = (-13.0 - 2.0 * math.cos(2 * ph), 16.0 * s, 3.0 * c, ZERO)
    P["Head"] = (11.0 + 1.5 * math.cos(2 * ph), -7.0 * s, -1.5 * c, ZERO)
    _legs(P, ph, k, 52.0, 6.0, 18.0, 88.0, 0.42, 1.2, 0.55, -30.0, 55.0, 3.0)
    P["LeftUpperArm"] = (-50.0 * s + 4.0, 0.0, -9.0, ZERO)
    P["RightUpperArm"] = (50.0 * s + 4.0, 0.0, 9.0, ZERO)
    P["LeftLowerArm"] = (84.0 - 16.0 * s, 0.0, 0.0, ZERO)
    P["RightLowerArm"] = (84.0 + 16.0 * s, 0.0, 0.0, ZERO)
    P["LeftHand"] = (-8.0, 0.0, 0.0, ZERO)
    P["RightHand"] = (-8.0, 0.0, 0.0, ZERO)
    return P


_POSE_FNS = {"idle": _pose_idle, "walk": _pose_walk, "run": _pose_run}


def pose_for(clip, frame, k=1.0):
    """Pose dict: bone -> (rx, ry, rz in degrees, R-space offset in studs) relative to the parent."""
    n = CLIP_FRAMES[clip]
    f = frame % n  # frame == n wraps to 0 -> the loop closes exactly
    return _POSE_FNS[clip](2.0 * math.pi * f / n, k)


# ============================ armature ============================
def create_armature(ctx, collection, name="UnitRig"):
    arm = bpy.data.armatures.new(name)
    obj = bpy.data.objects.new(name, arm)
    collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    for bn in BONES:
        b = eb.new(bn)
        head = r2b(ctx.scaled_pivots[bn])
        b.head = head
        b.tail = head + Vector((0.0, 0.0, max(0.28, 0.8 * ctx.parts[bn].size.y)))
        b.roll = 0.0
        b.use_deform = True
    for bn in BONES:
        par = PARENT[bn]
        if par in eb:
            eb[bn].parent = eb[par]
            eb[bn].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)
    return obj


def bind_weights(arm_obj, part_objs):
    """Run Blender automatic weights (bone heat), then lock each R15 part rigidly to its
    own bone (weight 1.0). Roblox R15 parts are rigid and accessories must follow one part."""
    stats = {"auto_attempted": 0, "auto_with_groups": 0}
    def host_of(n):
        if not n.startswith("Acc_"):
            return n
        rest = n[4:]
        if rest in R15 or rest == "HumanoidRootPart":
            return rest
        return rest.split("_")[0]
    deform = [o for o in part_objs if host_of(o.name) != "HumanoidRootPart"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in deform:
        o.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    stats["auto_attempted"] = len(deform)
    try:
        res = bpy.ops.object.parent_set(type="ARMATURE_AUTO")
        stats["auto_operator"] = sorted(res)
    except Exception as exc:  # bone heat can fail on tiny disconnected shells
        stats["auto_operator"] = ["EXCEPTION: " + str(exc)]
    stats["auto_with_groups"] = sum(1 for o in deform if len(o.vertex_groups) > 0)
    for o in part_objs:
        mod = next((m for m in o.modifiers if m.type == "ARMATURE"), None)
        if mod is None:
            mod = o.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj
        if o.parent != arm_obj:
            o.parent = arm_obj
            o.matrix_parent_inverse = arm_obj.matrix_world.inverted()
    for o in part_objs:
        o.vertex_groups.clear()
        host = host_of(o.name)
        if host != "HumanoidRootPart":
            vg = o.vertex_groups.new(name=host)
            vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    return stats


# ============================ posing / actions ============================
def rest_rotations(arm_obj):
    return {b.name: b.matrix_local.to_3x3().normalized() for b in arm_obj.data.bones}


def apply_pose(arm_obj, pose, rest_rot):
    for pb in arm_obj.pose.bones:
        rx, ry, rz, t = pose.get(pb.name, (0.0, 0.0, 0.0, ZERO))
        R_rb = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ").to_matrix()
        R_b = C_R2B @ R_rb @ C_B2R
        R0 = rest_rot[pb.name]
        rot_local = R0.transposed() @ R_b @ R0
        loc_local = R0.transposed() @ (C_R2B @ Vector(t))
        M = rot_local.to_4x4()
        M.translation = loc_local
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = M


def assign_action(arm_obj, action):
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    arm_obj.animation_data.action = action
    try:
        slots = getattr(action, "slots", None)
        if slots is not None and len(slots) > 0:
            arm_obj.animation_data.action_slot = slots[0]
    except Exception:
        pass


def make_action(arm_obj, name, n_frames, rest_rot, k):
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm_obj.animation_data.action = act
    for f in range(n_frames + 1):
        apply_pose(arm_obj, pose_for(name, f, k), rest_rot)
        for pb in arm_obj.pose.bones:
            pb.keyframe_insert(data_path="location", frame=f, group=pb.name)
            pb.keyframe_insert(data_path="rotation_quaternion", frame=f, group=pb.name)
    try:
        act.frame_range = (0.0, float(n_frames))
    except Exception:
        pass
    return act


def _part_world_rb(arm_obj, rest_rot, name, center, pivot):
    center = Vector(center)
    pivot = Vector(pivot)
    if name == "HumanoidRootPart":
        return center.copy(), Quaternion((1.0, 0.0, 0.0, 0.0))
    pb = arm_obj.pose.bones[name]
    R0 = rest_rot[name]
    local_off = R0.transposed() @ (r2b(center) - r2b(pivot))
    pos_bl = pb.matrix @ local_off
    rot_bl = pb.matrix.to_3x3().normalized() @ R0.transposed()
    pos_rb = C_B2R @ pos_bl
    rot_rb = C_B2R @ rot_bl @ C_R2B
    return pos_rb, rot_rb.to_quaternion()


def export_clips(scene, arm_obj, ctx, unit_id, rest, actions, rest_rot, k):
    """Sample each action from the Blender rig and build the unitpipe clips JSON."""
    clips = []
    stats = {"loop_error": 0.0, "mid_motion": {}}
    rnd = lambda v, n=5: [round(float(x), n) for x in v]
    for name, n_frames, priority in CLIPS:
        assign_action(arm_obj, actions[name])
        frames = []
        prev_q = {}
        for f in range(n_frames + 1):
            scene.frame_set(f)
            bpy.context.view_layer.update()
            row = []
            for part in R15:
                pos, q = _part_world_rb(arm_obj, rest_rot, part, rest[part]["position"], rest[part]["pivot"])
                if part in prev_q and prev_q[part].dot(q) < 0.0:
                    q = -q
                prev_q[part] = q.copy()
                row.append((pos.copy(), q.copy()))
            frames.append(row)
        # seamless loop: frame N must equal frame 0
        loop_err = 0.0
        for i, part in enumerate(R15):
            p0, q0 = frames[0][i]
            pn, qn = frames[n_frames][i]
            loop_err = max(loop_err, (p0 - pn).length, 1.0 - abs(q0.dot(qn)))
            if q0.dot(qn) < 0.0:
                frames[n_frames][i] = (frames[n_frames][i][0], -qn)
        stats["loop_error"] = max(stats["loop_error"], loop_err)
        half = n_frames // 2
        mid_diff = max((frames[0][i][0] - frames[half][i][0]).length for i in range(len(R15)))
        qdiff = max(1.0 - abs(frames[0][i][1].dot(frames[half][i][1])) for i in range(len(R15)))
        stats["mid_motion"][name] = round(mid_diff + qdiff, 5)
        keyframes = []
        for f, row in enumerate(frames):
            t = round(f / FPS, 6)
            for part, (pos, q) in zip(R15, row):
                # clips JSON uses [x, y, z, w]; mathutils stores (w, x, y, z)
                keyframes.append({"bone": part, "time": t, "position": rnd(pos, 5),
                                  "rotation": [round(q.x, 6), round(q.y, 6), round(q.z, 6), round(q.w, 6)]})
        clips.append({"name": name, "loop": True, "priority": priority, "fps": FPS,
                      "duration": round(n_frames / FPS, 4), "keyframes": keyframes})
    scene.frame_set(0)
    return {"unit": unit_id, "fps": FPS, "rest": rest, "clips": clips}, stats
