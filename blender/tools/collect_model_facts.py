#!/usr/bin/env python3
"""Collect per-card facts from the built .blend files for the spec-match check.

Run inside headless Blender:

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python blender/tools/collect_model_facts.py -- \
      --units <dir with <id>/<id>.blend> --guardians <dir with gN/gN.blend> \
      --out blender/model_build_facts.json

For every unit spec (blender/specs/<id>.json) and guardian spec
(blender/guardians/specs/gN.json) the script opens the built .blend and records:
  - the material keys that have faces on the mesh, and the actual sRGB hex of each
    material (read from the Principled BSDF Base Color, not from the spec),
  - the Acc_* accessory mesh objects welded to the rig,
  - body part count and triangles.
The JSON is committed so tools/unitpipe/check_spec_match.mjs can compare every
card's built model with its spec without Blender.
"""
import argparse
import json
import sys
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
BLENDER = HERE.parent
ROOT = BLENDER.parent


def linear_to_srgb(c):
    c = max(0.0, min(1.0, float(c)))
    return c * 12.92 if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055


def rgb_to_hex(rgb):
    return "#%02X%02X%02X" % tuple(max(0, min(255, round(linear_to_srgb(c) * 255))) for c in rgb[:3])


def material_hex(mat):
    if mat is None:
        return None
    if mat.use_nodes and mat.node_tree:
        for node in mat.node_tree.nodes:
            if node.type == "BSDF_PRINCIPLED":
                col = node.inputs["Base Color"].default_value
                return rgb_to_hex(col)
    return rgb_to_hex(mat.diffuse_color)


def collect_blend(blend_path):
    bpy.ops.wm.open_mainfile(filepath=str(blend_path))
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    rig = bpy.data.objects.get("UnitRig")
    if rig is not None:
        children = [o for o in meshes if o.parent == rig]
        if children:
            meshes = children
    used = {}
    faces = {}
    tris = 0
    accessories = []
    body_parts = []
    for obj in meshes:
        if obj.name.startswith("Acc_"):
            accessories.append(obj.name)
        elif obj.name in {
            "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
            "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
            "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
        }:
            body_parts.append(obj.name)
        me = obj.data
        mats = list(me.materials)
        for poly in me.polygons:
            mat = mats[poly.material_index] if poly.material_index < len(mats) else None
            if mat is None:
                continue
            key = mat.name[3:] if mat.name.startswith("pv_") else mat.name
            used[key] = material_hex(mat)
            faces[key] = faces.get(key, 0) + 1
            tris += len(poly.vertices) - 2
    return {
        "parts": len(body_parts),
        "accessories": sorted(accessories),
        "materials": sorted(used),
        "material_hexes": {k: used[k] for k in sorted(used)},
        "used_faces": {k: faces[k] for k in sorted(faces)},
        "triangles": tris,
    }


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--units", default=str(BLENDER / "units"))
    ap.add_argument("--guardians", default=str(BLENDER / "guardians" / "out"))
    ap.add_argument("--out", default=str(BLENDER / "model_build_facts.json"))
    args = ap.parse_args(argv)

    facts = {"schema": 1, "units": {}, "guardians": {}}
    for spec_path in sorted((BLENDER / "specs").glob("*.json")):
        char_id = json.loads(spec_path.read_text(encoding="utf-8"))["id"]
        blend = Path(args.units) / char_id / f"{char_id}.blend"
        if not blend.exists():
            raise RuntimeError(f"missing built model {blend}")
        facts["units"][char_id] = collect_blend(blend)
    for spec_path in sorted((BLENDER / "guardians" / "specs").glob("g*.json")):
        gid = json.loads(spec_path.read_text(encoding="utf-8"))["id"]
        blend = Path(args.guardians) / gid / f"{gid}.blend"
        if not blend.exists():
            raise RuntimeError(f"missing built model {blend}")
        facts["guardians"][gid] = collect_blend(blend)
    out = Path(args.out)
    out.write_text(json.dumps(facts, indent=2) + "\n", encoding="utf-8")
    print("MODEL_FACTS_OK " + json.dumps({
        "units": len(facts["units"]), "guardians": len(facts["guardians"]), "out": str(out),
    }))


if __name__ == "__main__":
    main()
