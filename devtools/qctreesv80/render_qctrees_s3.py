#!/usr/bin/env python3
"""render_qctrees_s3.py - Blender Cycles renders for QC Trees V80 stage 3 (zone verge layer).

Run from the repo root with the repo Blender 4.5:
  blender --background --factory-startup --python devtools/qctreesv80/render_qctrees_s3.py -- \
      [--samples 16] [--only yard|p1|..|p6]

Reads:
  devtools/qctreesv80/zone_scene.json        every saved part near the six lane bands (BEFORE = zone only)
  devtools/qctreesv80/qctrees_stage3_v80.json the 18 new verge props (AFTER = zone + 3 props)
  devtools/qctreesv80/render_dump.json       old Yard.Trees parts (yard BEFORE)
  devtools/qctreesv80/qctrees_v80.json       stage 1+2 yard props (yard AFTER)
Writes raw frames to promo/qctrees_v80/_raw/:
  yard_before.png / yard_after.png, zone_pN_before.png / zone_pN_after.png (390x844)
compose_qctrees_s3.py turns these into the final boards.

Prototype renders only, not Studio shots. Each part shows its first texture over the whole part;
the place textures only the listed faces. The R15 dummy is 15 Block parts, 5.4572 studs tall.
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

with open(os.path.join(HERE, "zone_scene.json"), "r", encoding="utf-8") as f:
    SCENE = json.load(f)
with open(os.path.join(HERE, "qctrees_stage3_v80.json"), "r", encoding="utf-8") as f:
    S3 = json.load(f)
with open(os.path.join(HERE, "render_dump.json"), "r", encoding="utf-8") as f:
    DUMP = json.load(f)
with open(os.path.join(HERE, "qctrees_v80.json"), "r", encoding="utf-8") as f:
    S2 = json.load(f)
with open(os.path.join(ROOT, "devtools", "atmosv78", "atmos_profiles.json"), "r", encoding="utf-8") as f:
    ATMOS = json.load(f)["profiles"]

BASE_Y = 16.1
BOARD_W, BOARD_H = 390, 844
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
BOX_FACES = [
    ((0, 3, 2, 1), 2, -1), ((4, 5, 6, 7), 2, 1),
    ((0, 1, 5, 4), 1, -1), ((1, 2, 6, 5), 0, 1),
    ((2, 3, 7, 6), 1, 1), ((3, 0, 4, 7), 0, -1),
]


def box_uvs(size, tile_u, tile_v):
    uvs = []
    hx, hy, hz = size[0] / 2.0, size[1] / 2.0, size[2] / 2.0
    for face, n_axis, _sign in BOX_FACES:
        u_axis = (n_axis + 1) % 3 if n_axis != 2 else 0
        v_axis = 2 if n_axis == 1 else 1
        for vi in face:
            s = BOX_VERTS[vi]
            c = (s[0] * hx, s[1] * hy, s[2] * hz)
            uvs.append((c[u_axis] / tile_u + 0.5, c[v_axis] / tile_v + 0.5))
    return uvs


def add_block(scene, name, center_rb, size_rb, colour, material, textures=None, rot_rb=None):
    scale = Matrix.Diagonal(Vector((size_rb[0], size_rb[1], size_rb[2], 1.0)))
    faces = [f[0] for f in BOX_FACES]
    if textures:
        mat = mat_for(colour, material, textures)
        return mesh_object(scene, name, BOX_VERTS, faces, box_uvs(size_rb, *tile_for(textures)), mat, center_rb, rot_rb, scale)
    mat = plain_material(colour, material)
    scaled = [(v[0] * size_rb[0] / 2.0, v[1] * size_rb[1] / 2.0, v[2] * size_rb[2] / 2.0) for v in BOX_VERTS]
    return mesh_object(scene, name, scaled, faces, None, mat, center_rb, rot_rb, None)


def add_cylinder_axis(scene, name, center_rb, length, diameter, colour, material, textures=None, rot_rb=None, seg=20):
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
        faces.append((i, j, seg + j, seg + i))
    faces.append(tuple(range(seg - 1, -1, -1)))
    faces.append(tuple(range(seg, seg * 2)))
    mat = mat_for(colour, material, textures)
    return mesh_object(scene, name, verts, faces, None, mat, center_rb, rot_rb, None)


def add_ball(scene, name, center_rb, size_rb, colour, material, rot_rb=None):
    rings, seg = 10, 16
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
    scale = Matrix.Diagonal(Vector((size_rb[0], size_rb[1], size_rb[2], 1.0)))
    return mesh_object(scene, name, verts, faces, None, plain_material(colour, material), center_rb, rot_rb, scale)


def rot_from_ypr(yaw, pitch, roll):
    return (Matrix.Rotation(math.radians(yaw), 4, "Y")
            @ Matrix.Rotation(math.radians(pitch), 4, "X")
            @ Matrix.Rotation(math.radians(roll), 4, "Z"))


def rot_from_dump(rows):
    return Matrix(((rows[0], rows[1], rows[2], 0.0), (rows[3], rows[4], rows[5], 0.0),
                   (rows[6], rows[7], rows[8], 0.0), (0.0, 0.0, 0.0, 1.0)))


# ----------------------------------------------------------------------------- part wrappers
def add_scene_part(scene, p):
    """One saved zone part from zone_scene.json (Rot* matrix, pos, size, colour, material, textures)."""
    rot = rot_from_dump(p["rot"])
    shape = p.get("shape", "Block")
    tex = p.get("textures") or []
    if shape == "Cylinder":
        add_cylinder_axis(scene, p["name"], tuple(p["pos"]), p["size"][0], max(p["size"][1], p["size"][2]), p["colour"], p["material"], tex, rot)
    elif shape == "Ball":
        add_ball(scene, p["name"], tuple(p["pos"]), tuple(p["size"]), p["colour"], p["material"], rot)
    else:
        add_block(scene, p["name"], tuple(p["pos"]), tuple(p["size"]), p["colour"], p["material"], tex, rot)


def add_old_part(scene, p):
    """Old Yard.Trees part from render_dump.json (world coordinates)."""
    rot = rot_from_dump(p["rot"])
    shape = p["shape"]
    if shape == "Cylinder":
        add_cylinder_axis(scene, p["name"], tuple(p["pos"]), p["size"][0], max(p["size"][1], p["size"][2]), p["colour"], p["material"], None, rot)
    elif shape == "Ball":
        add_ball(scene, p["name"], tuple(p["pos"]), tuple(p["size"]), p["colour"], p["material"], rot)
    else:
        add_block(scene, p["name"], tuple(p["pos"]), tuple(p["size"]), p["colour"], p["material"], None, rot)


def add_s3_part(scene, p):
    """A stage-3 verge prop from qctrees_stage3_v80.json (world coordinates, yaw only)."""
    rot = rot_from_ypr(p.get("yaw", 0.0), p.get("pitch", 0.0), p.get("roll", 0.0))
    add_block(scene, p["name"], tuple(p["pos"]), tuple(p["size"]), p["colour"], p["material"], p.get("textures"), rot)


def add_s2_part(scene, wp):
    """A stage 1+2 yard prop part from qctrees_v80.json (world coordinates)."""
    tex = wp.get("textures")
    if wp["shape"] == "Cylinder":
        frm, to = wp["from"], wp["to"]
        d = Vector((to[0] - frm[0], to[1] - frm[1], to[2] - frm[2]))
        length = d.length
        x = d.normalized()
        up = Vector((0.0, 1.0, 0.0))
        if abs(x.dot(up)) > 0.999:
            up = Vector((0.0, 0.0, 1.0))
        y = (up - x * up.dot(x)).normalized()
        z = x.cross(y)
        rot = Matrix(((x.x, y.x, z.x, 0.0), (x.y, y.y, z.y, 0.0), (x.z, y.z, z.z, 0.0), (0.0, 0.0, 0.0, 1.0)))
        add_cylinder_axis(scene, wp["name"], tuple(wp["pos"]), length, wp["diameter"], wp["colour"], wp["material"], tex, rot)
    else:
        rot = rot_from_ypr(wp.get("yaw", 0.0), wp.get("pitch", 0.0), wp.get("roll", 0.0))
        add_block(scene, wp["name"], tuple(wp["pos"]), tuple(wp["size"]), wp["colour"], wp["material"], tex, rot)


def add_r15_dummy(scene, x, z, yaw_deg=90.0, base_y=BASE_Y):
    mat = "#DCE3EE"
    joint = "#B9C4D6"
    foot_h = 0.4572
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


def add_yard_ground(scene):
    """Yard floor plane (hub_lawn) centred on the west yard cluster at (-300, 600), 1000 x 1000 studs."""
    cx, cz = -300.0, 600.0
    size = 500.0
    verts = [(cx - size, BASE_Y, cz - size), (cx + size, BASE_Y, cz - size), (cx + size, BASE_Y, cz + size), (cx - size, BASE_Y, cz + size)]
    tile = 12.0
    uvs = [(0.0, 0.0), (0.0, 2 * size / tile), (2 * size / tile, 2 * size / tile), (2 * size / tile, 0.0)]
    mesh = bpy.data.meshes.new("YardGround")
    mesh.from_pydata([rb(*v) for v in verts], [], [(0, 3, 2, 1)])
    mesh.update()
    layer = mesh.uv_layers.new(name="UVMap")
    for i, uv in enumerate([uvs[0], uvs[3], uvs[2], uvs[1]]):
        layer.data[i].uv = uv
    obj = bpy.data.objects.new("YardGround", mesh)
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


# ----------------------------------------------------------------------------- camera line of sight
def _ray_hits(a, b, p):
    """True if the segment a-b (Roblox coords) hits part p's oriented box."""
    R = p["rot"]
    o = [a[0] - p["pos"][0], a[1] - p["pos"][1], a[2] - p["pos"][2]]
    d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]]
    # local = R^T * v
    lo = [R[0] * o[0] + R[3] * o[1] + R[6] * o[2], R[1] * o[0] + R[4] * o[1] + R[7] * o[2], R[2] * o[0] + R[5] * o[1] + R[8] * o[2]]
    ld = [R[0] * d[0] + R[3] * d[1] + R[6] * d[2], R[1] * d[0] + R[4] * d[1] + R[7] * d[2], R[2] * d[0] + R[5] * d[1] + R[8] * d[2]]
    h = [p["size"][0] / 2.0 + 0.05, p["size"][1] / 2.0 + 0.05, p["size"][2] / 2.0 + 0.05]
    tmin, tmax = 0.0, 1.0
    for i in range(3):
        if abs(ld[i]) < 1e-9:
            if abs(lo[i]) > h[i]:
                return False
        else:
            t1 = (-h[i] - lo[i]) / ld[i]
            t2 = (h[i] - lo[i]) / ld[i]
            if t1 > t2:
                t1, t2 = t2, t1
            tmin = max(tmin, t1)
            tmax = min(tmax, t2)
            if tmin > tmax:
                return False
    return tmin < 0.995


def _blockers(parts, cam, targets):
    n = 0
    for t in targets:
        for p in parts:
            if _ray_hits(cam, t, p):
                n += 1
    return n


def clearance(cam, p):
    """Distance from point cam to part p's oriented box (0 if inside)."""
    R = p["rot"]
    o = [cam[0] - p["pos"][0], cam[1] - p["pos"][1], cam[2] - p["pos"][2]]
    lo = [R[0] * o[0] + R[3] * o[1] + R[6] * o[2], R[1] * o[0] + R[4] * o[1] + R[7] * o[2], R[2] * o[0] + R[5] * o[1] + R[8] * o[2]]
    d = [max(abs(lo[i]) - p["size"][i] / 2.0, 0.0) for i in range(3)]
    return (d[0] ** 2 + d[1] ** 2 + d[2] ** 2) ** 0.5


def pick_zone_camera(zid, s, sc):
    """Pick a camera just off the kerb with a clear, unobstructed line to the whole verge.

    A candidate camera is accepted when (a) its five rays to the strip, the shrub and the rock slab hit no
    saved part (walls and ZoneDress / ZoneAtmos props count; Terrain, Baseplate and Ground_* do not) and
    (b) it has 2.5 studs of clearance to every such part, so no prop fills the frame from close range.
    """
    parts = [p for p in sc["parts"] if p["name"] not in ("Terrain", "Baseplate") and not p["name"].startswith("Ground_")]
    cx = (s["x0"] + s["x1"]) / 2.0
    cz = (s["z0"] + s["z1"]) / 2.0
    kerb = s["x1"] + 0.04
    targets = [
        (cx, 17.6, cz),
        (cx, 17.6, s["z1"] - 2.3),
        (cx, 17.2, s["z0"] + 2.3),
        (cx, 16.8, s["z0"] + 0.3),
        (cx, 16.8, s["z1"] - 0.3),
        (cx - 2.0, 17.4, cz),
        (cx + 2.0, 17.4, cz),
    ]
    cands = []
    for dz in (1.0, 2.0, 4.0, 6.0, 9.0):
        for y in (19.6, 21.5, 24.0):
            for dx in (1.0, 2.2):
                cands.append((kerb + dx, y, s["z0"] - dz))
    for dz in (1.0, 2.0, 4.0, 6.0, 9.0):
        for y in (19.6, 21.5, 24.0):
            for dx in (1.0, 2.2):
                cands.append((kerb + dx, y, s["z1"] + dz))
    best, best_n = None, 10 ** 9
    for cam in cands:
        close = sum(1 for p in parts if clearance(cam, p) < 2.5)
        n = _blockers(parts, cam, targets) + 3 * close
        if n < best_n:
            best, best_n = cam, n
        if n == 0:
            break
    tgt = (cx, 17.6, cz)
    return best, tgt, best_n


# ----------------------------------------------------------------------------- zone frames
def render_zone(zid, after, out_path):
    zone = next(z for z in S3["zones"] if z["id"] == zid)
    sc = SCENE["zones"][zid]
    s = zone["strip"]
    cz = (s["z0"] + s["z1"]) / 2.0
    hl = (s["z1"] - s["z0"]) / 2.0
    z = next(zz for zz in S3["zones"] if zz["id"] == zid)
    scene = reset_scene()
    MAT_CACHE.clear()
    IMG_CACHE.clear()
    for p in sc["parts"]:
        if p["name"] == "Terrain":
            continue  # the Terrain object is a giant invisible volume, not a visible part
        add_scene_part(scene, p)
    if after:
        for p in sorted(S3["props"], key=lambda p: p["kind"]):
            if p["zone"] == zid:
                add_s3_part(scene, p)
    # R15 dummy on the road beside the verge for scale
    add_r15_dummy(scene, -197.2, (s["z0"] + s["z1"]) / 2.0, yaw_deg=95.0, base_y=16.2)
    setup_lighting(scene, zid)
    cam_pos, target, blocked = pick_zone_camera(zid, s, sc)
    print("ZONE %s camera %s -> %s (blocked rays %d)" % (zid, tuple(round(v, 1) for v in cam_pos), tuple(round(v, 1) for v in target), blocked))
    setup_camera(scene, cam_pos, target, 58.0, BOARD_W, BOARD_H)
    scene.render.filepath = out_path
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    print("RENDERED %s in %.1fs" % (out_path, time.time() - t0))


# ----------------------------------------------------------------------------- yard frames
def render_yard(after, out_path):
    scene = reset_scene()
    MAT_CACHE.clear()
    IMG_CACHE.clear()
    add_yard_ground(scene)
    if after:
        for p in S2["props"]:
            for wp in p["worldParts"]:
                add_s2_part(scene, wp)
    else:
        for unit in DUMP["units"].values():
            for p in unit["parts"]:
                add_old_part(scene, p)
    add_r15_dummy(scene, -436.0, 738.0, yaw_deg=160.0, base_y=BASE_Y + 0.1)
    setup_lighting(scene, "safe")
    cam_pos = (-425.0, 21.5, 790.0)
    target = (-455.0, 19.5, 730.0)
    setup_camera(scene, cam_pos, target, 62.0, BOARD_W, BOARD_H)
    scene.render.filepath = out_path
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    print("RENDERED %s in %.1fs" % (out_path, time.time() - t0))


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    if ONLY in (None, "yard"):
        render_yard(False, os.path.join(OUT_DIR, "yard_before.png"))
        render_yard(True, os.path.join(OUT_DIR, "yard_after.png"))
    for zid in ("p1", "p2", "p3", "p4", "p5", "p6"):
        if ONLY not in (None, zid):
            continue
        render_zone(zid, False, os.path.join(OUT_DIR, "zone_%s_before.png" % zid))
        render_zone(zid, True, os.path.join(OUT_DIR, "zone_%s_after.png" % zid))


if __name__ == "__main__":
    main()
