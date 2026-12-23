"""Blender-side view renderer for the zone prop reference sheets.

Runs inside headless Blender (4.5 LTS). It opens the built .blend of one prop, renders four
orthographic views (front, 3/4, side, back) at one shared scale on a transparent background,
and writes metrics.json with the measured bounding box, triangles and the ground/top rows.

  blender --background --factory-startup --python-exit-code 1 \
      --python zoneprops/render_sheet_views.py -- \
      --blend zoneprops/out/zone_sign_p1/zone_sign_p1.blend --out zoneprops/out/zone_sign_p1/views \
      --id zone_sign_p1 [--size 336x420] [--samples 10] [--elevation 0]

The prop front faces Blender +Y (Roblox -Z maps to Blender +Y), so the front camera sits on +Y,
the 3/4 camera at azimuth 38 degrees from +Y toward +X, the side camera on +X and the back camera
on -Y. Upright props use elevation 0 so the ground line (y = 0) is one straight row across every
tile; a flat floor plate (the safe zone emblem) passes --elevation 52 so its shape reads. Lights
orbit with the camera.
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

VIEWS = [("front", 0.0), ("three_quarter", 38.0), ("side", 90.0), ("back", 180.0)]
MARGIN = 1.10
TILE_W, TILE_H = 336, 420


def rnd(value, digits=3):
    return round(float(value), digits)


def look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def payload_dir(azimuth_deg, elev_deg, distance, centre):
    a = math.radians(azimuth_deg)
    e = math.radians(elev_deg)
    return Vector((centre.x + distance * math.cos(e) * math.sin(a),
                   centre.y + distance * math.cos(e) * math.cos(a),
                   centre.z + distance * math.sin(e)))


def make_light(stage, name, loc, target, energy, size, color):
    light = bpy.data.lights.new(name, "AREA")
    light.energy = energy
    light.size = size
    light.color = color
    obj = bpy.data.objects.new(name, light)
    stage.objects.link(obj)
    obj.location = loc
    look_at(obj, target)
    return obj


def aim_lights(lights, azimuth_deg, radius, centre):
    specs = [
        ("key", 34.0, 42.0, 245.0, 3.4, (1.0, 0.96, 0.90)),
        ("fill", -52.0, 24.0, 85.0, 3.6, (0.82, 0.90, 1.0)),
        ("rim", 156.0, 48.0, 150.0, 3.0, (0.74, 0.86, 1.0)),
    ]
    for light, (tag, d_az, elev, energy, size, color) in zip(lights, specs):
        a = math.radians(azimuth_deg + d_az)
        e = math.radians(elev)
        d = radius * 3.0
        pos = Vector((centre.x + d * math.cos(e) * math.sin(a),
                      centre.y + d * math.cos(e) * math.cos(a),
                      centre.z + d * math.sin(e)))
        light.location = pos
        light.data.energy = energy * radius * radius
        light.data.size = size * radius
        light.data.color = color
        look_at(light, centre)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Render the four reference-sheet views of one zone prop")
    ap.add_argument("--blend", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--id", required=True)
    ap.add_argument("--size", default=f"{TILE_W}x{TILE_H}")
    ap.add_argument("--samples", type=int, default=10)
    ap.add_argument("--elevation", type=float, default=0.0)
    ap.add_argument("--no-render", action="store_true")
    args = ap.parse_args(argv)

    width_px, height_px = (int(v) for v in args.size.lower().split("x"))
    aspect = width_px / float(height_px)
    out_dir = Path(args.out).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    elev = math.radians(args.elevation)

    bpy.ops.wm.open_mainfile(filepath=str(Path(args.blend).resolve()))
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    part_objs = [o for o in scene.objects if o.type == "MESH"]
    if not part_objs:
        raise RuntimeError(f"{args.id}: no mesh objects in {args.blend}")
    bpy.context.view_layer.update()

    pts = [o.matrix_world @ v.co for o in part_objs for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    centre = (mn + mx) * 0.5
    radius = max(0.6, (mx - mn).length * 0.5)

    tris = 0
    for o in part_objs:
        for poly in o.data.polygons:
            tris += len(poly.vertices) - 2

    # One orthographic vertical span that fits every view with the same scale.
    span = 0.0
    for _, azimuth in VIEWS:
        a = math.radians(azimuth)
        right = Vector((math.cos(a), -math.sin(a), 0.0))
        up = Vector((-math.sin(a) * math.sin(elev), -math.cos(a) * math.sin(elev), math.cos(elev)))
        h = [(p - centre).dot(right) for p in pts]
        v = [(p - centre).dot(up) for p in pts]
        span = max(span, 2.0 * max(abs(min(v)), abs(max(v))), 2.0 * max(abs(min(h)), abs(max(h))) / aspect)
    span *= MARGIN

    # ---- studio
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = args.samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x, scene.render.resolution_y = width_px, height_px
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    for vt, look in (("AgX", "AgX - Medium High Contrast"), ("AgX", "Medium High Contrast"), ("Standard", "None")):
        try:
            scene.view_settings.view_transform = vt
            scene.view_settings.look = look
            break
        except Exception:
            continue

    world = bpy.data.worlds.new("zoneprops_sheet_world")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.50, 0.57, 0.68, 1.0)
    bg.inputs[1].default_value = 0.75
    scene.world = world

    stage = bpy.data.collections.new("SheetViewsStage")
    scene.collection.children.link(stage)
    cam_data = bpy.data.cameras.new("sheet_cam")
    cam_data.type = "ORTHO"
    cam_data.sensor_fit = "VERTICAL"
    cam_data.ortho_scale = span
    cam_data.clip_start = 0.1
    cam_data.clip_end = 400.0
    cam = bpy.data.objects.new("sheet_cam", cam_data)
    stage.objects.link(cam)
    scene.camera = cam
    lights = [make_light(stage, f"sheet_{tag}", (0, 0, 5), centre, 10.0, 2.0, (1, 1, 1))
              for tag in ("key", "fill", "rim")]

    distance = max(40.0, radius * 8.0)
    pps = height_px / span
    # ground row: the floor point under the model centre (exact for elevation 0, where z=0 is a row)
    floor_v = (-centre.z) * math.cos(elev)
    metrics = {
        "id": args.id,
        "parts": len(part_objs),
        "part_names": [o.name for o in part_objs],
        "triangles": tris,
        "bbox_min": [rnd(v) for v in mn],
        "bbox_max": [rnd(v) for v in mx],
        "size_studs": [rnd(mx.x - mn.x), rnd(mx.z - mn.z), rnd(mx.y - mn.y)],
        "tile": {"width": width_px, "height": height_px},
        "elevation_deg": rnd(args.elevation, 1),
        "ortho_span_studs": rnd(span),
        "pixels_per_stud": rnd(pps, 4),
        "ground_y_px": rnd(height_px / 2.0 - floor_v * pps, 2),
        "top_y_px": rnd(height_px / 2.0 - (mx.z - centre.z) * math.cos(elev) * pps, 2),
        "ruler": abs(args.elevation) < 1e-6,
        "views": {},
    }

    for view_name, azimuth in VIEWS:
        cam.location = payload_dir(azimuth, args.elevation, distance, centre)
        look_at(cam, centre)
        aim_lights(lights, azimuth, radius, centre)
        rel_path = f"{view_name}.png"
        metrics["views"][view_name] = rel_path
        if args.no_render:
            continue
        scene.render.filepath = str(out_dir / rel_path)
        bpy.ops.render.render(write_still=True)

    (out_dir / "metrics.json").write_text(json.dumps(metrics, indent=2) + "\n", encoding="utf-8")
    print("SHEET_VIEWS_OK " + json.dumps({"id": args.id, "triangles": tris, "size": metrics["size_studs"],
                                          "ortho_span": metrics["ortho_span_studs"], "out": str(out_dir)}))


if __name__ == "__main__":
    main()
