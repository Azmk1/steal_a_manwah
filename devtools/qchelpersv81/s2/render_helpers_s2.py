#!/usr/bin/env python3
"""render_helpers_s2.py - Helper QC stage 2 reference sheets (Blender Cycles CPU software renders).

SOFTWARE RENDER ONLY - not Roblox Studio screenshots. For each of the 3 real helpers it renders
three views (front, side, 3/4) next to the standard R15 dummy at the same camera:
  before : the live chibi helper rig rows (devtools/qchelpersv81/render_scene.json "before")
           drawn as box proxies with the propkit spec colours;
  after  : the built stage 2 model (.blend: standard R15 body + welded accessories) opened in
           rest pose next to the same R15 dummy proxy.

Run inside Blender from the repo root:
  blender/blender --background --factory-startup --python-exit-code 1 \
      --python devtools/qchelpersv81/s2/render_helpers_s2.py -- --raw ../logs/s2_raw --samples 8
"""
import argparse
import importlib.util
import json
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent.parent
W, H = 800, 800


def load_base_renderer():
    path = REPO / "devtools" / "qchelpersv81" / "render_qchelpers_v81.py"
    spec = importlib.util.spec_from_file_location("render_qchelpers_v81", path)
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(mod)
    mod.REPO = REPO
    return mod


VIEWS = (
    ("front", (0.0, 14.0, 2.75)),
    ("side", (14.0, 0.0, 2.75)),
    ("three_quarter", (9.9, 9.9, 3.0)),
)
OFFSETS = {"front": ((-2.05, 0.0), (2.05, 0.0)), "side": ((0.0, 2.05), (0.0, -2.05)), "three_quarter": ((-2.05, 0.0), (2.05, 0.0))}


def add_dummy(base, scene_data, view, prefix="R15"):
    hoff, roff = OFFSETS[view]
    base.build_character(scene_data["r15Rig"], scene_data["r15Colors"], roff[0], roff[1], prefix + "_dummy")


def render_before(base, scene_data, helper, out, view, samples):
    hid = helper["id"]
    hoff, roff = OFFSETS[view]
    scene, cam = base.setup_scene(samples)
    base.build_character(helper["before"], helper["colors"], hoff[0], hoff[1], hid)
    base.build_character(scene_data["r15Rig"], scene_data["r15Colors"], roff[0], roff[1], "R15")
    base.aim(cam, VIEWS_DICT[view])
    scene.render.filepath = str(out / f"{hid}_before_{view}.png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)


def render_after(base, scene_data, hid, out, view, samples):
    blend = HERE / "models" / hid / f"{hid}.blend"
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    rig = bpy.data.objects.get("UnitRig")
    if rig is None:
        raise RuntimeError(f"UnitRig missing in {blend}")
    rig.animation_data_clear()
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    scene.frame_set(0)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 2
    scene.cycles.diffuse_bounces = 1
    scene.render.resolution_x = W
    scene.render.resolution_y = H
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    try:
        scene.view_settings.view_transform = "AgX"
    except Exception:
        pass
    world = bpy.data.worlds.new("WorldS2")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = (0.025, 0.055, 0.10, 1.0)
        bg.inputs["Strength"].default_value = 0.35
    scene.world = world
    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, -0.01))
    ground = bpy.context.active_object
    ground.data.materials.append(base.material("ground_s2", "#16263d", 0.8))
    hoff, roff = OFFSETS[view]
    rig.location.x += hoff[0]
    rig.location.y += -hoff[1]
    for name, loc, energy, color, size in (
        ("Key", (4.0, 6.0, 8.0), 520, (1.0, 0.96, 0.9), 6.0),
        ("Fill", (-5.0, 5.0, 5.0), 210, (0.72, 0.84, 1.0), 7.0),
        ("Rim", (0.0, -6.0, 7.0), 170, (0.65, 0.85, 1.0), 5.0),
    ):
        data = bpy.data.lights.new(name, "AREA")
        data.energy = energy
        data.color = color
        data.size = size
        obj = bpy.data.objects.new(name, data)
        obj.location = loc
        scene.collection.objects.link(obj)
        obj.rotation_euler = (Vector((0.0, 0.0, 2.75)) - obj.location).to_track_quat("-Z", "Y").to_euler()
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 8.2
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    add_dummy(base, scene_data, view, prefix="R15")
    base.aim(cam, VIEWS_DICT[view])
    scene.render.filepath = str(out / f"{hid}_after_{view}.png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)


VIEWS_DICT = {name: loc for name, loc in VIEWS}


def main():
    raw_args = sys.argv
    argv = raw_args[raw_args.index("--") + 1:] if "--" in raw_args else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--scene", default=str(REPO / "devtools" / "qchelpersv81" / "render_scene.json"))
    parser.add_argument("--raw", required=True)
    parser.add_argument("--samples", type=int, default=8)
    parser.add_argument("--only", default="")
    parser.add_argument("--tags", default="before,after")
    args = parser.parse_args(argv)
    scene_data = json.loads(Path(args.scene).read_text(encoding="utf-8"))
    out = Path(args.raw).resolve()
    out.mkdir(parents=True, exist_ok=True)
    only = {x.strip() for x in args.only.split(",") if x.strip()}
    tags = {x.strip() for x in args.tags.split(",") if x.strip()}
    base = load_base_renderer()
    frames = 0
    for helper in scene_data["helpers"]:
        hid = helper["id"]
        if only and hid not in only:
            continue
        for tag in ("before", "after"):
            if tag not in tags:
                continue
            for view, _loc in VIEWS:
                if tag == "before":
                    render_before(base, scene_data, helper, out, view, args.samples)
                else:
                    render_after(base, scene_data, hid, out, view, args.samples)
                frames += 1
    print(f"RENDER S2 DONE frames={frames}")


if __name__ == "__main__":
    main()
