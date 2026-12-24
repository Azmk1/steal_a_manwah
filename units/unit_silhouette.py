"""Silhouette layer for the 0.40.0 unit model pack.

Adds the three readable shapes on top of the existing R15 builder (blender/unit_parts.py +
blender/unit_outfit.py): a body mass (small / medium / heavy), a head shape and one prop.
Everything is welded geometry on Acc_* accessory parts, so the 16 R15 body parts keep their exact
standard sizes, the 15 Motor6D joints and the official idle/walk/run clips keep working.

R space: X right (+X = character's right), Y up, -Z front. Coordinates are relative to the host
part's rest centre (Acc_Head near the head centre, Acc_RightHand near the right hand, ...).
"""
import math

INK = "ink"
WOOD = "wood"
PAPER = "paper"
ACC = "trim"      # locked rarity accent colour (already defined by the spec builder)
GLOW = "glow"


def define_materials(ctx):
    """Extra prop materials (the accent stays the locked rarity colour from the card spec)."""
    accent = (ctx.spec.get("outfit") or {}).get("trim", "#8E98A6")
    ctx.pal.define(INK, "#171A23", 0.45, 0.35)
    ctx.pal.define(WOOD, "#6B4A2F", 0.65, 0.05)
    ctx.pal.define(PAPER, "#F2EAD4", 0.70, 0.0)
    ctx.pal.define("prop_accent", accent, 0.40, 0.45)
    return accent


# ------------------------------------------------------------------ body mass
def add_body_bulk(ctx, body):
    if body == "heavy":
        _heavy(ctx)
    elif body == "small":
        _small(ctx)
    else:
        _medium(ctx)


def _heavy(ctx):
    U = ctx.part("Acc_UpperTorso")
    for sx in (-1, 1):
        U.sphere((sx * 1.10, 0.62, 0.0), (0.86, 0.70, 1.04), "top", segs=10, rings=6)
        U.box((sx * 1.10, 0.62, 0.0), (0.64, 0.20, 1.06), ACC, bevel=0.0)
    U.box((0, 0.10, -0.54), (1.42, 0.96, 0.20), "top", bevel=0.0)
    U.box((0, 0.10, -0.64), (0.36, 0.36, 0.10), GLOW, bevel=0.0, rot=(0, 0, 45))
    U.box((0, 0.66, 0.02), (1.18, 0.26, 1.10), ACC, bevel=0.0)
    Lo = ctx.part("Acc_LowerTorso")
    for sx in (-1, 1):
        Lo.box((sx * 0.86, -0.06, 0.0), (0.32, 0.78, 1.02), "top", bevel=0.0)
    Lo.box((0, 0.30, -0.52), (1.36, 0.24, 0.16), ACC, bevel=0.0)
    Lo.box((0, -0.42, 0.50), (1.30, 0.70, 0.22), "coat", bevel=0.0)
    for side in ("Left", "Right"):
        A = ctx.part(f"Acc_{side}LowerArm")
        A.box((0, 0.06, 0.0), (0.84, 0.62, 0.86), "top", bevel=0.0)
        A.box((0, 0.30, 0.0), (0.88, 0.14, 0.90), ACC, bevel=0.0)
        Ua = ctx.part(f"Acc_{side}UpperArm")
        Ua.box((0, 0.24, 0.0), (0.82, 0.42, 0.84), "top", bevel=0.0)
        Lg = ctx.part(f"Acc_{side}UpperLeg")
        Lg.box((0, 0.02, 0.0), (0.76, 0.52, 0.82), "top", bevel=0.0)
        Lg.box((0, 0.26, 0.0), (0.80, 0.12, 0.86), ACC, bevel=0.0)
        F = ctx.part(f"Acc_{side}Foot")
        F.box((0, 0.24, 0.06), (0.94, 0.44, 0.96), "shoes", bevel=0.0)
        F.box((0, 0.36, -0.36), (0.86, 0.16, 0.34), ACC, bevel=0.0)


def _medium(ctx):
    U = ctx.part("Acc_UpperTorso")
    for sx in (-1, 1):
        U.sphere((sx * 0.98, 0.66, 0.0), (0.56, 0.42, 0.74), "top", segs=10, rings=5)
        U.box((sx * 0.98, 0.70, 0.0), (0.50, 0.12, 0.76), ACC, bevel=0.0)
    U.box((0.0, 0.20, -0.50), (0.16, 1.34, 0.12), ACC, bevel=0.0, rot=(0, 0, 28))
    Lo = ctx.part("Acc_LowerTorso")
    Lo.box((0, 0.28, -0.49), (1.28, 0.20, 0.14), ACC, bevel=0.0)
    for side in ("Left", "Right"):
        A = ctx.part(f"Acc_{side}LowerArm")
        A.box((0, 0.26, 0.0), (0.80, 0.16, 0.82), ACC, bevel=0.0)
        F = ctx.part(f"Acc_{side}Foot")
        F.box((0, 0.26, 0.04), (0.88, 0.24, 0.92), "shoes", bevel=0.0)
        F.box((0, 0.26, -0.42), (0.80, 0.12, 0.16), ACC, bevel=0.0)


def _small(ctx):
    U = ctx.part("Acc_UpperTorso")
    U.box((0, 0.84, 0.0), (0.96, 0.24, 0.92), ACC, bevel=0.0)
    U.box((0.22, 0.52, 0.52), (0.26, 0.56, 0.12), ACC, bevel=0.0, rot=(12, 0, 14))
    Lo = ctx.part("Acc_LowerTorso")
    Lo.box((0.62, 0.04, -0.40), (0.30, 0.36, 0.24), "belt", bevel=0.0)
    Lo.box((0.62, 0.14, -0.53), (0.24, 0.08, 0.06), ACC, bevel=0.0)
    for side in ("Left", "Right"):
        A = ctx.part(f"Acc_{side}LowerArm")
        A.box((0, 0.26, 0.0), (0.72, 0.11, 0.76), ACC, bevel=0.0)


# ------------------------------------------------------------------ head shapes
def add_headgear(ctx, head):
    P = ctx.part("Acc_Head")
    hair = "hair"
    if head == "cap":
        P.sphere((0, 0.62, 0.02), (1.24, 0.56, 1.24), "top", segs=10, rings=5)
        P.box((0, 0.50, -0.82), (1.06, 0.10, 0.64), INK, bevel=0.0, rot=(-8, 0, 0))
        P.box((0, 0.42, 0.06), (1.32, 0.12, 1.32), ACC, bevel=0.0)
        P.sphere((0, 0.66, -0.56), (0.28, 0.26, 0.10), ACC)
    elif head == "bun":
        P.sphere((0, 0.70, 0.06), (1.26, 0.44, 1.26), hair, segs=10, rings=5)
        P.sphere((0, 1.18, 0.16), (0.74, 0.70, 0.74), hair, segs=10, rings=6)
        P.box((0, 1.20, 0.16), (0.98, 0.10, 0.12), ACC, bevel=0.0, rot=(0, 0, 24))
        P.sphere((0.44, 1.32, 0.16), (0.20, 0.20, 0.20), ACC)
    elif head == "ears":
        P.sphere((0, 0.60, 0.04), (1.24, 0.44, 1.24), hair, segs=10, rings=5)
        for sx in (-1, 1):
            P.frustum((sx * 0.44, 1.06, 0.02), 0.32, 0.02, 0.84, hair, rot=(-84, 0, -sx * 16), verts=8)
            P.frustum((sx * 0.44, 0.98, -0.32), 0.17, 0.01, 0.36, ACC, rot=(96, 0, -sx * 16), verts=6)
    elif head == "hood":
        P.sphere((0, 0.58, 0.20), (1.46, 0.86, 1.40), "top", segs=10, rings=6)
        P.box((0, 0.20, 0.66), (1.44, 1.10, 0.36), "top", bevel=0.0, segs=2)
        for sx in (-1, 1):
            P.box((sx * 0.72, 0.12, 0.22), (0.28, 1.24, 1.06), "top", bevel=0.0, segs=2)
            P.box((sx * 0.62, 0.12, -0.44), (0.16, 1.20, 0.24), ACC, bevel=0.0)
        P.box((0, 0.72, -0.46), (1.30, 0.18, 0.26), ACC, bevel=0.0)
        P.frustum((0, 1.22, 0.44), 0.44, 0.02, 0.90, "top", rot=(-62, 0, 0), verts=8)
    elif head == "spikes":
        P.sphere((0, 0.60, 0.04), (1.24, 0.42, 1.24), hair, segs=10, rings=5)
        spikes = [
            (0.00, 0.06, 0.30, 1.05, -6, 0, ACC),
            (-0.42, 0.02, 0.25, 0.82, -4, 28, hair),
            (0.42, 0.02, 0.25, 0.82, -4, -28, hair),
            (-0.20, 0.38, 0.22, 0.66, 34, 10, hair),
            (0.20, 0.38, 0.22, 0.66, 34, -10, hair),
            (0.16, 0.04, 0.20, 0.72, -18, 8, hair),
        ]
        for (x, z, r, h, rx, rz, mat) in spikes:
            P.frustum((x, 0.82 + h / 2, z), r, 0.02, h, mat, rot=(-90 + rx, 0, rz), verts=7)
    elif head == "twintails":
        P.sphere((0, 0.60, 0.04), (1.24, 0.44, 1.24), hair, segs=10, rings=5)
        for sx in (-1, 1):
            P.sphere((sx * 0.82, 0.52, 0.14), (0.46, 0.46, 0.46), ACC)
            P.box((sx * 0.98, -0.15, 0.24), (0.42, 1.48, 0.48), hair, bevel=0.0, segs=2, rot=(0, 0, sx * 7))
            P.sphere((sx * 1.10, -0.96, 0.28), (0.40, 0.44, 0.42), hair)
            P.box((sx * 0.74, 0.66, 0.14), (0.16, 0.22, 0.34), ACC, bevel=0.0)
    elif head == "halo":
        P.sphere((0, 0.62, 0.04), (1.22, 0.40, 1.22), hair, segs=10, rings=5)
        for i in range(8):
            a = math.radians(i * 45.0)
            x, z = 0.50 * math.cos(a), 0.50 * math.sin(a)
            P.box((x, 1.34, z), (0.44, 0.10, 0.16), GLOW, bevel=0.0, rot=(0, -math.degrees(a), 0))
    elif head == "tophat":
        P.cyl((0, 0.52, 0.02), (1.90, 1.90), 0.12, INK, rot=(90, 0, 0), verts=14)
        P.cyl((0, 1.06, 0.02), (1.10, 1.10), 1.04, INK, rot=(90, 0, 0), verts=14)
        P.cyl((0, 0.66, 0.02), (1.16, 1.16), 0.24, ACC, rot=(90, 0, 0), verts=14)
        P.box((0, 0.66, -0.56), (0.32, 0.24, 0.10), GLOW, bevel=0.0)
    elif head == "helm":
        P.sphere((0, 0.42, 0.02), (1.46, 1.30, 1.46), ACC, segs=12, rings=7)
        P.box((0, 0.14, -0.62), (1.02, 0.28, 0.24), INK, bevel=0.0)
        P.box((0, 0.14, -0.76), (0.80, 0.10, 0.07), GLOW, bevel=0.0)
        P.box((0, 1.18, 0.06), (0.16, 0.66, 0.92), ACC, bevel=0.0)
        P.box((0, -0.05, -0.58), (0.84, 0.30, 0.20), "top", bevel=0.0)
    elif head == "crown":
        P.cyl((0, 0.72, 0.02), (1.20, 1.20), 0.20, ACC, rot=(90, 0, 0), verts=14)
        for i in range(5):
            a = math.radians(-60 + i * 30)
            P.frustum((0.52 * math.sin(a), 0.98, -0.52 * math.cos(a)), 0.15, 0.02, 0.48, ACC, verts=6)
        for sx in (-1, 1):
            P.sphere((sx * 0.62, 0.80, 0.0), (0.18, 0.18, 0.18), ACC)
        P.sphere((0, 0.80, -0.64), (0.24, 0.24, 0.10), GLOW)
    elif head == "horns":
        P.sphere((0, 0.58, 0.06), (1.24, 0.42, 1.22), hair, segs=10, rings=5)
        for sx in (-1, 1):
            P.frustum((sx * 0.60, 0.94, 0.02), 0.26, 0.16, 0.50, INK, rot=(-78, 0, -sx * 40), verts=8)
            P.frustum((sx * 0.88, 1.32, 0.02), 0.16, 0.02, 0.52, INK, rot=(-96, 0, sx * 14), verts=8)
    elif head == "wizard":
        P.cyl((0, 0.46, 0.02), (2.02, 1.88), 0.12, "top", rot=(90, 0, 0), verts=14)
        P.frustum((0, 0.94, 0.02), 0.66, 0.44, 0.62, "top", verts=12)
        P.frustum((0, 1.48, 0.16), 0.44, 0.03, 0.80, "top", rot=(-72, 0, 0), verts=12)
        P.cyl((0, 0.62, 0.02), (1.18, 1.18), 0.16, ACC, rot=(90, 0, 0), verts=12)
        P.sphere((0, 0.66, -0.58), (0.26, 0.24, 0.10), GLOW)
    elif head == "mask":
        P.box((0, -0.10, -0.60), (1.08, 0.46, 0.16), INK, bevel=0.0)
        P.box((0, 0.44, -0.02), (1.26, 0.16, 1.24), "top", bevel=0.0)
        P.box((0, 0.44, -0.62), (0.92, 0.10, 0.10), ACC, bevel=0.0)
        for sx in (-1, 1):
            P.box((sx * 0.62, 0.30, 0.54), (0.14, 0.44, 0.16), "top", bevel=0.0, rot=(0, 0, sx * 20))
    else:
        raise ValueError(f"unknown head shape {head}")


# ------------------------------------------------------------------ one readable prop
def add_prop(ctx, prop):
    fn = _PROPS.get(prop)
    if fn is None:
        raise ValueError(f"unknown prop {prop}")
    fn(ctx)


def _katana(ctx):
    P = ctx.part("Acc_RightHand")
    P.box((0.16, 0.20, -0.20), (0.12, 0.66, 0.12), INK, bevel=0.0, rot=(0, 0, -4))
    P.box((0.14, 0.52, -0.22), (0.44, 0.10, 0.36), ACC, bevel=0.0, rot=(0, 0, -4))
    P.box((0.06, 1.72, -0.24), (0.17, 2.30, 0.08), "blade", bevel=0.0, rot=(0, 0, -4))
    P.box((0.06, 1.72, -0.29), (0.07, 2.16, 0.05), GLOW, bevel=0.0, rot=(0, 0, -4))
    P.frustum((0.20, 3.10, -0.24), 0.18, 0.012, 0.50, "blade", rot=(-90, 0, -4), verts=6)


def _greatsword(ctx):
    P = ctx.part("Acc_UpperTorso")
    deg = -32.0
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))

    def at(x, y, z):
        return (0.50 + c * x - s * y, 0.22 + s * x + c * y, 0.76 + z)

    P.box(at(0, 0.55, 0), (0.64, 2.55, 0.16), "blade", bevel=0.0, rot=(0, 0, deg))
    P.box(at(0, 0.55, 0.10), (0.20, 2.30, 0.07), GLOW, bevel=0.0, rot=(0, 0, deg))
    P.frustum(at(0, 2.08, 0), 0.34, 0.02, 0.66, "blade", rot=(-90, 0, deg), aspect=0.3, verts=6)
    P.box(at(0, -0.82, 0), (1.18, 0.22, 0.26), ACC, bevel=0.0, rot=(0, 0, deg))
    P.box(at(0, -1.28, 0), (0.26, 0.74, 0.24), INK, bevel=0.0, rot=(0, 0, deg))
    P.sphere(at(0, -1.70, 0), (0.34, 0.34, 0.34), ACC)


def _staff(ctx):
    P = ctx.part("Acc_RightHand")
    P.box((0.18, 1.20, -0.24), (0.14, 3.70, 0.14), WOOD, bevel=0.0)
    P.cyl((0.18, 3.30, -0.24), (0.50, 0.50), 0.16, ACC, rot=(90, 0, 0), verts=10)
    P.sphere((0.18, 3.62, -0.24), (0.68, 0.68, 0.68), GLOW, segs=10, rings=6)
    P.cyl((0.18, 3.62, -0.24), (1.08, 1.08), 0.10, ACC, rot=(90, 0, 0), verts=12)


def _tome(ctx):
    P = ctx.part("Acc_UpperTorso")
    P.box((0, -0.10, -0.80), (1.20, 1.42, 0.34), ACC, bevel=0.0, rot=(0, 0, -8))
    P.box((0, -0.10, -0.87), (1.06, 1.26, 0.28), PAPER, bevel=0.0, rot=(0, 0, -8))
    P.box((0, -0.10, -1.00), (0.46, 0.46, 0.07), GLOW, bevel=0.0, rot=(0, 0, 37))
    P.box((0.44, -0.10, -0.80), (0.12, 1.30, 0.30), INK, bevel=0.0, rot=(0, 0, -8))


def _lantern(ctx):
    P = ctx.part("Acc_RightHand")
    P.box((0.22, 0.42, -0.46), (0.12, 0.70, 0.12), INK, bevel=0.0)
    P.box((0.22, 0.80, -0.46), (0.52, 0.10, 0.14), INK, bevel=0.0)
    P.box((0.22, 0.72, -0.66), (0.06, 0.26, 0.06), ACC)
    P.box((0.22, 0.36, -0.66), (0.46, 0.52, 0.46), GLOW, bevel=0.0)
    P.box((0.22, 0.36, -0.66), (0.62, 0.10, 0.62), ACC, bevel=0.0)
    P.box((0.22, 0.36, -0.66), (0.10, 0.60, 0.60), INK, bevel=0.0)
    P.frustum((0.22, 0.70, -0.66), 0.38, 0.10, 0.22, INK, verts=8)
    P.box((0.22, 0.06, -0.66), (0.52, 0.10, 0.52), INK, bevel=0.0)


def _orb(ctx):
    P = ctx.part("Acc_RightHand")
    P.sphere((0.42, 1.20, -0.50), (0.74, 0.74, 0.74), GLOW, segs=10, rings=6)
    P.cyl((0.42, 1.20, -0.50), (1.08, 1.08), 0.10, ACC, rot=(0, 28, 0), verts=12)
    P.cyl((0.42, 1.20, -0.50), (1.08, 1.08), 0.10, ACC, rot=(28, 0, 0), verts=12)


def _gauntlet(ctx):
    P = ctx.part("Acc_RightHand")
    P.box((0.10, 0.02, -0.10), (1.06, 0.94, 1.10), "top", bevel=0.0)
    P.box((0.10, 0.02, -0.10), (1.12, 0.22, 1.16), ACC, bevel=0.0)
    for i in range(4):
        x = -0.28 + i * 0.26
        P.frustum((0.10 + x, 0.58, -0.42), 0.12, 0.02, 0.36, ACC, verts=6)
    P.box((0.10, 0.02, -0.62), (0.54, 0.42, 0.08), GLOW, bevel=0.0)


def _hammer(ctx):
    P = ctx.part("Acc_RightHand")
    P.box((0.16, 0.95, -0.18), (0.15, 2.30, 0.15), WOOD, bevel=0.0)
    P.box((0.20, 2.12, -0.20), (1.08, 0.74, 0.82), INK, bevel=0.0)
    P.box((0.20, 2.12, -0.20), (1.16, 0.24, 0.88), ACC, bevel=0.0)
    P.sphere((0.16, 0.0, -0.18), (0.28, 0.28, 0.28), ACC)


def _scythe(ctx):
    P = ctx.part("Acc_RightHand")
    P.box((0.16, 1.30, -0.18), (0.14, 3.90, 0.14), INK, bevel=0.0)
    P.box((-0.42, 3.10, -0.18), (1.58, 0.26, 0.12), ACC, bevel=0.0, rot=(0, 0, -8))
    P.box((-1.32, 2.72, -0.18), (0.24, 0.80, 0.11), ACC, bevel=0.0, rot=(0, 0, 24))
    P.sphere((0.16, 3.28, -0.18), (0.30, 0.30, 0.30), GLOW)


def _spear(ctx):
    P = ctx.part("Acc_RightHand")
    P.box((0.16, 1.20, -0.20), (0.12, 3.80, 0.12), WOOD, bevel=0.0)
    P.frustum((0.16, 3.52, -0.20), 0.30, 0.02, 0.86, "blade", verts=8)
    P.box((0.16, 2.94, -0.20), (0.44, 0.24, 0.44), ACC, bevel=0.0)
    P.box((0.16, 2.62, -0.20), (0.20, 0.50, 0.20), GLOW, bevel=0.0)


def _banner(ctx):
    P = ctx.part("Acc_UpperTorso")
    P.box((0.62, 0.95, 0.70), (0.12, 3.30, 0.12), INK, bevel=0.0)
    P.box((0.02, 1.80, 0.70), (1.26, 1.06, 0.08), ACC, bevel=0.0, rot=(0, 0, -4))
    P.box((0.02, 1.80, 0.77), (0.46, 0.46, 0.06), GLOW, bevel=0.0, rot=(0, 0, 41))
    P.sphere((0.62, 2.64, 0.70), (0.24, 0.24, 0.24), ACC)


def _fan(ctx):
    P = ctx.part("Acc_RightHand")
    px, py, pz = 0.24, 0.14, -0.36
    for i in range(6):
        th = math.radians(-42 + i * 17)
        dx, dy = math.sin(th), math.cos(th)
        cx, cy = px + 0.66 * dx, py + 0.66 * dy
        P.box((cx, cy, pz), (0.40, 1.30, 0.09), ACC if i % 2 == 0 else "top",
              bevel=0.0, rot=(0, 0, -math.degrees(th)))
    P.box((px, py + 1.24, pz), (1.70, 0.12, 0.10), GLOW, bevel=0.0)
    P.sphere((px, py + 0.02, pz), (0.26, 0.26, 0.18), ACC)


def _mic(ctx):
    P = ctx.part("Acc_RightHand")
    P.box((0.24, 0.66, -0.52), (0.18, 1.24, 0.18), INK, bevel=0.0, rot=(-18, 0, -10))
    P.sphere((0.36, 1.42, -0.66), (0.76, 0.76, 0.76), ACC, segs=10, rings=6)
    P.cyl((0.36, 1.28, -0.64), (0.52, 0.52), 0.12, GLOW, rot=(90, 0, 0), verts=10)
    P.sphere((0.36, 1.42, -0.66), (0.82, 0.18, 0.82), INK, segs=10, rings=4)


def _shield(ctx):
    P = ctx.part("Acc_LeftLowerArm")
    P.cyl((-0.28, 0.0, -0.50), (1.86, 1.86), 0.16, INK, verts=14)
    P.cyl((-0.28, 0.0, -0.60), (1.70, 1.70), 0.20, ACC, verts=14)
    P.cyl((-0.28, 0.0, -0.74), (0.64, 0.64), 0.14, GLOW, verts=10)
    P.box((-0.28, 0.70, -0.66), (0.32, 0.32, 0.08), "top", bevel=0.0, rot=(0, 0, 45))


def _tablet(ctx):
    P = ctx.part("Acc_LeftHand")
    P.box((0.12, 0.42, -0.56), (0.86, 1.12, 0.12), INK, bevel=0.0, rot=(-8, 0, 8))
    P.box((0.12, 0.42, -0.64), (0.70, 0.94, 0.07), GLOW, bevel=0.0, rot=(-8, 0, 8))
    P.box((0.12, 0.88, -0.60), (0.74, 0.10, 0.11), ACC, bevel=0.0, rot=(-8, 0, 8))


def _goboard(ctx):
    P = ctx.part("Acc_UpperTorso")
    P.box((0, 0.18, 0.82), (2.06, 2.06, 0.22), WOOD, bevel=0.0, rot=(0, 0, 22))
    for k in (-0.45, 0.0, 0.45):
        P.box((k * math.cos(math.radians(22)), 0.18 + k * math.sin(math.radians(22)), 0.94),
              (1.70, 0.07, 0.05), INK, rot=(0, 0, 22))
        P.box((-k * math.sin(math.radians(22)), 0.18 + k * math.cos(math.radians(22)), 0.94),
              (0.07, 1.70, 0.05), INK, rot=(0, 0, 22))
    for i, (cx, cy, mat) in enumerate([(-0.38, 0.34, INK), (0.34, 0.48, PAPER), (0.26, -0.38, INK), (-0.40, -0.32, PAPER)]):
        P.sphere((cx, 0.18 + cy, 0.98), (0.28, 0.28, 0.16), mat, segs=8, rings=5)
    P.box((0, 0.92, 0.62), (1.24, 0.16, 0.32), ACC, bevel=0.0, rot=(0, 0, 22))


def _backpack(ctx):
    P = ctx.part("Acc_UpperTorso")
    P.box((0, 0.10, 0.86), (1.62, 1.76, 0.82), "top", bevel=0.0)
    P.box((0, -0.66, 0.86), (1.70, 0.34, 0.86), ACC, bevel=0.0)
    P.cyl((0, 1.06, 0.86), (0.68, 0.68), 2.06, WOOD, rot=(0, 90, 0), verts=10)
    for sx in (-1, 1):
        P.box((sx * 0.98, -0.16, 0.80), (0.40, 1.00, 0.66), ACC, bevel=0.0)
        P.cyl((sx * 1.20, 1.16, 0.84), (0.46, 0.46), 0.40, ACC, rot=(0, 90, 0), verts=8)
    P.box((0, 0.62, 0.60), (1.34, 0.24, 0.36), ACC, bevel=0.0)


def _camera(ctx):
    P = ctx.part("Acc_UpperTorso")
    P.box((0, 0.05, -0.82), (1.34, 0.96, 0.46), INK, bevel=0.0)
    P.cyl((0, 0.05, -1.08), (0.82, 0.82), 0.26, ACC, verts=12)
    P.cyl((0, 0.05, -1.24), (0.58, 0.58), 0.14, "lens", verts=12)
    P.box((0.44, 0.54, -0.84), (0.42, 0.22, 0.38), ACC, bevel=0.0)
    P.box((0, 0.60, -0.62), (0.24, 0.34, 0.10), "belt", bevel=0.0)


def _brush(ctx):
    P = ctx.part("Acc_RightHand")
    P.box((0.16, 0.72, -0.22), (0.15, 1.90, 0.15), WOOD, bevel=0.0)
    P.box((0.16, 1.74, -0.22), (0.38, 0.26, 0.38), ACC, bevel=0.0)
    P.frustum((0.16, 2.26, -0.22), 0.18, 0.44, 0.86, ACC, verts=10)
    P.sphere((0.16, 2.74, -0.22), (0.36, 0.36, 0.36), GLOW)


_PROPS = {
    "katana": _katana, "greatsword": _greatsword, "staff": _staff, "tome": _tome,
    "lantern": _lantern, "orb": _orb, "gauntlet": _gauntlet, "hammer": _hammer,
    "scythe": _scythe, "spear": _spear, "banner": _banner, "fan": _fan,
    "mic": _mic, "shield": _shield, "tablet": _tablet, "goboard": _goboard,
    "backpack": _backpack, "camera": _camera, "brush": _brush,
}
