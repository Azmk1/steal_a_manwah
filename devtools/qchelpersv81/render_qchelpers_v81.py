#!/usr/bin/env python3
"""render_qchelpers_v81.py - software renders (Blender Cycles CPU) for the Helper QC pass V81.

SOFTWARE RENDER ONLY - not Roblox Studio screenshots. Each frame shows one helper next to a
standard R15 dummy at the same camera distance, from the front and from the side. Before frames
use the live rig rows from Place1.rbxl (devtools/qchelpersv81/render_scene.json "before"); after
frames use the target R15 rows from QcHelpersV81.luau ("after"). The helper body parts and the
accessory-bearing hosts are drawn as boxes from the real rig rows (size / centre) with the
propkit spec colours; the R15 dummy is the standard R15 rig in neutral grey.

Run inside Blender from the repo root:
  blender/blender --background --factory-startup --python-exit-code 1 \
      --python devtools/qchelpersv81/render_qchelpers_v81.py -- --raw /tmp/qchelpers_raw --samples 8
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
W, H = 800, 800


def hex_to_rgb(h):
    h = h.lstrip("#")
    return int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0


def material(name, hex_color, rough=0.62):
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    r, g, b = hex_to_rgb(hex_color)
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = rough
    return mat


def add_box(name, size, center, mat, parent_collection):
    """Roblox studs -> Blender: x right, y = -z (face at +Y), z up = y."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(center[0], -center[2], center[1]))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    return obj


def part_material(part, colors):
    n = part
    if n == "Head":
        return colors["skin"]
    if n.startswith("LeftHand") or n.startswith("RightHand"):
        return colors["skin"]
    if n in ("UpperTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm"):
        return colors["body"]
    if n in ("LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"):
        return colors["pants"]
    if n in ("LeftFoot", "RightFoot"):
        return colors["shoes"]
    return colors["body"]


def build_character(rig, colors, x_offset, z_offset, prefix):
    for idx, row in enumerate(rig):
        name = row["name"]
        if name == "HumanoidRootPart":
            continue
        # R15 limb boxes overlap at the joints; give every box a tiny depth step so coplanar
        # front faces never z-fight (0.002 studs per part, invisible).
        side_step = (idx % 5) * 0.002
        c = [row["center"][0] + x_offset + side_step, row["center"][1], row["center"][2] + z_offset + idx * 0.002]
        add_box(f"{prefix}_{name}", row["size"], c, material(f"{prefix}_{part_material(name, colors)}", part_material(name, colors)), None)
        if name == "Head":
            # simple hair cap proxy for the head-hosted accessory; wraps the head top and sides
            hs = row["size"]
            cap = [hs[0] * 1.035, hs[1] * 0.38, hs[2] * 1.035]
            cc = [c[0], c[1] + hs[1] / 2 - cap[1] / 2 + 0.005, c[2] + 0.004]
            add_box(f"{prefix}_Acc_Head_Hair", cap, cc, material(f"{prefix}_{colors['hair']}", colors["hair"]), None)
            # face panel proxy on the front (-Z in Roblox = +Y in Blender), 0.02 studs proud of the hair
            face = [hs[0] * 0.62, hs[1] * 0.26, 0.03]
            fc = [c[0], c[1] - hs[1] * 0.06, c[2] - hs[2] * 0.52 - 0.02]
            add_box(f"{prefix}_Acc_Head_Face", face, fc, material(f"{prefix}_{colors['skin']}", colors["skin"], 0.5), None)
        if name == "LowerTorso":
            hs = row["size"]
            band = [hs[0] * 1.015, hs[1] * 0.26, hs[2] * 1.015]
            bc = [c[0], c[1] + hs[1] * 0.30, c[2] + 0.002]
            add_box(f"{prefix}_Acc_LowerTorso_Trim", band, bc, material(f"{prefix}_{colors['trim']}", colors["trim"]), None)


def setup_scene(samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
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
    scene.view_settings.view_transform = "AgX"
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = (0.025, 0.055, 0.10, 1.0)
        bg.inputs["Strength"].default_value = 0.35
    scene.world = world

    # ground
    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, -0.01))
    ground = bpy.context.active_object
    ground.data.materials.append(material("ground", "#16263d", 0.8))

    def light(name, kind, loc, energy, color=(1, 1, 1), size=6.0):
        data = bpy.data.lights.new(name, kind)
        data.energy = energy
        data.color = color
        if kind == "AREA":
            data.size = size
        obj = bpy.data.objects.new(name, data)
        obj.location = loc
        scene.collection.objects.link(obj)
        direction = Vector((0.0, 0.0, 2.7)) - obj.location
        obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return obj

    light("Key", "AREA", (4.0, 6.0, 8.0), 520, (1.0, 0.96, 0.9), 6.0)
    light("Fill", "AREA", (-5.0, 5.0, 5.0), 210, (0.72, 0.84, 1.0), 7.0)
    light("Rim", "AREA", (0.0, -6.0, 7.0), 170, (0.65, 0.85, 1.0), 5.0)

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 8.2
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    return scene, cam


def aim(cam, loc, target=(0.0, 0.0, 2.75)):
    cam.location = loc
    direction = Vector(target) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def main():
    raw_args = sys.argv
    argv = raw_args[raw_args.index("--") + 1:] if "--" in raw_args else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--scene", default=str(HERE / "render_scene.json"))
    parser.add_argument("--raw", default="/tmp/qchelpers_raw")
    parser.add_argument("--samples", type=int, default=6)
    parser.add_argument("--only", default="")
    args = parser.parse_args(argv)
    scene_data = json.loads(Path(args.scene).read_text(encoding="utf-8"))
    out = Path(args.raw)
    out.mkdir(parents=True, exist_ok=True)
    only = {x.strip() for x in args.only.split(",") if x.strip()}

    frames = 0
    for helper in scene_data["helpers"]:
        hid = helper["id"]
        if only and hid not in only:
            continue
        for tag in ("before", "after"):
            rig = helper[tag]
            # front view: side by side along X; side view: side by side along Z so both stay visible
            # at the same camera distance (camera never changes distance or ortho scale).
            for view, loc, hoff, roff in (
                ("front", (0.0, 14.0, 2.75), (-2.05, 0.0), (2.05, 0.0)),
                ("side", (14.0, 0.0, 2.75), (0.0, 2.05), (0.0, -2.05)),
            ):
                scene, cam = setup_scene(args.samples)
                build_character(rig, helper["colors"], hoff[0], hoff[1], hid)
                build_character(scene_data["r15Rig"], scene_data["r15Colors"], roff[0], roff[1], "R15")
                aim(cam, loc)
                scene.render.filepath = str(out / f"{hid}_{tag}_{view}.png")
                bpy.ops.render.render(write_still=True)
                frames += 1
                print("RENDERED", scene.render.filepath)
    print(f"RENDER DONE frames={frames}")


if __name__ == "__main__":
    main()
