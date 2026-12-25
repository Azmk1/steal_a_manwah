#!/usr/bin/env python3
"""Headless builder for 0.78.0 R15 Base Plus Accessories guardians.

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python guardians/build_guardian_accessories.py -- [--only g1,g6] \
      [--out guardians/out_v78] [--budget 3000]

Same rule as the 0.77.0 units: the body is Roblox's standard R15 rig only
(16 plain R15 boxes at canonical sizes and rest centres, 15 canonical Motor6D
joints, uniform guardian scale 1.9x..2.1x). All guardian modelling - clothes,
face, head pieces, the huge zone silhouette and glow - becomes separate Acc_*
accessory meshes welded to valid R15 host parts. The seam-locked polycut keeps
the accessory triangle total at or under --budget (3,000 by default).

Output in <out>/<gid>/: <gid>.glb, <gid>.clips.json, <gid>.blend, build.json.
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
BLENDER = ROOT / "blender"
for p in (str(HERE), str(BLENDER), str(BLENDER / "guardians")):
    if p not in sys.path:
        sys.path.insert(0, p)

from guardian_common import GuardianCtx  # noqa: E402
from guardian_models import build_all as build_guardian_models  # noqa: E402
from guardian_silhouette import add_guardian_silhouette  # noqa: E402
from r15_spec import (R15_ANIMATIONS, R15_CENTER, R15_FEET_Y, R15_HEIGHT, R15_HIP_HEIGHT,  # noqa: E402
                      R15_JOINTS, R15_PARTS, R15_ROOT_HEIGHT, R15_SIZES)
from unit_anim import (CLIPS, FPS, assign_action, bind_weights, create_armature,  # noqa: E402
                       export_clips, make_action, rest_rotations)
from unit_geom import PartMesh, make_mesh_object, r2b, set_polycut_lod  # noqa: E402
from unit_parts import R15, design_spec  # noqa: E402
from build_unit import build_rest, export_glb, inspect_glb  # noqa: E402

PARTS = R15_PARTS
BUCKETS = ("Look", "Extras")


class _Sink:
    """Dropped root-detail geometry (hidden inside the torso in the old rig)."""

    def box(self, *a, **k):
        return self

    def sphere(self, *a, **k):
        return self

    def cyl(self, *a, **k):
        return self

    def frustum(self, *a, **k):
        return self


class GuardianAccessoryCtx(GuardianCtx):
    """GuardianCtx that never edits the body: all guardian geometry becomes accessories."""

    def __init__(self, spec):
        super().__init__(spec)
        self._make_plain_body()

    def _make_plain_body(self):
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

    def _look(self, host):
        name = f"Acc_{host}_Look"
        if name not in self.parts:
            dc, ds = design_spec(self, host)
            ts = Vector(R15_SIZES[host]) * 1.04
            self.parts[name] = PartMesh(
                name, Vector(R15_CENTER[host]), self.pal, ctx=self, host=host,
                design_center=dc, design_size=ds,
                target_center=Vector(R15_CENTER[host]), target_size=ts,
            )
        return self.parts[name]

    def _extras(self, host):
        name = f"Acc_{host}_Extras"
        if name not in self.parts:
            self.parts[name] = PartMesh(name, Vector(R15_CENTER[host]), self.pal, ctx=self, host=host)
        return self.parts[name]

    def part(self, name):
        if name == "HumanoidRootPart":
            return _Sink()
        if name in PARTS:
            return self._look(name)
        if name.startswith("Acc_"):
            host = name[4:]
            if host not in PARTS:
                raise KeyError(f"accessory {name} has no R15 host part")
            return self._extras(host)
        raise KeyError(f"unknown part or accessory '{name}'")

    def overflow_part(self, host_name):
        return self._extras(host_name)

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
        factors = {
            "UpperTorso": 1.012, "LowerTorso": 1.004,
            "Head": 1.014,
            "LeftUpperArm": 1.020, "RightUpperArm": 1.020,
            "LeftLowerArm": 1.040, "RightLowerArm": 1.040,
            "LeftHand": 1.025, "RightHand": 1.025,
            "LeftUpperLeg": 1.020, "RightUpperLeg": 1.020,
            "LeftLowerLeg": 1.045, "RightLowerLeg": 1.045,
            "LeftFoot": 1.035, "RightFoot": 1.035,
        }
        for name, part in list(self.parts.items()):
            if name in PARTS:
                stats[name] = {"plain_r15_box": True}
                continue
            if name.endswith("_Look"):
                if part.verts:
                    base_mat = part.fmat[0]
                    ts = Vector(R15_SIZES[part.host]) * factors.get(part.host, 1.012)
                    self._append_box(part, ts, base_mat)
                    part.size = ts.copy()
                part.recenter()
            else:
                part.recenter()
            stats[name] = {"host": part.host, "bucket": name.rsplit("_", 1)[1]}
        return stats


def build_one(gid, out_root, budget):
    t_start = time.time()
    des = json.loads((HERE / "designs.json").read_text(encoding="utf-8"))
    design = next(g for g in des["guardians"] if g["id"] == gid)
    spec = json.loads((BLENDER / "guardians" / "specs" / f"{gid}.json").read_text(encoding="utf-8"))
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
    ctx = GuardianAccessoryCtx(spec)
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

    from polycut.seamlock import decimate_character, mesh_tris
    body_names = set(R15)
    body_tris = sum(mesh_tris(o.data) for o in part_objs if o.name in body_names)
    polycut_report = decimate_character(part_objs, scale=scale, budget=budget + body_tris)
    if sum(mesh_tris(o.data) for o in part_objs) > budget + body_tris:
        # Seam-locked pass keeps every small flat box; shave unlocked vertices on the Acc_* parts
        # (largest first) until the accessory total fits, keeping seam vertices locked.
        from polycut.seamlock import (_apply_decimate, _set_rigid_weights, host_name,
                                      seam_lock_set)
        by_name = {o.name: o for o in part_objs}
        limit = budget + body_tris
        for _pass in range(6):
            total = sum(mesh_tris(o.data) for o in part_objs)
            if total <= limit:
                break
            over = total - limit
            cands = sorted((o for o in part_objs if o.name.startswith("Acc_")),
                           key=lambda o: -mesh_tris(o.data))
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

    tris = accessory_tris + body_tris_after
    summary = {
        "guardian": gid, "name": design["name"], "pack": design["pack"], "zone": design["zone"],
        "manhwa": design["manhwa"], "kind": design["kind"], "rigType": "R15",
        "pipeline": "r15-base-plus-accessories-v77",
        "body": "standard Roblox R15 rig (16 plain R15 boxes, canonical sizes/centres/joints, uniform guardian scale)",
        "silhouette": {"shape": design["shape"], "shape_label": design["shapeLabel"],
                       "head": design["head"], "glow": design["glow"], "accent": design["accent"],
                       "accent_name": design["accentName"]},
        "height_studs": round(R15_HEIGHT * scale, 4), "height_ratio": round(scale, 2),
        "feet_y": round(R15_FEET_Y * scale, 4), "scale": round(scale, 5),
        "hipHeight": round(R15_HIP_HEIGHT * scale, 4), "rootHeight": round(R15_ROOT_HEIGHT * scale, 4),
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
    print(f"GUARDIAN ACC OK {gid} acc_tris={accessory_tris} body_tris={body_tris_after} "
          f"acc={len(accessories)} within_budget={summary['within_budget']} t={summary['timings_s']['total']}s")
    if not summary["within_budget"]:
        raise SystemExit(f"accessory triangle budget exceeded for {gid}: {accessory_tris} > {budget}")
    return summary


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default=str(HERE / "out_v78"))
    ap.add_argument("--budget", type=int, default=3000)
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
