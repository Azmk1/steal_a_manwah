"""Geometry, material and mesh helpers for build_unit.py (Blender 4.5, headless).

Coordinates: Roblox / glTF ("R") = X right, Y up, -Z front, studs. Left limbs at -X.
Blender ("B") = (X, -Z, Y), so the character faces +Y in Blender. Blender's glTF
exporter maps B -> (Bx, Bz, -By) = R exactly, so the exported GLB is in R space.
"""
import math

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

C_B2R = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))  # B vector -> R vector
C_R2B = C_B2R.transposed()                            # R vector -> B vector
C_B2R4 = C_B2R.to_4x4()
C_R2B4 = C_R2B.to_4x4()


def r2b(p):
    return Vector((p[0], -p[2], p[1]))


def b2r(p):
    return Vector((p[0], p[2], -p[1]))


def rot4(deg):
    """Roblox-axis Euler rotation in degrees, applied X then Y then Z."""
    rx, ry, rz = (math.radians(a) for a in deg)
    return Euler((rx, ry, rz), "XYZ").to_matrix().to_4x4()


# ---------- colour helpers ----------
def _hex_rgb(h):
    h = h.lstrip("#")
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]


def _rgb_hex(rgb):
    return "#%02X%02X%02X" % tuple(max(0, min(255, round(c * 255))) for c in rgb)


def darken(h, f):
    return _rgb_hex([c * f for c in _hex_rgb(h)])


def lighten(h, f):
    return _rgb_hex([min(1.0, c * f) for c in _hex_rgb(h)])


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_linear(h):
    rgb = [srgb_to_linear(c) for c in _hex_rgb(h)]
    return (rgb[0], rgb[1], rgb[2], 1.0)


class Palette:
    """Preview materials (Principled BSDF) plus linear colours for vertex-colour export."""

    def __init__(self):
        self.meta = {}      # key -> (hex, roughness, metallic, emission strength)
        self.linear = {}    # key -> linear RGBA for COLOR_0
        self._preview = {}
        self.export_mat = None

    def define(self, key, hexcolor, rough=0.6, metal=0.0, emit=0.0):
        self.meta[key] = (hexcolor, rough, metal, emit)
        self.linear[key] = hex_linear(hexcolor)

    def has(self, key):
        return key in self.meta

    def preview_material(self, key):
        if key in self._preview:
            return self._preview[key]
        hexcolor, rough, metal, emit = self.meta[key]
        r, g, b, _ = self.linear[key]
        mat = bpy.data.materials.new("pv_" + key)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if emit > 0.0:
            bsdf.inputs["Emission Color"].default_value = (r, g, b, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emit
        mat.diffuse_color = (r, g, b, 1.0)
        self._preview[key] = mat
        return mat

    def get_export_material(self):
        if self.export_mat is None:
            mat = bpy.data.materials.new("UnitVertexColor")
            mat.use_nodes = True
            bsdf = mat.node_tree.nodes.get("Principled BSDF")
            bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.85
            bsdf.inputs["Metallic"].default_value = 0.0
            self.export_mat = mat
        return self.export_mat


class PartMesh:
    """Collects primitive pieces for one R15 part. Vertices start in nominal armature
    space (Blender coordinates); recenter() turns them into part-local vertices."""

    def __init__(self, name, nominal_center, palette):
        self.name = name
        self.origin_bl = r2b(nominal_center)
        self.palette = palette
        self.verts = []
        self.faces = []
        self.fmat = []
        self.fsmooth = []
        self.center = None   # R-space rest centre (after recenter / scale)
        self.size = None     # R-space bounding box size
        self.tris = 0

    # --- emit a bmesh built in R-local axes around `center` (R-local offset) ---
    def _emit(self, bm, local_rb_matrix, mat, smooth=True):
        if mat not in self.palette.meta:
            raise KeyError(f"material '{mat}' is not defined in the palette (part {self.name})")
        full = Matrix.Translation(self.origin_bl) @ C_R2B4 @ local_rb_matrix
        base = len(self.verts)
        bm.verts.index_update()
        for v in bm.verts:
            self.verts.append(full @ v.co)
        for f in bm.faces:
            self.faces.append(tuple(base + v.index for v in f.verts))
            self.fmat.append(mat)
            self.fsmooth.append(smooth)
            self.tris += len(f.verts) - 2
        bm.free()

    def _matrix(self, center, rot):
        return Matrix.Translation(Vector(center)) @ rot4(rot or (0, 0, 0))

    def box(self, center, size, mat, bevel=0.25, segs=2, rot=None, smooth=True):
        """Rounded box. size = (x, y, z) extents in R-local axes; bevel = fraction of min(size)."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
        w = bevel * min(size)
        if w > 1e-4 and segs > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=w, segments=segs,
                            affect="EDGES", profile=0.5, clamp_overlap=True)
        self._emit(bm, self._matrix(center, rot), mat, smooth)

    def sphere(self, center, diam, mat, rot=None, segs=18, rings=10, smooth=True):
        """Ellipsoid. diam = (x, y, z) full diameters in R-local axes."""
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=0.5)
        bmesh.ops.scale(bm, vec=Vector(diam), verts=bm.verts)
        self._emit(bm, self._matrix(center, rot), mat, smooth)

    def cyl(self, center, diam, depth, mat, rot=None, verts=18, smooth=True):
        """Cylinder along local Z before rot; diam = (x, y) full diameters."""
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts,
                              radius1=0.5, radius2=0.5, depth=1.0)
        bmesh.ops.scale(bm, vec=Vector((diam[0], diam[1], depth)), verts=bm.verts)
        self._emit(bm, self._matrix(center, rot), mat, smooth)

    def frustum(self, center, r_bottom, r_top, depth, mat, rot=(-90, 0, 0), aspect=1.0,
                verts=16, smooth=False):
        """Cone/frustum along +Z (bottom at -Z, top at +Z) before rot. aspect scales local Y."""
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts,
                              radius1=r_bottom, radius2=r_top, depth=depth)
        if aspect != 1.0:
            bmesh.ops.scale(bm, vec=Vector((1.0, aspect, 1.0)), verts=bm.verts)
        self._emit(bm, self._matrix(center, rot), mat, smooth)

    # --- recenter on bbox, measure rest size, scale ---
    def recenter(self):
        pts = [b2r(v) for v in self.verts]
        mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        c = (mn + mx) * 0.5
        self.center = c
        self.size = mx - mn
        shift = r2b(c)
        self.verts = [v - shift for v in self.verts]

    def apply_scale(self, s):
        self.verts = [v * s for v in self.verts]
        self.center = self.center * s
        self.size = self.size * s


def make_mesh_object(part, palette, collection):
    """Create the Blender mesh object (part-local vertices, origin at rest centre)
    with preview materials and a CORNER colour attribute 'Col' for export."""
    mesh = bpy.data.meshes.new(part.name)
    mesh.from_pydata([tuple(v) for v in part.verts], [], part.faces)
    mesh.update()
    mat_keys = []
    for m in part.fmat:
        if m not in mat_keys:
            mat_keys.append(m)
    for key in mat_keys:
        mesh.materials.append(palette.preview_material(key))
    idx = {k: i for i, k in enumerate(mat_keys)}
    for poly, mkey, sm in zip(mesh.polygons, part.fmat, part.fsmooth):
        poly.material_index = idx[mkey]
        poly.use_smooth = sm
    col = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="CORNER")
    for poly, mkey in zip(mesh.polygons, part.fmat):
        rgba = palette.linear[mkey]
        for li in poly.loop_indices:
            col.data[li].color = rgba
    try:
        mesh.color_attributes.active_color = col
        mesh.color_attributes.render_color_index = 0
    except Exception:
        pass
    mesh.validate(verbose=False)
    mesh.update()
    obj = bpy.data.objects.new(part.name, mesh)
    obj.location = r2b(part.center)
    collection.objects.link(obj)
    return obj
