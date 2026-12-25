#!/usr/bin/env python3
"""render_qcunitv81.py - software renders (Blender Cycles CPU) for the Unit Look QC pass V81.

SOFTWARE RENDER ONLY - not Roblox Studio screenshots. Each frame is 390x844 (phone shape),
shows the character next to a standard R15 dummy and is rendered headless with the same
camera, lights and ground for the before and after pair.

Before : the current live GLB (blender/units_v76, blender/units_v77, guardians/out_v78).
After  : stage 1 units -> same GLB with the V81 MeshPart.Color tint multiplied into the
                        accessory vertex colours and the V81 material set (SmoothPlastic / Neon);
         stage 2 units / guardians -> the new model built under devtools/qcunitv81/models/.

Run inside Blender from the repo root:
  blender/blender --background --factory-startup --python-exit-code 1 \
      --python devtools/qcunitv81/render_qcunitv81.py -- --only p5-02,p2-02 --raw /tmp/qcunitv81_raw
Writes raw frames <raw>/<id>_<before|after>.png. compose_qcunitv81.py adds the labels and
contact sheets and copies the final PNGs into promo/qcunitv81/.
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
W, H = 390, 844
ASPECT = W / H

R15_RIG = [
    ("LowerTorso", (1.9914, 0.4007, 1.004), (0.0, 2.392, 0.0)),
    ("UpperTorso", (1.9432, 1.698, 1.004), (0.0, 3.441, 0.0)),
    ("Head", (1.159, 1.182, 1.1606), (0.0, 4.866, 0.0)),
    ("LeftUpperArm", (1.0011, 1.2416, 1.0019), (-1.472, 3.62, 0.0)),
    ("LeftLowerArm", (1.0011, 1.1175, 1.0019), (-1.472, 2.99, 0.0)),
    ("LeftHand", (0.9843, 0.3158, 1.0283), (-1.472, 2.327, 0.0)),
    ("RightUpperArm", (1.0011, 1.2416, 1.0019), (1.472, 3.62, 0.0)),
    ("RightLowerArm", (1.0011, 1.1175, 1.0019), (1.472, 2.99, 0.0)),
    ("RightHand", (0.9843, 0.3158, 1.0283), (1.472, 2.327, 0.0)),
    ("LeftUpperLeg", (0.9928, 1.3629, 0.9727), (-0.5, 1.721, 0.0)),
    ("LeftLowerLeg", (0.9928, 1.3007, 0.9728), (-0.5, 0.859, 0.0)),
    ("LeftFoot", (1.0089, 0.312, 1.0011), (-0.5, 0.156, 0.0)),
    ("RightUpperLeg", (0.9928, 1.3629, 0.9727), (0.5, 1.721, 0.0)),
    ("RightLowerLeg", (0.9928, 1.3007, 0.9728), (0.5, 0.859, 0.0)),
    ("RightFoot", (1.0089, 0.312, 1.0011), (0.5, 0.156, 0.0)),
]


def hex_to_rgb(h):
    h = h.lstrip("#")
    return int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def before_glb(cid):
    if cid.startswith("g"):
        return REPO / "guardians" / "out_v78" / cid / f"{cid}.glb"
    if cid.startswith("p1"):
        return REPO / "blender" / "units_v76" / cid / f"{cid}.glb"
    return REPO / "blender" / "units_v77" / cid / f"{cid}.glb"


def base_name(name):
    # imported mesh objects can carry .001 style suffixes
    i = name.find(".")
    return name[:i] if i > 0 else name


def apply_paint(obj, paint):
    """Multiply the V81 tint into the vertex colours (what MeshPart.Color does in Roblox)."""
    tint = paint["tint"]
    tr, tg, tb = hex_to_rgb(tint)
    ca = obj.data.color_attributes.active_color
    if ca is None:
        return
    for item in ca.data:
        c = item.color
        item.color = (c[0] * tr, c[1] * tg, c[2] * tb, c[3])
    mat = paint.get("material", "SmoothPlastic")
    for slot in obj.material_slots:
        m = slot.material
        if m is None or not m.use_nodes:
            continue
        # the GLB shares one material across all parts: copy it so the V81 material only
        # changes this accessory part, not the whole character.
        m = m.copy()
        slot.material = m
        bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is not None:
            bsdf.inputs["Roughness"].default_value = 0.35 if mat == "Neon" else 0.66
            if mat == "Neon":
                bsdf.inputs["Emission Strength"].default_value = 0.35
                bsdf.inputs["Emission Color"].default_value = (tr * 0.6, tg * 0.6, tb * 0.6, 1.0)


def import_character(glb, paint=None):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    if paint:
        for o in meshes:
            p = paint.get(base_name(o.name))
            if p is not None:
                apply_paint(o, p)
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            for i in range(3):
                mn[i] = min(mn[i], w[i])
                mx[i] = max(mx[i], w[i])
    return meshes, mn, mx


def add_dummy(x_offset):
    mat = bpy.data.materials.new("R15Dummy")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.62, 0.66, 0.72, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.7
    for _name, size, center in R15_RIG:
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        obj = bpy.context.active_object
        # roblox (x, y up, z front) -> blender (x, z up-ish? importer maps y_up -> z, z_front -> -y)
        obj.scale = (size[0], size[2], size[1])
        obj.location = (center[0] + x_offset, -center[2], center[1])
        obj.data.materials.append(mat)


def add_ground(z0, xmin, xmax, ymin, ymax):
    bpy.ops.mesh.primitive_plane_add(size=1.0)
    obj = bpy.context.active_object
    obj.scale = ((xmax - xmin) * 1.6, (ymax - ymin) * 1.6, 1.0)
    obj.location = ((xmin + xmax) / 2, (ymin + ymax) / 2, z0)
    mat = bpy.data.materials.new("Ground")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.055, 0.085, 0.14, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.9
    obj.data.materials.append(mat)


def add_lights(target):
    bpy.ops.object.light_add(type="SUN")
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(52), 0.0, math.radians(-32))
    bpy.ops.object.light_add(type="AREA")
    fill = bpy.context.active_object
    fill.data.energy = 260
    fill.data.size = 8
    fill.location = (target[0] - 6, target[1] - 8, target[2] + 5)
    fill.rotation_euler = (math.radians(55), 0, math.radians(-35))
    bpy.ops.object.light_add(type="AREA")
    rim = bpy.context.active_object
    rim.data.energy = 180
    rim.data.size = 6
    rim.location = (target[0] + 6, target[1] + 6, target[2] + 4)
    rim.rotation_euler = (math.radians(60), 0, math.radians(140))


def setup_world():
    world = bpy.data.worlds.new("QcWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.012, 0.035, 0.075, 1.0)
    bg.inputs["Strength"].default_value = 1.0


def render_frame(glb, paint, raw_path, is_guardian, samples):
    clear_scene()
    setup_world()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.render.resolution_x = W
    scene.render.resolution_y = H
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"

    meshes, mn, mx = import_character(glb, paint)
    height = mx.z - mn.z
    width = mx.x - mn.x
    depth = mx.y - mn.y
    offset = max(2.15, mx.x + 2.15)
    add_dummy(offset)
    x0 = mn.x - 0.35
    x1 = offset + 2.15
    span_x = (x1 - x0) * 1.10
    span_z = max((height + 0.8) * 1.10, span_x / ASPECT)
    cx = (x0 + x1) / 2.0
    cz = (mn.z + mx.z) / 2.0
    cy = (mn.y + mx.y) / 2.0

    add_ground(0.0, mn.x - 4, offset + 4, mn.y - 4, mx.y + 4)
    add_lights((cx, cy, cz))

    cam_data = bpy.data.cameras.new("QcCam")
    cam_data.type = "ORTHO"
    cam_data.sensor_fit = "VERTICAL"
    cam_data.ortho_scale = span_z
    cam = bpy.data.objects.new("QcCam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (cx + 1.2, cy - 16.0, cz + 0.5)
    look = Vector((cx, cy, cz)) - cam.location
    cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    scene.render.filepath = str(raw_path)
    bpy.ops.render.render(write_still=True)
    return {
        "width": W,
        "height": H,
        "characterHeightStuds": round(height, 3),
        "characterWidthStuds": round(width, 3),
        "orthoHeightStuds": round(span_z, 3),
        "orthoWidthStuds": round(span_z * ASPECT, 3),
        "dummyOffsetX": round(offset, 3),
    }


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--raw", default="/tmp/qcunitv81_raw")
    ap.add_argument("--samples", type=int, default=10)
    args = ap.parse_args(argv)
    raw = Path(args.raw)
    raw.mkdir(parents=True, exist_ok=True)
    data = json.loads((HERE / "qcunit_v81.json").read_text(encoding="utf-8"))
    audit = json.loads((HERE / "audit_v81.json").read_text(encoding="utf-8"))
    rows = {r["id"]: r for r in audit["rows"]}
    only = {x.strip() for x in args.only.split(",") if x.strip()}

    metrics = {}
    mpath = HERE / "render_metrics.json"
    if mpath.exists():
        metrics = json.loads(mpath.read_text(encoding="utf-8"))

    # stage 1 units: before and after are the same GLB, after uses the V81 paint table
    for s in data["stage1Units"]:
        cid = s["unit"]
        if only and cid not in only:
            continue
        glb = before_glb(cid)
        m = render_frame(glb, None, raw / f"{cid}_before.png", False, args.samples)
        metrics[cid] = {"before": m, "name": s["manhwa"], "stage": "stage1", "afterSource": "same GLB + V81 V81-QC paint"}
        m = render_frame(glb, s["paint"], raw / f"{cid}_after.png", False, args.samples)
        metrics[cid]["after"] = m
        print(f"RENDER {cid} before+after (stage 1)")

    # stage 2 units: before = live GLB, after = new model GLB
    for s in data["stage2Units"]:
        cid = s["unit"]
        if only and cid not in only:
            continue
        glb_before = before_glb(cid)
        glb_after = REPO / s["build"]["model"]
        m = render_frame(glb_before, None, raw / f"{cid}_before.png", False, args.samples)
        metrics[cid] = {"before": m, "name": s["manhwa"], "stage": "stage2", "afterSource": s["build"]["model"]}
        m = render_frame(glb_after, None, raw / f"{cid}_after.png", False, args.samples)
        metrics[cid]["after"] = m
        print(f"RENDER {cid} before+after (stage 2)")

    # stage 2 guardians: before = live GLB, after = new model GLB
    for s in data["stage2Guardians"]:
        cid = s["guardian"]
        if only and cid not in only:
            continue
        glb_before = before_glb(cid)
        glb_after = REPO / s["build"]["model"]
        m = render_frame(glb_before, None, raw / f"{cid}_before.png", True, args.samples)
        metrics[cid] = {"before": m, "name": s["name"], "stage": "stage2-guardian", "afterSource": s["build"]["model"]}
        m = render_frame(glb_after, None, raw / f"{cid}_after.png", True, args.samples)
        metrics[cid]["after"] = m
        print(f"RENDER {cid} before+after (stage 2 guardian)")

    mpath.write_text(json.dumps(metrics, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
