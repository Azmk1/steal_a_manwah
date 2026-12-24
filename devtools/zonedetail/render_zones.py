#!/usr/bin/env python3
"""Render the six zone details from one play camera into promo/zones_v2/.

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python devtools/zonedetail/render_zones.py -- [--only p1] [--samples 8]

Mock render from the real prop lists (devtools/zonedetail/zone_p1.json .. zone_p6.json) and
the saved lane coordinates: ground, road, canyon walls, wall treatment panels, accent lines,
ground treatment, repeat props as blocky proxies in their zone colours, the existing zone
sign (title in plain type), a landmark massing proxy and one unit proxy on the road.
Camera is the same play camera for every zone: lane centre, eye height 7.5 studs above the
lane floor, looking down the lane from the gate toward the landmark. This is not an in-engine
screenshot; there is no Roblox Studio in the cloud chat.
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parent.parent.parent
ZONEDIR = ROOT / "devtools" / "zonedetail"
OUT = ROOT / "promo" / "zones_v2"
CX = -183.5
LANE_Y = 16.2
GATE_Z = {1: 366, 2: 166, 3: -34, 4: -234, 5: -434, 6: -634}
FLOOR = {1: "#4C8FE8", 2: "#805CE0", 3: "#30A684", 4: "#FFA246", 5: "#CEB2FF", 6: "#B03050"}
BACKDROP = {1: "#12346E", 2: "#4C2A96", 3: "#0C685A", 4: "#16244A", 5: "#8462CC", 6: "#58142A"}
LANDMARK_COLORS = {
    1: ("#FFD24A", "#1B2A4A", "#F2E7CE"),
    2: ("#F2E7CE", "#8C2B36", "#1B2A4A"),
    3: ("#FF6A3D", "#1B2A4A", "#00D4FF"),
    4: ("#24213A", "#E8C15A", "#4A7BD6"),
    5: ("#5A5878", "#FFC53D", "#E8C15A"),
    6: ("#1E1A38", "#4A1FC0", "#8B4DFF"),
}


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, hex_color, emit=0.0, rough=0.7):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    lin = tuple(srgb_to_linear(c) for c in hex_rgb(hex_color))
    bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    if emit > 0:
        bsdf.inputs["Emission Color"].default_value = (*lin, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit
    return m


def add_box(name, rx, ry, rz, sx, sy, sz, material, yaw=0.0, bevel=0.0):
    """Box at Roblox coordinates (x, y up, z), size (sx, sy up, sz). Blender: X=x, Y=z, Z=y."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(rx, rz, ry))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (sx, sz, sy)
    if yaw:
        obj.rotation_euler = (0.0, 0.0, math.radians(-yaw))
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 1
    obj.data.materials.append(material)
    return obj


def add_cyl(name, rx, ry, rz, diameter, height, material):
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=diameter * 0.5, depth=height,
                                        location=(rx, rz, ry))
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(material)
    return obj


def add_text(name, body, rx, ry, rz, size, material, yaw=0.0):
    curve = bpy.data.curves.new(name, "FONT")
    curve.body = body
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.size = size
    curve.extrude = 0.01
    obj = bpy.data.objects.new(name, curve)
    bpy.context.scene.collection.objects.link(obj)
    # Stand the text up: local +Z normal faces +Y (toward the camera at +Z Roblox).
    obj.rotation_euler = (math.radians(90.0), 0.0, math.radians(180.0 + yaw))
    obj.location = (rx, rz, ry)
    curve.materials.append(material)
    return obj


def prop_proxy(entry, accent, second):
    key = entry["modelKey"]
    x, y, z, yaw = entry["x"], entry["y"], entry["z"], entry["yaw"]
    dark = mat("dark_" + accent, "#141C30")
    zone = mat("zone_" + accent, accent)
    zone2 = mat("zone2_" + accent, second)
    if key == "bin":
        add_cyl("bin_body", x, y + 1.0, z, 1.3, 2.0, zone)
        add_box("bin_rim", x, y + 2.0, z, 1.5, 0.35, 1.5, dark)
        add_box("bin_accent", x, y + 1.1, z, 1.36, 0.14, 1.36, zone, )
    elif key == "bench":
        w, d = (entry["depth"], entry["width"]) if yaw in (90, 270) else (entry["width"], entry["depth"])
        add_box("bench_base", x, y + 0.25, z, w + 0.1, 0.5, d + 0.1, dark)
        add_box("bench_seat", x, y + 0.75, z, w, 0.35, d, zone)
        back_x = x - (0.55 if yaw == 90 else -0.55 if yaw == 270 else 0.0)
        add_box("bench_back", back_x, y + 1.45, z, 0.28 if yaw in (90, 270) else w, 1.1,
                d if yaw in (90, 270) else 0.28, zone2)
    elif key == "planter":
        add_box("planter_box", x, y + 0.9, z, 1.9, 1.4, 1.9, zone2)
        add_box("planter_rim", x, y + 1.55, z, 2.3, 0.25, 2.3, zone)
        add_box("planter_shrub", x, y + 2.25, z, 1.7, 0.9, 1.7, mat("leaf", "#3F9B4A"))
        add_box("planter_flower", x, y + 2.75, z, 1.0, 0.3, 1.0, zone)
    elif key == "market_crate_stack":
        add_box("crate_a", x, y + 0.8, z, 2.2, 1.5, 2.2, mat("wood", "#B98A55"))
        add_box("crate_b", x - 0.3, y + 2.0, z - 0.2, 1.5, 1.1, 1.5, mat("wood2", "#8E6238"))
        add_box("crate_c", x + 0.6, y + 1.8, z + 0.3, 0.7, 1.2, 1.4, mat("paper", "#F2E7CE"))
        add_box("crate_label", x, y + 1.0, z - 1.15, 1.6, 0.45, 0.12, zone)
    elif key == "market_sandwich_board":
        w, d = (entry["depth"], entry["width"]) if yaw in (90, 270) else (entry["width"], entry["depth"])
        add_box("board_body", x, y + 1.8, z, w * 0.7, 3.4, d * 0.6, mat("board_dark", "#0B1322"))
        nx = 1.0 if yaw == 270 else -1.0 if yaw == 90 else 0.0
        add_box("board_panel", x + nx * d * 0.32, y + 2.0, z, 0.14 if yaw in (90, 270) else w * 0.68, 2.0,
                d * 0.68 if yaw in (90, 270) else 0.14, zone)
        add_box("board_strip", x, y + 3.62, z, w * 0.8, 0.18, d * 0.7, zone)
    elif key == "lamp_post":
        add_cyl("lamp_base", x, y + 0.25, z, 1.1, 0.5, dark)
        add_cyl("lamp_post", x, y + 3.0, z, 0.5, 5.6, mat("navy_lamp", "#2B3652"))
        add_box("lamp_arm", x, y + 5.6, z, 3.2, 0.22, 0.35, dark)
        for dx in (-1.3, 1.3):
            add_box("lamp_head", x + dx, y + 5.85, z, 0.6, 0.55, 0.6, zone)
            add_box("lamp_glow", x + dx, y + 5.55, z, 0.45, 0.18, 0.45, zone, )


def landmark_proxy(zone_id, accent, second):
    x, z = CX, GATE_Z[zone_id] - 146
    y = LANE_Y
    main, dark, trim = LANDMARK_COLORS[zone_id]
    m_main = mat("lm_" + main, main)
    m_dark = mat("lm_" + dark, dark)
    m_trim = mat("lm_" + trim, trim, emit=0.8)
    m_accent = mat("zone_" + accent, accent, emit=1.2)
    if zone_id == 1:
        add_box("lm_base", x, y + 0.7, z, 15.0, 1.4, 8.4, mat("lm_stone", "#C9B9A0"))
        add_box("lm_kiosk", x, y + 4.2, z, 14.2, 5.6, 7.4, m_main)
        add_box("lm_window", x, y + 4.4, z + 3.75, 7.4, 2.8, 0.2, m_dark)
        add_box("lm_awning", x, y + 8.4, z + 3.9, 15.2, 1.0, 2.6, mat("lm_orange", accent))
        add_box("lm_tower", x, y + 13.0, z, 5.0, 9.0, 4.8, mat("lm_navy", "#1B2A4A"))
        add_box("lm_roof", x, y + 18.2, z, 6.2, 1.2, 5.8, m_dark)
        add_box("lm_sign", x, y + 12.0, z + 3.2, 5.2, 5.2, 0.4, mat("lm_paper", "#F2E7CE"), yaw=0)
        add_box("lm_signframe", x, y + 12.0, z + 3.45, 5.8, 5.8, 0.2, m_trim)
        add_box("lm_glow", x, y + 22.0, z, 1.5, 1.5, 1.5, m_accent)
    elif zone_id == 2:
        add_box("lm_base", x, y + 0.8, z, 16.4, 1.6, 8.0, mat("lm_stone2", "#B8B0A0"))
        for sx in (-1, 1):
            add_box("lm_pillar", x + sx * 6.2, y + 8.4, z, 2.6, 15.0, 2.6, m_main)
            add_box("lm_band", x + sx * 6.2, y + 6.0, z, 2.9, 1.0, 2.9, mat("lm_crimson", "#8C2B36"))
            add_box("lm_glow", x + sx * 6.2, y + 12.0, z + 1.4, 0.5, 2.4, 0.2, m_accent)
        add_box("lm_beam", x, y + 16.2, z, 15.0, 1.2, 2.8, m_main)
        add_box("lm_roof", x, y + 18.2, z, 16.0, 2.4, 4.6, m_dark)
        add_box("lm_gate", x, y + 6.0, z, 9.6, 10.4, 0.5, m_dark)
        add_box("lm_clock", x, y + 19.8, z + 2.4, 2.2, 2.2, 0.4, mat("lm_gold", "#E8C15A"))
        add_box("lm_sign", x, y + 11.0, z + 1.6, 8.6, 2.6, 0.4, mat("lm_navy", "#1B2A4A"))
    elif zone_id == 3:
        add_box("lm_pad", x, y + 0.5, z, 13.0, 1.0, 5.31, mat("lm_concrete", "#9CA2AC"))
        for sx in (-4.2, 4.2):
            add_box("lm_post", x + sx, y + 7.0, z, 1.0, 12.0, 1.0, m_main)
        add_box("lm_cross", x, y + 13.2, z, 11.0, 0.8, 1.2, m_dark)
        add_box("lm_sign", x, y + 15.6, z, 9.4, 5.2, 0.5, m_main)
        add_box("lm_signface", x, y + 15.6, z + 0.35, 8.2, 4.0, 0.15, m_dark)
        add_box("lm_glow", x, y + 15.6, z + 0.5, 6.0, 0.5, 0.1, m_trim)
        for i in range(3):
            add_cyl("lm_hoop", x + 1.6 + i * 1.2, y + 1.6, z + 1.8, 1.6, 0.2, m_dark)
        add_box("lm_bike", x - 2.2, y + 1.2, z + 1.8, 2.6, 1.8, 0.6, m_main)
        add_box("lm_vane", x, y + 20.5, z, 0.4, 3.6, 0.4, mat("lm_gold", "#E8C15A"))
        add_box("lm_glowtop", x, y + 22.2, z, 1.1, 1.1, 1.1, m_trim)
    elif zone_id == 4:
        add_box("lm_base", x, y + 0.8, z, 16.0, 1.6, 9.4, m_main)
        add_cyl("lm_basin", x, y + 2.8, z, 11.0, 2.4, mat("lm_darkstone", "#2C2A44"))
        add_cyl("lm_water", x, y + 4.1, z, 9.3, 0.3, mat("lm_blue", "#4A7BD6"))
        add_cyl("lm_stem", x, y + 6.8, z, 2.0, 5.2, m_dark)
        add_cyl("lm_bowl", x, y + 9.7, z, 5.2, 1.2, m_main)
        add_box("lm_finial", x, y + 12.0, z, 1.4, 3.2, 1.4, mat("lm_gold", "#E8C15A"))
        add_box("lm_glow", x, y + 13.8, z + 0.2, 1.1, 1.1, 1.1, m_trim)
        for sx in (-1, 1):
            add_box("lm_brazier", x + sx * 4.0, y + 5.6, z + 3.6, 1.0, 2.4, 1.0, m_dark)
            add_box("lm_flame", x + sx * 4.0, y + 7.2, z + 3.6, 0.7, 0.9, 0.7, m_accent)
    elif zone_id == 5:
        add_box("lm_base", x, y + 1.0, z, 16.0, 2.0, 8.4, m_main)
        for sx in (-1, 1):
            add_box("lm_pier", x + sx * 5.6, y + 10.2, z, 3.2, 16.4, 3.4, m_main)
            add_box("lm_band", x + sx * 5.6, y + 12.0, z, 3.5, 1.0, 3.7, mat("lm_gold", "#FFC53D"))
            add_box("lm_rune", x + sx * 5.6, y + 15.0, z + 1.8, 0.8, 5.0, 0.2, m_accent)
        add_box("lm_top", x, y + 20.6, z, 15.6, 3.2, 4.6, m_main)
        add_box("lm_door", x, y + 7.0, z + 0.4, 7.6, 11.0, 1.0, m_dark)
        add_box("lm_key", x, y + 18.6, z + 2.4, 1.8, 1.8, 0.6, mat("lm_gold", "#FFC53D"))
        add_cyl("lm_crystal", x, y + 23.6, z, 2.2, 3.2, m_trim)
        add_box("lm_glow", x, y + 23.6, z, 3.0, 0.5, 3.0, m_accent)
    else:
        add_box("lm_base", x, y + 1.0, z, 16.2, 2.0, 7.6, m_main)
        for sx in (-1, 1):
            add_box("lm_pillar", x + sx * 6.2, y + 8.0, z, 2.2, 14.0, 2.4, m_main)
            add_box("lm_beam", x + sx * 3.0, y + 15.8, z, 8.0, 1.4, 1.8, m_main, yaw=sx * 18)
            add_box("lm_shard", x + sx * 7.8, y + 4.0, z + 1.4, 0.8, 4.0, 0.8, m_dark)
            add_box("lm_glow", x + sx * 6.2, y + 9.0, z + 1.3, 0.5, 5.0, 0.2, m_accent)
        add_box("lm_portal", x, y + 9.7, z + 0.2, 8.56, 16.9, 0.4, m_dark)
        add_box("lm_portalglow", x, y + 9.7, z + 0.5, 6.8, 14.4, 0.2, m_trim)
        add_box("lm_keystone", x, y + 17.2, z + 0.6, 2.4, 2.4, 1.2, m_accent, yaw=45)


def render_zone(zone_id, samples):
    data = json.loads((ZONEDIR / f"zone_{zone_id}.json").read_text(encoding="utf-8"))
    zone = data["zone"]
    gz = GATE_Z[zone]
    accent = data["accent"]
    second = data["second"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    m_floor = mat("floor", FLOOR[zone], rough=0.9)
    m_back = mat("backdrop", BACKDROP[zone])
    m_road = mat("road", "#D6E8FF", rough=0.85)
    m_ground = mat("ground_" + accent, accent)
    m_second = mat("second_" + accent, second)
    m_neon = mat("neon_" + accent, accent, emit=3.0)
    m_wall = mat("wallpanel_" + accent, accent)

    # Ground, road, canyon walls.
    add_box("ground", CX, LANE_Y - 0.1, gz - 89, 162.0, 0.2, 204.0, m_floor)
    add_box("road", CX, LANE_Y, gz - 89, 34.0, 0.1, 198.0, m_road)
    for sx in (-1, 1):
        add_box("canyon", CX + sx * 81.4, LANE_Y + 12.0, gz - 89, 0.8, 24.0, 196.0, m_back)

    # Treatment parts from the prop list.
    for part in data["treatment"]:
        if part["role"] == "light":
            continue
        color = part["color"]
        if part["role"] == "accent":
            m = mat("neon_" + color, color, emit=3.0)
        elif part["role"] == "wall":
            m = mat("wall_" + color, color, emit=0.35)
        else:
            m = mat("ground_" + color, color)
        add_box(part["name"], part["x"], part["y"], part["z"],
                part["size"][0], part["size"][1] + 0.02, part["size"][2], m)

    # Existing 0.32.0 zone props: sign with plain-text title, bin, bench, planter.
    sign_x, sign_z = -205.0, gz - 8.0
    add_box("old_sign_base", sign_x, LANE_Y + 0.65, sign_z, 3.9, 1.3, 1.3, mat("navy_sign", "#1B2A4A"))
    add_box("old_sign_frame", sign_x, LANE_Y + 3.5, sign_z, 4.4, 4.2, 0.58, mat("steel", "#8E9AAC"))
    add_box("old_sign_panel", sign_x, LANE_Y + 3.98, sign_z + 0.32, 3.6, 2.1, 0.14,
            mat("panel_dark", "#0B1322"))
    add_box("old_sign_accent", sign_x, LANE_Y + 5.72, sign_z + 0.34, 4.6, 0.16, 0.16, m_neon)
    title = data["manhwa"]
    add_text("sign_title", title, sign_x, LANE_Y + 4.0, sign_z + 0.52, 0.46,
             mat("title_text", "#F4F8FF"), yaw=0.0)
    add_cyl("old_bin", -224.0, LANE_Y + 1.1, gz - 42.0, 1.3, 2.2, mat("old_bin", accent))
    add_box("old_bench", -140.0, LANE_Y + 0.8, gz - 52.0, 1.3, 1.6, 3.6, mat("old_bench", accent))
    add_box("old_planter", -140.0, LANE_Y + 1.2, gz - 150.0, 2.2, 2.4, 2.2, mat("old_planter", accent))
    add_box("old_planter_top", -140.0, LANE_Y + 2.7, gz - 150.0, 1.6, 0.7, 1.6, mat("leaf", "#3F9B4A"))

    # New repeat props.
    for entry in data["repeatProps"]:
        prop_proxy(entry, accent, second)

    # Landmark massing proxy.
    landmark_proxy(zone, accent, second)

    # One unit / player proxy on the road to check that nothing hides a 5.46-stud figure.
    ux, uz = CX, gz - 62.0
    m_unit = mat("unit_body", "#E8F2FF")
    m_unit2 = mat("unit_trim", "#F2B93B", emit=0.3)
    for sx in (-0.45, 0.45):
        add_box("unit_leg", ux + sx, LANE_Y + 1.2, uz, 0.7, 2.4, 0.8, m_unit)
    add_box("unit_torso", ux, LANE_Y + 3.3, uz, 2.0, 2.0, 1.0, m_unit)
    add_box("unit_head", ux, LANE_Y + 4.95, uz, 1.0, 1.0, 1.0, m_unit)
    add_box("unit_band", ux, LANE_Y + 3.1, uz + 0.52, 2.05, 0.35, 0.12, m_unit2)

    # Play camera: same relative position for every zone.
    cam_data = bpy.data.cameras.new("play_camera")
    cam_data.lens = 16.0
    cam = bpy.data.objects.new("play_camera", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (CX, gz + 8.0, LANE_Y + 7.5)
    target = Vector((CX, gz - 100.0, LANE_Y + 4.5))
    direction = target - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    # Sun and sky.
    sun_data = bpy.data.lights.new("sun", "SUN")
    sun_data.energy = 2.2
    sun_data.angle = math.radians(4)
    sun = bpy.data.objects.new("sun", sun_data)
    scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(-50), 0.0, math.radians(25))
    fill_data = bpy.data.lights.new("fill", "SUN")
    fill_data.energy = 1.1
    fill = bpy.data.objects.new("fill", fill_data)
    scene.collection.objects.link(fill)
    fill.rotation_euler = (math.radians(-45), 0.0, math.radians(205))
    world = bpy.data.worlds.new("zone_world")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.62, 0.76, 0.96, 1.0)
    bg.inputs[1].default_value = 0.5
    scene.world = world

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.06
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    OUT.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(OUT / f"{zone_id}.png")
    bpy.ops.render.render(write_still=True)
    print(f"ZONE RENDER OK {zone_id} -> {scene.render.filepath}")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--samples", type=int, default=10)
    args = ap.parse_args(argv)
    ids = [x.strip() for x in args.only.split(",") if x.strip()] or [f"p{i}" for i in range(1, 7)]
    for zone_id in ids:
        render_zone(zone_id, args.samples)


if __name__ == "__main__":
    main()
