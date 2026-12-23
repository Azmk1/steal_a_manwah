#!/usr/bin/env python3
"""Headless Blender generator for the Steal a Manhwa Pack static props.

  blender/blender --background --factory-startup --python-exit-code 1 --python propkit/build_prop.py -- \
      --spec propkit/specs/treadmill.json [--out propkit/out] [--previews previews] [--no-render]

Output: <out>/<id>/<id>.glb          static Model GLB (named MeshParts, vertex colours, no Humanoid)
        <out>/<id>/<id>.clips.json   static rest table (parts, sizes, glow flags); clips = []
        <out>/<id>/<id>.blend        Blender source
        <previews>/<id>.png          3/4 Cycles CPU preview
        <out>/<id>/build.json        part list, bounds, triangles, GLB check
"""
import argparse
import json
import sys
import time
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
for p in (str(HERE),):
    if p not in sys.path:
        sys.path.insert(0, p)

from prop_common import (PropCtx, export_glb_objects, inspect_glb, make_mesh_object, model_bounds,  # noqa: E402
                         part_is_glow, render_prop_preview, slug, write_static_rest)
from prop_models import build_prop  # noqa: E402


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Build one static prop from a JSON spec")
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", default=str(HERE / "out"))
    ap.add_argument("--previews", default=str(HERE.parent / "previews"))
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--samples", type=int, default=10)
    ap.add_argument("--res", default="640x520")
    args = ap.parse_args(argv)

    t_start = time.time()
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    prop_id = spec.get("id") or slug(spec.get("name", "prop"))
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
    order = build_prop(ctx)
    for name in order:
        ctx.parts[name].recenter()
    t_build = time.time() - t0

    coll = bpy.data.collections.new("Prop")
    scene.collection.children.link(coll)
    part_objs = [make_mesh_object(ctx.parts[name], ctx.pal, coll) for name in order]
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{prop_id}.blend"))

    glb_path = out_dir / f"{prop_id}.glb"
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
        "static": True, "prop": prop_id, "kind": spec.get("kind"), "name": spec.get("name", prop_id),
        "title": spec.get("title"), "fps": 30, "rest": rest, "clips": [],
        "glowParts": glow_parts,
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

    mn, mx = model_bounds(ctx)
    tris = sum(ctx.parts[n].tris for n in order)
    summary = {
        "prop": prop_id, "kind": spec.get("kind"), "name": spec.get("name", prop_id),
        "title": spec.get("title"), "parts": len(order), "part_names": order, "glow_parts": glow_parts,
        "triangles": tris, "bounds_min": mn, "bounds_max": mx,
        "size_studs": [round(mx[i] - mn[i], 3) for i in range(3)],
        "glb": glb_info, "preview_seconds": round(preview_seconds, 2),
        "timings_s": {"build": round(t_build, 2), "total": round(time.time() - t_start, 2)},
        "files": {"glb": str(glb_path), "clips": str(out_dir / f"{prop_id}.clips.json"),
                  "blend": str(out_dir / f"{prop_id}.blend"),
                  "preview": None if args.no_render else str(preview_path)},
    }
    (out_dir / "build.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print("PROP_OK " + json.dumps({k: summary[k] for k in ("prop", "parts", "triangles", "size_studs")}
                                  | {"glb_ok": glb_info["all_have_color0"], "seconds": summary["timings_s"]["total"]}))


if __name__ == "__main__":
    main()
