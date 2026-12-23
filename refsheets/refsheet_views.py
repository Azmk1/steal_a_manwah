"""Blender-side view renderer for the character reference sheets.

Runs inside headless Blender (4.5 LTS). It opens the built .blend of one character,
puts the rig in its rest pose, renders four orthographic views (front, 3/4, side,
back) at one fixed scale on a transparent background, and writes metrics.json
with the measured bounding box, part/bone counts and the material keys that the
mesh actually uses.

  blender --background --factory-startup --python-exit-code 1 \
      --python refsheets/refsheet_views.py -- \
      --blend <cache>/units/p1-01/p1-01.blend --out <cache>/views/p1-01 \
      --kind unit --height 5.0 [--samples 12] [--size 384x480]

The character faces Blender +Y, so the front camera sits on +Y. The 3/4 and side
cameras sit on +X: both show the character's right side, and the character turns
to face the right edge of the tile in those two views. Lights orbit with the
camera, so every view gets the same key/fill/rim lighting.
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

# (name, camera azimuth in degrees; 0 = front on +Y, 90 = right side on +X)
VIEWS = [("front", 0.0), ("three_quarter", 35.0), ("side", 90.0), ("back", 180.0)]
# Vertical orthographic span in studs. Fixed per kind so every sheet has one scale
# and the characters can be compared across sheets.
ORTHO_SPAN = {"unit": 5.8, "guardian": 8.1}
R15 = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
]


def rnd(value, digits=3):
    return round(float(value), digits)


def look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def payload_dir(azimuth_deg, distance, height, target_z):
    a = math.radians(azimuth_deg)
    return Vector((distance * math.sin(a), distance * math.cos(a), target_z + height))


def make_light(stage, name, loc, target, energy, size, color):
    light = bpy.data.lights.new(name, "AREA")
    light.energy = energy
    light.size = size
    light.color = color
    obj = bpy.data.objects.new(name, light)
    stage.objects.link(obj)
    obj.location = loc
    look_at(obj, target)
    return obj


def bbox_world(obj):
    pts = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


def collect_metrics(rig, body_objs, acc_objs, kind, height_spec):
    bpy.context.view_layer.update()
    part_objs = body_objs + acc_objs
    boxes = {o.name: bbox_world(o) for o in part_objs}
    gmin = Vector((min(b[0].x for b in boxes.values()), min(b[0].y for b in boxes.values()),
                   min(b[0].z for b in boxes.values())))
    gmax = Vector((max(b[1].x for b in boxes.values()), max(b[1].y for b in boxes.values()),
                   max(b[1].z for b in boxes.values())))
    body_min = Vector((min(boxes[n][0].x for n in boxes if n in R15),
                       min(boxes[n][0].y for n in boxes if n in R15),
                       min(boxes[n][0].z for n in boxes if n in R15)))
    body_max = Vector((max(boxes[n][1].x for n in boxes if n in R15),
                       max(boxes[n][1].y for n in boxes if n in R15),
                       max(boxes[n][1].z for n in boxes if n in R15)))

    def union(names):
        names = [n for n in names if n in boxes]
        mn = Vector((min(boxes[n][0].x for n in names), min(boxes[n][0].y for n in names),
                     min(boxes[n][0].z for n in names)))
        mx = Vector((max(boxes[n][1].x for n in names), max(boxes[n][1].y for n in names),
                     max(boxes[n][1].z for n in names)))
        return mn, mx

    shoulder_mn, shoulder_mx = union(["LeftUpperArm", "RightUpperArm"])
    arm_mn, arm_mx = union(["LeftUpperArm", "LeftLowerArm", "LeftHand",
                            "RightUpperArm", "RightLowerArm", "RightHand"])
    head_mn, head_mx = union(["Head", "Acc_Head"])

    used_faces = {}
    per_part_tris = {}
    tris = 0
    for o in part_objs:
        mesh = o.data
        mats = [m.name[3:] if m.name.startswith("pv_") else m.name for m in mesh.materials]
        part_tris = 0
        for poly in mesh.polygons:
            key = mats[poly.material_index] if poly.material_index < len(mats) else "none"
            used_faces[key] = used_faces.get(key, 0) + 1
            part_tris += len(poly.vertices) - 2
        per_part_tris[o.name] = part_tris
        tris += part_tris

    return {
        "kind": kind,
        "height_spec_studs": rnd(height_spec),
        "height_studs": rnd(gmax.z - gmin.z),
        "body_height_studs": rnd(body_max.z - body_min.z),
        "body_feet_y": rnd(body_min.z),
        "arm_span_studs": rnd(arm_mx.x - arm_mn.x),
        "bbox_min": [rnd(v) for v in gmin],
        "bbox_max": [rnd(v) for v in gmax],
        "width_studs": rnd(gmax.x - gmin.x),
        "depth_studs": rnd(gmax.y - gmin.y),
        # Roblox axes: width = X, height = Y (Blender Z), depth = Z (Blender Y)
        "head_size_studs": [rnd(head_mx.x - head_mn.x), rnd(head_mx.z - head_mn.z), rnd(head_mx.y - head_mn.y)],
        "shoulder_width_studs": rnd(shoulder_mx.x - shoulder_mn.x),
        "parts": len(body_objs),
        "part_names": sorted(o.name for o in body_objs),
        "accessory_parts": sorted(o.name for o in acc_objs),
        "accessory_count": len(acc_objs),
        "all_r15_named": sorted(o.name for o in body_objs) == sorted(R15),
        "joints": len(rig.data.bones),
        "bone_names": sorted(b.name for b in rig.data.bones),
        "triangles": tris,
        "part_triangles": per_part_tris,
        "used_materials": sorted(used_faces),
        "used_faces": {k: used_faces[k] for k in sorted(used_faces)},
    }


def setup_scene(scene, args, k, zmin, zmax):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = args.samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x, scene.render.resolution_y = args.size[0], args.size[1]
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    for view_transform, look in (("AgX", "AgX - Medium High Contrast"), ("AgX", "Medium High Contrast"),
                                 ("Standard", "None")):
        try:
            scene.view_settings.view_transform = view_transform
            scene.view_settings.look = look
            break
        except Exception:
            continue

    world = bpy.data.worlds.new("refsheet_world")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.50, 0.57, 0.68, 1.0)
    bg.inputs[1].default_value = 0.75
    scene.world = world

    stage = bpy.data.collections.new("RefsheetStage")
    scene.collection.children.link(stage)

    cam_data = bpy.data.cameras.new("refsheet_camera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = args.ortho_span
    cam = bpy.data.objects.new("refsheet_camera", cam_data)
    stage.objects.link(cam)
    scene.camera = cam

    target_z = (zmin + zmax) / 2.0
    distance = 30.0 * k
    lights = {}
    specs = [
        ("key", -35.0, 35.0, 11.0, 950.0, 5.5, (1.0, 0.96, 0.90)),
        ("fill", 42.0, 12.0, 11.0, 340.0, 5.5, (0.82, 0.90, 1.0)),
        ("rim", 155.0, 40.0, 10.0, 700.0, 4.0, (0.72, 0.84, 1.0)),
    ]
    for name, az, elev, dist, energy, size, color in specs:
        e = math.radians(elev)
        radius = dist * k * math.cos(e)
        up = dist * k * math.sin(e)
        lights[name] = make_light(stage, "refsheet_" + name, payload_dir(az, radius, up, target_z),
                                  (0.0, 0.0, target_z), energy * k * k, size * k, color)
    return cam, lights, target_z, distance


def aim_lights(lights, azimuth, k, target_z):
    rel = {"key": (-35.0, 35.0, 11.0), "fill": (42.0, 12.0, 11.0), "rim": (155.0, 40.0, 10.0)}
    for name, (daz, elev, dist) in rel.items():
        e = math.radians(elev)
        radius = dist * k * math.cos(e)
        up = dist * k * math.sin(e)
        lights[name].location = payload_dir(azimuth + daz, radius, up, target_z)
        look_at(lights[name], (0.0, 0.0, target_z))


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Render reference-sheet views from a built character .blend")
    ap.add_argument("--blend", required=True)
    ap.add_argument("--out", required=True, help="directory for <id>_<view>.png and metrics.json")
    ap.add_argument("--kind", choices=["unit", "guardian"], required=True)
    ap.add_argument("--height", type=float, default=5.0, help="spec height in studs (sets the light scale k)")
    ap.add_argument("--samples", type=int, default=12)
    ap.add_argument("--size", default="384x480", help="tile size WxH; portrait keeps a fixed vertical scale")
    ap.add_argument("--no-render", action="store_true", help="only write metrics.json")
    args = ap.parse_args(argv)
    args.size = tuple(int(x) for x in args.size.lower().split("x"))
    args.ortho_span = ORTHO_SPAN[args.kind]

    blend_path = Path(args.blend).resolve()
    char_id = blend_path.stem
    out_dir = Path(args.out).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.open_mainfile(filepath=str(blend_path))
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    rig = bpy.data.objects.get("UnitRig")
    if rig is None:
        raise RuntimeError(f"UnitRig not found in {blend_path}")
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
    body_objs = [o for o in meshes if o.name in R15]
    acc_objs = [o for o in meshes if o.name.startswith("Acc_")]
    other = sorted(o.name for o in meshes if o not in body_objs and o not in acc_objs)
    if len(body_objs) != 16 or sorted(o.name for o in body_objs) != sorted(R15) or other:
        raise RuntimeError(f"{char_id}: expected the 16 R15 body parts + Acc_* accessories, found "
                           f"{len(body_objs)} body parts, {len(acc_objs)} accessories, unexpected {other}")

    # Rest pose: no action, identity pose bones, frame 0.
    rig.animation_data_clear()
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    scene.frame_set(0)
    bpy.context.view_layer.update()

    metrics = collect_metrics(rig, body_objs, acc_objs, args.kind, args.height)
    k = float(args.height) / 5.0
    cam, lights, target_z, distance = setup_scene(scene, args, k, metrics["bbox_min"][2], metrics["bbox_max"][2])

    width_px, height_px = args.size
    metrics["views"] = {}
    metrics["tile"] = {"width": width_px, "height": height_px}
    metrics["ortho_span_studs"] = args.ortho_span
    metrics["pixels_per_stud"] = rnd(height_px / args.ortho_span, 4)
    metrics["ground_y_px"] = rnd(height_px / 2.0 + (target_z - metrics["bbox_min"][2]) / args.ortho_span * height_px, 2)
    metrics["top_y_px"] = rnd(height_px / 2.0 - (metrics["bbox_max"][2] - target_z) / args.ortho_span * height_px, 2)

    for view_name, azimuth in VIEWS:
        cam.location = payload_dir(azimuth, distance, 0.0, target_z)
        look_at(cam, (0.0, 0.0, target_z))
        aim_lights(lights, azimuth, k, target_z)
        rel_path = f"{char_id}_{view_name}.png"
        metrics["views"][view_name] = rel_path
        if args.no_render:
            continue
        scene.render.filepath = str(out_dir / rel_path)
        bpy.ops.render.render(write_still=True)

    (out_dir / "metrics.json").write_text(json.dumps(metrics, indent=2) + "\n", encoding="utf-8")
    print("REFSHEET_VIEWS_OK " + json.dumps({"id": char_id, "height": metrics["height_studs"],
                                             "body_height": metrics["body_height_studs"],
                                             "parts": metrics["parts"], "accessories": metrics["accessory_count"],
                                             "joints": metrics["joints"],
                                             "triangles": metrics["triangles"], "out": str(out_dir)}))


if __name__ == "__main__":
    main()
