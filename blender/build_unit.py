#!/usr/bin/env python3
"""Headless Blender generator for Roblox R15-named hatching NPC units.

  blender/blender --background --factory-startup --python blender/build_unit.py -- \
      --spec blender/specs/p1-09.json [--out blender/units] [--no-render] [--samples 40]

Input : one JSON unit spec (see blender/README.md).
Output: <out>/<id>/<id>.glb         16 named R15 part meshes, vertex colours (unitpipe format)
        <out>/<id>/<id>.clips.json  rest rig + idle / walk / run clips for tools/unitpipe/import_unit.mjs
        <out>/<id>/<id>.blend       Blender source: 15-bone R15 armature, weights, 3 actions, materials
        <out>/<id>/preview.png      one Cycles CPU render: idle / walk / run poses side by side
"""
import argparse
import json
import re
import struct
import sys
import time
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from unit_anim import (CLIPS, FPS, assign_action, bind_weights, create_armature,  # noqa: E402
                       export_clips, make_action, rest_rotations)
from unit_geom import make_mesh_object  # noqa: E402
from unit_outfit import build_all  # noqa: E402
from unit_parts import JOINT, PARENT, R15, UnitCtx  # noqa: E402
from unit_preview import render_preview  # noqa: E402


def rnd(v, n=5):
    return [round(float(x), n) for x in v]


def slug(text):
    return re.sub(r"[^a-z0-9]+", "-", str(text).lower()).strip("-") or "unit"


def inspect_glb(path):
    data = Path(path).read_bytes()
    magic, version, _length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2:
        raise RuntimeError("not a glTF 2.0 binary")
    clen, ctype = struct.unpack_from("<I4s", data, 12)
    if ctype != b"JSON":
        raise RuntimeError("GLB has no JSON chunk")
    gltf = json.loads(data[20:20 + clen].decode("utf-8"))
    nodes = gltf.get("nodes", [])
    names = [n.get("name") for n in nodes]
    prims = [p for m in gltf.get("meshes", []) for p in m.get("primitives", [])]
    info = {
        "bytes": len(data),
        "nodes": len(nodes),
        "node_names_ok": sorted(names) == sorted(R15) and len(names) == len(R15),
        "meshes": len(gltf.get("meshes", [])),
        "primitives": len(prims),
        "materials": len(gltf.get("materials", [])),
        "all_have_color0": bool(prims) and all("COLOR_0" in p.get("attributes", {}) for p in prims),
        "skins": len(gltf.get("skins", [])),
        "animations": len(gltf.get("animations", [])),
        "node_translations": {n.get("name"): n.get("translation") for n in nodes if "translation" in n},
    }
    if not info["node_names_ok"]:
        raise RuntimeError(f"GLB node names mismatch: {names}")
    if not info["all_have_color0"]:
        raise RuntimeError("GLB is missing COLOR_0 on some primitives")
    return info


def export_glb(unit_dir, unit_id, part_objs, ctx, arm_obj):
    """Swap to one white material (vertex colours carry the colours) and export 16 named nodes."""
    scene = bpy.context.scene
    assign_action(arm_obj, None)
    for pb in arm_obj.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    scene.frame_set(0)
    export_mat = ctx.pal.get_export_material()
    saved = {}
    for o in part_objs:
        me = o.data
        saved[o.name] = ([m for m in me.materials], [p.material_index for p in me.polygons])
        me.materials.clear()
        me.materials.append(export_mat)
        for p in me.polygons:
            p.material_index = 0
    bpy.ops.object.select_all(action="DESELECT")
    for o in part_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = part_objs[0]
    glb_path = str(unit_dir / f"{unit_id}.glb")
    bpy.ops.export_scene.gltf(
        filepath=glb_path, export_format="GLB", use_selection=True, export_yup=True,
        export_apply=False, export_animations=False, export_skins=False, export_materials="EXPORT",
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_cameras=False,
        export_lights=False, export_extras=False, export_texcoords=False, export_normals=True,
    )
    for o in part_objs:
        me = o.data
        mats, idx = saved[o.name]
        me.materials.clear()
        for m in mats:
            me.materials.append(m)
        for p, i in zip(me.polygons, idx):
            p.material_index = i
    bpy.ops.object.select_all(action="DESELECT")
    return glb_path


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Build one Roblox R15 unit from a JSON spec")
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", default=str(HERE / "units"))
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--preview-only", action="store_true",
                    help="do not rebuild: open <out>/<id>/<id>.blend and render preview.png with --samples/--res")
    ap.add_argument("--samples", type=int, default=32)
    ap.add_argument("--res", default="960x640")
    args = ap.parse_args(argv)

    t_start = time.time()
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    unit_id = spec.get("id") or slug(spec.get("name", "unit"))
    target_height = float(spec.get("height", 5.0))
    out_dir = Path(args.out).resolve() / unit_id
    out_dir.mkdir(parents=True, exist_ok=True)
    rx, ry = (int(x) for x in args.res.lower().split("x"))

    if args.preview_only:
        # Render preview.png from the already-built .blend (GLB and clips stay untouched).
        bpy.ops.wm.open_mainfile(filepath=str(out_dir / f"{unit_id}.blend"))
        bpy.context.preferences.filepaths.save_version = 0
        scene = bpy.context.scene
        rig = bpy.data.objects.get("UnitRig")
        if rig is None:
            raise RuntimeError(f"UnitRig not found in {unit_id}.blend")
        part_objs = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
        k = float(rig.get("unit_scale", 1.0))
        secs = render_preview(scene, rig, part_objs, k, str(out_dir / "preview.png"), samples=args.samples, res=(rx, ry))
        bj_path = out_dir / "build.json"
        if bj_path.exists():
            bj = json.loads(bj_path.read_text(encoding="utf-8"))
            bj.setdefault("timings_s", {})["preview_render"] = round(secs, 2)
            bj.setdefault("files", {})["preview"] = str(out_dir / "preview.png")
            bj["preview"] = {"res": [rx, ry], "samples": args.samples, "seconds": round(secs, 2)}
            bj_path.write_text(json.dumps(bj, indent=2), encoding="utf-8")
        print("PREVIEW_OK " + json.dumps({"unit": unit_id, "seconds": round(secs, 2), "path": str(out_dir / "preview.png")}))
        return

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 0
    bpy.context.preferences.filepaths.save_version = 0

    # 1. Build geometry
    t0 = time.time()
    ctx = UnitCtx(spec)
    build_all(ctx)
    for name, part in ctx.parts.items():
        part.recenter()
    top = max(p.center.y + p.size.y / 2.0 for p in ctx.parts.values())
    bottom = min(p.center.y - p.size.y / 2.0 for p in ctx.parts.values())
    measured = top - bottom
    scale = target_height / measured
    for part in ctx.parts.values():
        part.apply_scale(scale)
    ctx.scale = scale
    ctx.scaled_pivots = {n: Vector(v) * scale for n, v in ctx.pivots.items()}
    t_build = time.time() - t0

    rest = {}
    for n in R15:
        p = ctx.parts[n]
        rest[n] = {
            "position": rnd(p.center), "rotation": [0.0, 0.0, 0.0, 1.0],
            "pivot": rnd(ctx.scaled_pivots[n]), "size": rnd(p.size),
            "parent": PARENT[n], "joint": JOINT[n],
        }

    # 2. Blender objects + armature + weights
    t0 = time.time()
    coll = bpy.data.collections.new("Unit")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[n], ctx.pal, coll) for n in R15]
    arm_obj = create_armature(ctx, coll, name="UnitRig")
    weight_stats = bind_weights(arm_obj, part_objs)
    rest_rot = rest_rotations(arm_obj)
    t_rig = time.time() - t0

    # 3. Actions in Blender + clip sampling from the rig
    t0 = time.time()
    actions = {}
    for name, n_frames, _priority in CLIPS:
        actions[name] = make_action(arm_obj, name, n_frames, rest_rot, scale)
    scene.frame_end = max(n for _, n, _ in CLIPS)
    assign_action(arm_obj, actions["idle"])
    scene.frame_set(0)
    bpy.context.view_layer.update()
    arm_obj["unit_scale"] = round(scale, 5)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{unit_id}.blend"))
    clips_data, clip_stats = export_clips(scene, arm_obj, ctx, unit_id, rest, actions, rest_rot, scale)
    (out_dir / f"{unit_id}.clips.json").write_text(json.dumps(clips_data, separators=(",", ":")), encoding="utf-8")
    t_anim = time.time() - t0

    # 4. GLB export + check
    t0 = time.time()
    glb_path = export_glb(out_dir, unit_id, part_objs, ctx, arm_obj)
    glb_info = inspect_glb(glb_path)
    t_glb = time.time() - t0

    # 5. Preview render
    t_render = 0.0
    if not args.no_render:
        assign_action(arm_obj, None)
        scene.frame_set(0)
        for pb in arm_obj.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
        t_render = render_preview(scene, arm_obj, part_objs, scale, str(out_dir / "preview.png"),
                                  samples=args.samples, res=(rx, ry))

    total = time.time() - t_start
    tris = sum(p.tris for p in ctx.parts.values())
    summary = {
        "unit": unit_id, "name": spec.get("name", unit_id), "height_studs": round(target_height, 3),
        "height_m_roblox": round(target_height * 0.28, 3), "scale": round(scale, 4),
        "measured_height_base": round(measured, 4), "triangles": tris,
        "parts": {n: {"size": rnd(ctx.parts[n].size, 3), "tris": ctx.parts[n].tris} for n in R15},
        "weight_stats": weight_stats, "clip_stats": clip_stats, "glb": glb_info,
        "timings_s": {"build": round(t_build, 2), "rig_weights": round(t_rig, 2), "actions_clips": round(t_anim, 2),
                      "glb_export": round(t_glb, 2), "preview_render": round(t_render, 2), "total": round(total, 2)},
        "files": {"glb": str(out_dir / f"{unit_id}.glb"), "clips": str(out_dir / f"{unit_id}.clips.json"),
                  "blend": str(out_dir / f"{unit_id}.blend"),
                  "preview": None if args.no_render else str(out_dir / "preview.png")},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print("UNIT_OK " + json.dumps(summary))


if __name__ == "__main__":
    main()
