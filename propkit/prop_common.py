"""Shared pieces for the prop kit: palette, context, GLB export/check, static rest table, preview render.

Reuses the unit kit geometry (blender/unit_geom.py, blender/unit_parts.py) and the guardian kit
export helpers (blender/guardians/guardian_common.py). One GLB node per named part, one white
material with COLOR_0 vertex colours, Y-up studs (1 unit = 1 stud), front = -Z, left = -X.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

BLENDER_DIR = Path(__file__).resolve().parent.parent / "blender"
for p in (str(BLENDER_DIR), str(BLENDER_DIR / "guardians")):
    if p not in sys.path:
        sys.path.insert(0, p)

from guardian_common import export_glb_objects, inspect_glb, rnd, slug, write_static_rest  # noqa: E402,F401
from unit_geom import Palette, PartMesh, make_mesh_object  # noqa: E402
from unit_parts import make_layout  # noqa: E402

# Every colour key a prop or helper spec can override. Keys with "floor"/"backdrop" are preview colours only.
PROP_COLORS = {
    # structure
    "body": "#2A3244", "body_dark": "#1B2233", "body_light": "#3E4966",
    "trim": "#66728F", "trim_dark": "#3B4560",
    "accent": "#EEF3FA", "dark": "#101018", "metal": "#C9D4E3", "shirt": "#F4F6FA",
    # neon / glow (real emission in the preview, Neon material in game)
    "glow": "#1E90FF", "glow2": "#00D4FF", "glow3": "#F2FBFF",
    # stone
    "stone": "#8C93A3", "stone_dark": "#5A6070", "stone_light": "#B3BAC8",
    # wood and fabric
    "wood": "#A9744A", "wood_dark": "#6E4A2E", "wood_light": "#C99562",
    "fabric_red": "#E84A5F", "fabric_cream": "#FFF4DC",
    # board screen (dark, not emissive) and its frame
    "screen": "#071426", "screen_frame": "#16233B",
    # comic covers and paper
    "cover_red": "#E84A5F", "cover_blue": "#2F7DE1", "cover_gold": "#FFC43C",
    "cover_mint": "#3FD6A8", "cover_purple": "#9B6BFF", "cover_pink": "#FF8FB8",
    "paper": "#FFF8E6", "paper_dark": "#D9CBA8",
    # helper characters
    "skin": "#F0C39A", "skin_dark": "#D79C78", "hair": "#1A1A22", "hair_hi": "#3A3A4A",
    "eye": "#231A17", "eye_hi": "#FFFFFF", "brow": "#14141A", "mouth": "#6E3B3A",
    "lip": "#D9536B", "blush": "#F28FA0",
    "top": "#2B3242", "top_dark": "#1D2331", "sleeves": "#2B3242", "forearms": "#2B3242",
    "cuffs": "#F2F3F5", "collar": "#F2F3F5", "tie": "#B03A2E", "ribbon": "#FFD447",
    "buttons": "#E4BE6A", "pants": "#20242F", "belt": "#14161E", "socks": "#F4F4F6",
    "shoes": "#15161A", "sole": "#EDEDF0", "shoe_accent": "#D9B25F", "hands": "#F0C39A",
    "gold": "#FFD24A", "gold_dark": "#B9861C", "hairclip": "#FFD447", "blush_on": "#F28FA0",
    "frame": "#16181D", "lens": "#26384A",
    "pen": "#E5394B", "pen_gold": "#FFD24A",
    "lanyard": "#1ABCAC", "badge": "#F4F6FA", "badge_trim": "#FFD24A",
    "watch": "#FFD24A", "cane": "#241A3C",
    "coat": "#2B3242", "coat_inner": "#3A4358", "tights": "#232C48",
}
PREVIEW_ONLY_KEYS = {"floor", "backdrop"}
GLOW_KEYS = {"glow", "glow2", "glow3"}
EMISSIVE = {"glow": 4.0, "glow2": 4.0, "glow3": 4.6, "eye_hi": 0.5}
METALLIC = {
    "metal": 0.8, "gold": 0.75, "gold_dark": 0.6, "pen_gold": 0.7, "watch": 0.8,
    "trim": 0.3, "buttons": 0.55, "frame": 0.3, "lens": 0.4, "hairclip": 0.3,
}
ROUGH = {
    "screen": 0.25, "lens": 0.08, "metal": 0.25, "gold": 0.3, "gold_dark": 0.35,
    "watch": 0.2, "pen_gold": 0.3, "pen": 0.4, "shoes": 0.42, "glass": 0.08,
}


def make_palette(colors):
    """Palette for the preview materials and the linear vertex colours (COLOR_0)."""
    p = Palette()
    for key, hexcolor in colors.items():
        if key in PREVIEW_ONLY_KEYS:
            continue
        p.define(key, str(hexcolor), ROUGH.get(key, 0.6), METALLIC.get(key, 0.0), EMISSIVE.get(key, 0.0))
    return p


class PropCtx:
    """Context for static props (rig=False) and rigged helpers (rig=True)."""

    def __init__(self, spec, rig=False):
        self.spec = spec
        cols = dict(PROP_COLORS)
        cols.update(spec.get("colors") or {})
        self.colors = cols
        self.pal = make_palette(cols)
        self.parts = {}
        self.order = []
        self.scale = 1.0
        self.rig = rig
        if rig:
            self.dims, self.nominal, self.pivots = make_layout(spec.get("build", "regular"))
            for k, v in self.dims.items():
                setattr(self, k, v)

    def add(self, name):
        if name not in self.parts:
            origin = self.nominal[name] if self.rig else (0.0, 0.0, 0.0)
            self.parts[name] = PartMesh(name, origin, self.pal)
            self.order.append(name)
        return self.parts[name]

    # alias so builders can read like the unit kit
    def part(self, name):
        return self.add(name)


def part_is_glow(part):
    return any(m in GLOW_KEYS for m in part.fmat)


def model_bounds(ctx):
    """R-space bounds of all parts (min/max of the part boxes), in studs."""
    mn = [1e9, 1e9, 1e9]
    mx = [-1e9, -1e9, -1e9]
    for p in ctx.parts.values():
        for i in range(3):
            mn[i] = min(mn[i], p.center[i] - p.size[i] / 2.0)
            mx[i] = max(mx[i], p.center[i] + p.size[i] / 2.0)
    return [round(v, 4) for v in mn], [round(v, 4) for v in mx]


# ============================ preview render (static props) ============================
def _hex_rgb(h):
    h = str(h).lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def _look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def _add_area(collection, name, loc, target, energy, size, color=(1.0, 1.0, 1.0)):
    light = bpy.data.lights.new(name, "AREA")
    light.energy = energy
    light.size = size
    light.color = color
    obj = bpy.data.objects.new(name, light)
    collection.objects.link(obj)
    obj.location = loc
    _look_at(obj, target)
    return obj


def _add_plane(collection, name, size, loc, rot, color, rough=0.92):
    mesh = bpy.data.meshes.new(name)
    h = size / 2.0
    mesh.from_pydata([(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0)], [], [(0, 1, 2, 3)])
    mesh.update()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    return obj


def render_prop_preview(scene, part_objs, out_path, floor_hex="#3A4658", backdrop_hex="#202B40",
                        samples=10, res=(640, 520), direction=(0.80, 1.42, 0.45)):
    """3/4 Cycles CPU preview: camera at the model's front-right (Blender +X, +Y), slightly above."""
    stage = bpy.data.collections.new("PropPreviewStage")
    scene.collection.children.link(stage)

    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in part_objs:
        for v in o.data.vertices:
            w = o.location + v.co
            for i in range(3):
                mn[i] = min(mn[i], w[i])
                mx[i] = max(mx[i], w[i])
    center = (mn + mx) * 0.5
    radius = max(0.6, (mx - mn).length * 0.5)

    _add_plane(stage, "pv_floor", max(40.0, 24.0 * radius), (0.0, 0.0, mn.z - 0.02),
               (0.0, 0.0, 0.0), _hex_rgb(floor_hex))
    _add_plane(stage, "pv_wall", max(60.0, 30.0 * radius), (0.0, center.y - 3.4 * radius, center.z + 6.0 * radius),
               (math.radians(-90), 0.0, 0.0), _hex_rgb(backdrop_hex))

    _add_area(stage, "pv_key", (center.x - 2.0 * radius, center.y + 2.6 * radius, center.z + 3.0 * radius),
              (center.x, center.y, center.z), 210.0 * radius * radius, 3.2 * radius, (1.0, 0.96, 0.90))
    _add_area(stage, "pv_fill", (center.x + 3.0 * radius, center.y + 2.4 * radius, center.z + 1.4 * radius),
              (center.x, center.y, center.z), 70.0 * radius * radius, 3.2 * radius, (0.82, 0.90, 1.0))
    _add_area(stage, "pv_rim", (center.x + 0.2 * radius, center.y - 2.2 * radius, center.z + 2.8 * radius),
              (center.x, center.y, center.z), 130.0 * radius * radius, 2.6 * radius, (0.72, 0.84, 1.0))

    cam_data = bpy.data.cameras.new("pv_camera")
    cam_data.lens = 50.0
    cam = bpy.data.objects.new("pv_camera", cam_data)
    stage.objects.link(cam)
    rx, ry = res
    hfov = 2.0 * math.atan(18.0 / 50.0)
    vfov = 2.0 * math.atan(math.tan(hfov / 2.0) * (ry / rx)) if ry < rx else hfov
    dist = radius / math.sin(min(hfov, vfov) / 2.0) * 1.06
    direction = Vector(direction).normalized()
    cam.location = center + direction * dist
    _look_at(cam, center)
    scene.camera = cam

    world = bpy.data.worlds.new("pv_world")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.16, 0.22, 0.36, 1.0)
    bg.inputs[1].default_value = 0.55
    scene.world = world

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x, scene.render.resolution_y = rx, ry
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    for vt, look in (("AgX", "AgX - Medium High Contrast"), ("AgX", "Medium High Contrast"), ("Standard", "None")):
        try:
            scene.view_settings.view_transform = vt
            scene.view_settings.look = look
            break
        except Exception:
            continue
    scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)


__all__ = [
    "GLOW_KEYS", "PROP_COLORS", "PropCtx", "bpy", "export_glb_objects", "inspect_glb", "make_mesh_object",
    "model_bounds", "part_is_glow", "render_prop_preview", "rnd", "slug", "write_static_rest",
]
