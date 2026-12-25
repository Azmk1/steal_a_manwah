#!/usr/bin/env python3
"""build_helper_stage2.py - stage 2 rebuild of the 3 Studio Assistant helpers (V81).

Runs inside headless Blender and reuses the existing R15 Base Plus Accessories pipeline
(blender/build_unit_accessories.py: AccessoryCtx, build_face, build_hair, build_head_extras,
build_torso, build_lower, build_arm, build_leg and the seam-lock polycut pass). The only
addition is one helper extras step per helper (lanyard/badge, notepad, pencil, glasses, watch,
pen, fedora, cane) added to existing Acc_* extras parts on valid R15 hosts, before the existing
polycut pass enforces the per-helper accessory triangle cap.

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python devtools/qchelpersv81/s2/build_helper_stage2.py -- \
      --spec devtools/qchelpersv81/s2/specs/helper_intern.json \
      --out devtools/qchelpersv81/s2/models --budget 2400 --no-render

Specs come from devtools/qchelpersv81/s2/specs/ so blender/ is never edited.
Body: standard Roblox R15 rig (16 plain R15 boxes, canonical sizes/centres/joints, 192 tris).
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
REPO = HERE.parent.parent.parent

# Per-helper accessory triangle caps from docs/QC_HELPERS_V81.md (section 4.1).
CAPS = {"helper_intern": 2400, "helper_editor": 2600, "helper_producer": 2800}


def load_builder():
    path = REPO / "blender" / "build_unit_accessories.py"
    spec = importlib.util.spec_from_file_location("unit_accessories_v76", path)
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(mod)
    return mod


def define_helper_materials(ctx, hid):
    """Extra palette entries used by the helper extras (clothes, props)."""
    p = ctx.pal
    if hid == "helper_intern":
        p.define("lanyard", "#12897E", 0.60)
        p.define("badge", "#F7FAFF", 0.45)
        p.define("gold", "#FFD24A", 0.35, 0.55)
        p.define("paper", "#FFFDF5", 0.70)
        p.define("paper_dark", "#C9BCA0", 0.70)
        p.define("wood_light", "#E0B07A", 0.60)
        p.define("fabric_red", "#E84A5F", 0.60)
        p.define("watch", "#FFD24A", 0.35, 0.55)
        p.define("watch_face", "#22304A", 0.30)
        p.define("glow2", "#00D4FF", 0.30, 0.0, 2.0)
    elif hid == "helper_editor":
        p.define("pen", "#E5394B", 0.40)
        p.define("pen_gold", "#FFC83C", 0.35, 0.55)
    elif hid == "helper_producer":
        p.define("watch", "#FFC83C", 0.35, 0.55)
        p.define("watch_face", "#120C22", 0.30)
        p.define("glow2", "#00D4FF", 0.30, 0.0, 2.0)
        p.define("cane", "#1A1026", 0.35, 0.20)
        p.define("hat", "#2E1E62", 0.62)


def add_watch(ctx, side, gold):
    """Metal wristwatch riding the R15 lower-arm box (host: <Side>LowerArm)."""
    A = ctx.part(f"Acc_{side}LowerArm_Extras")
    A.box((0.0, -0.40, 0.0), (1.06, 0.13, 1.06), gold, bevel=0.34, segs=2)
    A.box((0.0, -0.40, -0.55), (0.30, 0.26, 0.07), gold, bevel=0.35, segs=2)
    A.box((0.0, -0.40, -0.58), (0.20, 0.17, 0.05), "watch_face", bevel=0.30, segs=2)
    A.box((0.0, -0.37, -0.61), (0.06, 0.05, 0.025), "glow2", bevel=0.40, segs=2)


def add_intern_extras(ctx):
    """Teal hoodie details, lanyard + ID badge, glasses (spec), watch, notepad and pencil."""
    T = ctx.part("UpperTorso")
    cw, cd = ctx.chest_w, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    # hoodie: hood collar, drawstrings, kangaroo pocket
    T.box((0, 0.46, cd * 0.27), (cw * 0.76, 0.30, 0.40), "top", bevel=0.42, segs=3)
    T.box((0, 0.50, cd * 0.25), (cw * 0.50, 0.17, 0.26), "trim", bevel=0.40, segs=2)
    for sx in (-1, 1):
        T.box((sx * 0.23, 0.44, fz + 0.02), (0.28, 0.20, 0.16), "top", bevel=0.42, segs=2, rot=(0, 0, -sx * 18))
        T.box((sx * 0.10, 0.17, fz - 0.035), (0.05, 0.30, 0.05), "trim", bevel=0.42, segs=2)
        T.box((sx * 0.10, 0.015, fz - 0.035), (0.075, 0.075, 0.06), "trim", bevel=0.4, segs=2)
    T.box((0, -0.17, fz + 0.01), (cw * 0.58, 0.26, 0.085), "buttons", bevel=0.25, segs=2)
    # lanyard: teal V strap and a white ID badge with a gold clip
    for sx in (-1, 1):
        T.box((sx * 0.125, 0.295, fz - 0.038), (0.075, 0.44, 0.055), "lanyard", bevel=0.42, segs=2, rot=(0, 0, sx * 24))
    T.box((0, 0.085, fz - 0.062), (0.14, 0.09, 0.065), "gold", bevel=0.4, segs=2)
    T.box((0, -0.085, fz - 0.066), (0.32, 0.36, 0.06), "badge", bevel=0.25, segs=2)
    T.box((0, 0.05, fz - 0.072), (0.32, 0.09, 0.062), "lanyard", bevel=0.3, segs=2)
    # left hand: spiral notepad (teal back board, cream pages, gold spiral, ruled lines)
    L = ctx.part("Acc_LeftHand_Extras")
    L.box((0.03, 0.02, -0.62), (0.62, 0.78, 0.06), "lanyard", bevel=0.22, segs=2)
    L.box((0.03, 0.02, -0.665), (0.56, 0.72, 0.10), "paper", bevel=0.22, segs=2)
    L.box((0.03, 0.385, -0.675), (0.52, 0.07, 0.08), "gold", bevel=0.4, segs=2)
    for ly, lw in ((0.20, 0.34), (0.05, 0.34), (-0.10, 0.34), (-0.25, 0.22)):
        L.box((0.03, ly, -0.72), (lw, 0.05, 0.03), "paper_dark", bevel=0.4, segs=2)
    # right hand: yellow pencil with eraser, gold ferrule and graphite tip
    R = ctx.part("Acc_RightHand_Extras")
    R.box((0.05, 0.18, -0.60), (0.09, 0.62, 0.09), "wood_light", bevel=0.42, segs=2, rot=(0, 0, -8))
    R.box((0.09, -0.16, -0.60), (0.098, 0.12, 0.098), "fabric_red", bevel=0.30, segs=2, rot=(0, 0, -8))
    R.box((0.075, -0.07, -0.60), (0.10, 0.06, 0.10), "gold", bevel=0.30, segs=2, rot=(0, 0, -8))
    R.box((0.018, 0.515, -0.60), (0.06, 0.10, 0.06), "brow", bevel=0.20, segs=1, rot=(0, 0, -8))
    add_watch(ctx, "Left", "watch")


def add_editor_extras(ctx):
    """Gold pocket square, lapel pin, gold buttons, red pen behind the right ear and in the right hand."""
    H = ctx.part("Head")
    hw = ctx.head_w / 2
    # red pen tucked behind the right ear (design-space head extras, remapped to the R15 head)
    H.box((hw + 0.03, 0.22, 0.10), (0.07, 0.42, 0.07), "pen", bevel=0.42, segs=2, rot=(0, 0, -12))
    H.box((hw + 0.074, 0.425, 0.10), (0.05, 0.08, 0.05), "pen_gold", bevel=0.3, segs=2)
    H.box((hw + 0.015, 0.34, 0.10), (0.03, 0.16, 0.03), "pen_gold", bevel=0.4, segs=2, rot=(0, 0, -12))
    T = ctx.part("UpperTorso")
    cw, cd = ctx.chest_w, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    # gold pocket square and lapel pin over the blazer
    T.box((-0.46, 0.20, fz - 0.02), (0.22, 0.10, 0.065), "trim", bevel=0.3, segs=2)
    T.box((-0.32, 0.34, fz - 0.055), (0.10, 0.10, 0.05), "trim", bevel=0.3, segs=2, rot=(0, 0, 45))
    for i in range(2):
        T.sphere((0.30, 0.07 - i * 0.20, fz - 0.05), (0.10, 0.10, 0.07), "buttons", segs=10, rings=6)
    # right hand: red pen with gold cap, band, clip and tip
    R = ctx.part("Acc_RightHand_Extras")
    R.box((0.05, 0.16, -0.60), (0.08, 0.56, 0.08), "pen", bevel=0.42, segs=2)
    R.box((0.05, 0.38, -0.60), (0.092, 0.10, 0.092), "pen_gold", bevel=0.35, segs=2)
    R.box((0.05, 0.46, -0.60), (0.055, 0.10, 0.055), "pen_gold", bevel=0.3, segs=2)
    R.box((0.05, 0.24, -0.555), (0.03, 0.26, 0.03), "pen_gold", bevel=0.4, segs=2)
    R.box((0.05, -0.15, -0.60), (0.045, 0.09, 0.045), "pen_gold", bevel=0.3, segs=1)


def add_producer_extras(ctx):
    """Purple fedora, gold watch, gold-topped cane, gold buttons and pocket square."""
    H = ctx.part("Head")
    # fedora: wide brim, crown, gold band (design-space head extras, remapped to the R15 head)
    H.cyl((0.0, 0.60, 0.0), (1.62, 1.54), 0.08, "hat", rot=(-90, 0, 0), verts=16)
    H.frustum((0.0, 0.80, 0.0), 0.50, 0.42, 0.34, "hat", rot=(-90, 0, 0), aspect=0.95, verts=12, smooth=True)
    H.cyl((0.0, 0.67, 0.0), (0.99, 0.94), 0.085, "trim", rot=(-90, 0, 0), verts=12)
    T = ctx.part("UpperTorso")
    cw, cd = ctx.chest_w, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    T.box((0, 0.16, fz - 0.04), (0.18, 0.44, 0.065), "trim", bevel=0.3, segs=2)
    T.box((0, 0.24, fz - 0.075), (0.185, 0.05, 0.03), "trim", bevel=0.4, segs=2)
    for i in range(2):
        T.sphere((0.32, 0.08 - i * 0.20, fz - 0.04), (0.10, 0.10, 0.07), "buttons", segs=10, rings=6)
    T.box((-0.47, 0.21, fz - 0.02), (0.23, 0.11, 0.065), "trim", bevel=0.3, segs=2)
    T.box((-0.31, 0.40, fz - 0.055), (0.11, 0.11, 0.05), "trim", bevel=0.3, segs=2, rot=(0, 0, 45))
    # left wrist: gold watch with a cyan face dot
    add_watch(ctx, "Left", "watch")
    # right hand: dark cane with a gold handle and gold tip (rides the R15 hand box)
    R = ctx.part("Acc_RightHand_Extras")
    R.box((0.06, -1.05, -0.62), (0.10, 2.20, 0.10), "cane", bevel=0.35, segs=2)
    R.box((0.06, 0.32, -0.56), (0.34, 0.18, 0.46), "trim", bevel=0.36, segs=3)
    R.box((0.06, 0.20, -0.56), (0.13, 0.10, 0.13), "trim", bevel=0.35, segs=2)
    R.box((0.06, -2.08, -0.62), (0.13, 0.16, 0.13), "trim", bevel=0.35, segs=2)


HELPER_EXTRAS = {
    "helper_intern": add_intern_extras,
    "helper_editor": add_editor_extras,
    "helper_producer": add_producer_extras,
}


def build_character(mod, spec, out_dir, budget, render=False):
    t_start = time.time()
    card = spec["id"]
    hid = card
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = mod.FPS
    scene.frame_start = 0
    bpy.context.preferences.filepaths.save_version = 0

    t0 = time.time()
    mod.set_polycut_lod(True)
    ctx = mod.AccessoryCtx(spec)
    define_helper_materials(ctx, hid)
    mod.define_materials(ctx)
    ctx.set_bucket("Head", "Face")
    mod.build_face(ctx)
    ctx.set_bucket("Head", "Hair")
    mod.build_hair(ctx)
    ctx.set_bucket("Head", "Extras")
    mod.build_head_extras(ctx)
    ctx.set_bucket("UpperTorso", "Clothes")
    mod.build_torso(ctx)
    ctx.set_bucket("LowerTorso", "Clothes")
    mod.build_lower(ctx)
    for side in ("Left", "Right"):
        for limb in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"):
            ctx.set_bucket(f"{side}{limb}", "Clothes")
        mod.build_arm(ctx, side)
        mod.build_leg(ctx, side)
    HELPER_EXTRAS[hid](ctx)

    fit_stats = ctx.finalize_parts()
    scale = 1.0
    ctx.scale = scale
    ctx.scaled_pivots = {n: Vector(v) for n, v in ctx.pivots.items()}
    rest, joints, accessories = mod.build_rest(ctx, scale)
    all_names = list(mod.R15) + [a["name"] for a in accessories]
    t_build = time.time() - t0

    t0 = time.time()
    coll = bpy.data.collections.new("Unit")
    scene.collection.children.link(coll)
    part_objs = [mod.make_mesh_object(ctx.parts[n], ctx.pal, coll) for n in all_names]
    arm_obj = mod.create_armature(ctx, coll, name="UnitRig")
    weight_stats = mod.bind_weights(arm_obj, part_objs)

    body_names = set(mod.R15)
    body_tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in part_objs if o.name in body_names)
    from polycut.seamlock import decimate_character, mesh_tris
    polycut_report = decimate_character(part_objs, scale=scale, budget=budget + body_tris)
    part_tris = {o.name: mesh_tris(o.data) for o in part_objs}
    accessory_tris = sum(v for n, v in part_tris.items() if n not in body_names)
    body_tris_after = sum(v for n, v in part_tris.items() if n in body_names)
    if accessory_tris > budget:
        raise SystemExit(f"accessory triangle budget exceeded for {card}: {accessory_tris} > {budget}")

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
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{card}.blend"))
    clips_data, clip_stats = mod.export_clips(scene, arm_obj, ctx, card, rest, actions, rest_rot, scale)
    clips_data["rigType"] = "R15"
    clips_data["scale"] = scale
    clips_data["animations"] = dict(mod.R15_ANIMATIONS)
    clips_data["rest"] = rest
    clips_data["accessories"] = accessories
    clips_data["joints"] = joints
    clips_data["heightStuds"] = round(mod.R15_HEIGHT * scale, 4)
    clips_data["feetY"] = round(mod.R15_FEET_Y * scale, 4)
    (out_dir / f"{card}.clips.json").write_text(json.dumps(clips_data, separators=(",", ":")), encoding="utf-8")
    t_anim = time.time() - t0

    t0 = time.time()
    glb_path = mod.export_glb(out_dir, card, part_objs, ctx, arm_obj)
    glb_info = mod.inspect_glb(glb_path, all_names)
    t_glb = time.time() - t0

    summary = {
        "unit": card, "helper": hid, "name": spec.get("name", card), "rigType": "R15",
        "pipeline": "r15-base-plus-accessories-v76 + qchelpersv81 stage 2 helper extras",
        "body": "standard Roblox R15 rig (16 plain R15 boxes, canonical sizes/centres/joints, 192 tris, untouched)",
        "height_studs": round(mod.R15_HEIGHT * scale, 4), "feet_y": round(mod.R15_FEET_Y * scale, 4),
        "scale": round(scale, 4), "hipHeight": round(mod.R15_HIP_HEIGHT * scale, 4),
        "rootHeight": round(mod.R15_ROOT_HEIGHT * scale, 4),
        "body_triangles": body_tris_after, "accessory_triangles": accessory_tris,
        "triangles": body_tris_after + accessory_tris,
        "accessory_budget": budget, "within_budget": accessory_tris <= budget,
        "seams_preserved": polycut_report["seams_preserved"],
        "parts": 16, "bones": 15, "accessories": accessories,
        "part_tris": part_tris, "fit": fit_stats, "weight_stats": weight_stats,
        "clip_stats": clip_stats, "glb": glb_info, "polycut": {
            "budget_total": polycut_report["budget"], "triangles_before": polycut_report["triangles_before"],
            "triangles_after": polycut_report["triangles_after"], "solver_m": polycut_report["solver_m"],
        },
        "timings_s": {"build": round(t_build, 2), "rig_weights_polycut": round(t_rig, 2),
                      "actions_clips": round(t_anim, 2), "glb_export": round(t_glb, 2),
                      "total": round(time.time() - t_start, 2)},
        "files": {"glb": f"{out_dir.name}/{card}/{card}.glb", "clips": f"{out_dir.name}/{card}/{card}.clips.json",
                  "blend": f"{out_dir.name}/{card}/{card}.blend"},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"ACC HELPER S2 OK {card} acc_tris={accessory_tris} body_tris={body_tris_after} "
          f"acc={len(accessories)} budget={budget} within_budget={summary['within_budget']} "
          f"t={summary['timings_s']['total']}s")
    return summary


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Build one stage 2 helper (R15 body + accessories)")
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", default=str(HERE / "models"))
    ap.add_argument("--budget", type=int, default=0)
    ap.add_argument("--no-render", action="store_true")
    args = ap.parse_args(argv)
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    card = spec["id"]
    budget = args.budget or CAPS.get(card, 3000)
    out_dir = Path(args.out).resolve() / card
    out_dir.mkdir(parents=True, exist_ok=True)
    mod = load_builder()
    summary = build_character(mod, spec, out_dir, budget)
    if not summary["within_budget"]:
        raise SystemExit(f"accessory triangle budget exceeded for {card}: {summary['accessory_triangles']} > {budget}")


if __name__ == "__main__":
    main()
