"""Character layout, palette and head/hair/face builders for build_unit.py.

The builders draw every piece in the old "design box" coordinates (per build: chunky /
regular / slim). PartMesh remaps those coordinates into the standard Roblox R15 box and
moves anything that sticks out into an "Acc_<PartName>" accessory part, so the 15 body
parts always end up with exact standard R15 sizes and joints.
"""
import math

from mathutils import Vector

from r15_spec import (BODY_PARTS, R15_ANIMATIONS, R15_CENTER, R15_FEET_Y, R15_HEIGHT, R15_JOINTS,
                      R15_JOINT_NAME, R15_PARENT, R15_PARTS, R15_PIVOT, R15_SIZES)
from unit_geom import PartMesh, Palette, darken, lighten

R15 = R15_PARTS
PARENT = R15_PARENT
JOINT = R15_JOINT_NAME
BONES = BODY_PARTS

BUILDS = {
    "chunky": {"w": 1.08, "d": 1.06, "t": 1.08},
    "regular": {"w": 1.00, "d": 1.00, "t": 1.00},
    "slim": {"w": 0.92, "d": 0.94, "t": 0.86},
}


def make_layout(build):
    if build not in BUILDS:
        raise ValueError(f"unknown build '{build}' (use {', '.join(BUILDS)})")
    b = BUILDS[build]
    w, d, t = b["w"], b["d"], b["t"]
    L = {"w": w, "d": d, "t": t}
    L["pelvis_w"], L["pelvis_h"], L["pelvis_d"] = 1.50 * w, 0.60, 0.86 * d
    L["chest_w"], L["chest_h"], L["chest_d"] = 1.64 * w, 0.94, 0.94 * d
    L["head_w"], L["head_h"], L["head_d"] = 1.28 * (0.94 + 0.06 * w), 1.26, 1.24 * d
    L["arm_w"], L["arm_d"] = 0.58 * t, 0.62 * d * t
    L["arm_cx"] = L["chest_w"] / 2 + 0.02 + L["arm_w"] / 2
    L["sh_px"] = L["chest_w"] / 2 - 0.03
    L["leg_w"], L["leg_d"] = 0.68 * t, 0.74 * d * t
    L["leg_cx"] = L["pelvis_w"] / 2 - L["leg_w"] / 2
    # Rest positions are the standard R15 layout (feet at y = 0). L keeps the old design
    # dimensions used by the builders in design space.
    nominal = {n: tuple(R15_CENTER[n]) for n in R15_PARTS}
    pivots = {n: tuple(R15_PIVOT[n]) for n in R15_PARTS}
    return L, nominal, pivots


def design_spec(ctx, name):
    """Design-space bbox (centre, size) of an old body part, around its old nominal centre."""
    if name == "HumanoidRootPart":
        return (0.0, 0.0, 0.0), (0.34, 0.34, 0.34)
    if name == "LowerTorso":
        return (0.0, 0.0, 0.0), (ctx.pelvis_w, ctx.pelvis_h, ctx.pelvis_d)
    if name == "UpperTorso":
        return (0.0, 0.0, 0.0), (ctx.chest_w, ctx.chest_h, ctx.chest_d)
    if name == "Head":
        return (0.0, 0.0, 0.0), (ctx.head_w, ctx.head_h, ctx.head_d)
    if name.endswith("UpperArm"):
        return (0.0, 0.0, 0.0), (ctx.arm_w, 0.74, ctx.arm_d)
    if name.endswith("LowerArm"):
        return (0.0, 0.0, 0.0), (ctx.arm_w, 0.62, ctx.arm_d)
    if name.endswith("Hand"):
        return (0.0, 0.0, 0.0), (ctx.arm_w, 0.42, ctx.arm_d)
    if name.endswith("UpperLeg"):
        return (0.0, 0.0, 0.0), (ctx.leg_w, 0.82, ctx.leg_d)
    if name.endswith("LowerLeg"):
        return (0.0, 0.0, 0.0), (ctx.leg_w, 0.72, ctx.leg_d)
    if name.endswith("Foot"):
        return (0.0, 0.06375, -0.08), (ctx.leg_w + 0.08, 0.4925, 1.14)
    raise KeyError(f"unknown R15 part '{name}'")


def setup_palette(spec):
    p = Palette()
    face = spec.get("face") or {}
    hair = spec.get("hair") or {}
    outfit = spec.get("outfit") or {}
    extras = spec.get("extras") or {}
    skin = spec.get("skin", "#E9B892")
    hair_col = hair.get("color", "#1A1A1F")
    top = outfit.get("top", "#2B3242")
    sleeves = outfit.get("sleeves", top)
    forearms = outfit.get("forearms", sleeves)
    shirt = outfit.get("shirt", "#F2F3F5")
    trim = outfit.get("trim", "#D9B25F")
    pants = outfit.get("pants", "#20242F")
    shoes = outfit.get("shoes", "#15161A")
    sock_col = outfit.get("socks", "#F4F4F6")
    skirt = extras.get("skirt") or {}
    coat = extras.get("coat") or {}
    glow_cfg = extras.get("glow") or {}
    sword = extras.get("sword") or {}
    headband = extras.get("headband") or {}
    glasses = extras.get("glasses") or {}
    glow_col = glow_cfg.get("color", "#35C8FF")
    strength = float(glow_cfg.get("strength", 5.0))
    expression = face.get("expression", "calm")
    p.define("skin", skin, 0.55)
    p.define("skin_shade", darken(skin, 0.87), 0.55)
    p.define("eye", face.get("eye", "#231A17"), 0.18)
    p.define("eye_hi", "#FFFFFF", 0.1, 0.0, 0.8)
    p.define("brow", face.get("brow", darken(hair_col, 0.85)), 0.5)
    p.define("mouth", face.get("mouth", "#6E3B3A" if expression != "bright" else "#D9536B"), 0.5)
    p.define("lip", face.get("lip", "#E05C74"), 0.35)
    p.define("blush", face.get("blush", "#F28FA0"), 0.85)
    p.define("hair", hair_col, 0.42)
    p.define("hair_hi", hair.get("highlight", lighten(hair_col, 1.28)), 0.40)
    p.define("top", top, 0.62)
    p.define("sleeves", sleeves, 0.62)
    p.define("forearms", forearms, 0.60)
    p.define("cuffs", outfit.get("cuffs", shirt), 0.60)
    p.define("shirt", shirt, 0.60)
    p.define("collar", outfit.get("collar", shirt), 0.60)
    p.define("tie", outfit.get("tie", "#B03A2E"), 0.55)
    p.define("ribbon", outfit.get("ribbon", outfit.get("tie", "#FFD447")), 0.50)
    p.define("trim", trim, 0.42, float(outfit.get("trimMetal", 0.35)))
    p.define("buttons", outfit.get("buttons", trim), 0.35, 0.55)
    p.define("pants", pants, 0.68)
    p.define("belt", outfit.get("belt", darken(pants, 0.65)), 0.50, 0.10)
    p.define("shoes", shoes, 0.45)
    p.define("sole", outfit.get("sole", "#EDEDF0"), 0.60)
    p.define("shoe_accent", outfit.get("shoeAccent", trim), 0.45)
    p.define("socks", sock_col, 0.75)
    p.define("skirt", skirt.get("color", "#2F7FA8"), 0.62)
    p.define("skirt_trim", skirt.get("trim", shirt), 0.60)
    p.define("coat", coat.get("color", top), 0.62)
    p.define("coat_inner", coat.get("inner", lighten(coat.get("color", top), 1.35)), 0.62)
    p.define("glow", glow_col, 0.30, 0.0, strength)
    p.define("hands", outfit.get("hands", skin), 0.55)
    p.define("blade", sword.get("blade", "#C3D0E0"), 0.25, 0.85)
    p.define("hilt", sword.get("hilt", "#1A1D26"), 0.45, 0.30)
    p.define("sword_glow", sword.get("glow", glow_col), 0.30, 0.0, strength)
    p.define("headband", headband.get("color", "#D64545"), 0.60)
    p.define("band_trim", headband.get("trim", lighten(headband.get("color", "#D64545"), 1.18)), 0.60)
    p.define("frame", glasses.get("frame", "#16181D"), 0.35, 0.30)
    p.define("lens", glasses.get("lens", "#26384A"), 0.08, 0.40)
    p.define("hairclip", hair.get("clip", "#FFD447"), 0.40, 0.20)
    return p


class UnitCtx:
    def __init__(self, spec):
        self.spec = spec
        self.dims, self.nominal, self.pivots = make_layout(spec.get("build", "chunky"))
        for k, v in self.dims.items():
            setattr(self, k, v)
        self.outfit = spec.get("outfit") or {}
        self.extras = spec.get("extras") or {}
        self.face = spec.get("face") or {}
        self.hair = spec.get("hair") or {}
        self.pal = setup_palette(spec)
        self.parts = {}
        self.scale = 1.0

    def part(self, name):
        if name not in self.parts:
            if name.startswith("Acc_"):
                host = name[4:]
                self.parts[name] = PartMesh(name, self.nominal[host], self.pal, ctx=self, host=host)
            elif name in R15_SIZES:
                dc, ds = design_spec(self, name)
                ts = R15_SIZES[name]
                full = (name in BODY_PARTS)
                self.parts[name] = PartMesh(
                    name, self.nominal[name], self.pal, ctx=self, host=None,
                    design_center=dc, design_size=ds,
                    target_center=self.nominal[name], target_size=ts,
                    box_half=(ts[0] / 2.0, ts[1] / 2.0, ts[2] / 2.0) if full else None,
                )
            else:
                self.parts[name] = PartMesh(name, self.nominal[name], self.pal, ctx=self)
        return self.parts[name]

    def overflow_part(self, host_name):
        """Accessory part that receives geometry sticking out of the host body part's R15 box."""
        return self.part("Acc_" + host_name)

    def finalize_parts(self):
        """Fit body parts into their exact standard R15 boxes and recentre accessory parts."""
        stats = {}
        for name, part in self.parts.items():
            if name in BODY_PARTS:
                part.normalize()
                stats[name] = {"fit_raw": part.fit_raw,
                               "fit_scale": [round(x, 4) for x in part.fit_scale] if part.fit_scale else None}
            else:
                part.recenter()
        return stats


# ============================ HEAD ============================
def build_head(ctx):
    P = ctx.part("Head")
    hw, hh, hd = ctx.head_w / 2, ctx.head_h / 2, ctx.head_d / 2
    kx = hw / 0.64
    front = -(hd - 0.02)
    expr = ctx.face.get("expression", "calm")
    glasses = ctx.extras.get("glasses")
    P.box((0, 0, 0), (ctx.head_w - 0.05, ctx.head_h - 0.06, ctx.head_d - 0.05), "skin", bevel=0.24, segs=3)
    for sx in (-1, 1):
        P.sphere((sx * (hw - 0.004), 0.02, 0.08), (0.16, 0.27, 0.22), "skin", segs=14, rings=8)
    eye_x = 0.235 * kx
    eye_y = 0.045
    eye_size = (0.17 * kx, 0.25, 0.075) if expr == "bright" else (0.165 * kx, 0.185, 0.075)
    eye_z = front + 0.012
    rx, ry, rz = eye_size[0] / 2, eye_size[1] / 2, eye_size[2] / 2

    def eye_front_z(dx, dy):
        inside = max(0.0, 1.0 - (dx / rx) ** 2 - (dy / ry) ** 2)
        return eye_z - rz * math.sqrt(inside) - 0.004

    for sx in (-1, 1):
        ex = sx * eye_x
        P.sphere((ex, eye_y, eye_z), eye_size, "eye", segs=16, rings=10)
        hi = (0.052, 0.062) if expr == "bright" else (0.048, 0.056)
        dx, dy = -0.04 * kx, 0.048
        P.plane((ex + dx, eye_y + dy, eye_front_z(dx, dy)), hi, "eye_hi")
        dx, dy = 0.036 * kx, -0.046
        P.plane((ex + dx, eye_y + dy, eye_front_z(dx, dy)), (0.022, 0.026), "eye_hi")
        if expr == "bright":
            P.plane((sx * (eye_x + 0.045 * kx), eye_y + 0.112, front - 0.0355),
                    (0.15 * kx, 0.038), "brow", rot=(0, 0, sx * 18))
        # brows
        by = (0.195 if expr == "tough" else 0.225 if expr == "calm" else 0.262) + (0.055 if glasses else 0.0)
        bsize = (0.31 * kx, 0.078, 0.06) if expr == "tough" else (0.27 * kx, 0.062, 0.055) if expr == "calm" else (0.23 * kx, 0.052, 0.05)
        bang = 18.0 if expr == "tough" else 8.0 if expr == "calm" else -9.0
        P.plane((sx * (eye_x + 0.008), by, front - 0.012 - bsize[2] / 2 - 0.001),
                (bsize[0], bsize[1]), "brow", rot=(0, 0, sx * bang))
    # nose
    P.sphere((0, -0.085, front + 0.005), (0.13, 0.15, 0.15), "skin_shade", segs=14, rings=8)
    # mouth (calm / tough draw a lip-colour tint behind the mouth line when face.lip is set)
    has_lip = bool(ctx.face.get("lip"))
    if expr == "tough":
        if has_lip:
            P.plane((0.02 * kx, -0.283, front - 0.0295), (0.30 * kx, 0.090), "lip", rot=(0, 0, 7))
        P.plane((0.02 * kx, -0.285, front - 0.039), (0.25 * kx, 0.058), "mouth", rot=(0, 0, 7))
    elif expr == "bright":
        P.sphere((0, -0.28, front + 0.012), (0.26 * kx, 0.12, 0.08), "lip", segs=16, rings=8)
        for sx in (-1, 1):
            P.plane((sx * 0.125 * kx, -0.262, front - 0.0325), (0.07, 0.06), "lip")
    else:
        if has_lip:
            P.plane((0, -0.283, front - 0.0295), (0.25 * kx, 0.088), "lip")
        P.plane((0, -0.285, front - 0.039), (0.20 * kx, 0.052), "mouth")
    # blush
    if expr == "bright" or ctx.face.get("blush"):
        for sx in (-1, 1):
            P.sphere((sx * 0.335 * kx, -0.14, front + 0.045), (0.18 * kx, 0.085, 0.075), "blush", segs=14, rings=8)


def build_hair(ctx):
    P = ctx.part("Head")
    hw, hd = ctx.head_w / 2, ctx.head_d / 2
    kx = hw / 0.64
    front = -(hd - 0.02)
    style = (ctx.hair.get("style") or "short").lower()
    if style == "bald":
        return
    hi = "hair_hi" if ctx.hair.get("highlight") else "hair"

    def base(back=True, sides=True):
        P.box((0, 0.70, 0.05), (ctx.head_w + 0.08, 0.34, ctx.head_d + 0.06), "hair", bevel=0.46, segs=3)
        if back:
            P.box((0, 0.36, hd - 0.10), (ctx.head_w + 0.04, 0.86, 0.30), "hair", bevel=0.42, segs=2)
        if sides:
            for sx in (-1, 1):
                P.box((sx * (hw - 0.03), 0.36, 0.05), (0.15, 0.66, ctx.head_d - 0.34), "hair", bevel=0.46, segs=2)

    if style == "short":
        base()
        P.box((-0.10 * kx, 0.555, front - 0.005), (0.88 * kx, 0.24, 0.18), "hair", bevel=0.42, rot=(0, 0, 6))
        P.box((0.36 * kx, 0.575, front + 0.02), (0.34 * kx, 0.20, 0.16), "hair", bevel=0.42, rot=(0, 0, -16))
        for sx in (-1, 1):
            P.box((sx * (hw - 0.025), 0.14, -0.15), (0.11, 0.36, 0.24), "hair", bevel=0.45)
        if ctx.hair.get("highlight"):
            P.box((0.22, 0.878, 0.10), (0.16, 0.035, 0.78), hi, bevel=0.0)
    elif style == "slick":
        base()
        P.box((0.02, 0.845, -0.20), (ctx.head_w - 0.32, 0.27, 0.64), "hair", bevel=0.44, segs=3, rot=(-10, 0, 0))
        P.box((-0.06, 0.70, front + 0.035), (ctx.head_w - 0.24, 0.26, 0.20), "hair", bevel=0.42, rot=(0, 0, 4))
        for sx in (-1, 1):
            P.box((sx * (hw - 0.025), 0.12, -0.13), (0.11, 0.40, 0.26), "hair", bevel=0.45)
        P.box((0.26, 0.878, 0.06), (0.16, 0.035, 0.78), hi, bevel=0.0)
    elif style == "spiky":
        base(back=True, sides=True)
        for sx in (-1, 1):
            P.box((sx * (hw - 0.03), 0.14, -0.10), (0.13, 0.44, 0.32), "hair", bevel=0.45)
        spikes = [
            (0.00, 0.82, 0.04, 0.42, 0.64, -14, 0), (-0.34, 0.80, 0.00, 0.36, 0.58, -8, 34),
            (0.34, 0.80, 0.00, 0.36, 0.58, -8, -34), (-0.25, 0.82, -0.31, 0.34, 0.56, -42, 14),
            (0.25, 0.82, -0.31, 0.34, 0.56, -42, -14), (0.00, 0.84, 0.37, 0.38, 0.58, 38, 0),
            (-0.40, 0.74, 0.29, 0.32, 0.50, 22, 48), (0.40, 0.74, 0.29, 0.32, 0.50, 22, -48),
            (-0.20, 0.86, -0.12, 0.30, 0.52, -22, 10), (0.20, 0.86, -0.12, 0.30, 0.52, -22, -10),
        ]
        has_hi = bool(ctx.hair.get("highlight"))
        for i, (x, y, z, r, depth, lean_x, lean_z) in enumerate(spikes):
            # the centre crown spike carries the highlight streak
            P.frustum((x, y, z), r, 0.02, depth, hi if (has_hi and i == 0) else "hair",
                      rot=(-90 + lean_x, 0, lean_z), verts=12, smooth=True)
        for i, (x, rz) in enumerate(((-0.30, 10), (0.02, -4), (0.30, -12))):
            # the middle fringe spike carries the highlight streak too
            P.frustum((x, 0.57, front - 0.01), 0.105, 0.01, 0.30, hi if (has_hi and i == 1) else "hair",
                      rot=(103, 0, rz), verts=10, smooth=True)
        if has_hi:
            P.box((0.26, 0.878, 0.06), (0.16, 0.035, 0.78), hi, bevel=0.0)
    elif style == "long":
        base()
        P.box((0, -0.02, hd + 0.04), (ctx.head_w + 0.14, 1.56, 0.30), "hair", bevel=0.36, segs=3)
        P.box((0, -0.66, hd + 0.10), (ctx.head_w + 0.30, 0.36, 0.28), "hair", bevel=0.42, rot=(10, 0, 0))
        for sx in (-1, 1):
            P.box((sx * (hw + 0.01), -0.22, -(hd - 0.27)), (0.22, 1.10, 0.26), "hair", bevel=0.44, segs=3, rot=(0, 0, -sx * 3))
            P.sphere((sx * (hw + 0.015), -0.80, -(hd - 0.24)), (0.26, 0.32, 0.28), "hair", segs=14, rings=8)
        P.box((-0.10, 0.575, front - 0.005), (0.92 * kx, 0.22, 0.18), "hair", bevel=0.42, rot=(0, 0, 8))
        P.box((0.38, 0.56, front + 0.025), (0.34, 0.20, 0.16), "hair", bevel=0.42, rot=(0, 0, -18))
        if ctx.hair.get("highlight"):
            P.box((0.27, 0.878, 0.08), (0.12, 0.035, 0.80), hi, bevel=0.0)
            P.plane((0.20, 0.0, hd + 0.1915), (0.13, 1.14), hi, face="back")
            for sx in (-1, 1):
                P.plane((sx * (hw + 0.035), -0.26, -hd + 0.1385), (0.055, 0.70), hi)
        if ctx.extras.get("hairclip"):
            P.plane((0.22, 0.69, -0.351), (0.20, 0.06), "hairclip", rot=(0, 0, -22))
    elif style == "bob":
        base()
        P.box((0, 0.16, hd - 0.08), (ctx.head_w + 0.10, 1.18, 0.32), "hair", bevel=0.42, segs=2)
        for sx in (-1, 1):
            P.box((sx * hw, 0.02, 0.0), (0.18, 1.04, ctx.head_d - 0.34), "hair", bevel=0.46, segs=2)
        P.box((0, 0.545, front - 0.002), (ctx.head_w - 0.24, 0.26, 0.18), "hair", bevel=0.42)
        P.box((0.04, 0.878, 0.10), (0.16, 0.035, 0.86), hi, bevel=0.0)
    elif style == "ponytail":
        base(back=True, sides=True)
        P.sphere((0, 0.64, 0.72), (0.40, 0.40, 0.40), "hair", segs=16, rings=10)
        P.box((0, 0.12, 0.90), (0.34, 0.98, 0.34), "hair", bevel=0.5, segs=3, rot=(-8, 0, 0))
        P.sphere((0.0, -0.40, 1.02), (0.30, 0.42, 0.30), "hair", segs=14, rings=8)
        P.box((0, 0.62, 0.70), (0.40, 0.11, 0.40), hi, bevel=0.4)
        P.box((0, 0.555, front - 0.002), (ctx.head_w - 0.26, 0.24, 0.18), "hair", bevel=0.42, rot=(0, 0, 7))
    elif style == "bun":
        base(back=True, sides=True)
        P.sphere((0, 0.90, 0.36), (0.62, 0.56, 0.58), "hair", segs=16, rings=10)
        P.box((0, 0.80, 0.36), (0.46, 0.10, 0.46), hi, bevel=0.45)
        P.box((0, 0.60, front - 0.002), (ctx.head_w - 0.30, 0.24, 0.18), "hair", bevel=0.42)
        for sx in (-1, 1):
            P.box((sx * (hw - 0.035), 0.16, -0.16), (0.15, 0.44, 0.30), "hair", bevel=0.45, rot=(0, 0, sx * 14))
    elif style == "twin":
        base(back=True, sides=True)
        P.box((0, 0.565, front - 0.002), (ctx.head_w - 0.26, 0.26, 0.18), "hair", bevel=0.42)
        for sx in (-1, 1):
            P.box((sx * (hw - 0.03), 0.14, -0.10), (0.12, 0.40, 0.28), "hair", bevel=0.45)
            P.sphere((sx * (hw + 0.17), 0.44, 0.30), (0.34, 0.34, 0.34), "hair", segs=14, rings=8)
            P.box((sx * (hw + 0.24), -0.08, 0.34), (0.28, 0.92, 0.30), "hair", bevel=0.5, segs=3, rot=(0, 0, sx * 6))
            P.sphere((sx * (hw + 0.28), -0.58, 0.38), (0.25, 0.34, 0.26), "hair", segs=14, rings=8)
            P.box((sx * (hw + 0.17), 0.47, 0.30), (0.35, 0.10, 0.35), hi, bevel=0.42)
    elif style == "messy":
        base()
        chunks = [(-0.34, 0.56, -0.5, 0.44, 0.24, 4), (0.02, 0.58, -0.52, 0.46, 0.28, -6),
                  (0.36, 0.55, -0.48, 0.38, 0.22, -14), (-0.56, 0.42, -0.30, 0.20, 0.44, 10),
                  (0.58, 0.42, -0.28, 0.20, 0.40, -12)]
        for (x, y, z, w, h, rz) in chunks:
            P.box((x, y, z, ), (w, h, 0.18), "hair", bevel=0.42, rot=(0, 0, rz))
        P.frustum((-0.10, 0.84, 0.06), 0.22, 0.02, 0.34, "hair", rot=(-75, 0, 22), verts=10, smooth=True)
        P.frustum((0.20, 0.84, 0.10), 0.18, 0.02, 0.28, "hair", rot=(-100, 0, -28), verts=10, smooth=True)
        if ctx.hair.get("highlight"):
            P.box((0.04, 0.878, 0.10), (0.16, 0.035, 0.82), hi, bevel=0.0)
            P.plane((0.02, 0.605, -0.6115), (0.30, 0.155), hi, rot=(0, 0, -6))
            P.plane((-0.34, 0.585, -0.5915), (0.26, 0.135), hi, rot=(0, 0, 4))
    else:
        raise ValueError(f"unknown hair style '{style}'")


def build_head_extras(ctx):
    P = ctx.part("Head")
    hw, hd = ctx.head_w / 2, ctx.head_d / 2
    front = -(hd - 0.02)
    eye_y = 0.045
    band = ctx.extras.get("headband")
    if band:
        P.box((0, 0.385, front - 0.002), (ctx.head_w + 0.04, 0.15, 0.15), "headband", bevel=0.45, segs=3)
        for sx in (-1, 1):
            P.box((sx * (hw + 0.002), 0.385, 0.05), (0.15, 0.15, ctx.head_d - 0.30), "headband", bevel=0.45, segs=2)
        P.box((0, 0.385, hd + 0.055), (ctx.head_w + 0.04, 0.15, 0.14), "headband", bevel=0.45, segs=2)
        P.plane((0, 0.385, front - 0.111), (ctx.head_w - 0.12, 0.045), "band_trim")
        if band.get("bow"):
            bx, by, bz = -0.48, 0.80, -0.14
            P.sphere((bx - 0.17, by + 0.02, bz + 0.03), (0.38, 0.28, 0.18), "headband", rot=(10, 0, 32), segs=16, rings=8)
            P.sphere((bx + 0.17, by + 0.02, bz - 0.02), (0.38, 0.28, 0.18), "headband", rot=(-8, 0, -32), segs=16, rings=8)
            P.sphere((bx, by, bz), (0.17, 0.17, 0.17), "band_trim", segs=14, rings=8)
            for sx in (-1, 1):
                P.box((bx + sx * 0.09, by - 0.20, bz - 0.03), (0.10, 0.32, 0.065), "headband", bevel=0.42, rot=(0, 0, sx * 0.30))
    clip = ctx.extras.get("hairclip")
    if clip and (ctx.hair.get("style") or "short").lower() not in ("long",):
        P.plane((-0.35, 0.59, front - 0.0945), (0.24, 0.075), "hairclip", rot=(0, 0, 26))
    g = ctx.extras.get("glasses")
    if g:
        round_shape = str(g.get("shape", "square")).lower() == "round"
        for sx in (-1, 1):
            if round_shape:
                # round lenses: a circular frame disc with a slightly smaller lens disc in front
                P.cyl((sx * 0.275, eye_y, front - 0.030), (0.46, 0.46), 0.07, "frame", verts=24)
                P.cyl((sx * 0.275, eye_y, front - 0.055), (0.37, 0.37), 0.055, "lens", verts=24)
            else:
                P.box((sx * 0.275, eye_y, front - 0.030), (0.43, 0.335, 0.07), "frame", bevel=0.45, segs=3)
                P.box((sx * 0.275, eye_y, front - 0.055), (0.355, 0.26, 0.055), "lens", bevel=0.45, segs=3)
            P.box((sx * (hw + 0.015), eye_y + 0.03, -0.18), (0.055, 0.07, 0.74), "frame", bevel=0.42)
        P.box((0, eye_y + 0.07, front - 0.030), (0.15, 0.07, 0.07), "frame", bevel=0.42)
