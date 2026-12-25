"""Torso, pelvis/coat/skirt, arms, legs and sword builders for build_unit.py."""
import math


def _chest_glow(P, cw, fz):
    P.box((0, 0.15, fz - 0.015), (0.26, 0.26, 0.07), "hilt", bevel=0.25, rot=(0, 0, 45))
    P.box((0, 0.15, fz - 0.035), (0.175, 0.175, 0.075), "glow", bevel=0.25, rot=(0, 0, 45))
    for sx in (-1, 1):
        P.box((sx * 0.18, 0.31, fz - 0.005), (0.055, 0.42, 0.075), "glow", bevel=0.42, segs=2, rot=(0, 0, -sx * 30))


def _sword(ctx, P):
    sw = ctx.extras.get("sword") or {}
    deg = float(sw.get("angle", 32))
    ang = math.radians(-deg)
    cx, cy, cz = 0.52, 0.55, ctx.chest_d / 2 + 0.14
    c, s = math.cos(ang), math.sin(ang)

    def at(x, y, z):
        return (cx + c * x - s * y, cy + s * x + c * y, cz + z)

    rot = (0, 0, -deg)
    P.box(at(0, -0.42, 0), (0.17, 1.58, 0.055), "blade", bevel=0.28, segs=2, rot=rot)
    P.frustum(at(0, -1.32, 0), 0.012, 0.085, 0.24, "blade", rot=(-90, 0, -deg), aspect=0.33, verts=8, smooth=False)
    P.box(at(0, -0.42, 0.042), (0.048, 1.30, 0.03), "sword_glow", bevel=0.42, segs=2, rot=rot)
    P.box(at(0, -0.42, -0.042), (0.048, 1.30, 0.03), "sword_glow", bevel=0.42, segs=2, rot=rot)
    P.box(at(0, 0.40, 0), (0.58, 0.11, 0.16), "trim", bevel=0.35, segs=2, rot=rot)
    P.box(at(0, 0.65, 0), (0.12, 0.40, 0.12), "hilt", bevel=0.35, segs=2, rot=rot)
    P.sphere(at(0, 0.885, 0), (0.20, 0.20, 0.20), "sword_glow", segs=14, rings=8)


def build_torso(ctx):
    P = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    style = (ctx.outfit.get("style") or "school_gakuran").lower()
    glow = ctx.extras.get("glow") or {}
    fz = -(cd / 2 - 0.035)
    if not getattr(ctx, "r15_accessories", False):
        # 0.76.0 accessory mode: the welded Acc_UpperTorso_Clothes base shell replaces this main box.
        P.box((0, 0, 0), (cw - 0.04, ch - 0.04, cd - 0.04), "top", bevel=0.17, segs=3)
    P.cyl((0, ch / 2 + 0.10, 0), (0.42, 0.42), 0.36, "skin", verts=18)
    for sx in (-1, 1):
        P.sphere((sx * (cw / 2 - 0.09), ch / 2 - 0.16, 0), (0.56, 0.46, 0.58), "sleeves", segs=18, rings=10)

    if style == "school_gakuran":
        cy = 0.495
        P.box((0, cy, fz + 0.085), (cw * 0.50, 0.16, 0.15), "top", bevel=0.42, segs=3)
        for sx in (-1, 1):
            P.box((sx * (cw * 0.25 - 0.075), cy, 0.0), (0.15, 0.16, cd * 0.76), "top", bevel=0.42, segs=2)
        P.box((0, cy, cd * 0.38), (cw * 0.50, 0.16, 0.15), "top", bevel=0.42, segs=2)
        P.box((0, cy + 0.078, fz + 0.085), (cw * 0.42, 0.045, 0.16), "collar", bevel=0.42, segs=2)
        P.box((0, -0.02, fz), (0.14, ch - 0.14, 0.07), "top", bevel=0.42, segs=2)
        for i in range(5):
            P.sphere((0, 0.34 - i * 0.152, fz - 0.05), (0.105, 0.105, 0.07), "buttons", segs=14, rings=8)
        # small chest pocket line
        P.box((0.42, 0.16, fz + 0.012), (0.30, 0.055, 0.06), "trim", bevel=0.42, segs=2)
    elif style == "long_coat":
        P.box((0, 0.17, fz + 0.005), (0.46, 0.54, 0.085), "shirt", bevel=0.24, segs=2)
        for sx in (-1, 1):
            P.box((sx * 0.30, 0.19, fz), (0.17, 0.62, 0.09), "top", bevel=0.32, segs=2, rot=(0, 0, -sx * 15))
            P.box((sx * 0.33, 0.52, 0.10), (0.40, 0.30, 0.56), "top", bevel=0.30, segs=2, rot=(0, 0, -sx * 7))
        P.box((0, 0.565, cd * 0.38 + 0.02), (cw * 0.50, 0.30, 0.16), "top", bevel=0.32, segs=2)
        if glow.get("chest", False):
            _chest_glow(P, cw, fz)
    elif style == "preppy_girl":
        P.box((0, 0.20, fz + 0.005), (0.48, 0.48, 0.085), "shirt", bevel=0.24, segs=2)
        for sx in (-1, 1):
            P.box((sx * 0.20, 0.41, fz - 0.005), (0.36, 0.15, 0.10), "collar", bevel=0.42, segs=3, rot=(0, 0, -sx * 22))
        P.box((0, 0.345, fz - 0.02), (0.105, 0.105, 0.08), "ribbon", bevel=0.40, segs=2)
        for sx in (-1, 1):
            P.sphere((sx * 0.115, 0.345, fz - 0.015), (0.20, 0.135, 0.075), "ribbon", rot=(0, 0, -sx * 14), segs=14, rings=8)
            P.box((sx * 0.055, 0.25, fz - 0.01), (0.075, 0.19, 0.055), "ribbon", bevel=0.42, segs=2, rot=(0, 0, sx * 12))
        for i in range(3):
            P.sphere((0, 0.06 - i * 0.15, fz - 0.05), (0.095, 0.095, 0.065), "buttons", segs=14, rings=8)
        P.box((0, -0.415, 0), (cw - 0.02, 0.09, cd - 0.02), "trim", bevel=0.30, segs=2)
    else:
        P.box((0, 0.20, fz + 0.005), (0.44, 0.46, 0.085), "shirt", bevel=0.24, segs=2)
        for sx in (-1, 1):
            P.box((sx * 0.18, 0.40, fz - 0.005), (0.32, 0.14, 0.10), "collar", bevel=0.42, segs=3, rot=(0, 0, -sx * 23))
        if style == "school_blazer":
            for sx in (-1, 1):
                P.box((sx * 0.30, 0.19, fz), (0.17, 0.62, 0.09), "top", bevel=0.32, segs=2, rot=(0, 0, -sx * 15))
                P.sphere((sx * 0.34, -0.30, fz - 0.03), (0.09, 0.09, 0.06), "buttons", segs=12, rings=8)
            P.box((0, 0.395, fz - 0.04), (0.15, 0.15, 0.07), "tie", bevel=0.3, segs=2, rot=(0, 0, 45))
            P.box((0, 0.17, fz - 0.04), (0.16, 0.42, 0.065), "tie", bevel=0.3, segs=2)
        if glow.get("chest", False):
            _chest_glow(P, cw, fz)
    if ctx.extras.get("sword"):
        _sword(ctx, P)


def build_lower(ctx):
    P = ctx.part("LowerTorso")
    pw, ph, pd = ctx.pelvis_w, ctx.pelvis_h, ctx.pelvis_d
    glow = ctx.extras.get("glow") or {}
    coat = ctx.extras.get("coat") or {}
    skirt = ctx.extras.get("skirt") or {}
    if skirt:
        # keep the pelvis core well inside the elliptical skirt cone (no corners poking through)
        if not getattr(ctx, "r15_accessories", False):
            P.box((0, 0, 0), (pw * 0.62, ph - 0.04, pd * 0.58), "skirt", bevel=0.30, segs=3)
    else:
        if not getattr(ctx, "r15_accessories", False):
            P.box((0, 0, 0), (pw - 0.04, ph - 0.04, pd - 0.04), "pants", bevel=0.24, segs=3)
        P.box((0, 0.265, 0), (pw + 0.01, 0.095, pd + 0.01), "belt", bevel=0.32, segs=2)
        buckle = "glow" if (glow and glow.get("buckle", True)) else "trim"
        P.box((0, 0.265, -(pd / 2 + 0.008)), (0.21, 0.13, 0.075), buckle, bevel=0.38, segs=2)
    if skirt:
        # design-space y is squashed 0.67x into the standard 0.4-tall LowerTorso, so the
        # hanging skirt is authored ~1.5x longer to keep the same real length in studs.
        glen = float(skirt.get("length", 0.72)) * 1.5
        r_top = pw / 2 * 1.00
        r_bot = pw / 2 * 1.26
        aspect = (pd / pw) * 0.98
        cy = 0.30 - glen / 2
        P.frustum((0, cy, 0), r_bot, r_top, glen, "skirt", rot=(-90, 0, 0), aspect=aspect, verts=16, smooth=False)
        P.frustum((0, 0.30 - glen + 0.035, 0), r_bot + 0.028, r_bot + 0.006, 0.07, "skirt_trim",
                  rot=(-90, 0, 0), aspect=aspect, verts=16, smooth=False)
    if coat.get("length", "none") != "none":
        L = 1.95 if coat.get("length") == "long" else 1.10
        top_y = 0.30
        P.box((0, top_y - L / 2, pd / 2 + 0.06), (pw + 0.06, L, 0.16), "coat", bevel=0.24, segs=2, rot=(-3, 0, 0))
        for sx in (-1, 1):
            P.box((sx * (pw / 2 + 0.06), top_y - L / 2, 0.02), (0.15, L, pd - 0.04), "coat", bevel=0.32, segs=2, rot=(0, 0, sx * 3.0))
            P.box((sx * (pw / 2 + 0.07), top_y - L / 2, -(pd / 2 - 0.07)), (0.17, L - 0.06, 0.10), "coat", bevel=0.32, segs=2, rot=(0, 0, sx * 3.0))


def build_arm(ctx, side):
    sx = -1 if side == "Left" else 1
    U = ctx.part(f"{side}UpperArm")
    L = ctx.part(f"{side}LowerArm")
    H = ctx.part(f"{side}Hand")
    aw, ad, t = ctx.arm_w, ctx.arm_d, ctx.t
    glow = ctx.extras.get("glow") or {}
    sleeves = ctx.outfit.get("sleeves", ctx.outfit.get("top", "#2B3242"))
    forearms = ctx.outfit.get("forearms", sleeves)
    cuff_mat = "glow" if (glow and glow.get("cuffs")) else "cuffs"
    acc_mode = getattr(ctx, "r15_accessories", False)
    if not acc_mode:
        U.box((0, 0, 0), (aw, 0.74, ad), "sleeves", bevel=0.30, segs=3)
        # R15 arms hang straight from the standard shoulder pivot: round cap inside the arm box.
        U.sphere((0, 0.20, 0), (aw - 0.02, 0.34, ad - 0.02), "sleeves", segs=18, rings=10)
    if forearms != sleeves:
        U.box((0, -0.345, 0), (aw + 0.05, 0.09, ad + 0.05), "cuffs", bevel=0.36, segs=2)
    if not acc_mode:
        L.box((0, 0, 0), (aw - 0.05, 0.62, ad - 0.05), "forearms", bevel=0.30, segs=3)
        L.sphere((0, 0.31, 0), (aw - 0.08, 0.40, ad - 0.10), "forearms", segs=16, rings=8)
    L.box((0, -0.252, 0), (aw - 0.015, 0.10, ad - 0.015), cuff_mat, bevel=0.34, segs=2)
    if not acc_mode:
        H.box((0, 0, -0.01), (0.46 * t, 0.42, 0.50 * t), "hands", bevel=0.36, segs=3)
    H.sphere((-sx * 0.21 * t, 0.02, -0.17), (0.17, 0.25, 0.21), "hands", segs=14, rings=8)


def build_leg(ctx, side):
    U = ctx.part(f"{side}UpperLeg")
    L = ctx.part(f"{side}LowerLeg")
    F = ctx.part(f"{side}Foot")
    lw, ld = ctx.leg_w, ctx.leg_d
    skirt_mode = bool(ctx.extras.get("skirt"))
    upper_mat = "skin" if skirt_mode else "pants"
    lower_mat = "socks" if skirt_mode else "pants"
    acc_mode = getattr(ctx, "r15_accessories", False)
    if not acc_mode:
        U.box((0, 0, 0), (lw, 0.82, ld), upper_mat, bevel=0.30, segs=3)
        U.sphere((0, 0.41, 0), (lw - 0.02, 0.46, ld - 0.02), upper_mat, segs=18, rings=8)
        L.box((0, 0, 0), (lw - 0.05, 0.72, ld - 0.05), lower_mat, bevel=0.30, segs=3)
        L.sphere((0, 0.35, 0), (lw - 0.08, 0.40, ld - 0.10), lower_mat, segs=16, rings=8)
    if skirt_mode:
        L.box((0, 0.235, 0), (lw - 0.015, 0.085, ld - 0.015), "trim", bevel=0.34, segs=2)
    if not acc_mode:
        F.box((0, -0.035, -0.04), (lw + 0.06, 0.22, 1.04), "shoes", bevel=0.36, segs=3)
        F.sphere((0, -0.03, -0.44), (lw + 0.04, 0.24, 0.42), "shoes", segs=18, rings=8)
        F.sphere((0, 0.13, 0.12), (lw - 0.12, 0.36, ld - 0.10), "socks" if skirt_mode else "pants", segs=16, rings=8)
    F.box((0, -0.145, -0.04), (lw + 0.08, 0.075, 1.06), "sole", bevel=0.32, segs=2)
    F.box((0, 0.045, -0.25), (lw * 0.55, 0.06, 0.26), "shoe_accent", bevel=0.42, segs=2)
    F.box((0, 0.02, -0.40), (lw * 0.62, 0.065, 0.12), "shoe_accent", bevel=0.42, segs=2)


def build_all(ctx):
    """Build every R15 part into ctx.parts and return the part order."""
    from unit_parts import R15, build_hair, build_head, build_head_extras
    root = ctx.part("HumanoidRootPart")
    root.box((0, 0, 0), (0.34, 0.34, 0.34), "pants", bevel=0.3, segs=1)
    build_head(ctx)
    build_hair(ctx)
    build_head_extras(ctx)
    build_torso(ctx)
    build_lower(ctx)
    for side in ("Left", "Right"):
        build_arm(ctx, side)
        build_leg(ctx, side)
    missing = [n for n in R15 if n not in ctx.parts]
    if missing:
        raise RuntimeError(f"parts not built: {missing}")
    return R15
