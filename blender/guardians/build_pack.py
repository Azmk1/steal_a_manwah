#!/usr/bin/env python3
"""Headless Blender generator for the six buried card pack models (static props).

  blender/blender --background --factory-startup --python-exit-code 1 --python blender/guardians/build_pack.py -- \
      --spec blender/guardians/pack_specs/p1.json [--out blender/guardians/out/packs] [--no-render]

Output: <out>/<id>/<id>.glb          static Model GLB (named MeshParts, vertex colours, no Humanoid)
        <out>/<id>/<id>.clips.json   static rest table (parts, sizes, glow flags); clips = []
        <out>/<id>/<id>.blend        Blender source
        <out>/<id>/preview.png       3/4 Cycles CPU preview (for review, not committed)
"""
import argparse
import json
import math
import sys
import time
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
BLENDER_DIR = HERE.parent
for p in (str(HERE), str(BLENDER_DIR)):
    if p not in sys.path:
        sys.path.insert(0, p)

from guardian_common import (GuardianCtx, export_glb_objects, inspect_glb, make_mesh_object,  # noqa: E402
                             rnd, write_static_rest)
from pack_models import build_pack, is_glow_part  # noqa: E402


def _look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def _hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def render_pack_preview(scene, out_path, k, floor_hex, backdrop_hex, samples=8, res=(512, 512)):
    stage = bpy.data.collections.new("PackPreviewStage")
    scene.collection.children.link(stage)
    # Floor at the buried ground line: local y = -0.7 in R-space -> Blender z = -0.7 (times scale).
    mesh = bpy.data.meshes.new("pv_floor")
    h = 30.0 * k
    mesh.from_pydata([(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0)], [], [(0, 1, 2, 3)])
    mesh.update()
    mat = bpy.data.materials.new("pv_floor")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    r, g, b = _hex_rgb(floor_hex)
    bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.92
    mesh.materials.append(mat)
    floor = bpy.data.objects.new("pv_floor", mesh)
    stage.objects.link(floor)
    floor.location = (0.0, 0.0, -0.70 * k)

    wall_mesh = bpy.data.meshes.new("pv_wall")
    wall_mesh.from_pydata([(-h, 0, 0), (h, 0, 0), (h, 0, 2 * h), (-h, 0, 2 * h)], [], [(0, 1, 2, 3)])
    wall_mesh.update()
    wmat = bpy.data.materials.new("pv_wall")
    wmat.use_nodes = True
    wb = wmat.node_tree.nodes.get("Principled BSDF")
    wr, wg, wbch = _hex_rgb(backdrop_hex)
    wb.inputs["Base Color"].default_value = (wr, wg, wbch, 1.0)
    wall_mesh.materials.append(wmat)
    wall = bpy.data.objects.new("pv_wall", wall_mesh)
    stage.objects.link(wall)
    wall.location = (0.0, -7.5 * k, 0.0)

    for name, loc, target, energy, size, col in (
        ("key", (-5.0 * k, 7.5 * k, 8.0 * k), (0.0, 0.0, 0.0), 900.0 * k * k, 5.0 * k, (1.0, 0.96, 0.9)),
        ("fill", (6.0 * k, 7.0 * k, 4.0 * k), (0.0, 0.0, 0.0), 320.0 * k * k, 5.0 * k, (0.82, 0.9, 1.0)),
        ("rim", (0.0, -5.0 * k, 7.0 * k), (0.0, 0.0, 0.0), 520.0 * k * k, 4.0 * k, (0.72, 0.84, 1.0)),
    ):
        light = bpy.data.lights.new("pv_" + name, "AREA")
        light.energy = energy
        light.size = size
        light.color = col
        obj = bpy.data.objects.new("pv_" + name, light)
        stage.objects.link(obj)
        obj.location = loc
        _look_at(obj, target)

    cam_data = bpy.data.cameras.new("pv_camera")
    cam_data.lens = 50.0
    cam = bpy.data.objects.new("pv_camera", cam_data)
    stage.objects.link(cam)
    cam.location = (4.2 * k, 8.6 * k, 4.6 * k)
    _look_at(cam, (0.0, 0.0, -0.15 * k))
    scene.camera = cam

    world = bpy.data.worlds.new("pv_world")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.16, 0.22, 0.36, 1.0)
    bg.inputs[1].default_value = 0.55
    scene.world = world
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    for vt, look in (("AgX", "AgX - Medium High Contrast"), ("AgX", "Medium High Contrast"), ("Standard", "None")):
        try:
            scene.view_settings.view_transform = vt
            scene.view_settings.look = look
            break
        except Exception:
            continue
    scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Build one buried card pack prop from a JSON spec")
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", default=str(HERE / "out" / "packs"))
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--samples", type=int, default=10)
    ap.add_argument("--res", default="512x512")
    args = ap.parse_args(argv)

    t_start = time.time()
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    pack_id = spec.get("id") or ("p" + str(spec.get("zone", 1)))
    out_dir = Path(args.out).resolve() / pack_id
    out_dir.mkdir(parents=True, exist_ok=True)
    rx, ry = (int(x) for x in args.res.lower().split("x"))
    colors = spec.get("colors") or {}

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    bpy.context.preferences.filepaths.save_version = 0

    t0 = time.time()
    ctx = GuardianCtx(spec)
    order = build_pack(ctx)
    for name in order:
        ctx.parts[name].recenter()
    t_build = time.time() - t0

    # The pack model is already in studs (no height normalisation; card slab is exactly 2.0 x 2.8 x 0.22).
    coll = bpy.data.collections.new("Pack")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[n], ctx.pal, coll) for n in order]
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{pack_id}.blend"))

    glb_path = out_dir / f"{pack_id}.glb"
    export_glb_objects(glb_path, part_objs, ctx.pal, None)
    glb_info = inspect_glb(glb_path, order)

    rest = write_static_rest(ctx.parts, order)
    for name in order:
        if is_glow_part(name):
            rest[name]["material"] = "Neon"
            rest[name]["transparency"] = 0.10
    payload = {
        "static": True, "pack": pack_id, "zone": spec.get("zone"), "name": spec.get("name", pack_id),
        "emblem": spec.get("emblem"), "rank": spec.get("zone"), "fps": 30, "rest": rest, "clips": [],
        "files": {"glb": str(glb_path), "blend": str(out_dir / f"{pack_id}.blend")},
    }
    (out_dir / f"{pack_id}.clips.json").write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")

    preview_seconds = 0.0
    preview_path = out_dir / "preview.png"
    if not args.no_render:
        t0 = time.time()
        render_pack_preview(scene, preview_path, 1.0, colors.get("floor", "#3A4658"),
                            colors.get("backdrop", "#202B40"), samples=args.samples, res=(rx, ry))
        preview_seconds = time.time() - t0

    tris = sum(ctx.parts[n].tris for n in order)
    summary = {
        "pack": pack_id, "zone": spec.get("zone"), "name": spec.get("name", pack_id),
        "emblem": spec.get("emblem"), "parts": len(order), "part_names": order, "triangles": tris,
        "glb": glb_info, "preview_seconds": round(preview_seconds, 2),
        "timings_s": {"build": round(t_build, 2), "total": round(time.time() - t_start, 2)},
        "files": {"glb": str(glb_path), "clips": str(out_dir / f"{pack_id}.clips.json"),
                  "blend": str(out_dir / f"{pack_id}.blend"),
                  "preview": None if args.no_render else str(preview_path)},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print("PACK_OK " + json.dumps(summary))


if __name__ == "__main__":
    main()
