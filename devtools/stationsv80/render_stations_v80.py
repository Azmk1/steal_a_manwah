#!/usr/bin/env python3
"""Headless Blender proxy renders for the 0.80.0 Economy Stations Look Pass (STATIONS_V80).

Reads  : devtools/stationsv80/scene_v80.json (applied place, full CFrame basis)
         sections_v78/scene_v78.json (0.78 sign item specs for TrailsStop, SummonBoard, stall BackPanels)
Writes : promo/stations_v80/<name>.png (phone 390x844 stills + one wide overview)
Run    : ../repo/blender/bin/blender-4.5.18-linux-x64/blender --background --factory-startup \\
           --python devtools/stationsv80/render_stations_v80.py -- [--samples N] [--only a,b] [--draft]

Coordinates: Roblox (x, y, z) -> Blender (x, z, y). Every part is placed with its real CFrame basis
(right / up / look), so cylinders and rotated parts match the place. An R15 dummy (5.4572 studs tall,
canonical R15 part sizes) stands beside every station for scale. Proxy renders from the placed
coordinates and sign data, not in-engine screenshots.
"""
import json
import math
import sys
import time
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
OUT = REPO / "promo" / "stations_v80"
FONTS = REPO / "promo" / "trailer" / "fonts"

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SAMPLES = 16
ONLY = None
DRAFT = False
for i, a in enumerate(argv):
    if a == "--samples":
        SAMPLES = int(argv[i + 1])
    elif a == "--only":
        ONLY = set(argv[i + 1].split(","))
    elif a == "--draft":
        DRAFT = True
if DRAFT:
    SAMPLES = min(SAMPLES, 6)
OUT.mkdir(parents=True, exist_ok=True)

# ---------------------------------------------------------------------------- scene reset
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = SAMPLES
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 2
scene.cycles.diffuse_bounces = 1
scene.cycles.glossy_bounces = 1
scene.cycles.transparent_max_bounces = 2
scene.render.use_persistent_data = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
scene.render.film_transparent = False
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"
scene.view_settings.exposure = -0.12

world = bpy.data.worlds.new("Sky")
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.46, 0.67, 0.93, 1.0)
bg.inputs[1].default_value = 0.42
scene.world = world


def add_sun(name, rx, rz, energy, color):
    light = bpy.data.lights.new(name, "SUN")
    light.energy = energy
    light.angle = math.radians(4.0)
    light.color = color
    ob = bpy.data.objects.new(name, light)
    ob.rotation_euler = (math.radians(rx), 0.0, math.radians(rz))
    scene.collection.objects.link(ob)


add_sun("SunKey", 52, 212, 2.3, (1.0, 0.95, 0.86))
add_sun("SunFill", 46, 34, 0.65, (0.82, 0.90, 1.0))

COL = bpy.data.collections.new("V80")
scene.collection.children.link(COL)

# ---------------------------------------------------------------------------- materials
MAT_CACHE = {}


def mat_for(rgb, kind, tr):
    r, g, b = rgb
    key = (r, g, b, kind, round(tr, 2))
    if key in MAT_CACHE:
        return MAT_CACHE[key]
    m = bpy.data.materials.new("M_%d_%d_%d_%s_%s" % (r, g, b, kind, key[4]))
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    base = (r / 255.0, g / 255.0, b / 255.0, 1.0)
    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Roughness"].default_value = 0.35 if kind == "marble" else 0.62
    if kind == "glass":
        bsdf.inputs["Roughness"].default_value = 0.1
    if kind == "neon":
        bsdf.inputs["Emission Color"].default_value = base
        bsdf.inputs["Emission Strength"].default_value = 2.8 if tr < 0.05 else 1.2
    if tr > 0.01:
        bsdf.inputs["Alpha"].default_value = max(0.15, 1.0 - tr)
    MAT_CACHE[key] = m
    return m


def text_mat(rgb, strength=1.7):
    rgb = tuple(rgb[:3])
    key = ("text", rgb, strength)
    if key in MAT_CACHE:
        return MAT_CACHE[key]
    m = bpy.data.materials.new("T_%d_%d_%d_%s" % (rgb[0], rgb[1], rgb[2], key[2]))
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = (rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0, 1.0)
    em.inputs[1].default_value = strength
    outn = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs[0], outn.inputs[0])
    MAT_CACHE[key] = m
    return m


def kind_of(material):
    if "Neon" in material:
        return "neon"
    if "Marble" in material:
        return "marble"
    if "Glass" in material:
        return "glass"
    return "plastic"


# ---------------------------------------------------------------------------- geometry templates
CUBE_V = [(-0.5, -0.5, -0.5), (0.5, -0.5, -0.5), (0.5, 0.5, -0.5), (-0.5, 0.5, -0.5),
          (-0.5, -0.5, 0.5), (0.5, -0.5, 0.5), (0.5, 0.5, 0.5), (-0.5, 0.5, 0.5)]
CUBE_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]


def cylinder_template(seg=20):
    """Roblox cylinder: length 1 along local X, diameter 1 in local YZ."""
    verts, faces = [], []
    for sx in (-0.5, 0.5):
        for j in range(seg):
            th = 2.0 * math.pi * j / seg
            verts.append((sx, 0.5 * math.cos(th), 0.5 * math.sin(th)))
    for j in range(seg):
        a, b = j, (j + 1) % seg
        faces.append((a, b, seg + b, seg + a))
    faces.append(tuple(range(seg - 1, -1, -1)))
    faces.append(tuple(range(seg, 2 * seg)))
    return verts, faces


def sphere_template(seg=14, ring=7):
    verts, faces = [], []
    for i in range(1, ring):
        phi = math.pi * i / ring
        for j in range(seg):
            th = 2.0 * math.pi * j / seg
            verts.append((0.5 * math.sin(phi) * math.cos(th), 0.5 * math.sin(phi) * math.sin(th), 0.5 * math.cos(phi)))
    top = len(verts)
    verts.append((0.0, 0.0, 0.5))
    bot = len(verts)
    verts.append((0.0, 0.0, -0.5))
    for i in range(ring - 2):
        for j in range(seg):
            a = i * seg + j
            b = i * seg + (j + 1) % seg
            c = (i + 1) * seg + (j + 1) % seg
            d = (i + 1) * seg + j
            faces.append((a, b, c, d))
    for j in range(seg):
        faces.append((top, (j + 1) % seg, j))
        base = (ring - 2) * seg
        faces.append((bot, base + j, base + (j + 1) % seg))
    return verts, faces


CYL_V, CYL_F = cylinder_template()
SPHERE_V, SPHERE_F = sphere_template()


def B(x, y, z):
    return Vector((x, z, y))


def Bdir(v):
    return Vector((v[0], v[2], v[1]))


def in_region(p):
    if "steal_an_egg" in p["path"] or "TitleBanner" in p["path"] or "SkyClouds" in p["path"]:
        return False
    if p["transparency"] >= 0.85:
        return False
    if not (-380 <= p["x"] <= 190 and 352 <= p["z"] <= 800):
        return False
    if p["y"] > 60:
        return False
    return True


def add_box_to(verts, faces, face_mat, mats, mat_idx, pos, right, up, look, scale, rgb, kind, tr, template=None):
    tv, tf = template if template is not None else (CUBE_V, CUBE_F)
    m = mat_for(rgb, kind, tr)
    if m.name not in mat_idx:
        mat_idx[m.name] = len(mats)
        mats.append(m)
    mi = mat_idx[m.name]
    base = len(verts)
    rv, uv, lv = Bdir(right), Bdir(up), Bdir(look)
    bp = B(*pos)
    for (lx, ly, lz) in tv:
        v = bp + rv * (lx * scale[0]) + uv * (ly * scale[1]) + lv * (lz * scale[2])
        verts.append((v.x, v.y, v.z))
    for f in tf:
        faces.append(tuple(base + i for i in reversed(f)))
        face_mat.append(mi)


def build_scene_mesh(name, parts):
    verts, faces, face_mat, mats, mat_idx = [], [], [], [], {}
    n = 0
    for p in parts:
        if not in_region(p):
            continue
        right, up, look = p["right"], p["up"], p["look"]
        shape = (p.get("shape") or "Block")
        sx, sy, sz = max(p["sx"], 0.02), max(p["sy"], 0.02), max(p["sz"], 0.02)
        rgb = (p["r"], p["g"], p["b"])
        kind = kind_of(p["material"])
        if shape == "Cylinder":
            d = max(min(sy, sz), 0.02)
            add_box_to(verts, faces, face_mat, mats, mat_idx, (p["x"], p["y"], p["z"]), right, up, look,
                       (sx, d, d), rgb, kind, p["transparency"], (CYL_V, CYL_F))
        elif shape == "Ball":
            d = max(min(sx, sy, sz), 0.02)
            add_box_to(verts, faces, face_mat, mats, mat_idx, (p["x"], p["y"], p["z"]), right, up, look,
                       (d, d, d), rgb, kind, p["transparency"], (SPHERE_V, SPHERE_F))
        else:
            add_box_to(verts, faces, face_mat, mats, mat_idx, (p["x"], p["y"], p["z"]), right, up, look,
                       (sx, sy, sz), rgb, kind, p["transparency"])
        n += 1
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    for m in mats:
        mesh.materials.append(m)
    for poly, mi in zip(mesh.polygons, face_mat):
        poly.material_index = mi
    ob = bpy.data.objects.new(name, mesh)
    COL.objects.link(ob)
    return ob, n


# ---------------------------------------------------------------------------- R15 dummy (canonical sizes, 5.4572 tall)
R15_SCALE = 5.4572 / 6.2563


def r15_boxes():
    s = R15_SCALE
    out = []
    for side in (-1, 1):
        x = side * 0.5
        out.append(((x, 0.156, 0.0), (1.0089, 0.312, 1.0011), (232, 242, 255), "plastic"))
        out.append(((x, 0.962, 0.0), (0.9928, 1.3007, 0.9728), (232, 242, 255), "plastic"))
        out.append(((x, 2.294, 0.0), (0.9928, 1.3629, 0.9727), (232, 242, 255), "plastic"))
        ax = side * 1.472
        out.append(((ax, 4.453, 0.0), (1.0011, 1.2416, 1.0019), (232, 242, 255), "plastic"))
        out.append(((ax, 3.274, 0.0), (1.0011, 1.1175, 1.0019), (232, 242, 255), "plastic"))
        out.append(((ax, 2.557, 0.0), (0.9843, 0.3158, 1.0283), (232, 242, 255), "plastic"))
    out.append(((0, 3.176, 0), (1.9914, 0.4007, 1.004), (210, 224, 244), "plastic"))
    out.append(((0, 4.225, 0), (1.9432, 1.698, 1.004), (232, 242, 255), "plastic"))
    out.append(((0, 5.665, 0), (1.159, 1.182, 1.1606), (232, 242, 255), "plastic"))
    # chest light + visor so the dummy reads as the standard R15 block figure
    out.append(((0, 4.42, -0.52), (1.05, 0.46, 0.06), (0, 212, 255), "neon"))
    out.append(((0, 5.74, -0.585), (1.0, 0.26, 0.06), (5, 20, 40), "plastic"))
    return [( (cx * s, cy * s, cz * s), (sx * s, sy * s, sz * s), rgb, kind) for ((cx, cy, cz), (sx, sy, sz), rgb, kind) in out]


R15 = r15_boxes()


def make_dummy(x, ground, z, yaw_deg):
    verts, faces, face_mat, mats, mat_idx = [], [], [], [], {}
    r = math.radians(yaw_deg)
    cy_, sy_ = math.cos(r), math.sin(r)
    for (lc, ls, rgb, kind) in R15:
        lx, ly, lz = lc
        wx = x + lx * cy_ + lz * sy_
        wz = z - lx * sy_ + lz * cy_
        wy = ground + ly
        right = (cy_, 0.0, -sy_)
        up = (0.0, 1.0, 0.0)
        look = (sy_, 0.0, cy_)
        add_box_to(verts, faces, face_mat, mats, mat_idx, (wx, wy, wz), right, up, look, ls, rgb, kind, 0.0)
    mesh = bpy.data.meshes.new("R15Dummy")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    for m in mats:
        mesh.materials.append(m)
    for poly, mi in zip(mesh.polygons, face_mat):
        poly.material_index = mi
    ob = bpy.data.objects.new("R15Dummy", mesh)
    COL.objects.link(ob)
    return ob


# ---------------------------------------------------------------------------- text and flat signs
FONTS_LOADED = {}


def get_font(kind):
    if kind not in FONTS_LOADED:
        fn = {"black": "Michroma-Regular.ttf", "bold": "Rajdhani-Bold.ttf", "regular": "Rajdhani-SemiBold.ttf"}.get(kind, "Rajdhani-Bold.ttf")
        FONTS_LOADED[kind] = bpy.data.fonts.load(str(FONTS / fn))
    return FONTS_LOADED[kind]


def basis(center_b, right, up, normal, flip_x=False):
    xb, yb, zb = Bdir(right), Bdir(up), Bdir(normal)
    if flip_x:
        xb = -xb
    return Matrix(((xb.x, yb.x, zb.x, center_b.x), (xb.y, yb.y, zb.y, center_b.y), (xb.z, yb.z, zb.z, center_b.z), (0.0, 0.0, 0.0, 1.0)))


def add_quad(center_b, right, up, normal, w, h, rgb, strength=0.9):
    mesh = bpy.data.meshes.new("quad")
    mesh.from_pydata([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], [], [(0, 1, 2, 3)])
    mesh.update()
    mesh.materials.append(text_mat(rgb, strength))
    ob = bpy.data.objects.new("sign_quad", mesh)
    COL.objects.link(ob)
    ob.matrix_world = basis(center_b, right, up, normal)


def add_text(text, center_b, right, up, normal, max_w, max_h, rgb, kind, align="center", wrap=False):
    if wrap and len(text) > 30:
        words = text.split(" ")
        best, best_diff, cur = 1, 10 ** 9, 0
        for i in range(1, len(words)):
            cur += len(words[i - 1]) + 1
            diff = abs(cur - (len(text) / 2.0))
            if diff < best_diff:
                best, best_diff = i, diff
        text = " ".join(words[:best]) + "\n" + " ".join(words[best:])
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body = text
    cu.font = get_font(kind)
    cu.align_x = {"left": "LEFT", "right": "RIGHT"}.get(align, "CENTER")
    cu.align_y = "CENTER"
    cu.size = 1.0
    cu.extrude = 0.0
    cu.space_line = 0.95
    cu.materials.append(text_mat(rgb, 1.9))
    ob = bpy.data.objects.new("sign_text", cu)
    COL.objects.link(ob)
    m = basis(center_b, right, up, normal, False)
    ob.matrix_world = m
    bpy.context.view_layer.update()
    dims = ob.dimensions
    s = 1.0
    if dims.x > 1e-6 and dims.y > 1e-6:
        s = min(max_w / dims.x, max_h / dims.y)
    ob.matrix_world = m @ Matrix.Scale(s, 4)


def add_sign(part, sign):
    face = sign["face"]
    # yaw from the part basis (Right / Look vector in the XZ plane)
    r0v, l0v = part["right"], part["look"]
    sx, sy, sz = part["sx"], part["sy"], part["sz"]
    # Roblox face normals in part-local axes: Front = LookVector (-Z), Right = RightVector (+X)
    if face == "Front":
        n0, r0, w, h, hd = (l0v[0], 0.0, l0v[2]), (-r0v[0], 0.0, -r0v[2]), sx, sy, sz / 2.0
    elif face == "Back":
        n0, r0, w, h, hd = (-l0v[0], 0.0, -l0v[2]), (r0v[0], 0.0, r0v[2]), sx, sy, sz / 2.0
    elif face == "Left":
        n0, r0, w, h, hd = (-r0v[0], 0.0, -r0v[2]), (-l0v[0], 0.0, -l0v[2]), sz, sy, sx / 2.0
    else:  # Right
        n0, r0, w, h, hd = (r0v[0], 0.0, r0v[2]), (l0v[0], 0.0, l0v[2]), sz, sy, sx / 2.0
    n, r, up = n0, r0, (0, 1, 0)
    # B(x, y, z) = (x, z, y) mirrors the scene: mirror every sign horizontally like the 0.78 renderer
    r = (-r[0], -r[1], -r[2])
    base = Vector((part["x"], part["y"], part["z"]))
    rv, uv, nv = Vector(r), Vector(up), Vector(n)
    for it in sign["items"]:
        rx, ry, rw, rh = it["rect"]
        dx = (rx + rw / 2.0 - 0.5) * w
        dy = (0.5 - (ry + rh / 2.0)) * h
        pos = base + rv * dx + uv * dy + nv * (hd + 0.06)
        kind = it["kind"]
        if kind == "panel":
            add_quad(B(*(pos - nv * 0.02)), r, up, n, rw * w, rh * h, it["color"], 0.45)
        elif kind == "bar":
            add_quad(B(*pos), r, up, n, rw * w, rh * h, it["color"], 1.4)
        elif kind == "chip":
            add_quad(B(*(pos + nv * 0.01)), r, up, n, rw * w, rh * h, it["color"], 1.2)
            add_text(it["text"], B(*(pos + nv * 0.03)), r, up, n, rw * w * 0.86, rh * h * 0.62, it["textColor"], it.get("font", "black"), "center")
        elif kind == "text":
            align = it.get("align", "center")
            if align == "left":
                anchor = base + rv * ((rx - 0.5) * w) + uv * dy + nv * (hd + 0.09)
                add_text(it["text"], B(*anchor), r, up, n, rw * w * 0.98, rh * h * 0.84, it["color"], it.get("font", "bold"), "left", bool(it.get("wrap")))
            elif align == "right":
                anchor = base + rv * ((rx + rw - 0.5) * w) + uv * dy + nv * (hd + 0.09)
                add_text(it["text"], B(*anchor), r, up, n, rw * w * 0.98, rh * h * 0.84, it["color"], it.get("font", "bold"), "right", bool(it.get("wrap")))
            else:
                anchor = base + rv * dx + uv * dy + nv * (hd + 0.09)
                add_text(it["text"], B(*anchor), r, up, n, rw * w * 0.98, rh * h * 0.84, it["color"], it.get("font", "bold"), "center", bool(it.get("wrap")))


# Hand-built sign for the helper stand Board WindowGui (Front), copied from the place labels.
BOARD_SIGN = {
    "face": "Front",
    "items": [
        {"kind": "panel", "rect": [0, 0, 1, 1], "color": [10, 25, 50]},
        {"kind": "bar", "rect": [0.0, 0.0, 1.0, 0.012], "color": [0, 212, 255]},
        {"kind": "text", "rect": [0.04, 0.03, 0.92, 0.11], "text": "STUDIO ASSISTANTS", "color": [0, 212, 255], "font": "black", "align": "left"},
        {"kind": "bar", "rect": [0.04, 0.19, 0.012, 0.15], "color": [142, 152, 166]},
        {"kind": "bar", "rect": [0.04, 0.19, 0.92, 0.15], "color": [14, 36, 72]},
        {"kind": "bar", "rect": [0.04, 0.19, 0.012, 0.15], "color": [155, 92, 240]},
        {"kind": "text", "rect": [0.07, 0.21, 0.30, 0.11], "text": "INTERN", "color": [245, 250, 255], "font": "bold", "align": "left"},
        {"kind": "text", "rect": [0.40, 0.21, 0.30, 0.11], "text": "$1,000", "color": [255, 224, 136], "font": "bold", "align": "center"},
        {"kind": "text", "rect": [0.72, 0.21, 0.22, 0.11], "text": "+$1/s", "color": [140, 255, 210], "font": "bold", "align": "right"},
        {"kind": "bar", "rect": [0.04, 0.37, 0.92, 0.15], "color": [14, 36, 72]},
        {"kind": "bar", "rect": [0.04, 0.37, 0.012, 0.15], "color": [74, 139, 224]},
        {"kind": "text", "rect": [0.07, 0.39, 0.30, 0.11], "text": "EDITOR", "color": [245, 250, 255], "font": "bold", "align": "left"},
        {"kind": "text", "rect": [0.40, 0.39, 0.30, 0.11], "text": "$15,000", "color": [255, 224, 136], "font": "bold", "align": "center"},
        {"kind": "text", "rect": [0.72, 0.39, 0.22, 0.11], "text": "+$10/s", "color": [140, 255, 210], "font": "bold", "align": "right"},
        {"kind": "bar", "rect": [0.04, 0.55, 0.92, 0.15], "color": [14, 36, 72]},
        {"kind": "bar", "rect": [0.04, 0.55, 0.012, 0.15], "color": [0, 212, 255]},
        {"kind": "text", "rect": [0.07, 0.57, 0.32, 0.11], "text": "PRODUCER", "color": [245, 250, 255], "font": "bold", "align": "left"},
        {"kind": "text", "rect": [0.40, 0.57, 0.30, 0.11], "text": "$280,000", "color": [255, 224, 136], "font": "bold", "align": "center"},
        {"kind": "text", "rect": [0.72, 0.57, 0.22, 0.11], "text": "+$30/s", "color": [140, 255, 210], "font": "bold", "align": "right"},
        {"kind": "text", "rect": [0.04, 0.80, 0.92, 0.10], "text": "Walk up and press E to hire or upgrade.", "color": [160, 200, 235], "font": "regular", "align": "center"},
    ],
}

def px_rect(x, y, w, h):
    return [x / 640.0, y / 568.0, w / 640.0, h / 568.0]


# Preview of the runtime PropClient BoardScreenGui (640 x 568 canvas, fresh save: level 0).
BOARD_SCREEN_SIGN = {
    "face": "Front",
    "items": [
        {"kind": "panel", "rect": [0, 0, 1, 1], "color": [5, 20, 40]},
        {"kind": "text", "rect": px_rect(32, 18, 576, 62), "text": "UPGRADE BOARD", "color": [235, 248, 255], "font": "black", "align": "center"},
        {"kind": "text", "rect": px_rect(32, 82, 576, 30), "text": "YOUR LEVELS  \u00b7  NEXT COST", "color": [0, 212, 255], "font": "bold", "align": "center"},
        {"kind": "bar", "rect": px_rect(32, 122, 576, 3), "color": [0, 212, 255]},
    ],
}
_ROW_Y = [134, 200, 266, 332]
_ROWS = [("TREADMILL  LV 0/25", "NEXT $100"), ("GRIP  LV 0/4", "NEXT $150"), ("LUCK  LV 0/8", "NEXT $200"), ("SHELF  LV 0/25", "NEXT $400")]
for _i, (_name, _cost) in enumerate(_ROWS):
    _y = _ROW_Y[_i]
    BOARD_SCREEN_SIGN["items"].append({"kind": "text", "rect": px_rect(32, _y, 370, 58), "text": _name, "color": [235, 248, 255], "font": "bold", "align": "left"})
    BOARD_SCREEN_SIGN["items"].append({"kind": "text", "rect": px_rect(404, _y, 204, 58), "text": _cost, "color": [0, 212, 255], "font": "bold", "align": "right"})
BOARD_SCREEN_SIGN["items"] += [
    {"kind": "bar", "rect": px_rect(32, 398, 576, 3), "color": [0, 212, 255]},
    {"kind": "text", "rect": px_rect(32, 406, 576, 32), "text": "TREADMILL LEVEL 0", "color": [235, 248, 255], "font": "regular", "align": "center"},
    {"kind": "text", "rect": px_rect(32, 440, 576, 32), "text": "REBIRTH 0  \u00b7  +0% INCOME", "color": [120, 255, 210], "font": "regular", "align": "center"},
    {"kind": "text", "rect": px_rect(32, 506, 576, 44), "text": "PRESS F OR TAP TO OPEN", "color": [120, 255, 210], "font": "bold", "align": "center"},
]

# ---------------------------------------------------------------------------- load scene + signs
scene_v80 = json.loads((HERE / "scene_v80.json").read_text())
parts = scene_v80["parts"]
by_path = {p["path"]: p for p in parts}

t0 = time.time()
scene_ob, nparts = build_scene_mesh("Scene_V80", parts)
print("[stations_v80] built mesh: %d parts (%.1fs)" % (nparts, time.time() - t0), flush=True)

sign_defs = json.loads((REPO / "sections_v78" / "scene_v78.json").read_text()).get("signs", [])
kept_signs = 0
for sign in sign_defs:
    p = by_path.get(sign["path"])
    if p is None:
        continue
    if not any(key in sign["path"] for key in ("Stations/TrailsStop/TrailsStop", "Stations/SummonPads/SummonBoard", "LaneProps/ManhwaStall_1/BackPanel", "LaneProps/ManhwaStall_2/BackPanel")):
        continue
    add_sign(p, sign)
    kept_signs += 1
hb = by_path.get("Workspace/MapAdditions/HelperStand/Board")
if hb is not None:
    add_sign(hb, BOARD_SIGN)
bs = by_path.get("Workspace/MapAdditions/Yard/Props/UpgradeBoardModel/BoardScreen")
if bs is not None:
    add_sign(bs, BOARD_SCREEN_SIGN)
print("[stations_v80] signs: %d from 0.78 + helper stand board (%.1fs)" % (kept_signs, time.time() - t0), flush=True)

# ---------------------------------------------------------------------------- shots
PLOT_X = [-200, -152, -104, -56, -8]
SHOTS = [
    dict(name="01_rebirth_altar", cam=(60.5, 23.4, 675.0), target=(72.5, 21.2, 698.0), lens=34, dummy=(66.4, 16.16, 690.4, 180)),
    dict(name="02_helper_stand", cam=(42.0, 23.3, 664.6), target=(42.0, 20.4, 690.0), lens=34, dummy=(46.0, 16.16, 687.6, 180)),
    dict(name="03_treadmill_deck", cam=(PLOT_X[1] + 3.2, 21.0, 661.2), target=(PLOT_X[1] + 13.9, 18.5, 674.8), lens=26, dummy=(PLOT_X[1] + 8.5, 16.10, 672.6, -160)),
    dict(name="04_helper_station", cam=(PLOT_X[2] + 7.8, 20.0, 678.3), target=(PLOT_X[2] + 16.8, 18.5, 683.5), lens=23, dummy=(PLOT_X[2] + 20.3, 16.10, 682.0, -107)),
    dict(name="05_upgrade_board", cam=(-238.0, 22.6, 661.5), target=(-261.8, 21.2, 656.0), lens=30, dummy=(-258.4, 16.10, 653.0, 90)),
    dict(name="06_trails_stop", cam=(-192.5, 20.8, 527.0), target=(-202.6, 19.9, 540.4), lens=28, dummy=(-197.56, 16.16, 538.4, 90)),
    dict(name="07_summon_pads", cam=(-291.0, 21.2, 564.0), target=(-316.0, 18.8, 567.5), lens=21, dummy=(-308.4, 16.16, 571.6, 90)),
    dict(name="08_market_mart", cam=(-118.3, 21.7, 452.2), target=(-120.0, 19.6, 463.6), lens=23, dummy=(-117.6, 16.10, 458.7, 180)),
    dict(name="09_market_books", cam=(-197.5, 22.0, 512.4), target=(-213.5, 19.2, 511.4), lens=25, dummy=(-209.0, 16.10, 509.9, 90)),
    dict(name="overview", cam=(75.0, 255.0, 955.0), target=(-128.0, 17.0, 568.0), lens=27, res=(1280, 720), dummy=(42.0, 16.16, 687.0, 180)),
]

cam_data = bpy.data.cameras.new("Cam")
cam_data.sensor_width = 36.0
cam_data.clip_start = 0.1
cam_data.clip_end = 4000.0
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam

for shot in SHOTS:
    if ONLY is not None and shot["name"] not in ONLY:
        continue
    cam_data.lens = shot["lens"]
    origin = B(*shot["cam"])
    cam.location = origin
    cam.rotation_euler = (B(*shot["target"]) - origin).to_track_quat("-Z", "Y").to_euler()
    w, h = shot.get("res", (390, 844))
    if DRAFT:
        w, h = max(1, int(w * 0.5)), max(1, int(h * 0.5))
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(OUT / (shot["name"] + ".png"))
    dummy = make_dummy(*shot["dummy"])
    t1 = time.time()
    bpy.ops.render.render(write_still=True)
    print("[stations_v80] rendered %s (%dx%d, %d samples, %.1fs)" % (shot["name"], w, h, SAMPLES, time.time() - t1), flush=True)
    mesh = dummy.data
    bpy.data.objects.remove(dummy, do_unlink=True)
    bpy.data.meshes.remove(mesh)

print("[stations_v80] render pass done (%.1fs)" % (time.time() - t0), flush=True)
