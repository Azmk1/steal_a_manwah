#!/usr/bin/env python3
"""Headless Blender generator for the three plot helper NPCs (R15 rig, idle + walk clips).

  blender/blender --background --factory-startup --python-exit-code 1 --python propkit/build_helper.py -- \
      --spec propkit/specs/helper_intern.json [--out propkit/out/helpers] [--previews previews] [--no-render]

Output: <out>/<id>/<id>.glb          16 named R15 part meshes, vertex colours (unitpipe format)
        <out>/<id>/<id>.clips.json   rest rig + idle / walk clips for tools/unitpipe/import_unit.mjs
        <out>/<id>/<id>.blend        Blender source: 15-bone R15 armature, weights, 2 actions
        <previews>/<id>.png          3/4 Cycles CPU preview (idle pose)
"""
import argparse
import json
import sys
import time
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import prop_common  # noqa: E402,F401  (adds blender/ and blender/guardians/ to sys.path)
from prop_common import (PropCtx, export_glb_objects, inspect_glb, make_mesh_object, rnd,  # noqa: E402
                         slug)
from helper_anim import (CLIPS, FPS, assign_action, bind_weights, create_armature,  # noqa: E402
                         export_clips, make_action, rest_rotations)
from helper_models import build_helper  # noqa: E402
from unit_parts import JOINT, PARENT, R15  # noqa: E402
from guardian_preview import render_guardian_preview  # noqa: E402


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Build one helper NPC from a JSON spec")
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", default=str(HERE / "out" / "helpers"))
    ap.add_argument("--previews", default=str(HERE.parent / "previews"))
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--preview-only", action="store_true",
                    help="do not rebuild: open <out>/<id>/<id>.blend and render <previews>/<id>.png")
    ap.add_argument("--samples", type=int, default=10)
    ap.add_argument("--res", default="640x640")
    args = ap.parse_args(argv)

    t_start = time.time()
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    helper_id = spec.get("id") or ("helper_" + slug(spec.get("name", "helper")))
    target_height = float(spec.get("height", 5.0))
    out_dir = Path(args.out).resolve() / helper_id
    out_dir.mkdir(parents=True, exist_ok=True)
    preview_dir = Path(args.previews).resolve()
    preview_dir.mkdir(parents=True, exist_ok=True)
    rx, ry = (int(x) for x in args.res.lower().split("x"))
    colors = spec.get("colors") or {}

    if args.preview_only:
        bpy.ops.wm.open_mainfile(filepath=str(out_dir / f"{helper_id}.blend"))
        bpy.context.preferences.filepaths.save_version = 0
        scene = bpy.context.scene
        rig = bpy.data.objects.get("UnitRig")
        if rig is None:
            raise RuntimeError(f"UnitRig not found in {helper_id}.blend")
        part_objs = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
        k = float(rig.get("unit_scale", 1.0))
        secs = render_guardian_preview(scene, rig, part_objs, k, str(preview_dir / f"{helper_id}.png"),
                                       samples=args.samples, res=(rx, ry),
                                       floor_hex=colors.get("floor", "#3A4658"),
                                       backdrop_hex=colors.get("backdrop", "#202B40"))
        print("HELPER_PREVIEW_OK " + json.dumps({"helper": helper_id, "seconds": round(secs, 2),
                                                 "path": str(preview_dir / f"{helper_id}.png")}))
        return

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 0
    bpy.context.preferences.filepaths.save_version = 0

    # 1. Geometry in nominal kit proportions, then scale to the target height.
    t0 = time.time()
    ctx = PropCtx(spec, rig=True)
    build_helper(ctx)
    for name in R15:
        ctx.parts[name].recenter()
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

    # 2. Blender objects + armature + rigid weights
    t0 = time.time()
    coll = bpy.data.collections.new("HelperRig")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[n], ctx.pal, coll) for n in R15]
    arm_obj = create_armature(ctx, coll, name="UnitRig")
    weight_stats = bind_weights(arm_obj, part_objs)
    rest_rot = rest_rotations(arm_obj)
    t_rig = time.time() - t0

    # 3. Actions in Blender + clip sampling from the rig (idle, walk)
    t0 = time.time()
    actions = {}
    for name, n_frames, _priority in CLIPS:
        actions[name] = make_action(arm_obj, name, n_frames, rest_rot, scale)
    scene.frame_end = max(n for _, n, _ in CLIPS)
    assign_action(arm_obj, actions["idle"])
    scene.frame_set(0)
    bpy.context.view_layer.update()
    arm_obj["unit_scale"] = round(scale, 5)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{helper_id}.blend"))
    clips_data, clip_stats = export_clips(scene, arm_obj, ctx, helper_id, rest, actions, rest_rot, scale)
    clips_data["helper"] = helper_id
    clips_data["name"] = spec.get("name", helper_id)
    (out_dir / f"{helper_id}.clips.json").write_text(json.dumps(clips_data, separators=(",", ":")), encoding="utf-8")
    t_anim = time.time() - t0

    # 4. GLB export + check
    t0 = time.time()
    glb_path = out_dir / f"{helper_id}.glb"
    export_glb_objects(glb_path, part_objs, ctx.pal, arm_obj)
    glb_info = inspect_glb(glb_path, R15)
    t_glb = time.time() - t0

    # 5. 3/4 preview render (idle pose)
    t_render = 0.0
    preview_path = preview_dir / f"{helper_id}.png"
    if not args.no_render:
        assign_action(arm_obj, None)
        scene.frame_set(0)
        for pb in arm_obj.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
        t_render = render_guardian_preview(scene, arm_obj, part_objs, scale, str(preview_path),
                                           samples=args.samples, res=(rx, ry),
                                           floor_hex=colors.get("floor", "#3A4658"),
                                           backdrop_hex=colors.get("backdrop", "#202B40"))

    total = time.time() - t_start
    tris = sum(p.tris for p in ctx.parts.values())
    summary = {
        "helper": helper_id, "kind": spec.get("kind"), "name": spec.get("name", helper_id),
        "tier": spec.get("tier"), "price": spec.get("price"), "income": spec.get("income"),
        "title": spec.get("title"), "height_studs": round(target_height, 3),
        "height_m_roblox": round(target_height * 0.28, 3), "scale": round(scale, 4),
        "measured_height_base": round(measured, 4), "triangles": tris, "bones": 15, "parts": 16,
        "part_tris": {n: ctx.parts[n].tris for n in R15},
        "clip_names": [c[0] for c in CLIPS], "clip_stats": clip_stats, "weight_stats": weight_stats,
        "glb": glb_info,
        "timings_s": {"build": round(t_build, 2), "rig_weights": round(t_rig, 2), "actions_clips": round(t_anim, 2),
                      "glb_export": round(t_glb, 2), "preview_render": round(t_render, 2), "total": round(total, 2)},
        "files": {"glb": str(glb_path), "clips": str(out_dir / f"{helper_id}.clips.json"),
                  "blend": str(out_dir / f"{helper_id}.blend"),
                  "preview": None if args.no_render else str(preview_path)},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print("HELPER_OK " + json.dumps({k: summary[k] for k in ("helper", "name", "height_studs", "triangles", "clip_names")}
                                    | {"seconds": summary["timings_s"]["total"]}))


if __name__ == "__main__":
    main()
