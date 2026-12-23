"""Helper NPC geometry for the Steal a Manhwa Pack prop kit (R15 parts, unit-kit style).

Three plot helpers that match GameConfig.Helpers: Intern (500 coins, +5/s), Editor (5000, +30/s),
Producer (50000, +200/s). Same 16 R15 parts, 15 bones, 1-unit vertex colours and -Z facing as the
55 unit characters; built at their own heights (Intern 4.6, Editor 5.0, Producer 5.15 studs).
"""
import sys
from pathlib import Path

_BLENDER_DIR = Path(__file__).resolve().parent.parent / "blender"
if str(_BLENDER_DIR) not in sys.path:
    sys.path.insert(0, str(_BLENDER_DIR))

from unit_parts import R15  # noqa: E402

# ============================ shared pieces ============================
def _arm(ctx, side, *, sleeve, forearm, cuff, hand, cuff_mat=None, band=None, extra=None):
    sx = -1 if side == "Left" else 1
    U = ctx.part(f"{side}UpperArm")
    L = ctx.part(f"{side}LowerArm")
    H = ctx.part(f"{side}Hand")
    aw, ad = ctx.arm_w, ctx.arm_d
    U.box((0, 0, 0), (aw, 0.74, ad), sleeve, bevel=0.30, segs=3)
    U.sphere((sx * (ctx.sh_px - ctx.arm_cx), 0.32, 0), (aw + 0.04, 0.50, ad + 0.04), sleeve, segs=18, rings=10)
    if band:
        bm, by, bh = band
        U.box((0, by, 0), (aw + 0.035, bh, ad + 0.035), bm, bevel=0.38, segs=2)
    L.box((0, 0, 0), (aw - 0.05, 0.62, ad - 0.05), forearm, bevel=0.30, segs=3)
    L.sphere((0, 0.31, 0), (aw - 0.08, 0.40, ad - 0.10), forearm, segs=16, rings=8)
    L.box((0, -0.252, 0), (aw - 0.015, 0.10, ad - 0.015), cuff_mat or cuff, bevel=0.34, segs=2)
    H.box((0, 0, -0.01), (0.46, 0.42, 0.50), hand, bevel=0.36, segs=3)
    H.sphere((-sx * 0.21, 0.02, -0.17), (0.17, 0.25, 0.21), hand, segs=14, rings=8)
    if extra:
        extra(U, L, H, sx)


def _leg(ctx, side, *, upper, lower, shoe, sole, accent, sock=None, extra=None):
    sx = -1 if side == "Left" else 1
    U = ctx.part(f"{side}UpperLeg")
    L = ctx.part(f"{side}LowerLeg")
    F = ctx.part(f"{side}Foot")
    lw, ld = ctx.leg_w, ctx.leg_d
    U.box((0, 0, 0), (lw, 0.82, ld), upper, bevel=0.30, segs=3)
    U.sphere((0, 0.41, 0), (lw - 0.02, 0.46, ld - 0.02), upper, segs=18, rings=8)
    L.box((0, 0, 0), (lw - 0.05, 0.72, ld - 0.05), lower, bevel=0.30, segs=3)
    L.sphere((0, 0.35, 0), (lw - 0.08, 0.40, ld - 0.10), lower, segs=16, rings=8)
    if sock:
        L.box((0, 0.23, 0), (lw - 0.015, 0.10, ld - 0.015), sock, bevel=0.34, segs=2)
    F.box((0, -0.035, -0.04), (lw + 0.06, 0.22, 1.04), shoe, bevel=0.36, segs=3)
    F.sphere((0, -0.03, -0.44), (lw + 0.04, 0.24, 0.42), shoe, segs=18, rings=8)
    F.sphere((0, 0.13, 0.12), (lw - 0.12, 0.36, ld - 0.10), sock or lower, segs=16, rings=8)
    F.box((0, -0.145, -0.04), (lw + 0.08, 0.075, 1.06), sole, bevel=0.32, segs=2)
    F.box((0, 0.045, -0.25), (lw * 0.55, 0.06, 0.26), accent, bevel=0.42, segs=2)
    F.box((0, 0.02, -0.40), (lw * 0.62, 0.065, 0.12), accent, bevel=0.42, segs=2)
    if extra:
        extra(U, L, F, sx)


def _torso_shell(ctx, P, mat, shoulder_mat=None, neck_mat="skin"):
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    P.box((0, 0, 0), (cw - 0.04, ch - 0.04, cd - 0.04), mat, bevel=0.17, segs=3)
    P.cyl((0, ch / 2 + 0.10, 0), (0.42, 0.42), 0.36, neck_mat, rot=(-90, 0, 0), verts=18)
    for sx in (-1, 1):
        P.sphere((sx * (cw / 2 - 0.09), ch / 2 - 0.16, 0), (0.56, 0.46, 0.58), shoulder_mat or mat, segs=18, rings=10)


def _pelvis(ctx, P, mat):
    pw, ph, pd = ctx.pelvis_w, ctx.pelvis_h, ctx.pelvis_d
    P.box((0, 0, 0), (pw - 0.04, ph - 0.04, pd - 0.04), mat, bevel=0.24, segs=3)


def _ears(ctx, P, mat="skin"):
    hw = ctx.head_w / 2
    for sx in (-1, 1):
        P.sphere((sx * (hw - 0.004), 0.02, 0.08), (0.16, 0.27, 0.22), mat, segs=14, rings=8)


def _hair_base(ctx, P, back=True, sides=True):
    hw, hd = ctx.head_w / 2, ctx.head_d / 2
    P.box((0, 0.70, 0.05), (ctx.head_w + 0.08, 0.34, ctx.head_d + 0.06), "hair", bevel=0.46, segs=3)
    if back:
        P.box((0, 0.36, hd - 0.10), (ctx.head_w + 0.04, 0.86, 0.30), "hair", bevel=0.42, segs=2)
    if sides:
        for sx in (-1, 1):
            P.box((sx * (hw - 0.03), 0.36, 0.05), (0.15, 0.66, ctx.head_d - 0.34), "hair", bevel=0.46, segs=2)


def _face(ctx, P, expr="calm", brow_bump=0.0, brow_bang=None, lashes=False):
    hw, hd = ctx.head_w / 2, ctx.head_d / 2
    kx = hw / 0.64
    front = -(hd - 0.02)
    eye_x = 0.235 * kx
    eye_y = 0.045
    eye_size = (0.205 * kx, 0.235, 0.075) if expr == "bright" else (0.165 * kx, 0.185, 0.075)
    for sx in (-1, 1):
        ex = sx * eye_x
        P.sphere((ex, eye_y, front + 0.012), eye_size, "eye", segs=16, rings=10)
        P.sphere((ex - 0.04 * kx, eye_y + 0.048, front - 0.016), (0.052, 0.062, 0.034), "eye_hi", segs=12, rings=8)
        P.sphere((ex + 0.036 * kx, eye_y - 0.046, front - 0.016), (0.024, 0.028, 0.020), "eye_hi", segs=10, rings=6)
        by = (0.20 if expr == "tough" else 0.235) + brow_bump
        bang = brow_bang if brow_bang is not None else (18.0 if expr == "tough" else 8.0)
        bsize = (0.31 * kx, 0.075, 0.06) if expr == "tough" else (0.27 * kx, 0.062, 0.055)
        P.box((sx * (eye_x + 0.008), by, front - 0.012), bsize, "brow", bevel=0.42, rot=(0, 0, sx * bang))
        if lashes:
            P.box((sx * (eye_x + 0.05 * kx), eye_y + 0.13, front - 0.014), (0.14 * kx, 0.045, 0.05), "brow",
                  bevel=0.45, rot=(0, 0, sx * 12))
        if expr == "bright":
            P.sphere((sx * 0.335 * kx, -0.14, front + 0.045), (0.17 * kx, 0.08, 0.07), "blush", segs=14, rings=8)
    P.sphere((0, -0.085, front + 0.005), (0.125, 0.145, 0.145), "skin_dark", segs=14, rings=8)
    if expr == "bright":
        P.sphere((0, -0.27, front + 0.008), (0.24 * kx, 0.115, 0.075), "lip", segs=16, rings=8)
        for sx in (-1, 1):
            P.sphere((sx * 0.115 * kx, -0.255, front - 0.005), (0.065, 0.055, 0.05), "lip", segs=12, rings=6)
    elif expr == "tough":
        P.box((0.02 * kx, -0.275, front - 0.008), (0.25 * kx, 0.06, 0.06), "mouth", bevel=0.42, rot=(0, 0, 6))
    else:
        P.box((0.01 * kx, -0.275, front - 0.008), (0.20 * kx, 0.052, 0.06), "mouth", bevel=0.42, rot=(0, 0, 3))


def _glasses(ctx, P):
    hw, hd = ctx.head_w / 2, ctx.head_d / 2
    front = -(hd - 0.02)
    eye_y = 0.045
    for sx in (-1, 1):
        P.box((sx * 0.275, eye_y, front - 0.038), (0.46, 0.36, 0.075), "frame", bevel=0.44, segs=3)
        P.box((sx * 0.275, eye_y, front - 0.062), (0.37, 0.27, 0.055), "lens", bevel=0.44, segs=3)
        P.box((sx * 0.275 - 0.07, eye_y + 0.01, front - 0.095), (0.055, 0.20, 0.02), "eye_hi", bevel=0.45,
              rot=(0, 0, 28))
        P.box((sx * (hw + 0.012), eye_y + 0.03, -0.16), (0.055, 0.075, 0.80), "frame", bevel=0.42)
    P.box((0, eye_y + 0.08, front - 0.038), (0.15, 0.075, 0.075), "frame", bevel=0.42)


# ============================ Intern (500 coins, +5/s) ============================
def _intern(ctx):
    P = ctx.part("HumanoidRootPart")
    P.box((0, 0, 0), (0.34, 0.34, 0.34), "pants", bevel=0.3, segs=1)

    # --- Head: young face, bright eyes, tousled brown hair ---
    H = ctx.part("Head")
    hw, hd = ctx.head_w / 2, ctx.head_d / 2
    front = -(hd - 0.02)
    H.box((0, 0, 0), (ctx.head_w - 0.05, ctx.head_h - 0.06, ctx.head_d - 0.05), "skin", bevel=0.24, segs=3)
    _ears(ctx, H, "skin")
    _face(ctx, H, "bright", brow_bump=-0.02, brow_bang=5.0)
    _hair_base(ctx, H, back=True, sides=True)
    for (x, y, z, w, h, rz) in ((-0.34, 0.56, front + 0.005, 0.44, 0.25, 6), (0.02, 0.59, front + 0.005, 0.48, 0.27, -5),
                                (0.36, 0.55, front + 0.02, 0.38, 0.23, -14), (-0.56, 0.42, -0.28, 0.20, 0.44, 10),
                                (0.58, 0.42, -0.26, 0.20, 0.40, -12)):
        H.box((x, y, z), (w, h, 0.18), "hair", bevel=0.42, rot=(0, 0, rz))
    H.box((-0.10, 0.86, 0.02), (0.52, 0.16, 0.54), "hair", bevel=0.45, rot=(-6, 0, 9))
    H.frustum((-0.04, 0.92, -0.08), 0.20, 0.02, 0.34, "hair", rot=(-72, 0, 20), verts=10, smooth=True)
    H.box((0.24, 0.80, 0.04), (0.16, 0.04, 0.74), "hair_hi", bevel=0.45, rot=(0, 0, 6))
    for sx in (-1, 1):
        H.box((sx * (hw - 0.025), 0.12, -0.16), (0.11, 0.34, 0.24), "hair", bevel=0.45)

    # --- Torso: teal hoodie with pocket, drawstrings, lanyard and badge card ---
    T = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    _torso_shell(ctx, T, "body", neck_mat="skin")
    T.box((0, 0.46, cd * 0.27), (cw * 0.76, 0.30, 0.40), "body", bevel=0.42, segs=3)
    T.box((0, 0.50, cd * 0.25), (cw * 0.50, 0.17, 0.26), "body_dark", bevel=0.40, segs=2)
    for sx in (-1, 1):
        T.box((sx * 0.23, 0.44, fz + 0.02), (0.28, 0.20, 0.16), "body", bevel=0.42, segs=2, rot=(0, 0, -sx * 18))
        T.box((sx * 0.10, 0.17, fz - 0.035), (0.05, 0.30, 0.05), "trim", bevel=0.42, segs=2)
        T.box((sx * 0.10, 0.015, fz - 0.035), (0.075, 0.075, 0.06), "trim", bevel=0.4, segs=2)
    T.box((0, -0.17, fz + 0.01), (cw * 0.58, 0.26, 0.085), "body_dark", bevel=0.25, segs=2)
    T.box((0, -0.10, fz - 0.012), (cw * 0.52, 0.05, 0.06), "body_light", bevel=0.42, segs=2)
    # lanyard: teal V strap and a white ID badge with a gold clip
    for sx in (-1, 1):
        T.box((sx * 0.125, 0.295, fz - 0.038), (0.075, 0.44, 0.055), "lanyard", bevel=0.42, segs=2,
              rot=(0, 0, sx * 24))
    T.box((0, 0.085, fz - 0.062), (0.14, 0.09, 0.065), "badge_trim", bevel=0.4, segs=2)
    T.box((0, -0.085, fz - 0.066), (0.32, 0.36, 0.06), "badge", bevel=0.25, segs=2)
    T.box((0, 0.05, fz - 0.072), (0.32, 0.09, 0.062), "lanyard", bevel=0.3, segs=2)
    T.box((-0.06, -0.11, fz - 0.10), (0.12, 0.14, 0.025), "skin_dark", bevel=0.3, segs=2)
    T.box((0.055, -0.135, fz - 0.10), (0.13, 0.045, 0.025), "body_dark", bevel=0.4, segs=2)
    T.box((0.055, -0.075, fz - 0.10), (0.09, 0.04, 0.025), "body_dark", bevel=0.4, segs=2)

    L = ctx.part("LowerTorso")
    _pelvis(ctx, L, "pants")
    L.box((0, 0.265, 0), (ctx.pelvis_w + 0.01, 0.095, ctx.pelvis_d + 0.01), "belt", bevel=0.32, segs=2)

    # --- Arms: long hoodie sleeves, notepad in the left hand, pencil in the right ---
    def arm_extra(side):
        def _x(U, Lr, Hd, sx):
            if side == "Left":
                Hd.box((0.02, 0.03, -0.315), (0.48, 0.60, 0.035), "lanyard", bevel=0.22, segs=2)
                Hd.box((0.02, 0.03, -0.36), (0.44, 0.56, 0.08), "paper", bevel=0.22, segs=2)
                Hd.box((0.02, 0.315, -0.365), (0.42, 0.055, 0.07), "badge_trim", bevel=0.4, segs=2)
                for ly, lw in ((0.11, 0.28), (-0.01, 0.28), (-0.13, 0.20)):
                    Hd.box((-0.01 if lw < 0.24 else 0.02, ly, -0.405), (lw, 0.045, 0.025), "paper_dark",
                           bevel=0.4, segs=2)
            else:
                Hd.box((0.03, 0.16, -0.29), (0.075, 0.42, 0.075), "badge_trim", bevel=0.42, segs=2)
                Hd.box((0.03, -0.06, -0.29), (0.082, 0.06, 0.082), "fabric_red", bevel=0.3, segs=2)
                Hd.box((0.03, 0.385, -0.29), (0.075, 0.07, 0.075), "wood_light", bevel=0.2, segs=1)
                Hd.box((0.03, 0.435, -0.29), (0.045, 0.05, 0.045), "brow", bevel=0.2, segs=1)
        return _x

    for side in ("Left", "Right"):
        _arm(ctx, side, sleeve="body", forearm="body", cuff="trim", hand="hands", extra=arm_extra(side))
        _leg(ctx, side, upper="pants", lower="pants", shoe="shoes", sole="sole", accent="shoe_accent", sock="socks",
             extra=lambda U, Lr, F, sx: U.box((0, -0.10, -(ctx.leg_d / 2 - 0.02)), (ctx.leg_w * 0.55, 0.26, 0.07),
                                              "body_light", bevel=0.38, segs=2))


# ============================ Editor (5000 coins, +30/s) ============================
def _editor(ctx):
    P = ctx.part("HumanoidRootPart")
    P.box((0, 0, 0), (0.34, 0.34, 0.34), "pants", bevel=0.3, segs=1)

    # --- Head: calm face, gold glasses with icy lenses, navy bob, gold clip, red pen behind the ear ---
    H = ctx.part("Head")
    hw, hd = ctx.head_w / 2, ctx.head_d / 2
    front = -(hd - 0.02)
    H.box((0, 0, 0), (ctx.head_w - 0.05, ctx.head_h - 0.06, ctx.head_d - 0.05), "skin", bevel=0.24, segs=3)
    _ears(ctx, H, "skin")
    _face(ctx, H, "calm", brow_bump=0.035, brow_bang=6.0, lashes=True)
    _glasses(ctx, H)
    _hair_base(ctx, H, back=True, sides=True)
    H.box((0, 0.16, hd - 0.08), (ctx.head_w + 0.10, 1.18, 0.32), "hair", bevel=0.42, segs=2)
    for sx in (-1, 1):
        H.box((sx * hw, 0.02, 0.0), (0.18, 1.04, ctx.head_d - 0.34), "hair", bevel=0.46, segs=2)
    H.box((0, 0.60, front - 0.002), (ctx.head_w - 0.24, 0.24, 0.18), "hair", bevel=0.42, rot=(0, 0, 4))
    H.box((0.04, 0.878, 0.10), (0.16, 0.035, 0.86), "hair_hi", bevel=0.45)
    H.box((-0.43, 0.52, front + 0.05), (0.24, 0.075, 0.12), "hairclip", bevel=0.45, rot=(0, 0, 24))
    # red pen tucked behind the right ear
    H.box((hw + 0.03, 0.22, 0.10), (0.07, 0.42, 0.07), "pen", bevel=0.42, segs=2, rot=(0, 0, -12))
    H.box((hw + 0.074, 0.425, 0.10), (0.05, 0.08, 0.05), "pen_gold", bevel=0.3, segs=2)
    H.box((hw + 0.015, 0.34, 0.10), (0.03, 0.16, 0.03), "pen_gold", bevel=0.4, segs=2, rot=(0, 0, -12))

    # --- Torso: blue blazer, white shirt, gold tie, gold buttons and pocket square ---
    T = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    _torso_shell(ctx, T, "body", neck_mat="skin")
    T.box((0, 0.19, fz + 0.005), (cw * 0.34, 0.56, 0.085), "shirt", bevel=0.24, segs=2)
    for sx in (-1, 1):
        T.box((sx * 0.29, 0.20, fz), (0.17, 0.62, 0.09), "body_dark", bevel=0.32, segs=2, rot=(0, 0, -sx * 16))
        T.box((sx * 0.17, 0.42, fz - 0.005), (0.30, 0.14, 0.10), "shirt", bevel=0.42, segs=3, rot=(0, 0, -sx * 26))
    T.box((0, 0.385, fz - 0.045), (0.15, 0.15, 0.075), "tie", bevel=0.3, segs=2, rot=(0, 0, 45))
    T.box((0, 0.16, fz - 0.04), (0.17, 0.42, 0.065), "tie", bevel=0.3, segs=2)
    for i in range(2):
        T.sphere((0.32, 0.07 - i * 0.20, fz - 0.04), (0.095, 0.095, 0.065), "buttons", segs=12, rings=8)
    T.box((-0.46, 0.20, fz - 0.02), (0.22, 0.10, 0.065), "trim", bevel=0.3, segs=2)
    T.box((-0.32, 0.34, fz - 0.055), (0.10, 0.10, 0.05), "trim", bevel=0.3, segs=2, rot=(0, 0, 45))
    T.box((0, 0.47, cd * 0.38 + 0.02), (cw * 0.52, 0.15, 0.16), "body_dark", bevel=0.42, segs=2)

    # --- Lower torso: navy pencil skirt with gold hem and gold buckle ---
    L = ctx.part("LowerTorso")
    pw, pd = ctx.pelvis_w, ctx.pelvis_d
    L.box((0, 0, 0), (pw * 0.62, ctx.pelvis_h - 0.04, pd * 0.58), "pants", bevel=0.30, segs=3)
    L.box((0, 0.265, 0), (pw + 0.01, 0.095, pd + 0.01), "belt", bevel=0.32, segs=2)
    L.box((0, 0.265, -(pd / 2 + 0.008)), (0.22, 0.14, 0.08), "trim", bevel=0.38, segs=2)
    glen = 0.88
    aspect = (pd / pw) * 0.98
    r_top = pw / 2 * 1.00
    r_bot = pw / 2 * 1.26
    L.frustum((0, 0.30 - glen / 2, 0), r_bot, r_top, glen, "pants", rot=(-90, 0, 0), aspect=aspect, verts=16, smooth=False)
    L.frustum((0, 0.30 - glen + 0.035, 0), r_bot + 0.028, r_bot + 0.006, 0.07, "trim", rot=(-90, 0, 0),
              aspect=aspect, verts=16, smooth=False)

    # --- Arms: blazer sleeves, white cuffs, red pen in the right hand ---
    def arm_extra(side):
        def _x(U, Lr, Hd, sx):
            Lr.box((0, -0.205, -(ctx.arm_d / 2 - 0.01)), (0.09, 0.09, 0.055), "trim", bevel=0.4, segs=2)
            if side == "Right":
                Hd.box((0.02, 0.14, -0.30), (0.075, 0.44, 0.075), "pen", bevel=0.42, segs=2)
                Hd.box((0.02, 0.30, -0.30), (0.088, 0.08, 0.088), "pen_gold", bevel=0.35, segs=2)
                Hd.box((0.02, 0.40, -0.30), (0.05, 0.09, 0.05), "pen_gold", bevel=0.3, segs=2)
                Hd.box((0.02, 0.20, -0.255), (0.03, 0.24, 0.03), "pen_gold", bevel=0.4, segs=2)
        return _x

    for side in ("Left", "Right"):
        _arm(ctx, side, sleeve="body", forearm="body", cuff="shirt", hand="hands", extra=arm_extra(side))
        _leg(ctx, side, upper="tights", lower="tights", shoe="shoes", sole="sole", accent="trim")


# ============================ Producer (50000 coins, +200/s) ============================
def _producer(ctx):
    P = ctx.part("HumanoidRootPart")
    P.box((0, 0, 0), (0.34, 0.34, 0.34), "pants", bevel=0.3, segs=1)

    # --- Head: confident face, slick black hair with a highlight streak ---
    H = ctx.part("Head")
    hw, hd = ctx.head_w / 2, ctx.head_d / 2
    front = -(hd - 0.02)
    H.box((0, 0, 0), (ctx.head_w - 0.05, ctx.head_h - 0.06, ctx.head_d - 0.05), "skin", bevel=0.24, segs=3)
    _ears(ctx, H, "skin")
    _face(ctx, H, "calm", brow_bump=0.0, brow_bang=13.0)
    _hair_base(ctx, H, back=True, sides=True)
    H.box((0.02, 0.845, -0.20), (ctx.head_w - 0.32, 0.27, 0.64), "hair", bevel=0.44, segs=3, rot=(-10, 0, 0))
    H.box((-0.06, 0.70, front + 0.035), (ctx.head_w - 0.24, 0.26, 0.20), "hair", bevel=0.42, rot=(0, 0, 4))
    H.box((0.08, 0.93, -0.26), (ctx.head_w * 0.52, 0.15, 0.30), "hair", bevel=0.44, segs=2, rot=(-16, 0, 0))
    for sx in (-1, 1):
        H.box((sx * (hw - 0.025), 0.12, -0.13), (0.11, 0.40, 0.26), "hair", bevel=0.45)
    H.box((0.26, 0.878, 0.06), (0.16, 0.035, 0.78), "hair_hi", bevel=0.45)
    H.box((-0.30, 0.05, -0.30), (0.05, 0.46, 0.50), "hair", bevel=0.45)

    # --- Torso: deep purple suit, peaked lapels, gold tie, pocket square, pin and buttons ---
    T = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    _torso_shell(ctx, T, "body", neck_mat="skin")
    T.box((0, 0.19, fz + 0.005), (cw * 0.32, 0.56, 0.085), "shirt", bevel=0.24, segs=2)
    for sx in (-1, 1):
        T.box((sx * 0.29, 0.21, fz), (0.18, 0.64, 0.095), "body_light", bevel=0.30, segs=2, rot=(0, 0, -sx * 16))
        T.box((sx * 0.205, 0.21, fz - 0.012), (0.04, 0.60, 0.10), "gold", bevel=0.42, segs=2, rot=(0, 0, -sx * 16))
        T.box((sx * 0.17, 0.43, fz - 0.005), (0.30, 0.14, 0.10), "shirt", bevel=0.42, segs=3, rot=(0, 0, -sx * 26))
    T.box((0, 0.395, fz - 0.045), (0.16, 0.16, 0.08), "gold", bevel=0.3, segs=2, rot=(0, 0, 45))
    T.box((0, 0.16, fz - 0.04), (0.18, 0.44, 0.065), "gold", bevel=0.3, segs=2)
    T.box((0, 0.24, fz - 0.075), (0.185, 0.05, 0.03), "gold_dark", bevel=0.4, segs=2)
    for i in range(2):
        T.sphere((0.32, 0.08 - i * 0.20, fz - 0.04), (0.10, 0.10, 0.07), "gold", segs=12, rings=8)
    T.box((-0.47, 0.21, fz - 0.02), (0.23, 0.11, 0.065), "gold", bevel=0.3, segs=2)
    T.box((-0.45, 0.28, fz - 0.02), (0.14, 0.07, 0.06), "gold", bevel=0.3, segs=2)
    T.box((-0.31, 0.40, fz - 0.055), (0.11, 0.11, 0.05), "gold", bevel=0.3, segs=2, rot=(0, 0, 45))
    T.box((0, 0.47, cd * 0.38 + 0.02), (cw * 0.54, 0.16, 0.17), "body_dark", bevel=0.40, segs=2)

    # --- Lower torso: dark trousers, gold buckle, suit tails with a gold hem ---
    L = ctx.part("LowerTorso")
    pw, pd = ctx.pelvis_w, ctx.pelvis_d
    _pelvis(ctx, L, "pants")
    L.box((0, 0.265, 0), (pw + 0.01, 0.10, pd + 0.01), "belt", bevel=0.32, segs=2)
    L.box((0, 0.265, -(pd / 2 + 0.008)), (0.24, 0.15, 0.085), "gold", bevel=0.38, segs=2)
    L.box((0, 0.22 - 0.46, pd / 2 + 0.065), (pw + 0.04, 0.92, 0.14), "body", bevel=0.22, segs=2, rot=(-3, 0, 0))
    for sx in (-1, 1):
        L.box((sx * (pw / 2 + 0.055), 0.22 - 0.42, 0.05), (0.13, 0.84, pd - 0.10), "body", bevel=0.30, segs=2)
    L.box((0, 0.22 - 0.90, pd / 2 + 0.085), (pw + 0.05, 0.06, 0.155), "gold", bevel=0.4, segs=2)

    # --- Arms: suit sleeves, gold cufflinks, gold watch, gold-topped cane in the right hand ---
    def arm_extra(side):
        def _x(U, Lr, Hd, sx):
            for off in (-0.14, -0.22, -0.30):
                U.box((sx * (ctx.arm_w / 2 - 0.005), off, 0.0), (0.075, 0.075, 0.075), "gold", bevel=0.45, segs=2)
            Lr.box((0, -0.205, -(ctx.arm_d / 2 - 0.012)), (0.09, 0.09, 0.055), "gold", bevel=0.4, segs=2)
            if side == "Left":
                Lr.box((0, -0.17, 0), (ctx.arm_w - 0.025, 0.12, ctx.arm_d - 0.025), "watch", bevel=0.34, segs=2)
                Lr.box((0, -0.17, -(ctx.arm_d / 2 - 0.005)), (0.26, 0.24, 0.06), "watch", bevel=0.35, segs=2)
                Lr.box((0, -0.17, -(ctx.arm_d / 2 - 0.032)), (0.17, 0.15, 0.05), "dark", bevel=0.3, segs=2)
                Lr.box((0, -0.145, -(ctx.arm_d / 2 - 0.058)), (0.05, 0.04, 0.025), "glow2", bevel=0.4, segs=2)
            else:
                Hd.box((0.02, -0.74, -0.16), (0.085, 1.70, 0.085), "cane", bevel=0.35, segs=2)
                Hd.box((0.02, 0.17, -0.16), (0.26, 0.17, 0.24), "gold", bevel=0.36, segs=3)
                Hd.box((0.02, 0.075, -0.16), (0.12, 0.08, 0.12), "gold_dark", bevel=0.35, segs=2)
                Hd.box((0.02, -1.56, -0.16), (0.11, 0.14, 0.11), "gold", bevel=0.35, segs=2)
        return _x

    for side in ("Left", "Right"):
        _arm(ctx, side, sleeve="body", forearm="body", cuff="shirt", hand="hands", extra=arm_extra(side))
        _leg(ctx, side, upper="pants", lower="pants", shoe="shoes", sole="sole", accent="shoe_accent", sock="socks")


HELPER_BUILDERS = {
    "intern": _intern,
    "editor": _editor,
    "producer": _producer,
}


def build_helper(ctx):
    kind = (ctx.spec.get("kind") or "").lower()
    if kind not in HELPER_BUILDERS:
        raise ValueError(f"unknown helper kind '{kind}' (use {', '.join(HELPER_BUILDERS)})")
    HELPER_BUILDERS[kind](ctx)
    missing = [n for n in R15 if n not in ctx.parts]
    if missing:
        raise RuntimeError(f"parts not built: {missing}")
    return R15
