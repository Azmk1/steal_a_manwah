#!/usr/bin/env python3
"""Headless Blender generator for the six zone landmark models of Steal a Manhwa Pack.

  blender/blender --background --factory-startup --python-exit-code 1 --python landmarks/build_landmark.py -- \
      --spec landmarks/specs/p1.json [--out landmarks/out] [--previews landmarks/previews] [--no-render]

Reuses the prop kit pipeline (propkit/prop_common.py, propkit/prop_models.py): named MeshParts,
one white material with COLOR_0 vertex colours, Neon glow parts, 1 unit = 1 stud, origin = ground
centre, front = -Z. Output:
  <out>/<id>/<id>.glb          static Model GLB
  <out>/<id>/<id>.clips.json   static rest table (parts, sizes, glow flags); clips = []
  <out>/<id>/<id>.blend        Blender source
  <previews>/<id>.png          3/4 Cycles CPU preview
  <out>/<id>/build.json        part list, bounds, triangles, checks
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
from landmark_models import build_landmark, validate_landmark  # noqa: E402


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Build one zone landmark from a JSON spec")
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", default=str(HERE / "out"))
    ap.add_argument("--previews", default=str(HERE / "previews"))
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--samples", type=int, default=16)
    ap.add_argument("--res", default="640x520")
    args = ap.parse_args(argv)

    t_start = time.time()
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    lm_id = spec.get("id") or slug(spec.get("name", "landmark"))
    out_dir = Path(args.out).resolve() / lm_id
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
    order = build_landmark(ctx)
    for name in order:
        ctx.parts[name].recenter()
    t_build = time.time() - t0

    mn, mx = model_bounds(ctx)
    checks = validate_landmark(lm_id, ctx, order, mn, mx)
    if not checks["ok"]:
        raise SystemExit(f"LANDMARK_CHECK_FAILED {lm_id}: " + "; ".join(checks["errors"]))

    coll = bpy.data.collections.new("Landmark")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[name], ctx.pal, coll) for name in order]
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{lm_id}.blend"))

    glb_path = out_dir / f"{lm_id}.glb"
    export_glb_objects(glb_path, part_objs, ctx.pal, None)
    glb_info = inspect_glb(glb_path, order)

    rest = write_static_rest(ctx.parts, order)
    glow_parts = []
    for name in order:
        if part_is_glow(ctx.parts[name]):
            rest[name]["material"] = "Neon"
            rest[name]["transparency"] = 0.0
            glow_parts.append(name)
    payload = {
        "static": True, "prop": lm_id, "kind": spec.get("kind"), "zone": spec.get("zone"),
        "name": spec.get("name", lm_id), "title": spec.get("title"), "fps": 30, "rest": rest,
        "clips": [], "glowParts": glow_parts,
        "files": {"glb": str(glb_path), "blend": str(out_dir / f"{lm_id}.blend")},
    }
    (out_dir / f"{lm_id}.clips.json").write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")

    preview_seconds = 0.0
    preview_path = preview_dir / f"{lm_id}.png"
    if not args.no_render:
        t0 = time.time()
        render_prop_preview(scene, part_objs, str(preview_path), colors.get("floor", "#3A4658"),
                            colors.get("backdrop", "#202B40"), samples=args.samples, res=(rx, ry),
                            direction=tuple(spec.get("previewDir") or (0.80, 1.42, 0.45)))
        preview_seconds = time.time() - t0

    tris = sum(ctx.parts[n].tris for n in order)
    summary = {
        "landmark": lm_id, "zone": spec.get("zone"), "kind": spec.get("kind"),
        "name": spec.get("name", lm_id), "title": spec.get("title"),
        "parts": len(order), "part_names": order, "glow_parts": glow_parts,
        "triangles": tris, "bounds_min": mn, "bounds_max": mx,
        "size_studs": [round(mx[i] - mn[i], 3) for i in range(3)],
        "footprint_studs": {"width": round(mx[0] - mn[0], 3), "depth": round(mx[2] - mn[2], 3)},
        "height_studs": round(mx[1] - mn[1], 3),
        "part_bounds": {n: {"min": [round(ctx.parts[n].center[i] - ctx.parts[n].size[i] / 2.0, 4) for i in range(3)],
                            "max": [round(ctx.parts[n].center[i] + ctx.parts[n].size[i] / 2.0, 4) for i in range(3)],
                            "size": [round(v, 4) for v in ctx.parts[n].size],
                            "glow": part_is_glow(ctx.parts[n])} for n in order},
        "checks": checks, "glb": glb_info, "preview_seconds": round(preview_seconds, 2),
        "timings_s": {"build": round(t_build, 2), "total": round(time.time() - t_start, 2)},
        "files": {"glb": str(glb_path), "clips": str(out_dir / f"{lm_id}.clips.json"),
                  "blend": str(out_dir / f"{lm_id}.blend"),
                  "preview": None if args.no_render else str(preview_path)},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print("LANDMARK_OK " + json.dumps({k: summary[k] for k in ("landmark", "parts", "triangles", "size_studs")}
                                       | {"glb_ok": glb_info["all_have_color0"], "checks_ok": checks["ok"],
                                          "seconds": summary["timings_s"]["total"]}))


if __name__ == "__main__":
    main()
