#!/usr/bin/env python3
"""Build the 0.40.0 unit silhouette pack with the existing Blender R15 pipeline.

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python units/build_units.py -- [--only p1-09,p6-09] [--out units/models] [--budget 3000]

For every card in units/designs.json it takes blender/specs/<id>.json, adds the silhouette
layer from units/unit_silhouette.py (body mass, head shape, one prop), runs the existing
seam-locked polycut reduction (blender/polycut/seamlock.py) to <= 3000 triangles, and writes:
  <out>/<id>/<id>.glb         16 standard R15 parts + Acc_* accessories, vertex colours
  <out>/<id>/<id>.clips.json  R15 rest rig + Acc_* list + reference clips (for the importer)
  <out>/<id>/<id>.blend       Blender source (armature, weights, actions, materials)
  <out>/<id>/build.json       triangles, accessories, silhouette triple, timings
The 16 R15 body parts keep exact standard R15 sizes, rest centres, 15 canonical Motor6D joints
and the official R15 idle/walk/run clips; silhouette pieces live on Acc_* parts only.
"""
import argparse
import json
import sys
import time
from pathlib import Path

import bpy
from mathutils import Matrix

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
BLENDER = ROOT / "blender"
for p in (str(HERE), str(BLENDER)):
    if p not in sys.path:
        sys.path.insert(0, p)

from r15_spec import (BODY_PARTS, R15_ANIMATIONS, R15_CENTER, R15_FEET_Y, R15_HEIGHT,  # noqa: E402
                      R15_JOINTS, R15_PARTS, R15_PIVOT, R15_SIZES, R15_HIP_HEIGHT, R15_ROOT_HEIGHT)
from unit_anim import (CLIPS, FPS, assign_action, bind_weights, create_armature,  # noqa: E402
                       export_clips, make_action, rest_rotations)
from unit_geom import make_mesh_object, set_polycut_lod  # noqa: E402
from unit_outfit import build_all  # noqa: E402
from unit_parts import JOINT, PARENT, R15, UnitCtx  # noqa: E402
from unit_silhouette import add_body_bulk, add_headgear, add_prop, define_materials  # noqa: E402
from build_unit import build_rest, export_glb, inspect_glb  # noqa: E402


def build_one(card, out_root, budget):
    t_start = time.time()
    des = json.loads((HERE / "designs.json").read_text(encoding="utf-8"))
    design = next(c for c in des["cards"] if c["id"] == card)
    spec = json.loads((BLENDER / "specs" / f"{card}.json").read_text(encoding="utf-8"))
    spec["build"] = design["build"]
    out_dir = Path(out_root).resolve() / card
    out_dir.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 0
    bpy.context.preferences.filepaths.save_version = 0

    t0 = time.time()
    set_polycut_lod(True)
    ctx = UnitCtx(spec)
    define_materials(ctx)
    build_all(ctx)
    add_body_bulk(ctx, design["body"])
    add_headgear(ctx, design["head"])
    add_prop(ctx, design["prop"])
    fit_stats = ctx.finalize_parts()
    scale = 1.0
    ctx.scale = scale
    ctx.scaled_pivots = {n: R15_PIVOT[n].copy() for n in ctx.pivots}
    rest, joints, accessories = build_rest(ctx, scale)
    all_names = list(R15) + [a["name"] for a in accessories]
    t_build = time.time() - t0

    t0 = time.time()
    coll = bpy.data.collections.new("Unit")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[n], ctx.pal, coll) for n in all_names]
    arm_obj = create_armature(ctx, coll, name="UnitRig")
    weight_stats = bind_weights(arm_obj, part_objs)
    from polycut.seamlock import decimate_character, seam_lock_set, _apply_decimate, host_name, mesh_tris, _set_rigid_weights
    polycut_report = decimate_character(part_objs, scale=scale, budget=budget)
    if polycut_report["triangles_after"] > budget:
        # The seam-locked pass keeps every small flat box, so a few cards with many added
        # silhouette boxes land over budget. Shave the unlocked vertices of the Acc_* parts that
        # carry the silhouette (seam vertices stay locked) until the card fits.
        by_name = {o.name: o for o in part_objs}
        for _pass in range(4):
            total = sum(mesh_tris(o.data) for o in part_objs)
            if total <= budget:
                break
            over = total - budget
            cands = sorted((o for o in part_objs if o.name.startswith("Acc_")),
                           key=lambda o: -mesh_tris(o.data))
            for o in cands:
                if over <= 0:
                    break
                t = mesh_tris(o.data)
                if t < 90:
                    continue
                host = by_name.get(host_name(o.name), o)
                locked, _ = seam_lock_set(o, host, scale)
                min_tris = 300 if o.name == "Acc_Head" else 60
                cut = min(t - min_tris, max(12, int(over * 1.8)))
                ratio = max(0.30, (t - cut) / t)
                _apply_decimate(o, ratio, locked)
                _set_rigid_weights(o, host_name(o.name))
                over -= t - mesh_tris(o.data)
        polycut_report["triangles_after"] = sum(mesh_tris(o.data) for o in part_objs)
        polycut_report["within_budget"] = polycut_report["triangles_after"] <= budget
    rest_rot = rest_rotations(arm_obj)
    t_rig = time.time() - t0

    t0 = time.time()
    actions = {}
    for name, n_frames, _priority in CLIPS:
        actions[name] = make_action(arm_obj, name, n_frames, rest_rot, scale)
    scene.frame_end = max(n for _, n, _ in CLIPS)
    assign_action(arm_obj, actions["idle"])
    scene.frame_set(0)
    bpy.context.view_layer.update()
    arm_obj["unit_scale"] = round(scale, 5)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{card}.blend"))
    clips_data, clip_stats = export_clips(scene, arm_obj, ctx, card, rest, actions, rest_rot, scale)
    clips_data["rigType"] = "R15"
    clips_data["scale"] = scale
    clips_data["animations"] = dict(R15_ANIMATIONS)
    clips_data["rest"] = rest
    clips_data["accessories"] = accessories
    clips_data["joints"] = joints
    clips_data["heightStuds"] = round(R15_HEIGHT * scale, 4)
    clips_data["feetY"] = round(R15_FEET_Y * scale, 4)
    (out_dir / f"{card}.clips.json").write_text(json.dumps(clips_data, separators=(",", ":")), encoding="utf-8")
    t_anim = time.time() - t0

    t0 = time.time()
    glb_path = export_glb(out_dir, card, part_objs, ctx, arm_obj)
    glb_info = inspect_glb(glb_path, all_names)
    t_glb = time.time() - t0

    tris = polycut_report["triangles_after"]
    part_tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in part_objs}
    summary = {
        "unit": card, "name": design["name"], "rigType": "R15",
        "tier": design["tier"], "zone": design["zone"],
        "silhouette": {"body": design["body"], "head": design["head"], "prop": design["prop"],
                       "accent": design["accent"], "accent_name": design["accent_name"]},
        "height_studs": round(R15_HEIGHT * scale, 4), "feet_y": round(R15_FEET_Y * scale, 4),
        "scale": round(scale, 4), "hipHeight": round(R15_HIP_HEIGHT * scale, 4),
        "rootHeight": round(R15_ROOT_HEIGHT * scale, 4),
        "triangles": tris, "triangles_before": polycut_report["triangles_before"],
        "within_budget": polycut_report["within_budget"], "seams_preserved": polycut_report["seams_preserved"],
        "bones": 15, "parts": 16, "accessories": [a["name"] for a in accessories],
        "part_tris": part_tris, "fit": fit_stats, "weight_stats": weight_stats,
        "clip_stats": clip_stats, "glb": glb_info,
        "timings_s": {"build": round(t_build, 2), "rig_weights_polycut": round(t_rig, 2),
                      "actions_clips": round(t_anim, 2), "glb_export": round(t_glb, 2),
                      "total": round(time.time() - t_start, 2)},
        "files": {"glb": f"units/models/{card}/{card}.glb",
                  "clips": f"units/models/{card}/{card}.clips.json",
                  "blend": f"units/models/{card}/{card}.blend"},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"UNIT OK {card} tris={tris} body={design['body']} head={design['head']} prop={design['prop']} "
          f"acc={len(accessories)} t={summary['timings_s']['total']}s")
    return summary


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default=str(HERE / "models"))
    ap.add_argument("--budget", type=int, default=3000)
    args = ap.parse_args(argv)
    des = json.loads((HERE / "designs.json").read_text(encoding="utf-8"))
    cards = [c["id"] for c in des["cards"]]
    if args.only:
        want = [x.strip() for x in args.only.split(",") if x.strip()]
        cards = [c for c in cards if c in want]
    for card in cards:
        build_one(card, args.out, args.budget)


if __name__ == "__main__":
    main()
