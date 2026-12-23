#!/usr/bin/env python3
"""Seam-locked decimation pass on one built R15 character .blend (headless Blender).

  blender --background --factory-startup --python-exit-code 1 \
      --python blender/polycut/decimate_assets.py -- \
      --blend <in.blend> --id p1-01 --kind unit --scale 1 \
      --out-blend <out.blend> --out-glb <out.glb> --report <report.json> \
      --budget 3000

What it does:
  1. Opens the built character .blend (16 standard R15 parts + Acc_* parts).
  2. Locks every joint seam vertex (elbow, knee, shoulder, wrist, ankle, waist,
     neck, hip + welded accessory joint planes) with polycut.seamlock.
  3. Collapse-decimates only the unlocked vertices to the --budget triangle
     count, keeping faces / hair / hands / feet at the highest ratio.
  4. Re-asserts the rigid one-bone weights, verifies every locked seam vertex
     is still at its exact rest position, and verifies part/material/colour names.
  5. Saves the low-poly .blend, exports the low-poly GLB (same node names, one
     white material, COLOR_0 vertex colours) and writes the JSON report.
  The rig (15 bones, C0/C1 values, rest centres) and the R15 part sizes are not
  touched, so the clips JSON stays valid.
"""
import argparse
import json
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

HERE = Path(__file__).resolve().parent
BLENDER_DIR = HERE.parent
GUARD_DIR = BLENDER_DIR / "guardians"
for p in (str(HERE), str(BLENDER_DIR), str(GUARD_DIR)):
    if p not in sys.path:
        sys.path.insert(0, p)

from seamlock import R15_PARTS, decimate_character, mesh_tris  # noqa: E402
from guardian_common import export_glb_objects, inspect_glb  # noqa: E402
from unit_geom import Palette  # noqa: E402


def collect_parts(rig):
    objs = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
    return sorted(objs, key=lambda o: o.name)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Seam-locked polycut pass for one R15 character")
    ap.add_argument("--blend", required=True, help="built input .blend")
    ap.add_argument("--id", required=True)
    ap.add_argument("--kind", choices=["unit", "guardian"], required=True)
    ap.add_argument("--scale", type=float, default=1.0)
    ap.add_argument("--budget", type=int, default=3000)
    ap.add_argument("--out-blend", required=True)
    ap.add_argument("--out-glb", required=True)
    ap.add_argument("--report", required=True)
    args = ap.parse_args(argv)

    blender_path = Path(args.blend).resolve()
    bpy.ops.wm.open_mainfile(filepath=str(blender_path))
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    rig = bpy.data.objects.get("UnitRig")
    if rig is None:
        raise RuntimeError(f"UnitRig not found in {blender_path}")

    # Rest pose (no action, identity pose bones) before locking / measuring.
    rig.animation_data_clear()
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    scene.frame_set(0)
    bpy.context.view_layer.update()

    part_objs = collect_parts(rig)
    names = [o.name for o in part_objs]
    body = [n for n in names if n in R15_PARTS]
    accs = [n for n in names if n.startswith("Acc_")]
    if len(body) != 16 or len(body) + len(accs) != len(names):
        raise RuntimeError(f"{args.id}: expected 16 R15 parts + Acc_*, found body={body} acc={accs} all={names}")

    report = decimate_character(part_objs, scale=args.scale, budget=args.budget)
    report["id"] = args.id
    report["kind"] = args.kind
    report["scale"] = args.scale
    report["parts_count"] = len(names)
    report["accessory_count"] = len(accs)
    report["part_names"] = names

    # Save the low-poly .blend, then export the GLB from it.
    out_blend = Path(args.out_blend).resolve()
    out_blend.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))

    out_glb = Path(args.out_glb).resolve()
    out_glb.parent.mkdir(parents=True, exist_ok=True)
    export_glb_objects(out_glb, part_objs, Palette(), None)
    glb_info = inspect_glb(out_glb, names)
    report["glb"] = {
        "bytes": glb_info["bytes"],
        "nodes": glb_info["nodes"],
        "primitives": glb_info["primitives"],
        "all_have_color0": glb_info["all_have_color0"],
        "node_names_ok": glb_info["node_names_ok"],
    }

    # Final mesh sanity: rigid weights are still one bone per part.
    rigid_ok = True
    for o in part_objs:
        expected = o.name[4:] if o.name.startswith("Acc_") else o.name
        if [g.name for g in o.vertex_groups] != [expected]:
            rigid_ok = False
        else:
            for v in o.data.vertices:
                if len(v.groups) != 1 or abs(v.groups[0].weight - 1.0) > 1e-4:
                    rigid_ok = False
                    break
    report["rigid_weights_ok"] = rigid_ok
    report["rig_bones"] = len(rig.data.bones)

    rep_path = Path(args.report).resolve()
    rep_path.parent.mkdir(parents=True, exist_ok=True)
    rep_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("POLYCUT_OK " + json.dumps({
        "id": args.id, "kind": args.kind,
        "before": report["triangles_before"], "after": report["triangles_after"],
        "within_budget": report["within_budget"], "seams_preserved": report["seams_preserved"],
        "materials_same": report["materials_same"], "rigid_weights_ok": rigid_ok,
        "glb_nodes": glb_info["nodes"], "glb_color0": glb_info["all_have_color0"],
    }))


if __name__ == "__main__":
    main()
