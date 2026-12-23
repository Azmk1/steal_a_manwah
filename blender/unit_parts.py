"""Character layout, palette and head/hair/face builders for build_unit.py."""
import math

from unit_geom import PartMesh, Palette, darken, lighten

R15 = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
]
PARENT = {
    "HumanoidRootPart": None, "LowerTorso": "HumanoidRootPart", "UpperTorso": "LowerTorso", "Head": "UpperTorso",
    "LeftUpperArm": "UpperTorso", "LeftLowerArm": "LeftUpperArm", "LeftHand": "LeftLowerArm",
    "RightUpperArm": "UpperTorso", "RightLowerArm": "RightUpperArm", "RightHand": "RightLowerArm",
    "LeftUpperLeg": "LowerTorso", "LeftLowerLeg": "LeftUpperLeg", "LeftFoot": "LeftLowerLeg",
    "RightUpperLeg": "LowerTorso", "RightLowerLeg": "RightUpperLeg", "RightFoot": "RightLowerLeg",
}
JOINT = {
    "HumanoidRootPart": None, "LowerTorso": "Root", "UpperTorso": "Waist", "Head": "Neck",
    "LeftUpperArm": "LeftShoulder", "LeftLowerArm": "LeftElbow", "LeftHand": "LeftWrist",
    "RightUpperArm": "RightShoulder", "RightLowerArm": "RightElbow", "RightHand": "RightWrist",
    "LeftUpperLeg": "LeftHip", "LeftLowerLeg": "LeftKnee", "LeftFoot": "LeftAnkle",
    "RightUpperLeg": "RightHip", "RightLowerLeg": "RightKnee", "RightFoot": "RightAnkle",
}
BONES = [n for n in R15 if n != "HumanoidRootPart"]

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
    acx, lcx, shx = L["arm_cx"], L["leg_cx"], L["sh_px"]
    nominal = {
        "HumanoidRootPart": (0.0, 2.12, 0.0), "LowerTorso": (0.0, 2.12, 0.0),
        "UpperTorso": (0.0, 2.89, 0.0), "Head": (0.0, 4.10, 0.0),
        "LeftUpperArm": (-acx, 2.84, 0.0), "LeftLowerArm": (-acx, 2.16, 0.0), "LeftHand": (-acx, 1.64, 0.0),
        "RightUpperArm": (acx, 2.84, 0.0), "RightLowerArm": (acx, 2.16, 0.0), "RightHand": (acx, 1.64, 0.0),
        "LeftUpperLeg": (-lcx, 1.43, 0.0), "LeftLowerLeg": (-lcx, 0.67, 0.0), "LeftFoot": (-lcx, 0.155, -0.14),
        "RightUpperLeg": (lcx, 1.43, 0.0), "RightLowerLeg": (lcx, 0.67, 0.0), "RightFoot": (lcx, 0.155, -0.14),
    }
    pivots = {
        "HumanoidRootPart": (0.0, 2.12, 0.0), "LowerTorso": (0.0, 1.98, 0.0),
        "UpperTorso": (0.0, 2.42, 0.0), "Head": (0.0, 3.44, 0.0),
        "LeftUpperArm": (-shx, 3.16, 0.0), "LeftLowerArm": (-acx, 2.47, 0.0), "LeftHand": (-acx, 1.85, 0.0),
        "RightUpperArm": (shx, 3.16, 0.0), "RightLowerArm": (acx, 2.47, 0.0), "RightHand": (acx, 1.85, 0.0),
        "LeftUpperLeg": (-lcx, 1.84, 0.0), "LeftLowerLeg": (-lcx, 1.02, 0.0), "LeftFoot": (-lcx, 0.31, 0.02),
        "RightUpperLeg": (lcx, 1.84, 0.0), "RightLowerLeg": (lcx, 1.02, 0.0), "RightFoot": (lcx, 0.31, 0.02),
    }
    return L, nominal, pivots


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
            self.parts[name] = PartMesh(name, self.nominal[name], self.pal)
        return self.parts[name]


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
    for sx in (-1, 1):
        ex = sx * eye_x
        P.sphere((ex, eye_y, front + 0.012), eye_size, "eye", segs=16, rings=10)
        hi = (0.052, 0.062, 0.034) if expr == "bright" else (0.048, 0.056, 0.034)
        P.sphere((ex - 0.04 * kx, eye_y + 0.048, front - 0.016), hi, "eye_hi", segs=12, rings=8)
        P.sphere((ex + 0.036 * kx, eye_y - 0.046, front - 0.016), (0.022, 0.026, 0.020), "eye_hi", segs=10, rings=6)
        if expr == "bright":
            P.box((sx * (eye_x + 0.045 * kx), eye_y + 0.112, front - 0.012), (0.15 * kx, 0.038, 0.045),
                  "brow", bevel=0.45, rot=(0, 0, sx * 18))
        # brows
        by = (0.195 if expr == "tough" else 0.225 if expr == "calm" else 0.262) + (0.055 if glasses else 0.0)
        bsize = (0.31 * kx, 0.078, 0.06) if expr == "tough" else (0.27 * kx, 0.062, 0.055) if expr == "calm" else (0.23 * kx, 0.052, 0.05)
        bang = 18.0 if expr == "tough" else 8.0 if expr == "calm" else -9.0
        P.box((sx * (eye_x + 0.008), by, front - 0.012), bsize, "brow", bevel=0.42, rot=(0, 0, sx * bang))
    # nose
    P.sphere((0, -0.085, front + 0.005), (0.13, 0.15, 0.15), "skin_shade", segs=14, rings=8)
    # mouth
    if expr == "tough":
        P.box((0.02 * kx, -0.285, front - 0.008), (0.25 * kx, 0.058, 0.06), "mouth", bevel=0.42, rot=(0, 0, 7))
    elif expr == "bright":
        P.sphere((0, -0.28, front + 0.012), (0.26 * kx, 0.12, 0.08), "lip", segs=16, rings=8)
        for sx in (-1, 1):
            P.sphere((sx * 0.125 * kx, -0.262, front - 0.004), (0.07, 0.06, 0.055), "lip", segs=12, rings=6)
    else:
        P.box((0, -0.285, front - 0.008), (0.20 * kx, 0.052, 0.06), "mouth", bevel=0.42)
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
    elif style == "slick":
        base()
        P.box((0.02, 0.845, -0.20), (ctx.head_w - 0.32, 0.27, 0.64), "hair", bevel=0.44, segs=3, rot=(-10, 0, 0))
        P.box((-0.06, 0.70, front + 0.035), (ctx.head_w - 0.24, 0.26, 0.20), "hair", bevel=0.42, rot=(0, 0, 4))
        for sx in (-1, 1):
            P.box((sx * (hw - 0.025), 0.12, -0.13), (0.11, 0.40, 0.26), "hair", bevel=0.45)
        P.box((0.26, 0.878, 0.06), (0.16, 0.035, 0.78), hi, bevel=0.45)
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
        for (x, y, z, r, depth, lean_x, lean_z) in spikes:
            P.frustum((x, y, z), r, 0.02, depth, "hair", rot=(-90 + lean_x, 0, lean_z), verts=12, smooth=True)
        for (x, rz) in ((-0.30, 10), (0.02, -4), (0.30, -12)):
            P.frustum((x, 0.57, front - 0.01), 0.105, 0.01, 0.30, "hair", rot=(103, 0, rz), verts=10, smooth=True)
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
            P.box((0.27, 0.878, 0.08), (0.12, 0.035, 0.80), hi, bevel=0.45)
            P.box((0.20, 0.0, hd + 0.195), (0.13, 1.14, 0.035), hi, bevel=0.45)
            for sx in (-1, 1):
                P.box((sx * (hw + 0.035), -0.26, -(hd - 0.27) - 0.135), (0.055, 0.70, 0.035), hi, bevel=0.45)
        P.box((0.22, 0.69, -0.30), (0.20, 0.06, 0.10), "hairclip", bevel=0.45, rot=(0, 0, -22)) if ctx.extras.get("hairclip") else None
    elif style == "bob":
        base()
        P.box((0, 0.16, hd - 0.08), (ctx.head_w + 0.10, 1.18, 0.32), "hair", bevel=0.42, segs=2)
        for sx in (-1, 1):
            P.box((sx * hw, 0.02, 0.0), (0.18, 1.04, ctx.head_d - 0.34), "hair", bevel=0.46, segs=2)
        P.box((0, 0.545, front - 0.002), (ctx.head_w - 0.24, 0.26, 0.18), "hair", bevel=0.42)
        P.box((0.04, 0.878, 0.10), (0.16, 0.035, 0.86), hi, bevel=0.45)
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
        P.box((0, 0.385, front - 0.03), (ctx.head_w - 0.12, 0.045, 0.16), "band_trim", bevel=0.45)
        if band.get("bow"):
            bx, by, bz = -0.48, 0.80, -0.14
            P.sphere((bx - 0.17, by + 0.02, bz + 0.03), (0.38, 0.28, 0.18), "headband", rot=(10, 0, 32), segs=16, rings=8)
            P.sphere((bx + 0.17, by + 0.02, bz - 0.02), (0.38, 0.28, 0.18), "headband", rot=(-8, 0, -32), segs=16, rings=8)
            P.sphere((bx, by, bz), (0.17, 0.17, 0.17), "band_trim", segs=14, rings=8)
            for sx in (-1, 1):
                P.box((bx + sx * 0.09, by - 0.20, bz - 0.03), (0.10, 0.32, 0.065), "headband", bevel=0.42, rot=(0, 0, sx * 0.30))
    clip = ctx.extras.get("hairclip")
    if clip and (ctx.hair.get("style") or "short").lower() not in ("long",):
        P.box((-0.42, 0.62, front + 0.05), (0.24, 0.075, 0.12), "hairclip", bevel=0.45, rot=(0, 0, 26))
    g = ctx.extras.get("glasses")
    if g:
        for sx in (-1, 1):
            P.box((sx * 0.275, eye_y, front - 0.030), (0.43, 0.335, 0.07), "frame", bevel=0.45, segs=3)
            P.box((sx * 0.275, eye_y, front - 0.055), (0.355, 0.26, 0.055), "lens", bevel=0.45, segs=3)
            P.box((sx * (hw + 0.015), eye_y + 0.03, -0.18), (0.055, 0.07, 0.74), "frame", bevel=0.42)
        P.box((0, eye_y + 0.07, front - 0.030), (0.15, 0.07, 0.07), "frame", bevel=0.42)
