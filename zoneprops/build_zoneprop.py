#!/usr/bin/env python3
"""Headless Blender generator for the zone props (signs, street props, market props, emblem).

  blender/blender --background --factory-startup --python-exit-code 1 --python zoneprops/build_zoneprop.py -- \
      --spec zoneprops/specs/zone_sign_p1.json [--out zoneprops/out] [--previews zoneprops/previews] [--no-render]

Uses the propkit pipeline (propkit/prop_common.py): named MeshParts, one white material with
COLOR_0 vertex colours, Neon glow parts, 1 unit = 1 stud, origin = ground centre, front = -Z.
Output:
  <out>/<id>/<id>.glb          static Model GLB
  <out>/<id>/<id>.clips.json   static rest table (parts, sizes, glow flags); clips = []
  <out>/<id>/<id>.blend        Blender source
  <previews>/<id>.png          3/4 Cycles CPU preview
  <out>/<id>/build.json        part list, bounds, triangles, checks, panel
The build stops with ZONEPROP_CHECK_FAILED if any check in zoneprop_models.validate_zoneprop fails.
"""
import argparse
import json
import sys
import time
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
PROPKIT = HERE.parent / "propkit"
for p in (str(HERE), str(PROPKIT)):
    if p not in sys.path:
        sys.path.insert(0, p)

from prop_common import (PropCtx, export_glb_objects, inspect_glb, make_mesh_object, model_bounds,  # noqa: E402
                         part_is_glow, render_prop_preview, slug, write_static_rest)
from zoneprop_models import build_zoneprop, validate_zoneprop  # noqa: E402


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Build one zone prop from a JSON spec")
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", default=str(HERE / "out"))
    ap.add_argument("--previews", default=str(HERE / "previews"))
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--samples", type=int, default=12)
    ap.add_argument("--res", default="640x520")
    args = ap.parse_args(argv)

    t_start = time.time()
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    prop_id = spec.get("id") or slug(spec.get("name", "zoneprop"))
    out_dir = Path(args.out).resolve() / prop_id
    out_dir.mkdir(parents=True, exist_ok=True)
    preview_dir = Path(args.previews).resolve()
    preview_dir.mkdir(parents=True, exist_ok=True)
    rx, ry = (int(x) for x in args.res.lower().split("x"))
    colors = spec.get("colors") or {}

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    bpy.context.preferences.filepaths.save_version = 0

    t0 = time.time()
    ctx = PropCtx(spec, rig=False)
    for key, emit in (spec.get("glowEmission") or {}).items():
        hexcolor, rough, metal, _ = ctx.pal.meta[key]
        ctx.pal.define(key, hexcolor, rough, metal, float(emit))
    order = build_zoneprop(ctx, spec)
    for name in order:
        ctx.parts[name].recenter()
    t_build = time.time() - t0

    mn, mx = model_bounds(ctx)
    checks = validate_zoneprop(ctx, spec, order, mn, mx)
    if not checks["ok"]:
        raise SystemExit(f"ZONEPROP_CHECK_FAILED {prop_id}: " + "; ".join(checks["errors"]))

    coll = bpy.data.collections.new("Zoneprop")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[name], ctx.pal, coll) for name in order]
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{prop_id}.blend"))

    glb_path = out_dir / f"{prop_id}.glb"
    export_glb_objects(glb_path, part_objs, ctx.pal, None)
    glb_info = inspect_glb(glb_path, order)
    if not glb_info.get("all_have_color0", False):
        raise SystemExit(f"ZONEPROP_CHECK_FAILED {prop_id}: GLB primitives without COLOR_0")
    checks["glb_nodes_match"] = bool(glb_info.get("nodes_match", True))

    rest = write_static_rest(ctx.parts, order)
    glow_parts = []
    for name in order:
        if part_is_glow(ctx.parts[name]):
            rest[name]["material"] = "Neon"
            rest[name]["transparency"] = 0.0
            glow_parts.append(name)
    payload = {
        "static": True, "prop": prop_id, "kind": spec.get("kind"), "group": spec.get("group"),
        "zone": spec.get("zone"), "zoneId": spec.get("zoneId"),
        "name": spec.get("name", prop_id), "title": spec.get("title"), "fps": 30, "rest": rest,
        "clips": [], "glowParts": glow_parts, "panel": checks.get("panel"),
        "files": {"glb": str(glb_path), "blend": str(out_dir / f"{prop_id}.blend")},
    }
    (out_dir / f"{prop_id}.clips.json").write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")

    preview_seconds = 0.0
    preview_path = preview_dir / f"{prop_id}.png"
    if not args.no_render:
        t0 = time.time()
        render_prop_preview(scene, part_objs, str(preview_path), colors.get("floor", "#3A4658"),
                            colors.get("backdrop", "#202B40"), samples=args.samples, res=(rx, ry),
                            direction=tuple(spec.get("previewDir") or (0.80, 1.42, 0.45)))
        preview_seconds = time.time() - t0

    tris = sum(ctx.parts[n].tris for n in order)
    summary = {
        "prop": prop_id, "group": spec.get("group"), "kind": spec.get("kind"), "zone": spec.get("zone"),
        "zoneId": spec.get("zoneId"), "manhwa": spec.get("manhwa"),
        "name": spec.get("name", prop_id), "title": spec.get("title"),
        "parts": len(order), "part_names": order, "glow_parts": glow_parts,
        "triangles": tris, "tri_budget": checks["tri_budget"], "tri_status": checks["tri_status"],
        "size_studs": [round(mx[i] - mn[i], 3) for i in range(3)],
        "width_studs": round(mx[0] - mn[0], 3), "height_studs": round(mx[1] - mn[1], 3),
        "depth_studs": round(mx[2] - mn[2], 3),
        "footprint_studs": {"width": round(mx[0] - mn[0], 3), "depth": round(mx[2] - mn[2], 3)},
        "bounds_min": mn, "bounds_max": mx,
        "part_bounds": {n: {"min": [round(ctx.parts[n].center[i] - ctx.parts[n].size[i] / 2.0, 4) for i in range(3)],
                            "max": [round(ctx.parts[n].center[i] + ctx.parts[n].size[i] / 2.0, 4) for i in range(3)],
                            "size": [round(v, 4) for v in ctx.parts[n].size],
                            "tris": ctx.parts[n].tris,
                            "glow": part_is_glow(ctx.parts[n])} for n in order},
        "checks": checks, "glb": {k: glb_info[k] for k in glb_info if k != "nodes"} if isinstance(glb_info, dict) else glb_info,
        "preview_seconds": round(preview_seconds, 2),
        "timings_s": {"build": round(t_build, 2), "total": round(time.time() - t_start, 2)},
        "files": {"glb": str(glb_path), "clips": str(out_dir / f"{prop_id}.clips.json"),
                  "blend": str(out_dir / f"{prop_id}.blend"),
                  "preview": None if args.no_render else str(preview_path)},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print("ZONEPROP_OK " + json.dumps({k: summary[k] for k in ("prop", "parts", "triangles", "tri_budget", "size_studs")}
                                     | {"glb_ok": glb_info.get("all_have_color0"), "checks_ok": checks["ok"],
                                        "seconds": summary["timings_s"]["total"]}))


if __name__ == "__main__":
    main()
