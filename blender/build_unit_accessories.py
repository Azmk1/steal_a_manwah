#!/usr/bin/env python3
"""Headless builder for 0.76.0 R15 Base Plus Accessories characters.

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python blender/build_unit_accessories.py -- --spec blender/specs/p1-01.json \
      [--out blender/units_v76] [--budget 3000] [--no-render]

The body is the standard Roblox R15 rig only: 16 plain R15 boxes at the canonical
R15 sizes and rest centres, 15 canonical Motor6D joints, Animator, official R15
clips. We do not sculpt the body, the limbs or the head shape.

All modelling goes into accessories. Every piece the existing outfit / face /
hair / extras / silhouette builders draw is routed into its own Acc_<Part>_<Kind>
mesh (Acc_Head_Hair, Acc_Head_Face, Acc_Head_Extras, Acc_<Limb>_Clothes,
Acc_<Host>_Extras) fitted to the standard R15 part box and welded to that R15 part.
The seam-locked polycut keeps the accessory triangle total at or under --budget
(3,000 by default), counting accessory meshes only.

Output in <out>/<id>/: <id>.glb, <id>.clips.json, <id>.blend, build.json.
The importer (tools/unitpipe/import_unit.mjs --r15) turns those into the game
module: 16 R15 parts, 15 canonical Motor6D joints, welded accessories, official
R15 idle/walk/run clips.
"""
import argparse
import json
import sys
import time
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
for p in (str(ROOT / "units"), str(HERE)):
    if p not in sys.path:
        sys.path.insert(0, p)

from r15_spec import (BODY_PARTS, R15_ANIMATIONS, R15_CENTER, R15_FEET_Y, R15_HEIGHT,  # noqa: E402
                      R15_JOINTS, R15_PARTS, R15_PIVOT, R15_SIZES, R15_HIP_HEIGHT, R15_ROOT_HEIGHT)
from unit_anim import (CLIPS, FPS, assign_action, bind_weights, create_armature,  # noqa: E402
                       export_clips, make_action, rest_rotations)
from unit_geom import PartMesh, make_mesh_object, r2b, set_polycut_lod  # noqa: E402
from unit_outfit import build_arm, build_leg, build_lower, build_torso  # noqa: E402
from unit_parts import JOINT, PARENT, R15, UnitCtx, build_hair, build_head_extras, design_spec  # noqa: E402
from unit_silhouette import add_body_bulk, add_headgear, add_prop, define_materials  # noqa: E402
from build_unit import build_rest, export_glb, inspect_glb  # noqa: E402

PARTS = R15_PARTS
BUCKETS = ("Hair", "Face", "Clothes", "Extras")


class AccessoryCtx(UnitCtx):
    """UnitCtx that never edits the body mesh: all geometry becomes accessories."""

    def __init__(self, spec):
        super().__init__(spec)
        self.bucket = {}
        # Tells unit_outfit to skip the old main garment boxes/caps: the welded base shell replaces them.
        self.r15_accessories = True
        self._make_plain_body()

    def _make_plain_body(self):
        """16 standard R15 boxes at canonical sizes and rest centres, no sculpting."""
        for name in PARTS:
            size = Vector(R15_SIZES[name])
            part = PartMesh(name, R15_CENTER[name], self.pal, ctx=self, host=None,
                            target_center=R15_CENTER[name], target_size=size)
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0)
            bmesh.ops.scale(bm, vec=size, verts=bm.verts)
            part._emit(bm, Matrix.Identity(4), "skin", smooth=False)
            part.center = Vector(R15_CENTER[name])
            part.size = size.copy()
            self.parts[name] = part

    def set_bucket(self, host, bucket):
        if bucket not in BUCKETS:
            raise ValueError(f"unknown accessory kind {bucket}")
        self.bucket[host] = bucket

    def _acc_part(self, host, bucket, fitted):
        name = f"Acc_{host}_{bucket}"
        if name in self.parts:
            return self.parts[name]
        if fitted:
            dc, ds = design_spec(self, host)
            ts = Vector(R15_SIZES[host])
            # Clothes split like the old body did: the in-box garment shell fills the R15
            # part box (then puffs out 0.8% so it covers the plain body box), while pieces
            # that stick out go to Acc_<Host>_Extras as separate welded overflow.
            part = PartMesh(
                name, R15_CENTER[host], self.pal, ctx=self, host=host,
                design_center=dc, design_size=ds,
                target_center=R15_CENTER[host], target_size=ts,
                box_half=(ts.x / 2.0, ts.y / 2.0, ts.z / 2.0) if bucket == "Clothes" else None,
            )
        else:
            part = PartMesh(name, R15_CENTER[host], self.pal, ctx=self, host=host)
        self.parts[name] = part
        return part

    def overflow_part(self, host_name):
        """Separate welded overflow mesh for pieces sticking out of a clothes host box."""
        parts = host_name.split("_")
        host = parts[1] if host_name.startswith("Acc_") and len(parts) > 1 else host_name
        return self._acc_part(host, "Extras", fitted=False)

    def part(self, name):
        if name == "HumanoidRootPart":
            return self.parts[name]
        if name in PARTS:
            return self._acc_part(name, self.bucket.get(name, "Clothes"), fitted=True)
        if name.startswith("Acc_"):
            host = name[4:].split("_")[0]
            if host not in PARTS:
                raise KeyError(f"accessory {name} has no R15 host part")
            return self._acc_part(host, "Extras", fitted=False)
        raise KeyError(f"unknown part or accessory '{name}'")

    def _clothes_base_material(self, host):
        """Main outfit colour for the welded clothes base shell that covers the R15 body box."""
        skirt = bool(self.extras.get("skirt"))
        if host == "UpperTorso":
            return "top"
        if host == "LowerTorso":
            return "skirt" if skirt else "pants"
        if host.endswith("UpperArm"):
            return "sleeves"
        if host.endswith("LowerArm"):
            return "forearms"
        if host.endswith("Hand"):
            return "hands"
        if host.endswith("UpperLeg"):
            return "skin" if skirt else "pants"
        if host.endswith("LowerLeg"):
            return "socks" if skirt else "pants"
        if host.endswith("Foot"):
            return "shoes"
        return "top"

    def _append_clothes_shell(self, part, host):
        """Add a thin R15-box clothes shell (12 tris) just outside the plain body box.

        The old body-part mesh was normalized to the exact R15 box, so its flat garment
        faces sat slightly inside the box at rounded corners. With the plain R15 body box
        in place those faces would be hidden. This base shell (same outfit colour) covers
        the body box; garment details and overflow stay on top as separate geometry.
        """
        # Stagger the shell size slightly per host so overlapping R15 joint boxes (elbow,
        # knee, wrist, ankle, shoulder) are never coplanar: coplanar faces render black.
        factors = {
            "UpperTorso": 1.012, "LowerTorso": 1.004,
            "LeftUpperArm": 1.020, "RightUpperArm": 1.020,
            "LeftLowerArm": 1.040, "RightLowerArm": 1.040,
            "LeftHand": 1.025, "RightHand": 1.025,
            "LeftUpperLeg": 1.020, "RightUpperLeg": 1.020,
            "LeftLowerLeg": 1.045, "RightLowerLeg": 1.045,
            "LeftFoot": 1.035, "RightFoot": 1.035,
        }
        ts = Vector(R15_SIZES[host]) * factors.get(host, 1.012)
        self._append_box(part, ts, self._clothes_base_material(host))
        if host == "LowerTorso" and self.extras.get("skirt"):
            # Skirt mode: keep the outfit's pants colour on a hidden inner box so the full
            # colour set stays on the built mesh (the visible shell stays the skirt colour).
            self._append_box(part, Vector(R15_SIZES[host]) * 0.98, "pants")
        part.size = ts.copy()

    def _append_box(self, part, size_r, mat):
        hx, hy, hz = size_r.x * 0.5, size_r.z * 0.5, size_r.y * 0.5  # Blender x, y(front), z(up)
        pts = {}
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    pts[(sx, sy, sz)] = Vector((sx * hx, sy * hy, sz * hz))
        face_signs = [
            ((1, -1, 1), (1, -1, -1), (1, 1, -1), (1, 1, 1)),
            ((-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)),
            ((-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)),
            ((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)),
            ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)),
            ((-1, 1, -1), (1, 1, -1), (1, -1, -1), (-1, -1, -1)),
        ]
        keys = [(sx, sy, sz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        base = len(part.verts)
        for key in keys:
            part.verts.append(pts[key])
        for face in face_signs:
            part.faces.append(tuple(base + keys.index(k) for k in face))
            part.fmat.append(mat)
            part.fsmooth.append(False)
            part.tris += 2

    def finalize_parts(self):
        stats = {}
        for name, part in self.parts.items():
            if name in PARTS:
                stats[name] = {"plain_r15_box": True}
                continue
            if name.endswith("_Clothes") and part.ts is not None:
                # Detail pieces stay in remapped R15 coordinates, puffed 4% so shirt/belt/
                # pocket/cuff details sit outside the thin Acc_<Host>_Clothes base shell.
                for i, v in enumerate(part.verts):
                    part.verts[i] = v * 1.04
                self._append_clothes_shell(part, part.host)
                part.recenter()
            else:
                part.recenter()
            if name == "Acc_Head_Face" and part.verts:
                # Push the face layer 0.035 studs forward so eyes/brows/mouth sit on the
                # standard R15 head front instead of clipping into the head box.
                shift_b = r2b(Vector((0.0, 0.0, -0.035)))
                part.verts = [v + shift_b for v in part.verts]
                part.center = part.center + Vector((0.0, 0.0, -0.035))
            stats[name] = {"host": part.host, "bucket": name.rsplit("_", 1)[1]}
        return stats


def build_face(ctx):
    """Face features only (eyes, brows, mouth, blush). The head box stays the R15 rig."""
    P = ctx.part("Head")
    hw, hh, hd = ctx.head_w / 2, ctx.head_h / 2, ctx.head_d / 2
    kx = hw / 0.64
    front = -(hd - 0.02)
    expr = ctx.face.get("expression", "calm")
    glasses = ctx.extras.get("glasses")
    eye_x = 0.235 * kx
    eye_y = 0.045
    eye_size = (0.17 * kx, 0.25, 0.075) if expr == "bright" else (0.165 * kx, 0.185, 0.075)
    for sx in (-1, 1):
        ex = sx * eye_x
        P.sphere((ex, eye_y, front + 0.012), eye_size, "eye", segs=16, rings=10)
        hi = (0.052, 0.062, 0.034) if expr == "bright" else (0.048, 0.056, 0.034)
        P.sphere((ex - 0.04 * kx, eye_y + 0.048, front - 0.016), hi, "eye_hi", segs=12, rings=8)
        P.sphere((ex + 0.036 * kx, eye_y - 0.046, front - 0.016), (0.022, 0.026, 0.020), "eye_hi", segs=10, rings=6)
        if expr == "bright":
            P.box((sx * (eye_x + 0.045 * kx), eye_y + 0.112, front - 0.012), (0.15 * kx, 0.038, 0.045),
                  "brow", bevel=0.45, rot=(0, 0, sx * 18))
        by = (0.195 if expr == "tough" else 0.225 if expr == "calm" else 0.262) + (0.055 if glasses else 0.0)
        bsize = ((0.31 * kx, 0.078, 0.06) if expr == "tough" else
                 (0.27 * kx, 0.062, 0.055) if expr == "calm" else (0.23 * kx, 0.052, 0.05))
        bang = 18.0 if expr == "tough" else 8.0 if expr == "calm" else -9.0
        P.box((sx * (eye_x + 0.008), by, front - 0.012), bsize, "brow", bevel=0.42, rot=(0, 0, sx * bang))
    has_lip = bool(ctx.face.get("lip"))
    if expr == "tough":
        if has_lip:
            P.box((0.02 * kx, -0.283, front - 0.001), (0.30 * kx, 0.090, 0.055), "lip", bevel=0.42, rot=(0, 0, 7))
        P.box((0.02 * kx, -0.285, front - 0.008), (0.25 * kx, 0.058, 0.06), "mouth", bevel=0.42, rot=(0, 0, 7))
    elif expr == "bright":
        P.sphere((0, -0.28, front + 0.012), (0.26 * kx, 0.12, 0.08), "lip", segs=16, rings=8)
        for sx in (-1, 1):
            P.sphere((sx * 0.125 * kx, -0.262, front - 0.004), (0.07, 0.06, 0.055), "lip", segs=12, rings=6)
    else:
        if has_lip:
            P.box((0, -0.283, front - 0.001), (0.25 * kx, 0.088, 0.055), "lip", bevel=0.42)
        P.box((0, -0.285, front - 0.008), (0.20 * kx, 0.052, 0.06), "mouth", bevel=0.42)
    if expr == "bright" or ctx.face.get("blush"):
        for sx in (-1, 1):
            P.sphere((sx * 0.335 * kx, -0.14, front + 0.045), (0.18 * kx, 0.085, 0.075), "blush", segs=14, rings=8)


def build_character(spec, out_dir, budget, render=False, samples=16, res=(512, 512)):
    t_start = time.time()
    card = spec["id"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 0
    bpy.context.preferences.filepaths.save_version = 0

    t0 = time.time()
    # The 0.40.0 silhouette layer (body mass, head shape, one prop) stays as extras.
    design = None
    designs_path = ROOT / "units" / "designs.json"
    if designs_path.exists():
        designs = json.loads(designs_path.read_text(encoding="utf-8"))
        design = next((c for c in designs.get("cards", []) if c["id"] == card), None)
    if design:
        spec["build"] = design["build"]
    set_polycut_lod(True)
    ctx = AccessoryCtx(spec)
    define_materials(ctx)
    ctx.set_bucket("Head", "Face")
    build_face(ctx)
    ctx.set_bucket("Head", "Hair")
    build_hair(ctx)
    ctx.set_bucket("Head", "Extras")
    build_head_extras(ctx)
    ctx.set_bucket("UpperTorso", "Clothes")
    build_torso(ctx)
    ctx.set_bucket("LowerTorso", "Clothes")
    build_lower(ctx)
    for side in ("Left", "Right"):
        for limb in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"):
            ctx.set_bucket(f"{side}{limb}", "Clothes")
        build_arm(ctx, side)
        build_leg(ctx, side)

    if design:
        add_body_bulk(ctx, design["body"])
        add_headgear(ctx, design["head"])
        add_prop(ctx, design["prop"])

    fit_stats = ctx.finalize_parts()
    scale = 1.0
    ctx.scale = scale
    ctx.scaled_pivots = {n: Vector(v) for n, v in ctx.pivots.items()}
    rest, joints, accessories = build_rest(ctx, scale)
    all_names = list(R15) + [a["name"] for a in accessories]
    t_build = time.time() - t0

    t0 = time.time()
    coll = bpy.data.collections.new("Unit")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[n], ctx.pal, coll) for n in all_names]
    arm_obj = create_armature(ctx, coll, name="UnitRig")
    weight_stats = bind_weights(arm_obj, part_objs)

    body_names = set(R15)
    body_tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in part_objs if o.name in body_names)
    from polycut.seamlock import decimate_character, mesh_tris
    polycut_report = decimate_character(part_objs, scale=scale, budget=budget + body_tris)
    part_tris = {o.name: mesh_tris(o.data) for o in part_objs}
    accessory_tris = sum(v for n, v in part_tris.items() if n not in body_names)
    body_tris_after = sum(v for n, v in part_tris.items() if n in body_names)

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
    (out_dir / f"{card}.blend").write_text("", encoding="utf-8")  # placeholder removed below
    (out_dir / f"{card}.blend").unlink()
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

    summary = {
        "unit": card, "name": spec.get("name", card), "rigType": "R15",
        "pipeline": "r15-base-plus-accessories-v76",
        "body": "standard Roblox R15 rig (16 plain R15 boxes, canonical sizes/centres/joints)",
        "height_studs": round(R15_HEIGHT * scale, 4), "feet_y": round(R15_FEET_Y * scale, 4),
        "scale": round(scale, 4), "hipHeight": round(R15_HIP_HEIGHT * scale, 4),
        "rootHeight": round(R15_ROOT_HEIGHT * scale, 4),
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
        "silhouette": None if not design else {"body": design["body"], "head": design["head"], "prop": design["prop"]},
        "timings_s": {"build": round(t_build, 2), "rig_weights_polycut": round(t_rig, 2),
                      "actions_clips": round(t_anim, 2), "glb_export": round(t_glb, 2),
                      "total": round(time.time() - t_start, 2)},
        "files": {"glb": f"{out_dir.name}/{card}/{card}.glb", "clips": f"{out_dir.name}/{card}/{card}.clips.json",
                  "blend": f"{out_dir.name}/{card}/{card}.blend"},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"ACC UNIT OK {card} acc_tris={accessory_tris} body_tris={body_tris_after} "
          f"acc={len(accessories)} within_budget={summary['within_budget']} t={summary['timings_s']['total']}s")
    return summary


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Build one R15 Base Plus Accessories unit")
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", default=str(HERE / "units_v76"))
    ap.add_argument("--budget", type=int, default=3000)
    ap.add_argument("--no-render", action="store_true")
    args = ap.parse_args(argv)
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    card = spec["id"]
    out_dir = Path(args.out).resolve() / card
    out_dir.mkdir(parents=True, exist_ok=True)
    summary = build_character(spec, out_dir, args.budget, render=not args.no_render)
    if not summary["within_budget"]:
        raise SystemExit(f"accessory triangle budget exceeded for {card}: {summary['accessory_triangles']} > {args.budget}")


if __name__ == "__main__":
    main()
