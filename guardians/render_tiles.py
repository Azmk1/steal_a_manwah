#!/usr/bin/env python3
"""Render 390x390 transparent tiles of the built guardian models (and a unit for scale).

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python guardians/render_tiles.py -- [--only g1,g6] [--out guardians/tiles] [--samples 12]

Opens guardians/models/<id>/<id>.blend (or units/models/<id>/<id>.blend with --kind unit) in
rest pose, frames the full model with an orthographic 3/4 front camera (azimuth 18 deg, the
character faces Blender +Y) and renders Cycles CPU with key/fill/rim lights and a transparent
film. Pass --fixed-span and --fixed-target-z to lock one camera between a guardian and a unit so
the side-by-side scale comparison is true.
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def look_at(obj, target):
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def around(az_deg, distance, height, target):
    a = math.radians(az_deg)
    return Vector((math.sin(a) * distance, math.cos(a) * distance, height)) + Vector(target)


def make_light(stage, name, loc, target, energy, size, color):
    light = bpy.data.lights.new(name, "AREA")
    light.energy = energy
    light.size = size
    light.color = color
    obj = bpy.data.objects.new(name, light)
    obj.location = loc
    stage.objects.link(obj)
    look_at(obj, target)
    return obj


def render_one(kind, ident, out_root, samples, fixed_span=None, fixed_target_z=None,
               models_root=None, plot_bg=False):
    base = HERE if kind == "guardian" else HERE.parent / "units"
    models_dir = Path(models_root).resolve() if models_root else base / "models"
    blend = models_dir / ident / f"{ident}.blend"
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    rig = bpy.data.objects.get("UnitRig")
    if rig is None:
        raise RuntimeError(f"UnitRig missing in {blend}")
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
    rig.animation_data_clear()
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    scene.frame_set(0)
    bpy.context.view_layer.update()

    pts = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    center = (mn + mx) * 0.5
    # Blender axes: X right, Y front, Z up.
    if fixed_span:
        span = float(fixed_span)
        target = Vector((0.0, 0.0, float(fixed_target_z or span * 0.5)))
    else:
        height = mx.z - mn.z
        width = mx.x - mn.x
        span = max(height + 1.4, width + 1.6)
        target = Vector((center.x * 0.5, center.y * 0.5, max(mn.z + height * 0.5, 0.0)))

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.04
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x = 390
    scene.render.resolution_y = 390
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    world = bpy.data.worlds.new("tile_world")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.50, 0.57, 0.68, 1.0)
    bg.inputs[1].default_value = 0.75
    scene.world = world

    if plot_bg:
        nt = world.node_tree
        for node in list(nt.nodes):
            if node.type not in ("OUTPUT_WORLD",):
                nt.nodes.remove(node)
        out_node = next(n for n in nt.nodes if n.type == "OUTPUT_WORLD")
        bg_cam = nt.nodes.new("ShaderNodeBackground")
        bg_cam.inputs[0].default_value = (0.018, 0.032, 0.075, 1.0)
        bg_cam.inputs[1].default_value = 1.0
        bg_env = nt.nodes.new("ShaderNodeBackground")
        bg_env.inputs[0].default_value = (0.50, 0.57, 0.68, 1.0)
        bg_env.inputs[1].default_value = 0.75
        lp = nt.nodes.new("ShaderNodeLightPath")
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs[0])
        nt.links.new(bg_env.outputs[0], mix.inputs[1])
        nt.links.new(bg_cam.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out_node.inputs[0])
        floor_mesh = bpy.data.meshes.new("PlotFloor")
        floor_mesh.from_pydata([(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [], [(0, 1, 2, 3)])
        floor = bpy.data.objects.new("PlotFloor", floor_mesh)
        scene.collection.objects.link(floor)
        floor_mat = bpy.data.materials.new("PlotFloorMat")
        floor_mat.use_nodes = True
        pbs = floor_mat.node_tree.nodes.get("Principled BSDF")
        pbs.inputs["Base Color"].default_value = (0.028, 0.052, 0.112, 1.0)
        pbs.inputs["Roughness"].default_value = 0.92
        floor.data.materials.append(floor_mat)

    stage = bpy.data.collections.new("TileStage")
    scene.collection.children.link(stage)

    az = 18.0
    cam_data = bpy.data.cameras.new("tile_camera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = span
    cam = bpy.data.objects.new("tile_camera", cam_data)
    stage.objects.link(cam)
    cam.location = around(az, 60.0, 0.0, target)
    look_at(cam, target)
    scene.camera = cam

    dist = max(12.0, span * 1.2)
    for name, daz, elev, energy, size, color in [
        ("key", -35.0, 35.0, 2200.0, 8.0, (1.0, 0.96, 0.90)),
        ("fill", 42.0, 12.0, 800.0, 8.0, (0.82, 0.90, 1.0)),
        ("rim", 155.0, 40.0, 1500.0, 6.0, (0.72, 0.84, 1.0)),
    ]:
        e = math.radians(elev)
        radius = dist * math.cos(e)
        up = dist * math.sin(e)
        loc = around(az + daz, radius, up, target)
        make_light(stage, "tile_" + name, loc, target, energy, size, color)

    out_dir = Path(out_root).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(out_dir / f"{ident}.png")
    bpy.ops.render.render(write_still=True)
    print(f"TILE OK {kind} {ident} span={span:.2f} z={mn.z:.2f}..{mx.z:.2f}")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--kind", default="guardian", choices=["guardian", "unit"])
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default=str(HERE / "tiles"))
    ap.add_argument("--samples", type=int, default=10)
    ap.add_argument("--fixed-span", type=float, default=0.0)
    ap.add_argument("--fixed-target-z", type=float, default=0.0)
    ap.add_argument("--models", default="")
    ap.add_argument("--plot-bg", action="store_true")
    args = ap.parse_args(argv)
    if args.kind == "guardian":
        des = json.loads((HERE / "designs.json").read_text(encoding="utf-8"))
        ids = [g["id"] for g in des["guardians"]]
    else:
        des = json.loads((HERE.parent / "units" / "designs.json").read_text(encoding="utf-8"))
        ids = [c["id"] for c in des["cards"]]
    if args.only:
        want = [x.strip() for x in args.only.split(",") if x.strip()]
        ids = [i for i in ids if i in want]
    for ident in ids:
        render_one(args.kind, ident, args.out, args.samples,
                   args.fixed_span or None, args.fixed_target_z or None,
                   models_root=args.models or None, plot_bg=args.plot_bg)


if __name__ == "__main__":
    main()
