#!/usr/bin/env python3
"""Build the 0.41.0 guardian silhouette pack with the Blender R15 pipeline + seam-locked polycut.

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python guardians/build_guardians.py -- [--only g1,g6] [--out guardians/models] [--budget 6000]

For every guardian in guardians/designs.json it takes blender/guardians/specs/gN.json, applies
the locked zone accent as the guardian glow colour, adds the silhouette layer from
guardians/guardian_silhouette.py (one huge shape, head treatment, accent glow), scales the
standard R15 rig uniformly to the guardian scale (1.9x .. 2.4x the unit height), runs the
seam-locked polycut reduction (blender/polycut/seamlock.py) to <= 6000 triangles, and writes:
  <out>/<id>/<id>.glb         16 standard R15 parts + Acc_* accessories, vertex colours
  <out>/<id>/<id>.clips.json  R15 rest rig + Acc_* list + reference clips (for the importer)
  <out>/<id>/<id>.blend       Blender source (armature, weights, actions, materials)
  <out>/<id>/build.json       triangles, scale, accessories, shape triple, timings
The 16 R15 body parts keep exact standard R15 sizes and the 15 canonical Motor6D joints;
feet stay at y = 0. All silhouette geometry lives on Acc_* accessory parts.
"""
import argparse
import json
import sys
import time
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
BLENDER = ROOT / "blender"
for p in (str(HERE), str(BLENDER), str(BLENDER / "guardians")):
    if p not in sys.path:
        sys.path.insert(0, p)

from guardian_common import GuardianCtx  # noqa: E402
from guardian_models import build_all as build_guardian_models  # noqa: E402
from guardian_silhouette import add_guardian_silhouette  # noqa: E402
from r15_spec import (R15_ANIMATIONS, R15_FEET_Y, R15_HEIGHT, R15_HIP_HEIGHT, R15_JOINTS,  # noqa: E402
                      R15_PARTS, R15_PIVOT, R15_ROOT_HEIGHT)
from unit_anim import (CLIPS, FPS, assign_action, bind_weights, create_armature,  # noqa: E402
                       export_clips, make_action, rest_rotations)
from unit_geom import make_mesh_object, set_polycut_lod  # noqa: E402
from unit_parts import R15  # noqa: E402
from build_unit import build_rest, export_glb, inspect_glb  # noqa: E402


def build_one(gid, out_root, budget):
    t_start = time.time()
    des = json.loads((HERE / "designs.json").read_text(encoding="utf-8"))
    design = next(g for g in des["guardians"] if g["id"] == gid)
    spec = json.loads((BLENDER / "guardians" / "specs" / f"{gid}.json").read_text(encoding="utf-8"))
    # Locked zone accent = guardian glow colour; the silhouette layer paints with accent/glow.
    colors = dict(spec.get("colors") or {})
    colors["accent"] = design["accent"]
    colors["glow"] = design["accent"]
    spec["colors"] = colors
    spec["silhouette"] = {"shape": design["shape"], "accent": design["accent"]}
    spec["scale"] = design["scale"]
    out_dir = Path(out_root).resolve() / gid
    out_dir.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 0
    bpy.context.preferences.filepaths.save_version = 0

    t0 = time.time()
    set_polycut_lod(True)
    ctx = GuardianCtx(spec)
    build_guardian_models(ctx)
    add_guardian_silhouette(ctx, design["shape"])
    fit_stats = ctx.finalize_parts()
    scale = float(design["scale"])
    for part in ctx.parts.values():
        part.apply_scale(scale)
    ctx.scale = scale
    ctx.scaled_pivots = {n: Vector(v) * scale for n, v in ctx.pivots.items()}
    rest, joints, accessories = build_rest(ctx, scale)
    all_names = list(R15) + [a["name"] for a in accessories]
    t_build = time.time() - t0

    t0 = time.time()
    coll = bpy.data.collections.new("GuardianRig")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[n], ctx.pal, coll) for n in all_names]
    arm_obj = create_armature(ctx, coll, name="UnitRig")
    weight_stats = bind_weights(arm_obj, part_objs)
    from polycut.seamlock import decimate_character, seam_lock_set, _apply_decimate, host_name, mesh_tris, _set_rigid_weights
    polycut_report = decimate_character(part_objs, scale=scale, budget=budget)
    if polycut_report["triangles_after"] > budget:
        # Seam-locked pass keeps every small flat box; shave unlocked vertices on the Acc_* parts
        # that carry the big silhouette until the guardian fits (seam vertices stay locked).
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
                if t < 120:
                    continue
                host = by_name.get(host_name(o.name), o)
                locked, _ = seam_lock_set(o, host, scale)
                min_tris = 400 if o.name == "Acc_Head" else 80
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
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{gid}.blend"))
    clips_data, clip_stats = export_clips(scene, arm_obj, ctx, gid, rest, actions, rest_rot, scale)
    clips_data["rigType"] = "R15"
    clips_data["scale"] = scale
    clips_data["animations"] = dict(R15_ANIMATIONS)
    clips_data["rest"] = rest
    clips_data["accessories"] = accessories
    clips_data["joints"] = joints
    clips_data["heightStuds"] = round(R15_HEIGHT * scale, 4)
    clips_data["feetY"] = round(R15_FEET_Y * scale, 4)
    (out_dir / f"{gid}.clips.json").write_text(json.dumps(clips_data, separators=(",", ":")), encoding="utf-8")
    t_anim = time.time() - t0

    t0 = time.time()
    glb_path = export_glb(out_dir, gid, part_objs, ctx, arm_obj)
    glb_info = inspect_glb(glb_path, all_names)
    t_glb = time.time() - t0

    tris = polycut_report["triangles_after"]
    part_tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in part_objs}
    summary = {
        "guardian": gid, "name": design["name"], "pack": design["pack"], "zone": design["zone"],
        "manhwa": design["manhwa"], "kind": design["kind"], "rigType": "R15",
        "silhouette": {"shape": design["shape"], "shape_label": design["shapeLabel"],
                       "head": design["head"], "glow": design["glow"], "accent": design["accent"],
                       "accent_name": design["accentName"]},
        "height_studs": round(R15_HEIGHT * scale, 4), "height_ratio": round(scale, 2),
        "feet_y": round(R15_FEET_Y * scale, 4), "scale": round(scale, 5),
        "hipHeight": round(R15_HIP_HEIGHT * scale, 4), "rootHeight": round(R15_ROOT_HEIGHT * scale, 4),
        "triangles": tris, "triangles_before": polycut_report["triangles_before"],
        "within_budget": polycut_report["within_budget"], "seams_preserved": polycut_report["seams_preserved"],
        "bones": 15, "parts": 16, "accessories": [a["name"] for a in accessories],
        "part_tris": part_tris, "fit": fit_stats, "weight_stats": weight_stats,
        "clip_stats": clip_stats, "glb": glb_info, "polycut": polycut_report,
        "timings_s": {"build": round(t_build, 2), "rig_weights_polycut": round(t_rig, 2),
                      "actions_clips": round(t_anim, 2), "glb_export": round(t_glb, 2),
                      "total": round(time.time() - t_start, 2)},
        "files": {"glb": f"guardians/models/{gid}/{gid}.glb",
                  "clips": f"guardians/models/{gid}/{gid}.clips.json",
                  "blend": f"guardians/models/{gid}/{gid}.blend"},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"GUARDIAN OK {gid} tris={tris} scale={scale} height={summary['height_studs']} "
          f"shape={design['shape']} acc={len(accessories)} t={summary['timings_s']['total']}s")
    return summary


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default=str(HERE / "models"))
    ap.add_argument("--budget", type=int, default=6000)
    args = ap.parse_args(argv)
    des = json.loads((HERE / "designs.json").read_text(encoding="utf-8"))
    ids = [g["id"] for g in des["guardians"]]
    if args.only:
        want = [x.strip() for x in args.only.split(",") if x.strip()]
        ids = [i for i in ids if i in want]
    for gid in ids:
        build_one(gid, args.out, args.budget)


if __name__ == "__main__":
    main()
