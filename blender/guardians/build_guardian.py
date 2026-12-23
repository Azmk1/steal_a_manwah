#!/usr/bin/env python3
"""Headless Blender generator for the six Steal a Manhwa Pack guardians (standard R15 rigs, 1.4x).

  blender/blender --background --factory-startup --python-exit-code 1 --python blender/guardians/build_guardian.py -- \
      --spec blender/guardians/specs/g1.json [--out blender/guardians/out] [--no-render] [--samples 16]

Every guardian is the same standard R15 rig as the units, scaled uniformly by 1.4 (7.64 studs tall =
about 1.4x a unit's 5.46 studs): 16 standard body parts with standard R15 joints, feet on y = 0,
plus Acc_* accessory parts for helmets, horns, mantles, pauldrons, weapons and coat tails.

Output: <out>/<id>/<id>.glb         16 body parts + Acc_* accessory nodes, vertex colours
        <out>/<id>/<id>.clips.json  R15 rest rig (standard sizes, centres, C0/C1 joints) + accessories
        <out>/<id>/<id>.blend       Blender source
        <previews>/<id>.png          one 3/4 Cycles CPU render (idle pose)
"""
import argparse
import json
import sys
import time
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
BLENDER_DIR = HERE.parent
for p in (str(HERE), str(BLENDER_DIR)):
    if p not in sys.path:
        sys.path.insert(0, p)

from guardian_anim import (CLIPS, FPS, assign_action, bind_weights, create_armature,  # noqa: E402
                           export_clips, make_action, rest_rotations)
from guardian_common import (GuardianCtx, export_glb_objects, inspect_glb, make_mesh_object,  # noqa: E402
                             rnd, slug)
from guardian_models import build_all  # noqa: E402
from guardian_preview import render_guardian_preview  # noqa: E402
from r15_spec import (GUARDIAN_SCALE, R15_ANIMATIONS, R15_FEET_Y, R15_HEIGHT, R15_JOINTS,  # noqa: E402
                      R15_PARTS, R15_HIP_HEIGHT, R15_ROOT_HEIGHT)
from unit_parts import JOINT, PARENT, R15  # noqa: E402
from unit_geom import set_polycut_lod  # noqa: E402


def build_rest(ctx, scale):
    rest = {}
    for n in R15:
        p = ctx.parts[n]
        rest[n] = {
            "position": rnd(p.center), "rotation": [0.0, 0.0, 0.0, 1.0],
            "pivot": rnd(ctx.scaled_pivots[n]), "size": rnd(p.size),
            "parent": PARENT[n], "joint": JOINT[n],
        }
    joints = []
    for name, part0, part1, c0, c1 in R15_JOINTS:
        joints.append({"name": name, "part0": part0, "part1": part1,
                       "c0": [round(x * scale, 5) for x in c0], "c1": [round(x * scale, 5) for x in c1]})
    accessories = []
    for name in sorted(k for k in ctx.parts if k.startswith("Acc_")):
        p = ctx.parts[name]
        accessories.append({"name": name, "host": name[4:], "size": rnd(p.size), "center": rnd(p.center)})
    return rest, joints, accessories


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Build one standard R15 guardian from a JSON spec")
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", default=str(HERE / "out"))
    ap.add_argument("--previews", default=str(HERE / "previews"))
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--polycut", action="store_true",
                    help="low-triangle pass: source primitive LOD + seam-locked decimation to --budget triangles")
    ap.add_argument("--budget", type=int, default=3000,
                    help="triangle budget per character when --polycut is set (default 3000)")
    ap.add_argument("--preview-only", action="store_true",
                    help="do not rebuild: open <out>/<id>/<id>.blend and render <previews>/<id>.png")
    ap.add_argument("--samples", type=int, default=16)
    ap.add_argument("--res", default="640x640")
    args = ap.parse_args(argv)

    t_start = time.time()
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    guardian_id = spec.get("id") or slug(spec.get("name", "guardian"))
    out_dir = Path(args.out).resolve() / guardian_id
    out_dir.mkdir(parents=True, exist_ok=True)
    preview_dir = Path(args.previews).resolve()
    preview_dir.mkdir(parents=True, exist_ok=True)
    rx, ry = (int(x) for x in args.res.lower().split("x"))
    colors = spec.get("colors") or {}
    scale = GUARDIAN_SCALE

    if args.preview_only:
        bpy.ops.wm.open_mainfile(filepath=str(out_dir / f"{guardian_id}.blend"))
        bpy.context.preferences.filepaths.save_version = 0
        scene = bpy.context.scene
        rig = bpy.data.objects.get("UnitRig")
        if rig is None:
            raise RuntimeError(f"UnitRig not found in {guardian_id}.blend")
        part_objs = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
        secs = render_guardian_preview(scene, rig, part_objs, scale, str(preview_dir / f"{guardian_id}.png"),
                                       samples=args.samples, res=(rx, ry),
                                       floor_hex=colors.get("floor", "#3A4658"),
                                       backdrop_hex=colors.get("backdrop", "#202B40"))
        print("GUARDIAN_PREVIEW_OK " + json.dumps({"guardian": guardian_id, "seconds": round(secs, 2),
                                                    "path": str(preview_dir / f"{guardian_id}.png")}))
        return

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 0
    bpy.context.preferences.filepaths.save_version = 0

    # 1. Geometry: standard R15 body parts + Acc_* accessories, then uniform 1.4x guardian scale.
    t0 = time.time()
    set_polycut_lod(args.polycut)
    ctx = GuardianCtx(spec)
    build_all(ctx)
    fit_stats = ctx.finalize_parts()
    for part in ctx.parts.values():
        part.apply_scale(scale)
    ctx.scale = scale
    ctx.scaled_pivots = {n: Vector(v) * scale for n, v in ctx.pivots.items()}
    rest, joints, accessories = build_rest(ctx, scale)
    all_names = list(R15) + [a["name"] for a in accessories]
    top = max(ctx.parts[n].center.y + ctx.parts[n].size.y / 2.0 for n in R15)
    bottom = min(ctx.parts[n].center.y - ctx.parts[n].size.y / 2.0 for n in R15)
    t_build = time.time() - t0

    # 2. Blender objects + armature + rigid weights
    t0 = time.time()
    coll = bpy.data.collections.new("GuardianRig")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[n], ctx.pal, coll) for n in all_names]
    arm_obj = create_armature(ctx, coll, name="UnitRig")
    weight_stats = bind_weights(arm_obj, part_objs)
    polycut_report = None
    if args.polycut:
        from polycut.seamlock import decimate_character
        polycut_report = decimate_character(part_objs, scale=scale, budget=args.budget)
    rest_rot = rest_rotations(arm_obj)
    t_rig = time.time() - t0

    # 3. Actions in Blender + reference clips for previews
    t0 = time.time()
    actions = {}
    for name, n_frames, _priority in CLIPS:
        actions[name] = make_action(arm_obj, name, n_frames, rest_rot, scale)
    scene.frame_end = max(n for _, n, _ in CLIPS)
    assign_action(arm_obj, actions["idle"])
    scene.frame_set(0)
    bpy.context.view_layer.update()
    arm_obj["unit_scale"] = round(scale, 5)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{guardian_id}.blend"))
    clips_data, clip_stats = export_clips(scene, arm_obj, ctx, guardian_id, rest, actions, rest_rot, scale)
    clips_data["rigType"] = "R15"
    clips_data["scale"] = scale
    clips_data["animations"] = dict(R15_ANIMATIONS)
    clips_data["rest"] = rest
    clips_data["accessories"] = accessories
    clips_data["joints"] = joints
    clips_data["heightStuds"] = round(R15_HEIGHT * scale, 4)
    clips_data["feetY"] = round(R15_FEET_Y * scale, 4)
    (out_dir / f"{guardian_id}.clips.json").write_text(json.dumps(clips_data, separators=(",", ":")), encoding="utf-8")
    t_anim = time.time() - t0

    # 4. GLB export + check
    t0 = time.time()
    glb_path = out_dir / f"{guardian_id}.glb"
    export_glb_objects(glb_path, part_objs, ctx.pal, arm_obj)
    glb_info = inspect_glb(glb_path, all_names)
    t_glb = time.time() - t0

    # 5. 3/4 preview render
    t_render = 0.0
    preview_path = preview_dir / f"{guardian_id}.png"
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
    if polycut_report is not None:
        tris = polycut_report["triangles_after"]
        part_tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in part_objs}
    else:
        tris = sum(p.tris for p in ctx.parts.values())
        part_tris = {n: ctx.parts[n].tris for n in all_names}
    summary = {
        "guardian": guardian_id, "name": spec.get("name", guardian_id), "zone": spec.get("zone"),
        "pack": spec.get("pack"), "manhwa": spec.get("manhwa"), "title": spec.get("title"),
        "kind": spec.get("kind"), "rigType": "R15", "height_studs": round(R15_HEIGHT * scale, 4),
        "feet_y": round(R15_FEET_Y * scale, 4), "height_m_roblox": round(R15_HEIGHT * scale * 0.28, 3),
        "scale": round(scale, 4), "hipHeight": round(R15_HIP_HEIGHT * scale, 4),
        "rootHeight": round(R15_ROOT_HEIGHT * scale, 4), "triangles": tris, "bones": 15, "parts": 16,
        "accessories": len(accessories), "part_tris": part_tris,
        "fit": fit_stats, "weight_stats": weight_stats, "clip_stats": clip_stats, "glb": glb_info,
        "timings_s": {"build": round(t_build, 2), "rig_weights": round(t_rig, 2), "actions_clips": round(t_anim, 2),
                      "glb_export": round(t_glb, 2), "preview_render": round(t_render, 2), "total": round(total, 2)},
        "files": {"glb": str(glb_path), "clips": str(out_dir / f"{guardian_id}.clips.json"),
                  "blend": str(out_dir / f"{guardian_id}.blend"),
                  "preview": None if args.no_render else str(preview_path)},
    }
    if polycut_report is not None:
        summary["polycut"] = polycut_report
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print("GUARDIAN_OK " + json.dumps(summary))


if __name__ == "__main__":
    main()
