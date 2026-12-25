#!/usr/bin/env python3
"""Headless Blender proxy renders for the 0.78.0 Safe Zone and Plots Pass.

Reads  : sections_v78/scene_v77.json (current place, before), sections_v78/scene_v78.json (after, with sign specs)
Writes : promo/sections_v78/*.png
Run    : ./blender/blender --background --factory-startup --python sections_v78/render_sections_v78.py -- [--samples N] [--only a,b] [--draft]

Coordinates: Roblox (x, y, z) -> Blender (x, z, y). Signs use the real Michroma / Rajdhani fonts and the
navy glass palette from docs/HUD_LOOK.md. Proxy renders from the place coordinates, not in-engine screenshots.
"""
import json
import math
import sys
import time
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
OUT = REPO / "promo" / "sections_v78"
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
bg.inputs[0].default_value = (0.48, 0.68, 0.93, 1.0)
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

COL = {"before": bpy.data.collections.new("V77"), "after": bpy.data.collections.new("V78")}
for c in COL.values():
    scene.collection.children.link(c)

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
        bsdf.inputs["Emission Strength"].default_value = 2.6 if tr < 0.05 else 1.1
    if tr > 0.01:
        bsdf.inputs["Alpha"].default_value = max(0.15, 1.0 - tr)
    MAT_CACHE[key] = m
    return m


def text_mat(rgb, strength=1.7):
    rgb = tuple(rgb[:3])
    key = ("text", rgb, strength)
    if key in MAT_CACHE:
        return MAT_CACHE[key]
    m = bpy.data.materials.new("T_%d_%d_%d" % rgb)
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


def sphere_template(seg=12, ring=6):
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


def build_mesh(name, parts):
    """One combined mesh for the whole scene: fast to build, fast for Cycles."""
    verts, faces, face_mat, mats, mat_idx = [], [], [], [], {}

    def material_for(rgb, kind, tr):
        m = mat_for(rgb, kind, tr)
        if m.name not in mat_idx:
            mat_idx[m.name] = len(mats)
            mats.append(m)
        return mat_idx[m.name]

    def push(tv, tf, pos, scale, yaw, mi):
        base = len(verts)
        c, s = math.cos(math.radians(-yaw)), math.sin(math.radians(-yaw))
        for (lx, ly, lz) in tv:
            x = lx * scale[0]
            y = ly * scale[1]
            z = lz * scale[2]
            rx = x * c - y * s
            ry = x * s + y * c
            verts.append((pos[0] + rx, pos[1] + ry, pos[2] + z))
        for f in tf:
            faces.append(tuple(base + i for i in f))
            face_mat.append(mi)

    n = 0
    for p in parts:
        if not in_region(p):
            continue
        pos = (p["x"], p["z"], p["y"])
        scale = (max(p["sx"], 0.02), max(p["sz"], 0.02), max(p["sy"], 0.02))
        mi = material_for((p["r"], p["g"], p["b"]), kind_of(p["material"]), p["transparency"])
        shape = (p.get("shape") or "").split(".")[-1]
        if shape == "Ball":
            push(SPHERE_V, SPHERE_F, pos, scale, p["yaw"], mi)
        else:
            push(CUBE_V, CUBE_F, pos, scale, p["yaw"], mi)
        n += 1
    # ground skirt (grass) so the aerial view never shows void outside the floor slab
    mi = material_for((98, 190, 92), "plastic", 0.0)
    push([(-750, -750, 0), (750, -750, 0), (750, 750, 0), (-750, 750, 0)], [(0, 1, 2, 3)], (-150, 580, 16.0), (1, 1, 1), 0, mi)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    for m in mats:
        mesh.materials.append(m)
    for poly, mi in zip(mesh.polygons, face_mat):
        poly.material_index = mi
    ob = bpy.data.objects.new(name, mesh)
    return ob, n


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


def add_quad(coll, center_b, right, up, normal, w, h, rgb, strength=0.9):
    mesh = bpy.data.meshes.new("quad")
    mesh.from_pydata([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], [], [(0, 1, 2, 3)])
    mesh.update()
    mesh.materials.append(text_mat(rgb, strength))
    ob = bpy.data.objects.new("sign_quad", mesh)
    coll.objects.link(ob)
    ob.matrix_world = basis(center_b, right, up, normal)


def add_text(coll, text, center_b, right, up, normal, max_w, max_h, rgb, kind, wrap=False):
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
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.size = 1.0
    cu.extrude = 0.0
    cu.space_line = 0.95
    cu.materials.append(text_mat(rgb, 1.9))
    ob = bpy.data.objects.new("sign_text", cu)
    coll.objects.link(ob)
    m = basis(center_b, right, up, normal, False)
    ob.matrix_world = m
    bpy.context.view_layer.update()
    dims = ob.dimensions
    s = 1.0
    if dims.x > 1e-6 and dims.y > 1e-6:
        s = min(max_w / dims.x, max_h / dims.y)
    ob.matrix_world = m @ Matrix.Scale(s, 4)


def add_sign(coll, part, sign):
    face = sign["face"]
    yaw = math.radians(part.get("yaw", 0.0))
    sx, sy, sz = part["sx"], part["sy"], part["sz"]
    if face == "Front":
        n0, r0, w, h, hd = (0, 0, -1), (-1, 0, 0), sx, sy, sz / 2.0
    elif face == "Back":
        n0, r0, w, h, hd = (0, 0, 1), (1, 0, 0), sx, sy, sz / 2.0
    elif face == "Left":
        n0, r0, w, h, hd = (-1, 0, 0), (0, 0, 1), sz, sy, sx / 2.0
    else:
        n0, r0, w, h, hd = (1, 0, 0), (0, 0, -1), sz, sy, sx / 2.0
    c, s = math.cos(yaw), math.sin(yaw)

    def rot(v):
        return (v[0] * c + v[2] * s, v[1], -v[0] * s + v[2] * c)

    n, r, up = rot(n0), rot(r0), (0, 1, 0)
    # B(x, y, z) = (x, z, y) is a mirror projection, so an in-engine sign is the horizontal mirror of the
    # world-space layout. Mirror every sign horizontally (rect x offsets and glyph axis) to compensate:
    # the render then reads left-to-right and left/right exactly like the player sees it in Roblox.
    r = (-r[0], -r[1], -r[2])
    base = Vector((part["x"], part["y"], part["z"]))
    rv, uv, nv = Vector(r), Vector(up), Vector(n)
    for it in sign["items"]:
        rx, ry, rw, rh = it["rect"]
        dx = (rx + rw / 2.0 - 0.5) * w
        dy = (0.5 - (ry + rh / 2.0)) * h
        pos = base + rv * dx + uv * dy + nv * (hd + 0.06)
        if it["kind"] == "bar":
            add_quad(coll, B(*pos), r, up, n, rw * w, rh * h, it["color"], 1.4)
        elif it["kind"] == "chip":
            add_quad(coll, B(*(pos + nv * 0.01)), r, up, n, rw * w, rh * h, it["color"], 1.2)
            add_text(coll, it["text"], B(*(pos + nv * 0.03)), r, up, n, rw * w * 0.86, rh * h * 0.62, it["textColor"], it.get("font", "black"))
        elif it["kind"] == "text":
            add_text(coll, it["text"], B(*pos), r, up, n, rw * w * 0.98, rh * h * 0.84, it["color"], it.get("font", "bold"), bool(it.get("wrap")))


# ---------------------------------------------------------------------------- build both scenes
def load_scene(path):
    return json.loads((HERE / path).read_text())


before = load_scene("scene_v77.json")["parts"]
after_scene = load_scene("scene_v78.json")
after = after_scene["parts"]
after_by_path = {p["path"]: p for p in after}

t0 = time.time()
for key, parts in (("before", before), ("after", after)):
    ob, n = build_mesh("Scene_" + key, parts)
    COL[key].objects.link(ob)
    print("[sections_v78] built %s mesh: %d parts, %d verts (%.1fs)" % (key, n, len(ob.data.vertices), time.time() - t0), flush=True)

for sign in after_scene.get("signs", []):
    part = after_by_path.get(sign["path"])
    if part is None:
        continue
    add_sign(COL["after"], part, sign)
print("[sections_v78] signs built (%.1fs)" % (time.time() - t0), flush=True)

# ---------------------------------------------------------------------------- shots
PLOT_X = [-200, -152, -104, -56, -8]
SHOTS = [
    dict(name="overview_after", coll="after", cam=(75, 255, 955), target=(-128, 16.5, 568), lens=27, res=(1280, 720)),
    dict(name="overview_before", coll="before", cam=(75, 255, 955), target=(-128, 16.5, 568), lens=27, res=(1280, 720)),
    dict(name="spawn_from_avenue_before", coll="before", cam=(-186, 22.8, 471), target=(-187, 21.6, 420), lens=22, res=(1024, 576)),
    dict(name="spawn_from_avenue_after", coll="after", cam=(-186, 22.8, 471), target=(-187, 21.6, 420), lens=22, res=(1024, 576)),
    dict(name="spawn_view_toward_plots", coll="after", cam=(-188, 22.4, 399), target=(-188, 22.0, 447), lens=21, res=(1024, 576)),
    dict(name="spawn_view_toward_zones", coll="after", cam=(-158, 23.2, 434), target=(-200, 21.0, 402), lens=19, res=(1024, 576)),
    dict(name="gate_plot1_before", coll="before", cam=(PLOT_X[0] + 2.2, 23.1, 651.5), target=(PLOT_X[0] + 3.6, 21.3, 683.5), lens=21, res=(1024, 576)),
    dict(name="station_rebirth_altar", coll="after", cam=(52, 24.0, 672), target=(72, 20.9, 700), lens=24, res=(1024, 576)),
    dict(name="station_helper_stand", coll="after", cam=(42, 23.6, 671), target=(42, 20.2, 690), lens=24, res=(1024, 576)),
    dict(name="station_treadmill_deck", coll="after", cam=(PLOT_X[1] + 5.5, 22.6, 657.0), target=(PLOT_X[1] + 8.5, 19.2, 682.0), lens=20, res=(1024, 576)),
    dict(name="station_helper_station", coll="after", cam=(PLOT_X[3] + 10.6, 22.4, 670.2), target=(PLOT_X[3] + 15.6, 18.3, 682.0), lens=22, res=(1024, 576)),
    dict(name="station_upgrade_board", coll="after", cam=(-233, 23.0, 659.5), target=(-262, 21.2, 656), lens=24, res=(1024, 576)),
    dict(name="station_trails_stop", coll="after", cam=(-186, 21.8, 548), target=(-203, 20.3, 540.5), lens=24, res=(1024, 576)),
    dict(name="station_summon_pads", coll="after", cam=(-299.5, 21.6, 566), target=(-319, 18.6, 566), lens=20, res=(1024, 576)),
    dict(name="station_market_mart", coll="after", cam=(-116.5, 21.9, 455.0), target=(-120, 20.3, 465.0), lens=24, res=(1024, 576)),
    dict(name="station_market_books", coll="after", cam=(-202, 21.9, 512), target=(-212.8, 20.4, 512), lens=24, res=(1024, 576)),
    dict(name="station_sell_stall", coll="after", cam=(-9, 24.6, 475), target=(8, 20.8, 492), lens=24, res=(1024, 576)),
]
for i, cx in enumerate(PLOT_X):
    SHOTS.append(dict(name="gate_plot%d" % (i + 1), coll="after", cam=(cx + 2.2, 23.1, 651.5), target=(cx + 3.6, 21.3, 683.5), lens=21, res=(1024, 576)))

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
    COL["after"].hide_render = shot["coll"] != "after"
    COL["before"].hide_render = shot["coll"] != "before"
    cam_data.lens = shot["lens"]
    origin = B(*shot["cam"])
    cam.location = origin
    cam.rotation_euler = (B(*shot["target"]) - origin).to_track_quat("-Z", "Y").to_euler()
    w, h = shot["res"]
    if DRAFT:
        w, h = int(w * 0.5), int(h * 0.5)
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(OUT / (shot["name"] + ".png"))
    t1 = time.time()
    bpy.ops.render.render(write_still=True)
    print("[sections_v78] rendered %s (%dx%d, %d samples, %.1fs)" % (shot["name"], w, h, SAMPLES, time.time() - t1), flush=True)

print("[sections_v78] render pass done (%.1fs)" % (time.time() - t0), flush=True)
