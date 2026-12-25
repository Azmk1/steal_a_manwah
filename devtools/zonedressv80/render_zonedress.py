#!/usr/bin/env python3
"""render_zonedress.py - Blender Cycles prototype renders for the ZoneDress V80 pass.

Run from the repo root with the repo Blender 4.5:
  blender --background --factory-startup --python devtools/zonedressv80/render_zonedress.py -- \
      [--samples 24] [--only p1] [--mode all|phone|overview]

Reads devtools/zonedressv80/render_dump.json (export_render_dump.luau) and zonedress_v80.json,
writes raw renders to promo/zonedress_v80/_raw/:
  phone_p{1..6}.png           390x844 after (zone dressed, R15 dummy in the lane)
  overview_before_p{1..6}.png 760x380 before (0.81.0, R15 dummy at the same spot)
  overview_after_p{1..6}.png  760x380 after  (0.82.0, R15 dummy at the same spot)
compose_zonedress.py turns these into the final promo boards. Prototypes only, not Studio shots.
"""

import json
import math
import os
import sys
import time

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT_DIR = os.path.join(ROOT, "promo", "zonedress_v80", "_raw")
TEX_DIR = os.path.join(ROOT, "terrain_v78", "textures")

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default=None):
    if name in argv:
        i = argv.index(name)
        if i + 1 < len(argv):
            return argv[i + 1]
    return default


SAMPLES = int(arg("--samples", "24"))
ONLY = arg("--only", None)
MODE = arg("--mode", "all")

with open(os.path.join(HERE, "render_dump.json"), "r", encoding="utf-8") as f:
    DUMP = json.load(f)
with open(os.path.join(HERE, "zonedress_v80.json"), "r", encoding="utf-8") as f:
    SPEC = json.load(f)
with open(os.path.join(ROOT, "terrain_v78", "textures", "asset_ids.json"), "r", encoding="utf-8") as f:
    ASSET_FILE = json.load(f)

ASSET_BY_URI = {}
for key, t in ASSET_FILE["textures"].items():
    uri = t["rbxassetid"]
    if not uri.startswith("rbxassetid://"):
        uri = "rbxassetid://" + uri
    ASSET_BY_URI[uri] = key

ATMOS = None
with open(os.path.join(ROOT, "devtools", "atmosv78", "atmos_profiles.json"), "r", encoding="utf-8") as f:
    ATMOS = json.load(f)["profiles"]

FLOOR_Y = 16.25
R15 = SPEC["r15"]["height"]  # 5.4572


# ----------------------------------------------------------------------------- colour helpers
def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def lin_rgba(h, a=1.0):
    r, g, b = hex_rgb(h)
    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), a)


def lin_rgb_tuple(h):
    return lin_rgba(h)[:3]


# Roblox (x, y up, z) -> Blender (x, -z, y)
def rb(x, y, z):
    return (x, -z, y)


# ----------------------------------------------------------------------------- scene reset
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.cycles.max_bounces = 3
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 1
    scene.cycles.transmission_bounces = 1
    scene.cycles.transparent_max_bounces = 2
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.95
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    return scene


MAT_CACHE = {}
IMG_CACHE = {}


def get_image(key):
    if key in IMG_CACHE:
        return IMG_CACHE[key]
    path = os.path.join(TEX_DIR, key + ".png")
    img = bpy.data.images.load(path, check_existing=True)
    IMG_CACHE[key] = img
    return img


def plain_material(hexcol, matname, emissive=False):
    ck = ("plain", hexcol, matname, emissive)
    if ck in MAT_CACHE:
        return MAT_CACHE[ck]
    m = bpy.data.materials.new("m_" + hexcol + "_" + matname)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    col = lin_rgba(hexcol)
    bsdf.inputs["Base Color"].default_value = col
    bsdf.inputs["Roughness"].default_value = 0.45 if matname in ("SmoothPlastic", "Glass") else 0.7
    bsdf.inputs["Metallic"].default_value = 0.0
    if matname == "Neon":
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = 2.2
    elif emissive:
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = 0.8
    MAT_CACHE[ck] = m
    return m


def texture_material(key, tint_hex, emissive=False):
    ck = ("tex", key, tint_hex, emissive)
    if ck in MAT_CACHE:
        return MAT_CACHE[ck]
    m = bpy.data.materials.new("t_" + key + "_" + tint_hex)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = get_image(key)
    tex.interpolation = "Linear"
    tex.extension = "REPEAT"
    tint = lin_rgba(tint_hex)
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    nt.links.new(tex.outputs["Color"], mix.inputs[6])
    mix.inputs[7].default_value = tint
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.55
    if emissive:
        nt.links.new(mix.outputs[2], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.3
    MAT_CACHE[ck] = m
    return m


# ----------------------------------------------------------------------------- geometry helpers
def add_box(scene, name, center_rb, size_rb, colour_hex, matname, yaw_deg=0.0, transparency=0.0, emissive=False):
    cx, cy, cz = rb(*center_rb)
    sx, sy, sz = size_rb[0], size_rb[2], size_rb[1]  # Roblox X->X, Z->Y, Y->Z
    mesh = bpy.data.meshes.new(name)
    dx, dy, dz = sx / 2.0, sy / 2.0, sz / 2.0
    verts = [(-dx, -dy, -dz), (dx, -dy, -dz), (dx, dy, -dz), (-dx, dy, -dz),
             (-dx, -dy, dz), (dx, -dy, dz), (dx, dy, dz), (-dx, dy, dz)]
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = (cx, cy, cz)
    obj.rotation_euler = (0.0, 0.0, math.radians(yaw_deg))
    obj.data.materials.append(plain_material(colour_hex, matname, emissive))
    if transparency > 0.01:
        obj.visible_shadow = False
        m = obj.data.materials[0].copy()
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Alpha"].default_value = max(0.0, 1.0 - transparency)
        obj.data.materials.clear()
        obj.data.materials.append(m)
    scene.collection.objects.link(obj)
    return obj


def add_cylinder(scene, name, center_rb, size_rb, colour_hex, matname, yaw_deg=0.0, vertical=True):
    """Vertical cylinder: Roblox Size = (height, diameter, diameter) with roll 90."""
    cx, cy, cz = rb(*center_rb)
    h = size_rb[0]
    dia = max(size_rb[1], size_rb[2])
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=dia / 2.0, depth=h, location=(cx, cy, cz))
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(plain_material(colour_hex, matname, matname == "Neon"))
    return obj


def add_ball(scene, name, center_rb, size_rb, colour_hex, matname):
    cx, cy, cz = rb(*center_rb)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=0.5, location=(cx, cy, cz))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size_rb[0], size_rb[2], size_rb[1])  # X, Z(->Y), Y(->Z)
    obj.data.materials.append(plain_material(colour_hex, matname, matname == "Neon"))
    return obj


def add_face_plane(scene, name, center_rb, size_rb, face, key, tile_u, tile_v, tint_hex, emissive=False, pad=0.015):
    """Thin textured plane just in front of one face of a box at center_rb with size_rb."""
    cx, cy, cz = center_rb
    sx, sy, sz = size_rb
    if face in ("Right", "Left"):
        width = sz          # horizontal length along Roblox Z
        height = sy
        sign = 1.0 if face == "Right" else -1.0
        x = cx + sign * (sx / 2.0 + pad)
        y0, y1 = -cz - sz / 2.0, -cz + sz / 2.0
        z0, z1 = cy - height / 2.0, cy + height / 2.0
        if face == "Right":
            verts = [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)]
        else:
            verts = [(x, y1, z0), (x, y0, z0), (x, y0, z1), (x, y1, z1)]
    elif face == "Top":
        width = sx
        height = sz
        x0, x1 = cx - sx / 2.0, cx + sx / 2.0
        y0, y1 = -cz - sz / 2.0, -cz + sz / 2.0
        z = cy + sy / 2.0 + pad
        verts = [(x0, y1, z), (x0, y0, z), (x1, y0, z), (x1, y1, z)]
    else:
        return None
    n_u = max(0.05, width / max(0.05, tile_u))
    n_v = max(0.05, height / max(0.05, tile_v))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], [(0, 1, 2, 3)])
    mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    uvs = [(0.0, 0.0), (0.0, n_v), (n_u, n_v), (n_u, 0.0)]
    for i, loop in enumerate(mesh.loops):
        uv.data[loop.index].uv = uvs[i]
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(texture_material(key, tint_hex, emissive))
    scene.collection.objects.link(obj)
    return obj


def add_part_from_dict(scene, p, textures=None):
    shape = p.get("shape", "Block")
    if shape == "Cylinder":
        add_cylinder(scene, p["name"], (p["x"], p["y"], p["z"]), (p["sx"], p["sy"], p["sz"]), p["colour"], p.get("mat", "SmoothPlastic"))
    elif shape == "Ball":
        add_ball(scene, p["name"], (p["x"], p["y"], p["z"]), (p["sx"], p["sy"], p["sz"]), p["colour"], p.get("mat", "SmoothPlastic"))
    else:
        add_box(scene, p["name"], (p["x"], p["y"], p["z"]), (p["sx"], p["sy"], p["sz"]), p["colour"], p.get("mat", "SmoothPlastic"),
                yaw_deg=p.get("yaw", 0.0), transparency=p.get("tr", 0.0), emissive=p.get("mat") == "Neon")
    for t in textures or []:
        key = ASSET_BY_URI.get(t["assetId"])
        if key:
            add_face_plane(scene, p["name"] + "_tex", (p["x"], p["y"], p["z"]), (p["sx"], p["sy"], p["sz"]),
                           t["face"], key, t["u"], t["v"], t.get("tint", "#FFFFFF"),
                           emissive=(p.get("mat") == "Neon"), pad=0.02)


# ----------------------------------------------------------------------------- R15 dummy (15 parts, 5.4572 studs)
def add_r15_dummy(scene, x, z, yaw_deg=180.0):
    mat = "#DCE3EE"
    joint = "#B9C4D6"
    foot_h = 0.4572
    # (name, w, h, d, offset x, centre y, colour)
    pieces = [
        ("FootL", 0.95, foot_h, 1.30, -0.55, foot_h / 2, joint),
        ("FootR", 0.95, foot_h, 1.30, 0.55, foot_h / 2, joint),
        ("LowerLegL", 0.95, 1.30, 1.00, -0.55, foot_h + 0.65, mat),
        ("LowerLegR", 0.95, 1.30, 1.00, 0.55, foot_h + 0.65, mat),
        ("UpperLegL", 0.95, 1.30, 1.00, -0.55, foot_h + 1.30 + 0.65, mat),
        ("UpperLegR", 0.95, 1.30, 1.00, 0.55, foot_h + 1.30 + 0.65, mat),
        ("LowerTorso", 1.70, 0.55, 0.95, 0.0, foot_h + 2.60 + 0.275, joint),
        ("UpperTorso", 2.00, 0.85, 1.00, 0.0, foot_h + 2.60 + 0.55 + 0.425, mat),
        ("UpperArmL", 0.92, 1.35, 0.95, -1.47, foot_h + 2.60 + 1.05, mat),
        ("UpperArmR", 0.92, 1.35, 0.95, 1.47, foot_h + 2.60 + 1.05, mat),
        ("LowerArmL", 0.86, 1.25, 0.88, -1.47, foot_h + 2.60 + 1.05 - 0.675 - 0.625, mat),
        ("LowerArmR", 0.86, 1.25, 0.88, 1.47, foot_h + 2.60 + 1.05 - 0.675 - 0.625, mat),
        ("HandL", 0.80, 0.45, 0.85, -1.47, foot_h + 2.60 + 1.05 - 0.675 - 1.25 - 0.225, joint),
        ("HandR", 0.80, 0.45, 0.85, 1.47, foot_h + 2.60 + 1.05 - 0.675 - 1.25 - 0.225, joint),
        ("Head", 1.00, 1.00, 1.00, 0.0, foot_h + 2.60 + 1.40 + 0.50, mat),
    ]
    rad = math.radians(yaw_deg)
    for name, w, h, d, ox, oy, col in pieces:
        # Blender rot_z = +Roblox yaw; a local +X offset lands at (cos, sin) in Blender (x, y).
        bx = x + ox * math.cos(rad)
        by = -z + ox * math.sin(rad)
        add_box(scene, "R15_" + name, (bx, FLOOR_Y + oy, -by), (w, h, d), col, "SmoothPlastic", yaw_deg=yaw_deg)
    return 15


# ----------------------------------------------------------------------------- zone scene
def build_zone(scene, zone, after):
    gate = zone["gateZ"]
    zlo, zhi = gate - 208.0, gate + 16.0
    zid = zone["id"]
    reskin_by_path = {r["path"]: r for r in SPEC["reskins"] if r["zone"] == zid}
    banner_by_path = {b["path"]: b for b in SPEC["banners"] if b["zone"] == zid}

    for p in DUMP["parts"]:
        if p["z"] < zlo or p["z"] > zhi:
            continue
        add_part_from_dict(scene, p, p.get("textures"))

    if not after:
        return

    # 24 reskin hosts -> 24 glow props (lanterns + lane glyphs).
    for path, r in reskin_by_path.items():
        a = DUMP["anchors"].get(path)
        if not a:
            continue
        s = r["set"]
        pd = {"name": r["name"], "x": a["x"], "y": a["y"], "z": a["z"],
              "sx": s["size"][0], "sy": s["size"][1], "sz": s["size"][2],
              "colour": s["colour"], "mat": s["material"], "shape": s["shape"], "tr": s["transparency"], "yaw": 0}
        texs = []
        if r.get("texture"):
            t = r["texture"]
            texs.append({"assetId": t["assetId"], "face": t["face"], "u": t["studsPerTileU"], "v": t["studsPerTileV"], "tint": t["tintHex"]})
        add_part_from_dict(scene, pd, texs)

    # 6 new part props.
    for p in SPEC["newParts"]:
        if p["zone"] != zid:
            continue
        pd = {"name": p["name"], "x": p["pos"][0], "y": p["pos"][1], "z": p["pos"][2],
              "sx": p["size"][0], "sy": p["size"][1], "sz": p["size"][2],
              "colour": p["colour"], "mat": p["material"], "shape": p["shape"], "tr": p.get("transparency", 0.0), "yaw": 0}
        texs = []
        if p.get("texture"):
            t = p["texture"]
            texs.append({"assetId": t["assetId"], "face": t["face"], "u": t["studsPerTileU"], "v": t["studsPerTileV"], "tint": t["tintHex"]})
        add_part_from_dict(scene, pd, texs)

    # 2 wall banners (Texture children on existing run walls).
    for path, b in banner_by_path.items():
        w = DUMP["walls"].get(path)
        if not w:
            continue
        t = b["texture"]
        add_face_plane(scene, b["name"], (w["x"], w["y"], w["z"]), (w["sx"], w["sy"], w["sz"]),
                       b["face"], t["key"], t["studsPerTileU"], t["studsPerTileV"], "#FFFFFF", pad=0.03)


def setup_lighting(scene, zone):
    prof = ATMOS.get(zone["id"], ATMOS.get("safe"))
    fog = prof.get("fogColor", "#0A192F")
    clock = prof.get("clockTime", 18.0)
    bri = prof.get("brightness", 2.4)
    world = bpy.data.worlds.new("w_" + zone["id"])
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = lin_rgba(fog)
    bg.inputs["Strength"].default_value = 1.55
    scene.world = world

    hour = (clock - 12.0) / 12.0 * math.pi  # 18:00 -> pi/2 (sun low in the west)
    elev = max(0.14, math.cos(hour) * 0.55 + 0.12)
    warm = 0.5 + 0.5 * min(1.0, abs(clock - 17.75) / 2.2)  # 0 near golden hour, 1 at night
    sun_col = (1.0, 0.62 + 0.18 * warm, 0.36 + 0.35 * warm)
    sun_vec = Vector((-math.sin(hour), 0.35, elev)).normalized()
    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 4.2 * (bri / 2.4)
    sun_data.color = sun_col
    sun_data.angle = math.radians(8.0)
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = sun_vec.to_track_quat("Z", "Y").to_euler()
    scene.collection.objects.link(sun)

    fill_data = bpy.data.lights.new("Fill", "SUN")
    fill_data.energy = 1.5
    fill_data.color = lin_rgb_tuple(prof.get("outdoorAmbient", "#8FA8CE"))
    fill_data.angle = math.radians(40.0)
    fill = bpy.data.objects.new("Fill", fill_data)
    fill_vec = Vector((0.35, -0.7, 0.6)).normalized()
    fill.rotation_euler = fill_vec.to_track_quat("Z", "Y").to_euler()
    scene.collection.objects.link(fill)


def setup_camera(scene, pos_rb, target_rb, fov_deg, res_x, res_y):
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.sensor_fit = "VERTICAL"
    cam_data.angle_y = math.radians(fov_deg)
    cam_data.clip_start = 0.1
    cam_data.clip_end = 900.0
    cam = bpy.data.objects.new("Cam", cam_data)
    cam.location = rb(*pos_rb)
    direction = Vector(rb(*target_rb)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    return cam


def render_zone(zone, after, kind, out_path):
    scene = reset_scene()
    MAT_CACHE.clear()
    IMG_CACHE.clear()
    build_zone(scene, zone, after)
    setup_lighting(scene, zone)
    gate = zone["gateZ"]
    if kind == "phone":
        # Runner's-eye phone view from the left lane just past the pack pedestal, yawed 4.5 deg right
        # and pitched 8.5 deg down: kerb props, lanterns, glyphs, banners and the R15 dummy in frame.
        add_r15_dummy(scene, -186.0, gate - 42.0, yaw_deg=165.0)
        setup_camera(scene, (-187.5, 20.8, gate - 18.0), (-180.0, 6.5, gate - 114.0), 82.0, 390, 844)
    else:
        add_r15_dummy(scene, -189.8, gate - 40.0, yaw_deg=195.0)
        # Overview: closer 3/4 view from 31 studs up inside the zone, whole dressed band in frame.
        setup_camera(scene, (-183.5, 31.0, gate - 14.0), (-183.5, 15.5, gate - 88.0), 60.0, 760, 420)
    scene.render.filepath = out_path
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    print("RENDERED %s in %.1fs" % (out_path, time.time() - t0))


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    zones = SPEC["zones"]
    if ONLY:
        zones = [z for z in zones if z["id"] == ONLY]
    for zone in zones:
        zid = zone["id"]
        if MODE in ("all", "phone"):
            render_zone(zone, True, "phone", os.path.join(OUT_DIR, "phone_%s.png" % zid))
        if MODE in ("all", "overview"):
            render_zone(zone, False, "overview", os.path.join(OUT_DIR, "overview_before_%s.png" % zid))
            render_zone(zone, True, "overview", os.path.join(OUT_DIR, "overview_after_%s.png" % zid))


if __name__ == "__main__":
    main()
