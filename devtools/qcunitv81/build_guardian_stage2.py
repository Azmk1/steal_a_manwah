#!/usr/bin/env python3
"""build_guardian_stage2.py - stage 2 new accessory meshes for the 2 weakest guardians (V81).

Runs inside headless Blender and reuses the existing guardian pipeline
(guardians/build_guardian_accessories.py: GuardianAccessoryCtx, guardian_models,
guardian_silhouette, the polycut seam-lock pass and the GLB export). The only addition is one
new accessory geometry step per guardian, added to existing Acc_* extras parts on valid R15
hosts, before the existing polycut pass enforces the 3,000 accessory triangle cap.

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python devtools/qcunitv81/build_guardian_stage2.py -- --out devtools/qcunitv81/models

Specs and designs come from devtools/qcunitv81/guardian_stage2/ so blender/ is never edited.
"""
import argparse
import importlib.util
import json
import sys
import time
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
STAGE = HERE / "guardian_stage2"


def load_builder():
    path = REPO / "guardians" / "build_guardian_accessories.py"
    spec = importlib.util.spec_from_file_location("guardian_builder_v78", path)
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(mod)
    # Point spec/designs lookups at the staged V81 copies; the builder code is unchanged.
    mod.HERE = STAGE
    mod.BLENDER = STAGE
    return mod


def add_extras_g6(ctx):
    """Shadow Gatekeeper: five dark crown fins above the head + red wing-root strips."""
    H = ctx.part("Acc_Head")
    U = ctx.part("Acc_UpperTorso")
    for k in range(5):
        t = (k - 2) / 2.0
        x = t * 0.58
        y = 0.74 + (0.26 if abs(t) < 0.5 else 0.08)
        H.box((x, y, 0.06), (0.22, 0.50 + 0.24 * (1.0 - abs(t)), 0.12), "dark", bevel=0.08, segs=1, rot=(0, 0, -t * 26.0))
        H.box((x, y + 0.08, 0.13), (0.12, 0.28, 0.05), "glow", bevel=0.04, segs=1, rot=(0, 0, -t * 26.0))
    for sx in (-1, 1):
        U.box((sx * 1.34, 0.80, 0.38), (0.30, 1.10, 0.14), "glow", bevel=0.08, segs=1, rot=(0, sx * 0.20, 0))


def add_extras_g4(ctx):
    """Midnight Regent: tall crown ring spikes over the head + violet collar gems."""
    H = ctx.part("Acc_Head")
    U = ctx.part("Acc_UpperTorso")
    for k in range(5):
        t = (k - 2) / 2.0
        x = t * 0.52
        y = 0.80 + (0.30 if abs(t) < 0.5 else 0.10)
        H.box((x, y, 0.04), (0.16, 0.56 + 0.22 * (1.0 - abs(t)), 0.12), "metal", bevel=0.06, segs=1, rot=(0, 0, -t * 20.0))
        H.box((x, y + 0.06, 0.12), (0.10, 0.26, 0.05), "glow", bevel=0.04, segs=1, rot=(0, 0, -t * 20.0))
    for sx in (-1, 1):
        U.box((sx * 0.72, 0.62, -0.54), (0.28, 0.28, 0.10), "glow", bevel=0.12, rot=(0, 0, 45))
        U.box((sx * 0.72, 0.62, -0.50), (0.42, 0.42, 0.08), "dark", bevel=0.12, rot=(0, 0, 45))


def build_one(mod, gid, out_root, budget):
    t_start = time.time()
    des = json.loads((STAGE / "designs.json").read_text(encoding="utf-8"))
    design = next(g for g in des["guardians"] if g["id"] == gid)
    spec = json.loads((STAGE / "guardians" / "specs" / f"{gid}.json").read_text(encoding="utf-8"))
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
    scene.render.fps = mod.FPS
    scene.frame_start = 0
    bpy.context.preferences.filepaths.save_version = 0

    t0 = time.time()
    mod.set_polycut_lod(True)
    ctx = mod.GuardianAccessoryCtx(spec)
    mod.build_guardian_models(ctx)
    mod.add_guardian_silhouette(ctx, design["shape"])
    if gid == "g6":
        add_extras_g6(ctx)
    elif gid == "g4":
        add_extras_g4(ctx)
    fit_stats = ctx.finalize_parts()
    scale = float(design["scale"])
    for part in ctx.parts.values():
        part.apply_scale(scale)
    ctx.scale = scale
    ctx.scaled_pivots = {n: Vector(v) * scale for n, v in ctx.pivots.items()}
    rest, joints, accessories = mod.build_rest(ctx, scale)
    all_names = list(mod.R15) + [a["name"] for a in accessories]
    t_build = time.time() - t0

    t0 = time.time()
    coll = bpy.data.collections.new("GuardianRig")
    scene.collection.children.link(coll)
    part_objs = [mod.make_mesh_object(ctx.parts[n], ctx.pal, coll) for n in all_names]
    arm_obj = mod.create_armature(ctx, coll, name="UnitRig")
    weight_stats = mod.bind_weights(arm_obj, part_objs)

    from polycut.seamlock import decimate_character, mesh_tris
    body_names = set(mod.R15)
    body_tris = sum(mesh_tris(o.data) for o in part_objs if o.name in body_names)
    polycut_report = decimate_character(part_objs, scale=scale, budget=budget + body_tris)
    if sum(mesh_tris(o.data) for o in part_objs) > budget + body_tris:
        from polycut.seamlock import (_apply_decimate, _set_rigid_weights, host_name, seam_lock_set)
        by_name = {o.name: o for o in part_objs}
        limit = budget + body_tris
        for _pass in range(6):
            total = sum(mesh_tris(o.data) for o in part_objs)
            if total <= limit:
                break
            over = total - limit
            cands = sorted((o for o in part_objs if o.name.startswith("Acc_")), key=lambda o: -mesh_tris(o.data))
            for o in cands:
                if over <= 0:
                    break
                t = mesh_tris(o.data)
                if t < 100:
                    continue
                host = by_name.get(host_name(o.name), o)
                locked, _ = seam_lock_set(o, host, scale)
                min_tris = 60
                cut = min(t - min_tris, max(12, int(over * 1.8)))
                ratio = max(0.30, (t - cut) / t)
                _apply_decimate(o, ratio, locked)
                _set_rigid_weights(o, host_name(o.name))
                over -= t - mesh_tris(o.data)
        polycut_report["triangles_after"] = sum(mesh_tris(o.data) for o in part_objs)
    part_tris = {o.name: mesh_tris(o.data) for o in part_objs}
    accessory_tris = sum(v for n, v in part_tris.items() if n not in body_names)
    body_tris_after = sum(v for n, v in part_tris.items() if n in body_names)
    polycut_report["triangles_after"] = accessory_tris + body_tris_after
    polycut_report["within_budget"] = accessory_tris <= budget
    rest_rot = mod.rest_rotations(arm_obj)
    t_rig = time.time() - t0

    t0 = time.time()
    actions = {}
    for name, n_frames, _priority in mod.CLIPS:
        actions[name] = mod.make_action(arm_obj, name, n_frames, rest_rot, scale)
    scene.frame_end = max(n for _, n, _ in mod.CLIPS)
    mod.assign_action(arm_obj, actions["idle"])
    scene.frame_set(0)
    bpy.context.view_layer.update()
    arm_obj["unit_scale"] = round(scale, 5)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{gid}.blend"))
    clips_data, clip_stats = mod.export_clips(scene, arm_obj, ctx, gid, rest, actions, rest_rot, scale)
    clips_data["rigType"] = "R15"
    clips_data["scale"] = scale
    clips_data["animations"] = dict(mod.R15_ANIMATIONS)
    clips_data["rest"] = rest
    clips_data["accessories"] = accessories
    clips_data["joints"] = joints
    clips_data["heightStuds"] = round(mod.R15_HEIGHT * scale, 4)
    clips_data["feetY"] = round(mod.R15_FEET_Y * scale, 4)
    (out_dir / f"{gid}.clips.json").write_text(json.dumps(clips_data, separators=(",", ":")), encoding="utf-8")
    t_anim = time.time() - t0

    t0 = time.time()
    glb_path = mod.export_glb(out_dir, gid, part_objs, ctx, arm_obj)
    glb_info = mod.inspect_glb(glb_path, all_names)
    t_glb = time.time() - t0

    tris = accessory_tris + body_tris_after
    summary = {
        "guardian": gid, "name": design["name"], "pack": design["pack"], "zone": design["zone"],
        "manhwa": design["manhwa"], "kind": design["kind"], "rigType": "R15",
        "pipeline": "r15-base-plus-accessories-v77 + qcunitv81 stage 2 extras",
        "body": "standard Roblox R15 rig (16 plain R15 boxes, canonical sizes/centres/joints, uniform guardian scale)",
        "silhouette": {"shape": design["shape"], "shape_label": design["shapeLabel"],
                       "head": design["head"], "glow": design["glow"], "accent": design["accent"],
                       "accent_name": design["accentName"]},
        "height_studs": round(mod.R15_HEIGHT * scale, 4), "height_ratio": round(scale, 2),
        "feet_y": round(mod.R15_FEET_Y * scale, 4), "scale": round(scale, 5),
        "hipHeight": round(mod.R15_HIP_HEIGHT * scale, 4), "rootHeight": round(mod.R15_ROOT_HEIGHT * scale, 4),
        "body_triangles": body_tris_after, "accessory_triangles": accessory_tris,
        "triangles": tris, "accessory_budget": budget, "within_budget": accessory_tris <= budget,
        "seams_preserved": polycut_report["seams_preserved"],
        "bones": 15, "parts": 16, "accessories": accessories,
        "part_tris": part_tris, "fit": fit_stats, "weight_stats": weight_stats,
        "clip_stats": clip_stats, "glb": glb_info, "polycut": polycut_report,
        "timings_s": {"build": round(t_build, 2), "rig_weights_polycut": round(t_rig, 2),
                      "actions_clips": round(t_anim, 2), "glb_export": round(t_glb, 2),
                      "total": round(time.time() - t_start, 2)},
        "files": {"glb": f"{out_dir.name}/{gid}/{gid}.glb",
                  "clips": f"{out_dir.name}/{gid}/{gid}.clips.json",
                  "blend": f"{out_dir.name}/{gid}/{gid}.blend"},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"GUARDIAN STAGE2 OK {gid} acc_tris={accessory_tris} body_tris={body_tris_after} "
          f"acc={len(accessories)} within_budget={summary['within_budget']} t={summary['timings_s']['total']}s")
    if not summary["within_budget"]:
        raise SystemExit(f"accessory triangle budget exceeded for {gid}: {accessory_tris} > {budget}")
    return summary


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="g6,g4")
    ap.add_argument("--out", default=str(HERE / "models"))
    ap.add_argument("--budget", type=int, default=3000)
    args = ap.parse_args(argv)
    mod = load_builder()
    ids = [x.strip() for x in args.only.split(",") if x.strip()]
    for gid in ids:
        build_one(mod, gid, args.out, args.budget)


if __name__ == "__main__":
    main()
