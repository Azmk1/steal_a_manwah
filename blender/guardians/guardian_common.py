"""Shared pieces for the guardian kit: palette, context, GLB export and check.

The guardian kit reuses the unit kit primitives (blender/unit_geom.py, blender/unit_parts.py):
the same 16 R15 part meshes, one white material with COLOR_0 vertex colours, Y-up studs,
character faces -Z, left limbs at -X.
"""
import json
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

BLENDER_DIR = Path(__file__).resolve().parent.parent
if str(BLENDER_DIR) not in sys.path:
    sys.path.insert(0, str(BLENDER_DIR))

from unit_geom import Palette, hex_linear, make_mesh_object  # noqa: E402
from unit_parts import R15, UnitCtx, make_layout  # noqa: E402

# Defaults for every guardian colour key. Specs override what they need.
COLOR_DEFAULTS = {
    "body": "#3A4256",
    "body_dark": "#232838",
    "body_light": "#586484",
    "trim": "#F2C14E",
    "trim_dark": "#A67C28",
    "glow": "#35D6FF",
    "glow2": "#FFE066",
    "skin": "#F0C39A",
    "skin_dark": "#D79C78",
    "hair": "#1A1A22",
    "hair_hi": "#3A3A4A",
    "eye": "#FFFFFF",
    "pants": "#232838",
    "shoes": "#15161C",
    "sole": "#E8E8EE",
    "hands": "#F0C39A",
    "accent": "#F4F6FA",
    "dark": "#101018",
    "metal": "#C9D4E3",
    "mouth": "#4A2420",
    "shirt": "#F4F6FA",
    "stone": "#8C93A3",
    "stone_dark": "#5A6070",
    "stone_light": "#B3BAC8",
}
# Keys that glow in the Blender preview render (real emission; vertex colours carry the bright base).
EMISSIVE = {"glow": 4.0, "glow2": 4.0, "eye": 3.0}
METALLIC = {"metal": 0.8, "trim": 0.35}


def setup_guardian_palette(colors):
    p = Palette()
    for key, default in COLOR_DEFAULTS.items():
        hexcolor = str(colors.get(key, default))
        p.define(key, hexcolor, 0.55, METALLIC.get(key, 0.0), EMISSIVE.get(key, 0.0))
    p.define("glow_line", str(colors.get("glow", COLOR_DEFAULTS["glow"])), 0.3, 0.0, 2.0)
    return p


class GuardianCtx(UnitCtx):
    """Unit context with the guardian palette (same layout, pivots and part names)."""

    def __init__(self, spec):
        self.spec = spec
        self.dims, self.nominal, self.pivots = make_layout(spec.get("build", "chunky"))
        for k, v in self.dims.items():
            setattr(self, k, v)
        self.colors = dict(COLOR_DEFAULTS)
        self.colors.update(spec.get("colors") or {})
        self.pal = setup_guardian_palette(self.colors)
        self.parts = {}
        self.scale = 1.0


def rnd(v, n=5):
    return [round(float(x), n) for x in v]


def slug(text):
    import re

    return re.sub(r"[^a-z0-9]+", "-", str(text).lower()).strip("-") or "prop"


def export_glb_objects(out_path, part_objs, palette, arm_obj=None):
    """Swap to one white material (vertex colours carry the colour) and export GLB nodes."""
    scene = bpy.context.scene
    if arm_obj is not None:
        from guardian_anim import assign_action

        assign_action(arm_obj, None)
        for pb in arm_obj.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    scene.frame_set(0)
    export_mat = palette.get_export_material()
    saved = {}
    for o in part_objs:
        me = o.data
        saved[o.name] = ([m for m in me.materials], [p.material_index for p in me.polygons])
        me.materials.clear()
        me.materials.append(export_mat)
        for p in me.polygons:
            p.material_index = 0
    bpy.ops.object.select_all(action="DESELECT")
    for o in part_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = part_objs[0]
    bpy.ops.export_scene.gltf(
        filepath=str(out_path), export_format="GLB", use_selection=True, export_yup=True,
        export_apply=False, export_animations=False, export_skins=False, export_materials="EXPORT",
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_cameras=False,
        export_lights=False, export_extras=False, export_texcoords=False, export_normals=True,
    )
    for o in part_objs:
        me = o.data
        mats, idx = saved[o.name]
        me.materials.clear()
        for m in mats:
            me.materials.append(m)
        for p, i in zip(me.polygons, idx):
            p.material_index = i
    bpy.ops.object.select_all(action="DESELECT")


def inspect_glb(path, expected_names):
    data = Path(path).read_bytes()
    magic, version, _length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2:
        raise RuntimeError("not a glTF 2.0 binary")
    clen, ctype = struct.unpack_from("<I4s", data, 12)
    if ctype != b"JSON":
        raise RuntimeError("GLB has no JSON chunk")
    gltf = json.loads(data[20:20 + clen].decode("utf-8"))
    nodes = gltf.get("nodes", [])
    names = [n.get("name") for n in nodes]
    prims = [p for m in gltf.get("meshes", []) for p in m.get("primitives", [])]
    info = {
        "bytes": len(data),
        "nodes": len(nodes),
        "node_names_ok": sorted(names) == sorted(expected_names) and len(names) == len(expected_names),
        "meshes": len(gltf.get("meshes", [])),
        "primitives": len(prims),
        "materials": len(gltf.get("materials", [])),
        "all_have_color0": bool(prims) and all("COLOR_0" in p.get("attributes", {}) for p in prims),
        "skins": len(gltf.get("skins", [])),
        "animations": len(gltf.get("animations", [])),
    }
    if not info["node_names_ok"]:
        raise RuntimeError(f"GLB node names mismatch: {names} != {expected_names}")
    if not info["all_have_color0"]:
        raise RuntimeError("GLB is missing COLOR_0 on some primitives")
    return info


def write_static_rest(parts, expected_names):
    """Rest table for static prop models (same shape as the unitpipe clips JSON rest block)."""
    rest = {}
    for name in expected_names:
        p = parts[name]
        rest[name] = {
            "position": rnd(p.center),
            "rotation": [0.0, 0.0, 0.0, 1.0],
            "size": rnd(p.size),
        }
    return rest


__all__ = [
    "COLOR_DEFAULTS", "EMISSIVE", "GuardianCtx", "R15", "bpy", "export_glb_objects", "hex_linear",
    "inspect_glb", "make_mesh_object", "rnd", "setup_guardian_palette", "slug", "write_static_rest",
]
