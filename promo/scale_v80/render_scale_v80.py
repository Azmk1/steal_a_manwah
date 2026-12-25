"""render_scale_v80.py - Box-proxy renders for the 0.82.0 model scale pass (SCALE_V80).

Run from the repo root:
    ./blender/blender --background --factory-startup --python promo/scale_v80/render_scale_v80.py -- [--samples N] [--only fam1,fam2] [--draft]

Input : promo/scale_v80/scene_parts.json (written by devtools/scalev80/export_render_parts.luau
        from the part tables in Place1.rbxl and the targets in devtools/scalev80/ScaleV80.luau).
Output: promo/scale_v80/raw/<family>_before.png, <family>_after.png, kept_lineup.png

Every family uses ONE fixed orthographic camera (framed on the larger "after" scene) for both
frames, the same lights and the same R15 dummy (real R15 rig part table, 5.4572 studs tall).
Roblox (x, y, z) maps to Blender (x, z, y): Blender Z is up, the camera sits on the -Y side
(front of the stall / treadmill console / altar steps).
"""

import json
import math
import sys
import time
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
DATA = json.loads((HERE / "scene_parts.json").read_text())
OUT = HERE / "raw"
OUT.mkdir(parents=True, exist_ok=True)

RES = (844, 390)
SAMPLES = 16
ONLY = None
DRAFT = False
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
i = 0
while i < len(argv):
    if argv[i] == "--samples":
        SAMPLES = int(argv[i + 1])
        i += 1
    elif argv[i] == "--only":
        ONLY = set(argv[i + 1].split(","))
        i += 1
    elif argv[i] == "--draft":
        DRAFT = True
    i += 1
if DRAFT:
    SAMPLES = min(SAMPLES, 6)
    RES = (422, 195)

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
scene.view_settings.exposure = -0.08
scene.render.threads_mode = "AUTO"

world = bpy.data.worlds.new("Night")
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.035, 0.052, 0.10, 1.0)
bg.inputs[1].default_value = 0.45
scene.world = world


def add_sun(name, rx, rz, energy, color):
    light = bpy.data.lights.new(name, "SUN")
    light.energy = energy
    light.angle = math.radians(6.0)
    light.color = color
    ob = bpy.data.objects.new(name, light)
    ob.rotation_euler = (math.radians(rx), 0.0, math.radians(rz))
    scene.collection.objects.link(ob)
    return ob


FIXED = [
    add_sun("SunKey", 52, 214, 3.5, (1.0, 0.95, 0.86)),
    add_sun("SunFill", 48, 32, 0.55, (0.78, 0.88, 1.0)),
    add_sun("SunRim", 62, 150, 0.55, (0.72, 0.82, 1.0)),
]

# ---------------------------------------------------------------------------- materials
MAT_CACHE = {}


def make_mat(rgb, kind="matte", t=0.0):
    r, g, b = rgb
    key = (int(r), int(g), int(b), kind, round(t, 2))
    if key in MAT_CACHE:
        return MAT_CACHE[key]
    m = bpy.data.materials.new("M_%d_%d_%d_%s_%s" % (int(r), int(g), int(b), kind, key[4]))
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    base = (r / 255.0, g / 255.0, b / 255.0, 1.0)
    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Roughness"].default_value = 0.82 if kind == "matte" else 0.35
    if kind == "neon":
        bsdf.inputs["Emission Color"].default_value = base
        bsdf.inputs["Emission Strength"].default_value = 1.35
        bsdf.inputs["Roughness"].default_value = 0.3
    if kind == "neon_dim":
        bsdf.inputs["Base Color"].default_value = (r * 0.45 / 255.0, g * 0.45 / 255.0, b * 0.45 / 255.0, 1.0)
        bsdf.inputs["Emission Color"].default_value = base
        bsdf.inputs["Emission Strength"].default_value = 0.3
        bsdf.inputs["Roughness"].default_value = 0.25
    if kind == "metal":
        bsdf.inputs["Metallic"].default_value = 0.65
        bsdf.inputs["Roughness"].default_value = 0.38
    if t > 0.01:
        bsdf.inputs["Alpha"].default_value = max(0.2, 1.0 - t)
    MAT_CACHE[key] = m
    return m


def lighten(rgb, f):
    return tuple(min(255, int(c + (255 - c) * (f - 1.0) * 0.9)) for c in rgb)


def darken(rgb, f):
    return tuple(int(c * f) for c in rgb)


def mix(a, b, f):
    return tuple(int(a[k] + (b[k] - a[k]) * f) for k in range(3))


ACTOR_BASE = {
    "r15": (224, 218, 206),
    "helper_intern": (46, 148, 170),
    "helper_editor": (66, 108, 190),
    "helper_producer": (128, 96, 176),
    "manhwa_stall": (74, 88, 122),
    "treadmill": (56, 66, 92),
    "rebirth_altar": (66, 78, 112),
    "bench": (72, 86, 116),
    "upgrade_board": (58, 70, 106),
    "lamp_post": (58, 66, 92),
    "zone_sign": (52, 64, 102),
    "market_crate_stack": (98, 84, 88),
}
ACTOR_NEON = {
    "helper_intern": (120, 236, 250),
    "helper_editor": (130, 180, 255),
    "helper_producer": (196, 150, 255),
    "manhwa_stall": (255, 186, 96),
    "treadmill": (84, 214, 255),
    "rebirth_altar": (182, 128, 255),
    "bench": (96, 214, 238),
    "upgrade_board": (96, 214, 238),
    "lamp_post": (255, 222, 156),
    "zone_sign": (120, 196, 255),
    "market_crate_stack": (255, 196, 110),
}


def part_look(actor, part):
    n = part["n"]
    m = part.get("m", "")
    t = part.get("t", 0.0)
    base = ACTOR_BASE.get(actor, (90, 96, 120))
    neon = ACTOR_NEON.get(actor, (120, 200, 255))
    if actor == "r15":
        c = lighten(base, 1.08) if n == "Head" else base
        return c, "matte", 0.0
    if actor.startswith("helper"):
        if n == "Head":
            c = lighten(base, 1.5)
        elif n in ("LeftHand", "RightHand"):
            c = lighten(base, 1.25)
        elif n in ("LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg"):
            c = darken(base, 0.72)
        else:
            c = base
        return c, "matte", 0.0
    if m == "Neon" or "Accent" in n or "Glow" in n or "Neon" in n or "Display" in n or "Gem" in n:
        kind = "neon_dim" if max(part["s"]) > 1.3 else "neon"
        return neon, kind, 0.0
    c = base
    kind = "matte"
    if "BeltSlat" in n:
        c = (150, 158, 172)
    elif "Belt" in n:
        c = (22, 25, 34)
    elif "Roof" in n or "Awning" in n or "Valance" in n:
        c = mix(base, (34, 96, 126), 0.62)
    elif "RidgeBook" in n or "Book" in n:
        c = (228, 216, 190)
    elif "Counter" in n or "Wood" in n:
        c = (108, 84, 74)
    elif "Seat" in n:
        c = (120, 92, 76)
    elif "Ring" in n or "Trim" in n or "Gold" in n or "Rune" in n:
        c = (204, 166, 90)
        kind = "metal"
    elif "Bowl" in n or "Core" in n or "Halo" in n:
        c = mix(base, (150, 120, 220), 0.35)
        kind = "metal"
    elif "Step" in n or "Base" in n or "Deck" in n or "Frame" in n or "Skirt" in n or "Cap" in n:
        c = darken(base, 0.76)
    elif "Post" in n or "Riser" in n or "Leg" in n or "Rail" in n or "Console" in n or "Bezel" in n:
        c = darken(base, 0.86)
    elif "Sign" in n:
        c = darken(base, 0.9)
    elif "Crate" in n:
        c = mix(base, (120, 96, 88), 0.5)
    if n == "Head":
        c = lighten(base, 1.3)
    if t > 0.05:
        kind = "glass"
    return c, kind, t


# ---------------------------------------------------------------------------- mesh + helpers
BOX = bpy.data.meshes.new("BoxMesh")
BOX.from_pydata(
    [(-0.5, -0.5, -0.5), (0.5, -0.5, -0.5), (0.5, 0.5, -0.5), (-0.5, 0.5, -0.5), (-0.5, -0.5, 0.5), (0.5, -0.5, 0.5), (0.5, 0.5, 0.5), (-0.5, 0.5, 0.5)],
    [],
    [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)],
)
BOX.update()

# Ground slab
GROUND_MAT = make_mat((17, 23, 40), "matte")
gm = bpy.data.meshes.new("GroundMesh")
G = 400.0
gm.from_pydata([(-G, -G, 0), (G, -G, 0), (G, G, 0), (-G, G, 0)], [], [(0, 1, 2, 3)])
gm.update()
ground = bpy.data.objects.new("Ground", gm)
ground.location = (0, 0, -0.002)
ground.data.materials.append(GROUND_MAT)
scene.collection.objects.link(ground)

cam_data = bpy.data.cameras.new("Cam")
cam_data.type = "ORTHO"
cam_data.clip_start = 0.1
cam_data.clip_end = 900.0
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam

FRAME_OBJECTS = []


def clear_frame():
    for ob in FRAME_OBJECTS:
        bpy.data.objects.remove(ob, do_unlink=True)
    FRAME_OBJECTS.clear()


def build_frame(actors, frame):
    """Create one box object per part (mesh copy carries the object's material)."""
    pi = 0
    for a in actors:
        parts = a[frame]
        ax, az = a["x"], a["z"]
        for p in parts:
            c, kind, t = part_look(a["actor"], p)
            mesh = BOX.copy()
            mesh.materials.append(make_mat(c, kind, t))
            ob = bpy.data.objects.new("P_%s_%s" % (a["actor"], p["n"]), mesh)
            sx, sy, sz = p["s"]
            # Every box gets its own tiny shrink step: touching rig parts share coplanar faces
            # (same width/depth, overlapping height), which z-fight to black stripes otherwise.
            pi += 1
            k = 0.9985 - 0.0009 * (pi % 9)
            ob.scale = (sx * k, sz * k, sy * k)
            ob.location = (ax + p["c"][0], az + p["c"][2], p["c"][1])
            scene.collection.objects.link(ob)
            FRAME_OBJECTS.append(ob)


def world_bounds(actors, frame):
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for a in actors:
        for p in a[frame]:
            bx = a["x"] + p["c"][0]
            by = a["z"] + p["c"][2]
            bz = p["c"][1]
            for k in range(3):
                s = p["s"][k] / 2.0
                c = (bx, by, bz)[k]
                if c - s < mn[k]:
                    mn[k] = c - s
                if c + s > mx[k]:
                    mx[k] = c + s
    return mn, mx


def set_camera(actors, frame):
    """Orthographic camera fixed on the 'after' frame; same used for before/after."""
    mn, mx = world_bounds(actors, frame)
    target = (mn + mx) * 0.5
    az = math.radians(24.0)
    el = math.radians(13.0)
    direction = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    fwd = -direction
    right = fwd.cross(Vector((0, 0, 1))).normalized()
    up = right.cross(fwd).normalized()
    aspect = RES[0] / RES[1]
    us, vs = [], []
    for x in (mn.x, mx.x):
        for y in (mn.y, mx.y):
            for z in (mn.z, mx.z):
                d = Vector((x, y, z)) - target
                us.append(d.dot(right))
                vs.append(d.dot(up))
    uc = (min(us) + max(us)) * 0.5
    vc = (min(vs) + max(vs)) * 0.5
    w = max(us) - min(us)
    h = max(vs) - min(vs)
    target = target + right * uc + up * vc
    cam_data.ortho_scale = max(w * 1.12, h * 1.12 * aspect)
    R = 140.0
    cam.location = target + direction * R
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    return mn, mx


def render(name):
    scene.render.resolution_x = RES[0]
    scene.render.resolution_y = RES[1]
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(OUT / (name + ".png"))
    t1 = time.time()
    bpy.ops.render.render(write_still=True)
    print("[scale_v80] rendered %s (%dx%d, %d samples, %.1fs)" % (name, RES[0], RES[1], SAMPLES, time.time() - t1), flush=True)


t0 = time.time()
for fam in DATA["families"]:
    name = fam["name"]
    if ONLY is not None and name not in ONLY:
        continue
    if fam.get("single"):
        actors = fam["after"]
        clear_frame()
        set_camera(actors, "after")
        build_frame(actors, "after")
        render(name)
        continue
    # One camera for both frames, framed on the "after" scene.
    clear_frame()
    mn, mx = set_camera(fam["after"], "after")
    print("[scale_v80] %s after bounds %.2f x %.2f x %.2f" % (name, mx.x - mn.x, mx.y - mn.y, mx.z - mn.z), flush=True)
    cam_loc = cam.location.copy()
    cam_rot = cam.rotation_euler.copy()
    ortho = cam_data.ortho_scale
    for frame in ("before", "after"):
        clear_frame()
        cam.location = cam_loc
        cam.rotation_euler = cam_rot
        cam_data.ortho_scale = ortho
        build_frame(fam[frame], frame)
        render("%s_%s" % (name, frame))

clear_frame()
print("[scale_v80] done (%.1fs)" % (time.time() - t0), flush=True)
