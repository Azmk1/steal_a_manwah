"""Silhouette layer for the 0.41.0 guardian model pack.

Adds one huge readable shape, a head treatment and accent glow geometry on welded Acc_* parts
on top of the existing guardian builder (blender/guardians/guardian_models.py). The 16 R15 body
parts keep exact standard sizes, the 15 canonical Motor6D joints and the official idle/walk/run
clips plus the two existing guardian animations.

Coordinates are R-space local to the host R15 part's rest centre: X right (+X = character's
right), Y up, -Z front. Rotations are Roblox-axis Euler degrees (X then Y then Z).
"""
import math

PAPER = "paper"
INK = "ink"


def define_materials(ctx):
    """Extra paper/ink materials for the newsstand guardian (accent/glow come from the spec)."""
    if PAPER not in ctx.pal.meta:
        ctx.pal.define(PAPER, "#F2E7CE", 0.72, 0.0, 0.0)
    if INK not in ctx.pal.meta:
        ctx.pal.define(INK, "#1E1A24", 0.45, 0.25, 0.0)


def _rot_point(rot, v):
    rx, ry, rz = (math.radians(a) for a in rot)
    x, y, z = v
    y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
    x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
    x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
    return x, y, z


def _place(origin, rot, local):
    px, py, pz = _rot_point(rot, local)
    return (origin[0] + px, origin[1] + py, origin[2] + pz)


def _sub_box(P, origin, rot, local, size, mat, **kw):
    """Add a box placed in a rotated frame (origin + rot) at local offset."""
    P.box(_place(origin, rot, local), size, mat, rot=rot, **kw)


# ============================ g1 Newsstand Golem: broadsheet pages ============================
def _g1(ctx):
    U = ctx.part("Acc_UpperTorso")
    H = ctx.part("Acc_Head")
    # Twin giant flat newspaper pages flared up and out from the back.
    for sx, rot in ((-1, (0, -22, 12)), (1, (0, 22, -12))):
        o = (sx * 1.38, 0.58, 0.88)
        _sub_box(U, o, rot, (0, 0, 0), (1.95, 3.05, 0.14), PAPER, bevel=0.0, segs=1)
        _sub_box(U, o, rot, (0, 1.44, 0), (2.01, 0.15, 0.20), "accent", bevel=0.0)   # page spine
        _sub_box(U, o, rot, (0, 0.86, -0.10), (1.42, 0.30, 0.08), "accent", bevel=0.0)  # headline bar
        _sub_box(U, o, rot, (0, 0.46, -0.10), (1.30, 0.10, 0.06), INK, bevel=0.0)
        _sub_box(U, o, rot, (0, 0.20, -0.10), (1.16, 0.10, 0.06), INK, bevel=0.0)
        _sub_box(U, o, rot, (0, -0.06, -0.10), (1.24, 0.10, 0.06), INK, bevel=0.0)
        _sub_box(U, o, rot, (0, -0.74, -0.10), (1.30, 0.86, 0.06), INK, bevel=0.0)    # picture box
        _sub_box(U, o, rot, (0, -0.74, -0.145), (0.26, 0.26, 0.05), "glow", bevel=0.0)
        _sub_box(U, o, rot, (0, -1.20, -0.10), (1.20, 0.08, 0.06), "accent", bevel=0.0)
    # Shoulder awning band and a glowing chest sun.
    U.box((0, 0.84, 0.02), (2.42, 0.18, 1.14), "accent", bevel=0.25, segs=1)
    U.box((0, 0.36, -0.62), (0.46, 0.46, 0.12), "glow", bevel=0.15, rot=(0, 0, 45))
    U.box((0, 0.36, -0.66), (0.66, 0.66, 0.10), INK, bevel=0.15, rot=(0, 0, 45))
    # Head: newsprint cap with a wide folded-paper brim, orange peak and orange eye visor.
    H.box((0, 0.80, 0.02), (2.12, 0.15, 1.72), PAPER, bevel=0.12, segs=1)
    H.box((0, 0.80, 0.02), (2.18, 0.06, 1.78), "accent", bevel=0.10, segs=1)
    H.box((0, 0.99, 0.20), (1.52, 0.32, 0.94), PAPER, bevel=0.18, rot=(-8, 0, 0))
    H.box((0, 1.16, 0.26), (1.40, 0.08, 0.82), "accent", bevel=0.1, rot=(-8, 0, 0))
    H.box((0, 0.16, -0.72), (0.96, 0.17, 0.10), "glow", bevel=0.2)
    H.box((0, 0.16, -0.68), (1.08, 0.27, 0.10), INK, bevel=0.2)
    for sx in (-1, 1):
        H.box((sx * 0.62, 0.93, -0.56), (0.34, 0.12, 0.46), INK, bevel=0.0, rot=(-8, 0, 0))


# ============================ g2 Hallway Tyrant: locker slab ============================
def _g2(ctx):
    U = ctx.part("Acc_UpperTorso")
    H = ctx.part("Acc_Head")
    # One giant school locker slab bolted to the back, offset right and taller than the head.
    ox, oy, oz = 1.06, 0.86, 1.00
    U.box((ox, oy, oz), (1.45, 3.20, 0.92), "metal", bevel=0.10, segs=1)
    U.box((ox, oy, oz - 0.48), (1.20, 2.94, 0.07), "body_dark", bevel=0.0)
    U.box((ox, oy + 1.64, oz), (1.51, 0.13, 0.98), "accent", bevel=0.10)
    U.box((ox, oy - 1.64, oz), (1.51, 0.13, 0.98), "accent", bevel=0.10)
    for k in range(3):  # cyan vent slats
        U.box((ox, oy + 1.14 - k * 0.23, oz - 0.53), (0.92, 0.12, 0.07), "glow", bevel=0.0)
    U.box((ox + 0.38, oy - 0.08, oz - 0.54), (0.13, 0.52, 0.07), "glow", bevel=0.0)   # door handle
    U.box((ox, oy - 1.30, oz - 0.53), (1.06, 0.14, 0.07), "glow", bevel=0.0)          # door strip
    U.box((ox, oy + 1.80, oz), (1.10, 0.18, 0.70), "metal", bevel=0.10)
    # Cyan shoulder bars under the locker.
    U.box((0, 0.86, -0.06), (2.44, 0.16, 1.16), "accent", bevel=0.2, segs=1)
    U.box((0, 0.50, -0.60), (1.10, 0.20, 0.12), "glow", bevel=0.15)
    # Head: tall swept pompadour crest and a wide cyan sunglasses bar.
    H.box((0, 0.88, 0.10), (0.44, 0.66, 0.98), "hair", bevel=0.2, rot=(-16, 0, 0))
    H.box((0, 1.16, 0.16), (0.30, 0.34, 0.74), "hair", bevel=0.2, rot=(-28, 0, 0))
    H.box((0, 0.12, -0.68), (1.26, 0.32, 0.10), "dark", bevel=0.15)
    H.box((0, 0.12, -0.73), (1.12, 0.18, 0.09), "glow", bevel=0.15)


# ============================ g3 Courier Cyclone: monowheel ring ============================
def _g3(ctx):
    U = ctx.part("Acc_UpperTorso")
    H = ctx.part("Acc_Head")
    cy, cz = 1.00, 1.18
    # Giant wheel ring behind the back, wider than the torso. Rim/hub on the front face.
    U.cyl((0, cy, cz), (3.60, 3.60), 0.28, "dark", rot=(0, 0, 0), verts=18)
    U.cyl((0, cy, cz - 0.17), (3.00, 3.00), 0.17, "accent", rot=(0, 0, 0), verts=18)
    U.cyl((0, cy, cz - 0.28), (2.32, 2.32), 0.09, "body_dark", rot=(0, 0, 0), verts=16)
    U.cyl((0, cy, cz - 0.37), (1.12, 1.12), 0.13, "glow", rot=(0, 0, 0), verts=12)
    for deg in (0, 60, 120):
        U.box((0, cy, cz - 0.35), (2.56, 0.14, 0.09), "accent", bevel=0.0, rot=(0, 0, deg))
    # Lime chevrons across the windbreaker.
    for sx in (-1, 1):
        U.box((sx * 0.60, 0.58, -0.58), (0.94, 0.18, 0.10), "accent", bevel=0.1, rot=(0, 0, sx * 24))
    U.box((0, 0.40, -0.62), (0.34, 0.34, 0.10), "glow", bevel=0.1, rot=(0, 0, 45))
    # Head: long swept-back aero helmet tail with a lime spine and a wide lime visor.
    H.box((0, 0.66, 0.96), (0.28, 0.28, 1.94), "accent", bevel=0.2, rot=(12, 0, 0))
    H.box((0, 0.80, 0.98), (0.15, 0.11, 1.62), "glow", bevel=0.0, rot=(12, 0, 0))
    H.box((0, 0.82, 0.04), (0.17, 0.38, 1.30), "accent", bevel=0.2, rot=(-4, 0, 0))
    H.box((0, 0.10, -0.71), (1.16, 0.20, 0.10), "glow", bevel=0.15)
    H.box((0, 0.10, -0.67), (1.24, 0.30, 0.10), "dark", bevel=0.15)


# ============================ g4 Midnight Regent: crescent halo ============================
def _g4(ctx):
    U = ctx.part("Acc_UpperTorso")
    H = ctx.part("Acc_Head")
    # Giant violet crescent moon halo arching over both shoulders.
    cy, cz, R = 0.74, 1.24, 1.56
    for i in range(13):
        ang = -108 + i * 18
        a = math.radians(ang)
        x, y = R * math.sin(a), cy + R * math.cos(a)
        w = 1.02 - 0.024 * abs(ang)
        U.box((x, y, cz), (w, 0.58, 0.30), "accent", bevel=0.12, rot=(0, 0, -ang))
        U.box((x, y, cz - 0.16), (w * 0.80, 0.20, 0.09), "glow", bevel=0.0, rot=(0, 0, -ang))
    # Tall pointed collar blades behind the neck.
    for sx in (-1, 1):
        U.frustum((sx * 0.50, 0.42, 0.42), 0.18, 0.02, 1.05, "accent", rot=(-88, 0, -sx * 22), verts=8)
        U.box((sx * 0.86, 0.62, 0.02), (0.80, 0.28, 1.02), "body_dark", bevel=0.2, rot=(0, 0, -sx * 14))
        U.box((sx * 0.92, 0.80, 0.0), (0.84, 0.09, 1.06), "accent", bevel=0.1, rot=(0, 0, -sx * 14))
    U.sphere((0, 0.40, -0.64), (0.30, 0.30, 0.16), "glow", segs=10, rings=6)
    # Head: tall swept silver crest under a floating violet crown ring.
    H.box((0, 0.98, 0.16), (0.38, 0.86, 0.62), "hair_hi", bevel=0.25, rot=(-18, 0, 0))
    for i, sx in enumerate((-1, 0, 1)):
        h = 0.66 if sx == 0 else 0.44
        H.frustum((sx * 0.30, 1.02 + h * 0.32, 0.10), 0.17, 0.02, h, "accent",
                  rot=(-86, 0, -sx * 16), verts=8)
    H.cyl((0, 1.46, 0.04), (1.02, 1.02), 0.11, "glow", rot=(90, 0, 0), verts=14)
    for i in range(4):
        a = math.radians(i * 90 + 45)
        H.frustum((0.48 * math.cos(a), 1.56, 0.04 + 0.48 * math.sin(a)), 0.11, 0.02, 0.34, "accent",
                  verts=6)


# ============================ g5 Tower Warden: tower spire ============================
def _g5(ctx):
    U = ctx.part("Acc_UpperTorso")
    H = ctx.part("Acc_Head")
    # Wide stacked stone tower on the back (0.43.0 fix): the shaft is wider than the head so the
    # tower body reads beside and above the guardian, not as a thin spire behind the crown.
    # Same top height as before (~3.22 local, 12.6 studs) and the same teal beacon glow.
    oz = 1.26
    U.box((0, 0.05, oz), (2.60, 1.90, 1.15), "body_dark", bevel=0.10, segs=1)
    U.box((0, 1.28, oz), (2.20, 0.78, 1.02), "body", bevel=0.10, segs=1)
    U.box((0, 1.95, oz), (1.86, 0.68, 0.90), "body_dark", bevel=0.10, segs=1)
    # Four corner buttresses on the lower shaft.
    for sx in (-1, 1):
        for sz in (-1, 1):
            U.box((sx * 1.14, 0.70, oz + sz * 0.44), (0.36, 1.70, 0.36), "body", bevel=0.08, segs=1)
    # Teal stone bands, one per tier.
    U.box((0, 0.86, oz), (2.66, 0.14, 1.21), "accent", bevel=0.10)
    U.box((0, 1.62, oz), (2.26, 0.12, 1.08), "accent", bevel=0.10)
    U.box((0, 2.22, oz), (1.92, 0.11, 0.96), "accent", bevel=0.10)
    # Wide pointed roof and the teal beacon lamp on top.
    U.frustum((0, 2.59, oz), 1.06, 0.06, 0.70, "accent", rot=(-90, 0, 0), verts=8)
    U.sphere((0, 2.98, oz - 0.02), (0.52, 0.52, 0.52), "glow", segs=10, rings=6)
    # Teal window slits on the tower front and both side faces (clear of the head).
    for sx in (-1, 1):
        U.box((sx * 0.82, 0.42, oz - 0.60), (0.20, 0.86, 0.08), "glow", bevel=0.0)
        U.box((sx * 1.13, 1.26, oz), (0.08, 0.46, 0.26), "glow", bevel=0.0)
    U.box((0, 1.96, oz - 0.47), (0.34, 0.34, 0.08), "glow", bevel=0.0, rot=(0, 0, 45))
    # Head: low, small crenellated band (was a tall 6-block crown that hid the tower) and the
    # same twin glowing teal eye bars.
    for sx in (-1, 1):
        for sz in (-1, 1):
            H.box((sx * 0.42, 0.42, sz * 0.40), (0.22, 0.16, 0.22), "body_dark", bevel=0.08)
            H.box((sx * 0.42, 0.52, sz * 0.40), (0.24, 0.05, 0.24), "accent", bevel=0.05)
    H.box((0, 0.32, -0.66), (1.14, 0.17, 0.24), "accent", bevel=0.15)
    for sx in (-1, 1):
        H.box((sx * 0.30, 0.10, -0.74), (0.42, 0.17, 0.10), "glow", bevel=0.15)
    H.box((0, 0.36, 0.0), (1.16, 0.14, 1.14), "body_dark", bevel=0.15)


# ============================ g6 Shadow Gatekeeper: wide shadow wings ============================
def _g6(ctx):
    U = ctx.part("Acc_UpperTorso")
    H = ctx.part("Acc_Head")
    L = ctx.part("Acc_LowerTorso")
    # Two huge jagged shadow wings, three angular blades per side.
    blades = {
        "top": ((2.36, 0.44, 0.18), (0, 10, 24), (1.92, 1.08, 0.66)),
        "mid": ((2.50, 0.42, 0.18), (0, 8, 10), (1.98, 0.62, 0.72)),
        "low": ((2.20, 0.38, 0.18), (0, 6, -10), (1.78, 0.12, 0.74)),
    }
    for sx in (-1, 1):
        for _name, (size, rot0, origin) in blades.items():
            rot = (rot0[0], sx * rot0[1], sx * rot0[2])
            o = (sx * origin[0], origin[1], origin[2])
            _sub_box(U, o, rot, (0, 0, 0), size, "body_dark", bevel=0.12, segs=1)
            _sub_box(U, o, rot, (0, size[1] * 0.46, -0.10), (size[0] * 0.92, 0.075, 0.06), "glow", bevel=0.0)
            _sub_box(U, o, rot, (-sx * size[0] * 0.34, -size[1] * 0.24, -0.075), (0.34, size[1] * 0.40, 0.06), "accent", bevel=0.0)
        U.frustum((sx * 0.86, 1.02, 0.06), 0.23, 0.02, 0.94, "accent", rot=(-84, 0, -sx * 34), verts=8)
        U.box((sx * 0.62, 0.86, -0.56), (0.56, 0.18, 0.12), "accent", bevel=0.15, rot=(0, 0, sx * 20))
    U.box((0, 0.56, 1.14), (0.64, 0.64, 0.16), "glow", bevel=0.12, rot=(0, 0, 45))
    U.box((0, 0.56, 1.10), (0.92, 0.92, 0.14), "body_dark", bevel=0.12, rot=(0, 0, 45))
    # Head: long swept-back obsidian horns and a crimson visor slit.
    for sx in (-1, 1):
        H.frustum((sx * 0.56, 0.52, 0.10), 0.22, 0.07, 1.18, "accent", rot=(-74, 0, -sx * 32), verts=8)
        H.frustum((sx * 1.02, 0.94, 0.12), 0.13, 0.02, 0.78, "accent", rot=(-58, 0, -sx * 62), verts=8)
    H.box((0, 0.08, -0.74), (0.90, 0.19, 0.10), "glow", bevel=0.15)
    H.box((0, 0.08, -0.70), (1.02, 0.30, 0.10), "dark", bevel=0.15)
    H.box((0, 0.44, -0.58), (0.66, 0.16, 0.18), "accent", bevel=0.15)
    H.frustum((0, 0.64, 0.16), 0.17, 0.02, 0.56, "accent", rot=(-90, 0, 0), verts=8)
    # Crimson hip fins.
    L.box((0, 0.05, -0.60), (1.26, 0.18, 0.12), "accent", bevel=0.12)
    L.box((0, -0.36, -0.62), (0.52, 0.52, 0.10), "glow", bevel=0.12, rot=(0, 0, 45))


_SHAPES = {
    "broadsheet": _g1, "locker": _g2, "wheel": _g3,
    "crescent": _g4, "spire": _g5, "wings": _g6,
}


def add_guardian_silhouette(ctx, shape):
    """Add the huge shape, head treatment and accent glow for one guardian shape."""
    if shape not in _SHAPES:
        raise ValueError(f"unknown guardian shape {shape}")
    define_materials(ctx)
    _SHAPES[shape](ctx)
