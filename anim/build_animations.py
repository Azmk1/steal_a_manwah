#!/usr/bin/env python3
"""Headless Blender builder for the nine custom R15 animations.

Run:
  blender/blender --background --factory-startup --python-exit-code 1 \
      --python anim/build_animations.py -- [--no-render] [--only clip1,clip2] [--samples 16]

What it does:
  1. Builds two standard R15 dummy rigs: unit scale 1.0 (16 boxes) and guardian scale 1.4.
  2. Bakes every clip from anim/r15_pose_specs.py into a real Blender Action on the
     15-bone R15 armature (pose-bone location + rotation_quaternion keyed on every frame).
  3. Samples the evaluated rig and writes the unit/guardian clips JSONs into anim/clips/.
  4. Checks the evaluated rig against anim/r15_kin.py (forward-kinematics agreement,
     loop closure, feet on/above ground, stance speed) and prints a summary.
  5. Renders front and side stills at the three preview frames of every clip into
     previews/<clip>/ (front_fNNN.png, side_fNNN.png) plus a 3x2 contact sheet.
  6. Saves anim/out/animations.blend.
"""
import argparse
import json
import math
import sys
import time
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

HERE = Path(__file__).resolve().parent
ANIM_DIR = HERE
REPO = HERE.parent
BLENDER_DIR = REPO / "blender"
for _p in (str(ANIM_DIR), str(BLENDER_DIR)):
    if _p not in sys.path:
        sys.path.insert(0, _p)

from r15_kin import (  # noqa: E402
    BODY_PARTS, FPS, GUARDIAN_SCALE, R15_PARTS, R15Rig, euler_xyz, mat_vec,
)
from r15_pose_specs import CLIP_SPECS  # noqa: E402

# Blender ("B") = (X, -Z, Y) of the Roblox ("R") space used by the pose specs.
C_B2R = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
C_R2B = C_B2R.transposed()


def r2b(p):
    return Vector((p[0], -p[2], p[1]))


def clamp(x, lo, hi):
    return max(lo, min(hi, x))


# ------------------------------------------------------------------ scene helpers
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 0
    scene.frame_end = 90
    bpy.context.preferences.filepaths.save_version = 0
    return scene


def make_material(name, rgb, rough=0.6, metallic=0.0, emit=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    if emit > 0:
        bsdf.inputs["Emission Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit
    mat.diffuse_color = (rgb[0], rgb[1], rgb[2], 1.0)
    return mat


def clay_material(name, rgb, glow=0.55, rough=0.8):
    """Soft self-lit clay: readable form without hard black shadows in blocky joint overlaps."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (rgb[0] * 0.55, rgb[1] * 0.55, rgb[2] * 0.55, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Emission Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    bsdf.inputs["Emission Strength"].default_value = glow
    mat.diffuse_color = (rgb[0], rgb[1], rgb[2], 1.0)
    return mat


def make_box_mesh(name, corners_r, faces=None):
    """Create a mesh object from R-space corner points (8 points, or 16 for two boxes)."""
    verts = [tuple(r2b(c)) for c in corners_r]
    if faces is None:
        # outward-facing winding for the corner order produced by box_corners()
        faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    return mesh


def box_corners(center, size):
    cx, cy, cz = center
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    out = []
    for sz in (-1, 1):
        for sy in (-1, 1):
            for sx in (-1, 1):
                out.append((cx + sx * hx, cy + sy * hy, cz + sz * hz))
    return out


DUMMY_SHRINK = 0.94  # slightly smaller boxes keep bent joints readable in previews


def make_dummy(collection, rig_model, prefix, mats, visor_mat):
    """Grey-toned 16-part R15 dummy skinned rigidly to a 15-bone armature."""
    scale = rig_model.scale
    arm = bpy.data.armatures.new(f"{prefix}Rig")
    rig_obj = bpy.data.objects.new(f"{prefix}Rig", arm)
    collection.objects.link(rig_obj)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = rig_obj
    rig_obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    for bn in R15_PARTS:
        b = eb.new(bn)
        head = r2b(rig_model.pivot[bn])
        b.head = head
        b.tail = head + Vector((0.0, 0.0, max(0.28, 0.8 * rig_model.size[bn][1])))
        b.roll = 0.0
        b.use_deform = True
    from r15_kin import R15_PARENT
    for bn in R15_PARTS:
        par = R15_PARENT[bn]
        if par is not None and par in eb:
            eb[bn].parent = eb[par]
            eb[bn].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    rig_obj.select_set(False)

    part_objs = []

    def bind(obj, bone):
        vg = obj.vertex_groups.new(name=bone)
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = rig_obj
        obj.parent = rig_obj
        obj.matrix_parent_inverse = rig_obj.matrix_world.inverted()

    for part in BODY_PARTS:
        center = rig_model.center[part]
        size = [x * DUMMY_SHRINK for x in rig_model.size[part]]
        mesh = make_box_mesh(f"{prefix}_{part}", box_corners(center, size))
        if part.endswith("UpperArm"):
            mat = mats["arm_up"]
        elif part.endswith("LowerArm"):
            mat = mats["arm_low"]
        elif part.endswith("Hand"):
            mat = mats["hand"]
        elif part.endswith("UpperLeg"):
            mat = mats["leg_up"]
        elif part.endswith("LowerLeg"):
            mat = mats["leg_low"]
        elif part.endswith("Foot"):
            mat = mats["foot"]
        elif part == "Head":
            mat = mats["head"]
        else:
            mat = mats["torso"]
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(f"{prefix}_{part}", mesh)
        collection.objects.link(obj)
        bind(obj, part)
        part_objs.append(obj)

    # Dark visor plate on the front of the head (R-space front is -Z) so front/side read clearly.
    head_c = rig_model.center["Head"]
    head_s = [x * DUMMY_SHRINK for x in rig_model.size["Head"]]
    visor_c = (head_c[0], head_c[1] + 0.06 * scale, head_c[2] - head_s[2] * 0.5 - 0.02 * scale)
    visor_s = (head_s[0] * 0.72, head_s[1] * 0.24, 0.07 * scale)
    vmesh = make_box_mesh(f"{prefix}_HeadVisor", box_corners(visor_c, visor_s))
    vmesh.materials.append(visor_mat)
    vobj = bpy.data.objects.new(f"{prefix}_HeadVisor", vmesh)
    collection.objects.link(vobj)
    bind(vobj, "Head")
    part_objs.append(vobj)

    # HumanoidRootPart mesh: invisible in previews (it sits inside the torso); kept for completeness.
    hrp_mesh = make_box_mesh(f"{prefix}_HumanoidRootPart", box_corners(rig_model.center["HumanoidRootPart"],
                                                                       rig_model.size["HumanoidRootPart"]))
    hrp_mesh.materials.append(mats["torso"])
    hrp = bpy.data.objects.new(f"{prefix}_HumanoidRootPart", hrp_mesh)
    collection.objects.link(hrp)
    bind(hrp, "HumanoidRootPart")
    hrp.hide_render = True
    part_objs.append(hrp)
    return rig_obj, part_objs


# ------------------------------------------------------------------ posing / actions
def rest_rotations(rig_obj):
    return {b.name: b.matrix_local.to_3x3().normalized() for b in rig_obj.data.bones}


def apply_pose(rig_obj, pose, rest_rot):
    """Apply one pose dict (R-space Euler XYZ degrees + R-space translation per bone)."""
    for pb in rig_obj.pose.bones:
        rx, ry, rz, tx, ty, tz = pose.get(pb.name, (0.0, 0.0, 0.0, 0.0, 0.0, 0.0))
        R_rb = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ").to_matrix()
        R_b = C_R2B @ R_rb @ C_B2R
        R0 = rest_rot[pb.name]
        rot_local = R0.transposed() @ R_b @ R0
        loc_local = R0.transposed() @ (C_R2B @ Vector((tx, ty, tz)))
        M = rot_local.to_4x4()
        M.translation = loc_local
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = M


def assign_action(rig_obj, action):
    if rig_obj.animation_data is None:
        rig_obj.animation_data_create()
    rig_obj.animation_data.action = action
    try:
        slots = getattr(action, "slots", None)
        if slots is not None and len(slots) > 0:
            rig_obj.animation_data.action_slot = slots[0]
    except Exception:
        pass


def make_action(rig_obj, spec, rest_rot, rig_model):
    name = spec["name"]
    if rig_obj.animation_data is None:
        rig_obj.animation_data_create()
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig_obj.animation_data.action = act
    for f in range(spec["frames"] + 1):
        pose = spec["fn"](f, rig_model)
        apply_pose(rig_obj, pose, rest_rot)
        for pb in rig_obj.pose.bones:
            pb.keyframe_insert(data_path="location", frame=f, group=pb.name)
            pb.keyframe_insert(data_path="rotation_quaternion", frame=f, group=pb.name)
    try:
        act.frame_range = (0.0, float(spec["frames"]))
    except Exception:
        pass
    return act


def _part_world_rb(rig_obj, rest_rot, name, center, pivot):
    center = Vector(center)
    pivot = Vector(pivot)
    if name == "HumanoidRootPart":
        return center.copy(), Quaternion((1.0, 0.0, 0.0, 0.0))
    pb = rig_obj.pose.bones[name]
    R0 = rest_rot[name]
    local_off = R0.transposed() @ (r2b(center) - r2b(pivot))
    pos_bl = pb.matrix @ local_off
    rot_bl = pb.matrix.to_3x3().normalized() @ R0.transposed()
    pos_rb = C_B2R @ pos_bl
    rot_rb = C_B2R @ rot_bl @ C_R2B
    return pos_rb, rot_rb.to_quaternion()


def sample_clip(scene, rig_obj, spec, rest, rest_rot, rest_table, rig_model):
    """Evaluate the baked action frame by frame and return keyframes + rig statistics."""
    n = spec["frames"]
    name = spec["name"]
    assign_action(rig_obj, bpy.data.actions[name])
    frames = []
    prev_q = {}
    max_pos_dev = 0.0
    max_rot_dev = 0.0
    for f in range(n + 1):
        scene.frame_set(f)
        bpy.context.view_layer.update()
        row = []
        for part in R15_PARTS:
            pos, q = _part_world_rb(rig_obj, rest_rot, part, rest[part]["position"], rest[part]["pivot"])
            if part in prev_q and prev_q[part].dot(q) < 0.0:
                q = -q
            prev_q[part] = q.copy()
            row.append((pos.copy(), q.copy()))
            # cross-check with the pure-Python FK model
            pose = spec["fn"](f, rig_model)
            c_py, R_py = rig_model.part_center(pose, part)
            max_pos_dev = max(max_pos_dev, (pos - Vector(c_py)).length)
            q_py = Matrix(R_py).to_quaternion()
            dot = min(1.0, abs(q.dot(q_py)))
            max_rot_dev = max(max_rot_dev, 2.0 * math.acos(dot))
        frames.append(row)

    # loop closure / endpoint agreement
    max_pos = max((frames[0][i][0] - frames[n][i][0]).length for i in range(len(R15_PARTS)))
    max_ang = max(1.0 - abs(frames[0][i][1].dot(frames[n][i][1])) for i in range(len(R15_PARTS)))
    closure = max(max_pos, max_ang)
    if spec["loop"] and closure < 1e-3:
        # make the authored loop exact: frame N is frame 0
        frames[n] = [(p.copy(), q.copy()) for p, q in frames[0]]

    keyframes = []
    for f, row in enumerate(frames):
        t = round(f / FPS, 6)
        for part, (pos, q) in zip(R15_PARTS, row):
            keyframes.append({
                "bone": part, "time": t,
                "position": [round(float(x), 5) for x in pos],
                "rotation": [round(float(q.x), 6), round(float(q.y), 6),
                             round(float(q.z), 6), round(float(q.w), 6)],
            })

    # evaluated ground contact / stance speed
    scale = rig_model.scale
    foot_parts = {"Left": "LeftFoot", "Right": "RightFoot"}
    foot_idx = {s: R15_PARTS.index(p) for s, p in foot_parts.items()}
    foot_low = {"Left": [], "Right": []}
    foot_c = {"Left": [], "Right": []}
    for row in frames:
        for side, i in foot_idx.items():
            pos, q = row[i]
            foot_c[side].append(pos)
            R = q.to_matrix()
            h = Vector((rig_model.size[foot_parts[side]][0] * 0.5,
                        rig_model.size[foot_parts[side]][1] * 0.5,
                        rig_model.size[foot_parts[side]][2] * 0.5))
            low = min((pos + R @ Vector((sx * h.x, sy * h.y, sz * h.z))).y
                      for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1))
            foot_low[side].append(low)
    stats = {
        "name": name, "frames": n, "loop": spec["loop"],
        "maxPosDev": round(max_pos_dev, 6), "maxRotDevRad": round(max_rot_dev, 7),
        "closure": round(closure, 7),
        "footLowestMin": round(min(min(v) for v in foot_low.values()), 5),
        "maxFootAbove": round(max(max(v) for v in foot_low.values()), 4),
    }
    gait = spec.get("gait")
    if gait:
        duty = gait["duty"]
        speeds = []
        for side, off in (("Left", 0.0), ("Right", 0.5)):
            for f in range(n):
                p = ((f / n) + off) % 1.0
                if p + 1.0 / n < duty:
                    speeds.append((foot_c[side][f + 1].z - foot_c[side][f].z) * FPS)
        stats["stanceSpeed"] = round(sum(speeds) / len(speeds), 4)
        stats["naturalSpeed"] = spec["naturalSpeed"]
    return keyframes, stats


# ------------------------------------------------------------------ preview rendering
class PreviewStage:
    def __init__(self, scene):
        self.scene = scene
        self.col = bpy.data.collections.new("PreviewStage")
        scene.collection.children.link(self.col)
        # Cool grey clay tones: torso/head lightest, arms mid, legs darker, hands/feet darkest.
        self.mats = {
            "torso": clay_material("DummyTorso", (0.70, 0.72, 0.77)),
            "head": clay_material("DummyHead", (0.78, 0.80, 0.85), glow=0.6),
            "arm_up": clay_material("DummyArmUp", (0.58, 0.61, 0.69)),
            "arm_low": clay_material("DummyArmLow", (0.50, 0.53, 0.63)),
            "hand": clay_material("DummyHand", (0.38, 0.42, 0.54)),
            "leg_up": clay_material("DummyLegUp", (0.53, 0.56, 0.66)),
            "leg_low": clay_material("DummyLegLow", (0.44, 0.47, 0.59)),
            "foot": clay_material("DummyFoot", (0.31, 0.34, 0.47)),
        }
        self.visor = make_material("DummyVisor", (0.05, 0.06, 0.11), rough=0.25, emit=0.15)
        self.ground_mat = clay_material("DummyGround", (0.36, 0.40, 0.50), glow=0.45, rough=0.9)
        # big ground plane at Blender z = 0 (R-space y = 0)
        h = 60.0
        gm = bpy.data.meshes.new("pv_ground")
        gm.from_pydata([(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0)], [], [(0, 1, 2, 3)])
        gm.update()
        gm.materials.append(self.ground_mat)
        self.ground = bpy.data.objects.new("pv_ground", gm)
        self.col.objects.link(self.ground)
        self._make_cameras()
        self._make_lights()
        self._setup_render()

    def _look_at(self, obj, target):
        obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()

    def _make_cameras(self):
        self.cams = {}
        for name in ("front", "side"):
            data = bpy.data.cameras.new("pv_cam_" + name)
            data.type = "ORTHO"
            cam = bpy.data.objects.new("pv_cam_" + name, data)
            self.col.objects.link(cam)
            self.cams[name] = cam

    def set_camera(self, view, scale):
        center_z = 3.6 * scale
        cam = self.cams[view]
        if view == "front":
            cam.location = (0.0, 18.0 * scale, center_z + 0.7 * scale)
        else:
            cam.location = (18.0 * scale, 0.0, center_z + 0.7 * scale)
        self._look_at(cam, (0.0, 0.0, center_z))
        cam.data.ortho_scale = 8.4 * scale
        self.scene.camera = cam

    def _add_area(self, name, loc, target, energy, size, color):
        light = bpy.data.lights.new(name, "AREA")
        light.energy = energy
        light.size = size
        light.color = color
        obj = bpy.data.objects.new(name, light)
        self.col.objects.link(obj)
        obj.location = loc
        self._look_at(obj, target)
        return obj

    def _make_lights(self):
        # Energy scales with the rig size squared; guardians are 1.4x units.
        s = 1.4
        self.lights = [
            self._add_area("pv_key", (-6.0 * s, 9.5 * s, 10.0 * s), (0, 0, 2.6 * s), 180.0 * s * s, 7.0 * s, (1.0, 0.97, 0.93)),
            self._add_area("pv_fill", (7.5 * s, 9.0 * s, 5.5 * s), (0, 0, 2.6 * s), 80.0 * s * s, 7.0 * s, (0.86, 0.92, 1.0)),
            self._add_area("pv_rim", (0.5 * s, -5.5 * s, 8.5 * s), (0, 0, 2.8 * s), 90.0 * s * s, 5.0 * s, (0.80, 0.88, 1.0)),
        ]

    def _setup_render(self):
        world = bpy.data.worlds.new("pv_world")
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        bg.inputs[0].default_value = (0.20, 0.24, 0.33, 1.0)
        bg.inputs[1].default_value = 0.9
        self.scene.world = world
        sc = self.scene
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = 16
        sc.cycles.use_adaptive_sampling = True
        sc.cycles.adaptive_threshold = 0.05
        sc.cycles.use_denoising = True
        sc.cycles.max_bounces = 6
        sc.cycles.diffuse_bounces = 4
        sc.render.resolution_x, sc.render.resolution_y = 480, 600
        sc.render.resolution_percentage = 100
        sc.render.image_settings.file_format = "PNG"
        sc.render.image_settings.color_mode = "RGB"
        sc.render.film_transparent = False
        # Flat, bright clay look: keeps blocky joint overlap crevices readable.
        sc.view_settings.view_transform = "Standard"
        sc.view_settings.look = "None"
        sc.view_settings.exposure = 0.0

    def render_clip(self, spec, rig_obj, scale, out_dir, samples=16, res=(480, 600)):
        sc = self.scene
        sc.cycles.samples = samples
        sc.render.resolution_x, sc.render.resolution_y = res
        out_dir.mkdir(parents=True, exist_ok=True)
        assign_action(rig_obj, bpy.data.actions[spec["name"]])
        tiles = []
        for view in ("front", "side"):
            self.set_camera(view, scale)
            for f in spec["preview"]:
                sc.frame_set(f)
                bpy.context.view_layer.update()
                path = out_dir / f"{view}_f{f:03d}.png"
                sc.render.filepath = str(path)
                bpy.ops.render.render(write_still=True)
                tiles.append(path)
        # 3 columns (key frames) x 2 rows (front, side) contact sheet
        sheet_path = out_dir / "contact.png"
        tile_w, tile_h = int(res[0] * 0.75), int(res[1] * 0.75)
        tile(self, tiles, sheet_path, cols=3, tile_size=(tile_w, tile_h))
        return tiles, sheet_path


def tile(stage, paths, out_path, cols, tile_size, pad=8):
    tw, th = tile_size
    rows = (len(paths) + cols - 1) // cols
    W = cols * tw + (cols + 1) * pad
    H = rows * th + (rows + 1) * pad
    sheet = np.zeros((H, W, 3), dtype=np.float32)
    sheet[:, :] = (0.07, 0.07, 0.09)
    for i, path in enumerate(paths):
        img = bpy.data.images.load(str(path))
        w, h = img.size
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        arr = px.reshape(h, w, 4)[::-1]
        ys = (np.arange(th) * (h / th)).astype(np.int32)
        xs = (np.arange(tw) * (w / tw)).astype(np.int32)
        small = arr[ys][:, xs, :3]
        bpy.data.images.remove(img)
        r, c = divmod(i, cols)
        y0 = pad + r * (th + pad)
        x0 = pad + c * (tw + pad)
        sheet[y0:y0 + th, x0:x0 + tw] = small
    H, W = sheet.shape[0], sheet.shape[1]
    rgba = np.ones((H, W, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(sheet[::-1], 0.0, 1.0)
    out = bpy.data.images.new("contact_sheet", width=W, height=H, alpha=False)
    out.pixels.foreach_set(rgba.ravel())
    out.filepath_raw = str(out_path)
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(out)


# ------------------------------------------------------------------ main
def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Bake, export, check and preview the custom R15 clips")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--only", default="", help="comma-separated clip names to render (build/export still covers all)")
    ap.add_argument("--samples", type=int, default=16)
    ap.add_argument("--res", default="480x600")
    args = ap.parse_args(argv)
    rx, ry = (int(x) for x in args.res.lower().split("x"))
    res = (rx, ry)
    only = {s.strip() for s in args.only.split(",") if s.strip()}
    t_start = time.time()

    scene = reset_scene()
    stage = PreviewStage(scene)

    rigs = {}
    for key, scale, prefix in (("unit", 1.0, "Unit"), ("guardian", GUARDIAN_SCALE, "Guardian"), ("player", 1.0, "Player")):
        rig_model = R15Rig(scale)
        col = bpy.data.collections.new("Rig" + prefix)
        scene.collection.children.link(col)
        rig_obj, part_objs = make_dummy(col, rig_model, prefix, stage.mats, stage.visor)
        rest_rot = rest_rotations(rig_obj)
        rigs[key] = {"rig": rig_obj, "parts": part_objs, "model": rig_model, "scale": scale,
                     "rest_rot": rest_rot, "prefix": prefix}

    # Bake every clip as a real Blender Action on its rig.
    for spec in CLIP_SPECS:
        r = rigs[spec["rig"]]
        make_action(r["rig"], spec, r["rest_rot"], r["model"])

    # Sample evaluated rigs, export clips JSONs and collect stats.
    clips_by_rig = {"unit": [], "guardian": [], "player": []}
    all_stats = []
    out_clips = ANIM_DIR / "clips"
    out_clips.mkdir(parents=True, exist_ok=True)
    preview_root = REPO / "previews"
    render_log = []
    for spec in CLIP_SPECS:
        r = rigs[spec["rig"]]
        rest_table = r["model"].rest_table()
        keyframes, stats = sample_clip(scene, r["rig"], spec, rest_table, r["rest_rot"], rest_table, r["model"])
        clip_entry = {
            "name": spec["name"], "loop": bool(spec["loop"]), "priority": spec["priority"],
            "fps": FPS, "duration": round(spec["frames"] / FPS, 6), "frames": spec["frames"],
            "rigType": "R15", "rig": spec["rig"], "rigScale": r["scale"],
            "naturalSpeed": spec["naturalSpeed"], "previewFrames": spec["preview"], "use": spec["use"],
            "keyframes": keyframes,
        }
        clips_by_rig[spec["rig"]].append(clip_entry)
        all_stats.append(stats)
        if not args.no_render and (not only or spec["name"] in only):
            t0 = time.time()
            out_dir = preview_root / spec["name"]
            # show only the rig that owns this clip (the other scale stays hidden)
            for key, other in rigs.items():
                for o in other["parts"]:
                    o.hide_render = (key != spec["rig"]) or o.name.endswith("HumanoidRootPart")
            tiles, sheet = stage.render_clip(spec, r["rig"], r["scale"], out_dir, samples=args.samples, res=res)
            entry = {"clip": spec["name"], "seconds": round(time.time() - t0, 1),
                     "stills": len(tiles), "sheet": str(sheet.relative_to(REPO))}
            if spec["rig"] == "player":
                promo_dir = REPO / "anim" / "promo" / "v48"
                promo_dir.mkdir(parents=True, exist_ok=True)
                promo = promo_dir / f"{spec['name']}.png"
                tile(stage, tiles[3:6], promo, cols=3, tile_size=(240, 300))
                entry["promo"] = str(promo.relative_to(REPO))
            render_log.append(entry)
            print(f"RENDERED {spec['name']}: {len(tiles)} stills in {time.time() - t0:.1f}s", flush=True)

    for key in ("unit", "guardian", "player"):
        r = rigs[key]
        data = {
            "rigType": "R15", "fps": FPS, "scale": r["scale"],
            "source": "anim/r15_pose_specs.py baked by anim/build_animations.py (headless Blender 4.5)",
            "rest": r["model"].rest_table(),
            "joints": r["model"].joints_table(),
            "clips": clips_by_rig[key],
        }
        path = out_clips / f"{key}_animations.clips.json"
        path.write_text(json.dumps(data, separators=(",", ":")) + "\n", encoding="utf-8")
        print(f"WROTE {path.relative_to(REPO)} ({path.stat().st_size} bytes, {len(clips_by_rig[key])} clips)")

    out_dir = ANIM_DIR / "out"
    out_dir.mkdir(parents=True, exist_ok=True)
    blend_path = out_dir / "animations.blend"
    scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    print(f"SAVED {blend_path.relative_to(REPO)}")

    summary = {
        "clips": all_stats,
        "render": render_log,
        "seconds": round(time.time() - t_start, 1),
        "blender": bpy.app.version_string,
    }
    (out_dir / "build_summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print("BUILD_SUMMARY " + json.dumps(summary))
    worst = max(c["maxPosDev"] for c in all_stats)
    worst_rot = max(c["maxRotDevRad"] for c in all_stats)
    bad = [c["name"] for c in all_stats if c["maxPosDev"] > 2e-3 or c["maxRotDevRad"] > 2e-3]
    if bad:
        raise SystemExit(f"evaluated rig deviates from pure-Python FK: {bad}")
    print(f"BUILD_OK clips={len(all_stats)} worstPosDev={worst:.6f} worstRotDev={worst_rot:.7f} seconds={time.time() - t_start:.1f}")


if __name__ == "__main__":
    main()
