#!/usr/bin/env python3
"""render_qctrees.py - Blender Cycles prototype renders for the QC Trees V80 pass (step 5).

Run from the repo root with the repo Blender 4.5:
  blender --background --factory-startup --python devtools/qctreesv80/render_qctrees.py -- \
      [--samples 16] [--only p1]

Reads devtools/qctreesv80/render_dump.json (export_render_dump.luau, BEFORE = old Yard.Trees parts
with full CFrame rotation) and devtools/qctreesv80/qctrees_v80.json (AFTER = new props), and writes
raw 390x844 frames to promo/qctrees_v80/_raw/:
  before_p{1..6}.png   old zone tree (anchor of QCTree_01..06) + R15 dummy
  after_p{1..6}.png    new zone tree + that zone's bush and rock + R15 dummy
compose_qctrees.py turns these into the final boards, contact sheet, metrics and reference sheet.
Prototypes only, not Studio shots. Textures are the existing terrain_v78 PNGs; the renderer maps
the part's first texture over the whole part (the place textures only the listed faces).
"""

import json
import math
import os
import sys
import time

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT_DIR = os.path.join(ROOT, "promo", "qctrees_v80", "_raw")
TEX_DIR = os.path.join(ROOT, "terrain_v78", "textures")

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default=None):
    if name in argv:
        i = argv.index(name)
        if i + 1 < len(argv):
            return argv[i + 1]
    return default


SAMPLES = int(arg("--samples", "16"))
ONLY = arg("--only", None)

with open(os.path.join(HERE, "render_dump.json"), "r", encoding="utf-8") as f:
    DUMP = json.load(f)
with open(os.path.join(HERE, "qctrees_v80.json"), "r", encoding="utf-8") as f:
    SPEC = json.load(f)
with open(os.path.join(ROOT, "devtools", "atmosv78", "atmos_profiles.json"), "r", encoding="utf-8") as f:
    ATMOS = json.load(f)["profiles"]

BASE_Y = 16.1           # yard floor (YARD_Y)
R15 = SPEC["r15"]["height"]  # 5.4572 studs
BOARD_W, BOARD_H = 390, 844
CAM = (5.2, BASE_Y + 5.2, 34.5)          # camera position (Roblox studs)
DUMMY_AT = (3.2, 5.0)                     # (x, z) relative to the tree anchor
BUSH_AT = (-3.7, 5.2)
ROCK_AT = (-5.6, 1.4)

C = Matrix.Rotation(math.radians(90.0), 4, "X")
CINV = Matrix.Rotation(math.radians(-90.0), 4, "X")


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


def rb(x, y, z):
    """Roblox (x, y up, z) -> Blender (x, -z, y)."""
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
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.7
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.resolution_x = BOARD_W
    scene.render.resolution_y = BOARD_H
    scene.render.resolution_percentage = 100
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


def plain_material(hexcol, matname):
    ck = ("plain", hexcol, matname)
    if ck in MAT_CACHE:
        return MAT_CACHE[ck]
    m = bpy.data.materials.new("m_" + hexcol + "_" + matname)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    col = lin_rgba(hexcol)
    bsdf.inputs["Base Color"].default_value = col
    bsdf.inputs["Roughness"].default_value = 0.45 if matname in ("SmoothPlastic", "Glass") else 0.82
    bsdf.inputs["Metallic"].default_value = 0.0
    if matname == "Neon":
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = 2.2
    MAT_CACHE[ck] = m
    return m


def texture_material(key, tint_hex):
    ck = ("tex", key, tint_hex)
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
    bsdf.inputs["Roughness"].default_value = 0.62
    MAT_CACHE[ck] = m
    return m


def mat_for(colour, material, textures=None):
    if textures:
        return texture_material(textures[0]["key"], textures[0].get("tint", "#FFFFFF"))
    return plain_material(colour, material)


def tile_for(textures):
    if textures:
        return max(0.2, float(textures[0].get("tileU", 2.0))), max(0.2, float(textures[0].get("tileV", 2.0)))
    return 2.0, 2.0


# ----------------------------------------------------------------------------- mesh builders
def mesh_object(scene, name, verts_rb, faces, uvs, mat, pos_rb, rot_rb=None, scale_rb=None):
    """verts_rb: local vertices in Roblox-local coords; rot_rb: 4x4 Roblox rotation; scale_rb: 4x4 local."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([rb(*v) for v in verts_rb], [], faces)
    mesh.update()
    if uvs is not None:
        layer = mesh.uv_layers.new(name="UVMap")
        for i, uv in enumerate(uvs):
            layer.data[i].uv = uv
    obj = bpy.data.objects.new(name, mesh)
    R = rot_rb if rot_rb is not None else Matrix.Identity(4)
    S = scale_rb if scale_rb is not None else Matrix.Identity(4)
    # local vertex v (Roblox axes) -> S (Roblox local scale) -> R (Roblox rotation) -> C (Roblox -> Blender) -> world
    obj.matrix_world = Matrix.Translation(rb(*pos_rb)) @ C @ R @ S
    obj.data.materials.append(mat)
    scene.collection.objects.link(obj)
    return obj


BOX_VERTS = [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1),
             (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]
# (verts, normal axis, sign)
BOX_FACES = [
    ((0, 3, 2, 1), 2, -1), ((4, 5, 6, 7), 2, 1),
    ((0, 1, 5, 4), 1, -1), ((1, 2, 6, 5), 0, 1),
    ((2, 3, 7, 6), 1, 1), ((3, 0, 4, 7), 0, -1),
]


def box_uvs(size, tile_u, tile_v):
    uvs = []
    hx, hy, hz = size[0] / 2.0, size[1] / 2.0, size[2] / 2.0
    for face, n_axis, _sign in BOX_FACES:
        # u along the next axis, v along Y for side faces (or Z for the top/bottom faces)
        u_axis = (n_axis + 1) % 3 if n_axis != 2 else 0
        v_axis = 2 if n_axis == 1 else 1
        for vi in face:
            s = BOX_VERTS[vi]
            c = (s[0] * hx, s[1] * hy, s[2] * hz)
            uvs.append((c[u_axis] / tile_u + 0.5, c[v_axis] / tile_v + 0.5))
    return uvs


def add_block(scene, name, center_rb, size_rb, colour, material, textures=None, rot_rb=None, local_pos=(0.0, 0.0, 0.0)):
    """size_rb = (sx, sy, sz); local_pos added to center_rb (world Roblox coords)."""
    pos = (center_rb[0] + local_pos[0], center_rb[1] + local_pos[1], center_rb[2] + local_pos[2])
    scale = Matrix.Diagonal(Vector((size_rb[0], size_rb[1], size_rb[2], 1.0)))
    verts = BOX_VERTS
    uvs = box_uvs(size_rb, *tile_for(textures)) if textures else None
    faces = [f[0] for f in BOX_FACES]
    mat = mat_for(colour, material, textures)
    if textures:
        return mesh_object(scene, name, verts, faces, uvs, mat, pos, rot_rb, scale)
    # plain: bake the size into the verts (no UVs)
    scaled = [(v[0] * size_rb[0] / 2.0, v[1] * size_rb[1] / 2.0, v[2] * size_rb[2] / 2.0) for v in verts]
    return mesh_object(scene, name, scaled, faces, None, mat, pos, rot_rb, None)


def add_cylinder_axis(scene, name, center_rb, length, diameter, colour, material, textures=None, rot_rb=None, local_pos=(0.0, 0.0, 0.0), seg=24):
    """Cylinder with its axis on local X (Roblox Cylinder convention), centred on center_rb."""
    pos = (center_rb[0] + local_pos[0], center_rb[1] + local_pos[1], center_rb[2] + local_pos[2])
    r = diameter / 2.0
    h = length / 2.0
    verts = []
    for side in (-h, h):
        for i in range(seg):
            a = 2.0 * math.pi * i / seg
            verts.append((side, r * math.cos(a), r * math.sin(a)))
    faces = []
    for i in range(seg):
        j = (i + 1) % seg
        # side quad: (x- i, x- j, x+ j, x+ i)
        faces.append((i, j, seg + j, seg + i))
    faces.append(tuple(range(seg - 1, -1, -1)))          # x- cap
    faces.append(tuple(range(seg, seg * 2)))            # x+ cap
    uvs = None
    if textures:
        tile_u, tile_v = tile_for(textures)
        uvs = []
        for fi, f in enumerate(faces):
            if fi < seg:
                i = fi
                a0 = 2.0 * math.pi * i / seg
                a1 = 2.0 * math.pi * (i + 1) / seg
                u0, u1 = a0 * r / tile_u, a1 * r / tile_u
                uvs.extend([(u0, -h / tile_v), (u1, -h / tile_v), (u1, h / tile_v), (u0, h / tile_v)])
            else:
                for vi in f:
                    v = verts[vi]
                    uvs.append((v[2] / tile_u, v[1] / tile_v))
    mat = mat_for(colour, material, textures)
    return mesh_object(scene, name, verts, faces, uvs, mat, pos, rot_rb, None)


BALL_CACHE = {}


def ball_mesh():
    if "m" in BALL_CACHE:
        return BALL_CACHE["m"]
    rings, seg = 12, 20
    verts = [(0.0, 0.5, 0.0)]
    for r in range(1, rings):
        phi = math.pi * r / rings
        y = 0.5 * math.cos(phi)
        rad = 0.5 * math.sin(phi)
        for i in range(seg):
            a = 2.0 * math.pi * i / seg
            verts.append((rad * math.cos(a), y, rad * math.sin(a)))
    verts.append((0.0, -0.5, 0.0))
    faces = []
    for i in range(seg):
        j = (i + 1) % seg
        faces.append((0, 1 + j, 1 + i))
        for r in range(rings - 2):
            a = 1 + r * seg
            b = a + seg
            faces.append((a + i, a + j, b + j, b + i))
    top = len(verts) - 1
    a = 1 + (rings - 2) * seg
    for i in range(seg):
        j = (i + 1) % seg
        faces.append((top, a + i, a + j))
    BALL_CACHE["m"] = (verts, faces)
    return BALL_CACHE["m"]


def add_ball(scene, name, center_rb, size_rb, colour, material, rot_rb=None, local_pos=(0.0, 0.0, 0.0)):
    verts, faces = ball_mesh()
    pos = (center_rb[0] + local_pos[0], center_rb[1] + local_pos[1], center_rb[2] + local_pos[2])
    scale = Matrix.Diagonal(Vector((size_rb[0], size_rb[1], size_rb[2], 1.0)))
    return mesh_object(scene, name, verts, faces, None, plain_material(colour, material), pos, rot_rb, scale)


# ----------------------------------------------------------------------------- rotations
def rot_from_ypr(yaw, pitch, roll):
    return (Matrix.Rotation(math.radians(yaw), 4, "Y")
            @ Matrix.Rotation(math.radians(pitch), 4, "X")
            @ Matrix.Rotation(math.radians(roll), 4, "Z"))


def rot_from_dump(rows):
    return Matrix(((rows[0], rows[1], rows[2], 0.0), (rows[3], rows[4], rows[5], 0.0),
                   (rows[6], rows[7], rows[8], 0.0), (0.0, 0.0, 0.0, 1.0)))


def rot_from_to(frm, to):
    """Rotation that turns local +X onto (to - frm); local up stays as close to +Y as possible."""
    d = Vector((to[0] - frm[0], to[1] - frm[1], to[2] - frm[2]))
    x = d.normalized()
    up = Vector((0.0, 1.0, 0.0))
    if abs(x.dot(up)) > 0.999:
        up = Vector((0.0, 0.0, 1.0))
    y = (up - x * up.dot(x)).normalized()
    z = x.cross(y)
    return Matrix(((x.x, y.x, z.x, 0.0), (x.y, y.y, z.y, 0.0), (x.z, y.z, z.z, 0.0), (0.0, 0.0, 0.0, 1.0)))


# ----------------------------------------------------------------------------- part wrappers
def add_old_part(scene, p, origin):
    """Old Yard.Trees part from render_dump.json, shifted by -origin to put the unit at (0, BASE_Y, 0)."""
    pos = (p["pos"][0] - origin[0], p["pos"][1], p["pos"][2] - origin[1])
    rot = rot_from_dump(p["rot"])
    shape = p["shape"]
    if shape == "Cylinder":
        add_cylinder_axis(scene, p["name"], pos, p["size"][0], max(p["size"][1], p["size"][2]), p["colour"], p["material"], None, rot)
    elif shape == "Ball":
        add_ball(scene, p["name"], pos, p["size"], p["colour"], p["material"], rot)
    else:
        add_block(scene, p["name"], pos, p["size"], p["colour"], p["material"], None, rot)


def add_new_part(scene, wp, origin, offset=(0.0, 0.0, 0.0)):
    """New spec part (qctrees_v80.json worldParts) placed relative to the prop anchor + offset."""
    pos = (wp["pos"][0] - origin[0] + offset[0], wp["pos"][1], wp["pos"][2] - origin[2] + offset[2])
    tex = wp.get("textures")
    if wp["shape"] == "Cylinder":
        rot = rot_from_to(wp["from"], wp["to"])
        length = Vector((wp["to"][0] - wp["from"][0], wp["to"][1] - wp["from"][1], wp["to"][2] - wp["from"][2])).length
        add_cylinder_axis(scene, wp["name"], pos, length, wp["diameter"], wp["colour"], wp["material"], tex, rot)
    else:
        rot = rot_from_ypr(wp.get("yaw", 0.0), wp.get("pitch", 0.0), wp.get("roll", 0.0))
        add_block(scene, wp["name"], pos, wp["size"], wp["colour"], wp["material"], tex, rot)


# ----------------------------------------------------------------------------- R15 dummy (15 parts, 5.4572 studs)
def add_r15_dummy(scene, x, z, yaw_deg=180.0, base_y=BASE_Y):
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
        bx = x + ox * math.cos(rad)
        bz = z + ox * math.sin(rad)
        add_block(scene, "R15_" + name, (bx, base_y + oy, bz), (w, h, d), col, "SmoothPlastic", None, rot_from_ypr(yaw_deg, 0.0, 0.0))
    return 15


# ----------------------------------------------------------------------------- ground, lights, camera
def add_ground(scene):
    size = 220.0
    verts = [(-size, BASE_Y, -size), (size, BASE_Y, -size), (size, BASE_Y, size), (-size, BASE_Y, size)]
    tile = 12.0
    uvs = [(0.0, 0.0), (0.0, 2 * size / tile), (2 * size / tile, 2 * size / tile), (2 * size / tile, 0.0)]
    # from_pydata winding: make the quad face up in Blender (y up in Roblox -> z up in Blender)
    mesh = bpy.data.meshes.new("Ground")
    mesh.from_pydata([rb(*v) for v in verts], [], [(0, 3, 2, 1)])
    mesh.update()
    layer = mesh.uv_layers.new(name="UVMap")
    for i, uv in enumerate([uvs[0], uvs[3], uvs[2], uvs[1]]):
        layer.data[i].uv = uv
    obj = bpy.data.objects.new("Ground", mesh)
    obj.data.materials.append(texture_material("hub_lawn", "#FFFFFF"))
    scene.collection.objects.link(obj)


def setup_lighting(scene, zid):
    prof = ATMOS.get(zid, ATMOS.get("safe"))
    fog = prof.get("fogColor", "#0A1932")
    accent = prof.get("accent", "#00D4FF")
    second = prof.get("second", "#FFD24A")
    world = bpy.data.worlds.new("w_" + zid)
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = lin_rgba(fog)
    bg.inputs["Strength"].default_value = 1.15
    scene.world = world

    key = bpy.data.lights.new("Key", "SUN")
    key.energy = 3.3
    key.color = lin_rgb_tuple("#FFE9CF")
    key.angle = math.radians(10.0)
    ko = bpy.data.objects.new("Key", key)
    ko.rotation_euler = Vector((-0.55, -0.55, 0.62)).normalized().to_track_quat("Z", "Y").to_euler()
    scene.collection.objects.link(ko)

    rim = bpy.data.lights.new("Rim", "SUN")
    rim.energy = 1.9
    rim.color = lin_rgb_tuple(accent)
    rim.angle = math.radians(25.0)
    ro = bpy.data.objects.new("Rim", rim)
    ro.rotation_euler = Vector((0.55, 0.75, 0.35)).normalized().to_track_quat("Z", "Y").to_euler()
    scene.collection.objects.link(ro)

    fill = bpy.data.lights.new("Fill", "SUN")
    fill.energy = 1.0
    fill.color = lin_rgb_tuple(second)
    fill.angle = math.radians(45.0)
    fo = bpy.data.objects.new("Fill", fill)
    fo.rotation_euler = Vector((0.45, -0.65, 0.25)).normalized().to_track_quat("Z", "Y").to_euler()
    scene.collection.objects.link(fo)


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


# ----------------------------------------------------------------------------- boards
def zone_trees():
    """The six zone trees (QCTree_01..06 -> skins p1..p6) with their anchors."""
    out = []
    for i in range(1, 7):
        zid = "p%d" % i
        name = "QCTree_%02d" % i
        prop = next(p for p in SPEC["props"] if p["name"] == name)
        zone = next(z for z in SPEC["zones"] if z["id"] == zid)
        out.append({"zone": zone, "prop": prop})
    return out


def partner_props(skin):
    bush = next(p for p in SPEC["props"] if p["kind"] == "bush" and p["skin"] == skin)
    rock = next(p for p in SPEC["props"] if p["kind"] == "rock" and p["skin"] == skin)
    return bush, rock


def render_board(zone, prop, after, out_path):
    scene = reset_scene()
    MAT_CACHE.clear()
    IMG_CACHE.clear()
    BALL_CACHE.clear()
    add_ground(scene)
    anchor = prop["anchor"]
    origin = (prop["x"], prop["z"])
    height = prop["height"]
    if after:
        for wp in prop["worldParts"]:
            add_new_part(scene, wp, (origin[0], 0.0, origin[1]))
        bush, rock = partner_props(prop["skin"])
        for wp in bush["worldParts"]:
            add_new_part(scene, wp, (bush["x"], 0.0, bush["z"]), (BUSH_AT[0], 0.0, BUSH_AT[1]))
        for wp in rock["worldParts"]:
            add_new_part(scene, wp, (rock["x"], 0.0, rock["z"]), (ROCK_AT[0], 0.0, ROCK_AT[1]))
    else:
        unit = DUMP["units"][anchor]
        for p in unit["parts"]:
            add_old_part(scene, p, origin)
    add_r15_dummy(scene, DUMMY_AT[0], DUMMY_AT[1], yaw_deg=166.0)
    setup_lighting(scene, prop["skin"])
    target = (0.5, BASE_Y + 0.5 + max(9.8, height * 0.52), 0.0)
    setup_camera(scene, CAM, target, 55.0, BOARD_W, BOARD_H)
    scene.render.filepath = out_path
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    print("RENDERED %s in %.1fs" % (out_path, time.time() - t0))


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for entry in zone_trees():
        zid = entry["zone"]["id"]
        if ONLY and zid != ONLY:
            continue
        render_board(entry["zone"], entry["prop"], False, os.path.join(OUT_DIR, "before_%s.png" % zid))
        render_board(entry["zone"], entry["prop"], True, os.path.join(OUT_DIR, "after_%s.png" % zid))


if __name__ == "__main__":
    main()
