#!/usr/bin/env python3
"""Render one transparent-background still of a built unit / guardian / pack .blend.

  blender/blender --background --factory-startup --python-exit-code 1 --python promo/trailer/render_still.py -- \
      --blend blender/units/p6-09/p6-09.blend --out promo/trailer/stills/p6-09_run.png \
      --clip run --frame 4 --res 900x900 --samples 24

The .blend files come from `blender/build_unit.py`, `blender/guardians/build_guardian.py`
and `blender/guardians/build_pack.py` (all built with --no-render first).
"""
import argparse
import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
BLENDER_DIR = HERE.parents[1] / "blender"
for p in (str(HERE), str(BLENDER_DIR), str(BLENDER_DIR / "guardians")):
    if p not in sys.path:
        sys.path.insert(0, p)

from unit_anim import apply_pose, pose_for, rest_rotations  # noqa: E402
import guardian_anim  # noqa: E402
import unit_anim  # noqa: E402


def look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def add_area(coll, name, loc, target, energy, size, color=(1.0, 1.0, 1.0)):
    light = bpy.data.lights.new(name, "AREA")
    light.energy = energy
    light.size = size
    light.color = color
    obj = bpy.data.objects.new(name, light)
    coll.objects.link(obj)
    obj.location = loc
    look_at(obj, target)
    return obj


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--blend", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--clip", default="idle")
    ap.add_argument("--frame", type=int, default=8)
    ap.add_argument("--res", default="900x900")
    ap.add_argument("--samples", type=int, default=24)
    ap.add_argument("--yaw", type=float, default=28.0, help="camera angle around the character, degrees")
    ap.add_argument("--lens", type=float, default=60.0)
    ap.add_argument("--fill", type=float, default=1.18, help="bbox fill factor")
    ap.add_argument("--rim", default="cyan", choices=["cyan", "warm"])
    args = ap.parse_args(argv)

    rx, ry = (int(x) for x in args.res.lower().split("x"))
    bpy.ops.wm.open_mainfile(filepath=str(Path(args.blend).resolve()))
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene

    rig = bpy.data.objects.get("UnitRig")
    stage = bpy.data.collections.new("StillStage")
    scene.collection.children.link(stage)
    copies = []
    if rig is None:
        # Static prop (buried card pack): render the mesh objects as they are.
        for o in [m for m in bpy.data.objects if m.type == "MESH"]:
            o.hide_render = False
            copies.append(o)
        if not copies:
            raise RuntimeError("no MESH objects in " + args.blend)
    else:
        part_objs = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
        if not part_objs:
            raise RuntimeError("no MESH children under UnitRig")
        anim = unit_anim if "/units/" in args.blend else guardian_anim
        k = float(rig.get("unit_scale", 1.0))
        rest_rot = anim.rest_rotations(rig)
        for o in [rig] + part_objs:
            o.hide_render = True

        r2 = rig.copy()
        r2.data = rig.data
        r2.name = "still_rig"
        r2.animation_data_clear()
        stage.objects.link(r2)
        for p in part_objs:
            c = p.copy()
            c.data = p.data
            c.name = "still_" + p.name
            c.parent = r2
            c.matrix_parent_inverse = p.matrix_parent_inverse.copy()
            c.hide_render = False
            for m in c.modifiers:
                if m.type == "ARMATURE":
                    m.object = r2
            stage.objects.link(c)
            copies.append(c)
        apply_pose(r2, anim.pose_for(args.clip, args.frame, k), rest_rot)
    bpy.context.view_layer.update()

    # World-space bounding box of the posed meshes.
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    dg = bpy.context.evaluated_depsgraph_get()
    for c in copies:
        ev = c.evaluated_get(dg)
        for corner in ev.bound_box:
            w = ev.matrix_world @ Vector(corner)
            lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
            hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
    center = (lo + hi) / 2.0
    size = hi - lo

    # Character faces Blender +Y, so the camera sits at +Y and yaw degrees to the side.
    import math
    yaw = math.radians(args.yaw)
    horiz = max(size.x, size.y * 0.85)
    vert = size.z * 1.06
    cam_data = bpy.data.cameras.new("still_camera")
    cam_data.lens = args.lens
    cam_data.sensor_width = 36.0
    cam = bpy.data.objects.new("still_camera", cam_data)
    stage.objects.link(cam)
    aspect = rx / ry
    fov_h = 2.0 * math.atan(36.0 / (2.0 * args.lens))
    fov_v = 2.0 * math.atan(36.0 / aspect / (2.0 * args.lens))
    need_h = horiz / 2.0 / math.tan(fov_h / 2.0)
    need_v = vert / 2.0 / math.tan(fov_v / 2.0)
    dist = max(need_h, need_v) * args.fill
    cam.location = (center.x + math.sin(yaw) * dist, center.y + math.cos(yaw) * dist, center.z + dist * 0.10)
    look_at(cam, center)
    cam_data.clip_end = 500.0
    scene.camera = cam

    R = max(size.z, 1.0)
    add_area(stage, "key", (center.x - 1.3 * R, center.y + 2.0 * R, center.z + 1.9 * R), center, 520.0 * R * R, 1.4 * R, (1.0, 0.96, 0.90))
    add_area(stage, "fill", (center.x + 1.8 * R, center.y + 1.8 * R, center.z + 0.7 * R), center, 230.0 * R * R, 1.4 * R, (0.82, 0.92, 1.0))
    rim_col = (0.35, 0.85, 1.0) if args.rim == "cyan" else (1.0, 0.78, 0.45)
    add_area(stage, "rim", (center.x + 0.1 * R, center.y - 1.4 * R, center.z + 1.6 * R), center, 700.0 * R * R, 1.1 * R, rim_col)

    world = bpy.data.worlds.new("still_world")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.32, 0.42, 0.62, 1.0)
    bg.inputs[1].default_value = 0.7
    scene.world = world

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = args.samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x, scene.render.resolution_y = rx, ry
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.film_transparent = True
    for vt, look in (("AgX", "AgX - Medium High Contrast"), ("AgX", "Medium High Contrast"), ("Standard", "None")):
        try:
            scene.view_settings.view_transform = vt
            scene.view_settings.look = look
            break
        except Exception:
            continue
    scene.frame_set(0)
    scene.render.filepath = str(Path(args.out).resolve())
    bpy.ops.render.render(write_still=True)
    print("STILL_OK " + args.out)


if __name__ == "__main__":
    main()
