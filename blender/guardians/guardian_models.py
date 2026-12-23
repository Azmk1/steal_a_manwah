"""Guardian character geometry for the Steal a Manhwa Pack guardian kit.

Six original guardian designs, one per zone. Each is built with the unit kit primitives
(PartMesh.box / sphere / cyl / frustum) on the same 16 R15 parts and joint layout, so the
character is rigged, animated and exported exactly like the 55 units.
Coordinates are R-space: X right, Y up, -Z front, left limbs at -X, nominal unit build
scaled later to the spec height (7.0 studs = 1.4x the 5-stud units).
"""
from unit_parts import R15


# ============================ shared pieces ============================
def _arm(ctx, side, *, sleeve, forearm, cuff, hand, cuff_glow=None, pad=None, pad_glow=None,
         pad_top=None, band=None, band2=None, plate=None, extra=None):
    sx = -1 if side == "Left" else 1
    U = ctx.part(f"{side}UpperArm")
    L = ctx.part(f"{side}LowerArm")
    H = ctx.part(f"{side}Hand")
    aw, ad = ctx.arm_w, ctx.arm_d
    U.box((0, 0, 0), (aw, 0.74, ad), sleeve, bevel=0.30, segs=3)
    # Round cap inside the arm box; overflows into Acc_<side>UpperArm and rounds the shoulder.
    U.sphere((0, 0.18, 0), (aw - 0.02, 0.36, ad - 0.02), sleeve, segs=18, rings=10)
    if pad:
        pm, psz = pad
        U.box((sx * 0.05, 0.40, 0), psz, pm, bevel=0.36, segs=3)
        if pad_glow:
            U.box((sx * 0.05, 0.40 + psz[1] * 0.5, 0), (psz[0] * 0.74, 0.085, psz[2] * 0.74), pad_glow, bevel=0.45, segs=2)
        if pad_top:
            tm, tsz = pad_top
            U.box((sx * 0.05, 0.40 + psz[1] * 0.5 + 0.06, 0), tsz, tm, bevel=0.36, segs=2)
    if band:
        bm, by = band
        U.box((0, by, 0), (aw + 0.06, 0.11, ad + 0.06), bm, bevel=0.38, segs=2)
    if band2:
        bm, by = band2
        U.box((0, by, 0), (aw + 0.05, 0.08, ad + 0.05), bm, bevel=0.38, segs=2)
    L.box((0, 0, 0), (aw - 0.05, 0.62, ad - 0.05), forearm, bevel=0.30, segs=3)
    L.sphere((0, 0.31, 0), (aw - 0.08, 0.40, ad - 0.10), forearm, segs=16, rings=8)
    if plate:
        fm, fsz = plate
        L.box((0, -0.03, -(ad / 2 - 0.025)), fsz, fm, bevel=0.34, segs=2)
    L.box((0, -0.252, 0), (aw - 0.015, 0.10, ad - 0.015), cuff_glow or cuff, bevel=0.34, segs=2)
    H.box((0, 0, -0.01), (0.48, 0.44, 0.52), hand, bevel=0.36, segs=3)
    H.sphere((-sx * 0.22, 0.02, -0.17), (0.18, 0.26, 0.22), hand, segs=14, rings=8)
    if extra:
        extra(U, L, H, sx)


def _leg(ctx, side, *, upper, lower, shoe, sole, accent, knee=None, stripe=None, shin_glow=None,
         plate=None, boot_cuff=None, extra=None):
    sx = -1 if side == "Left" else 1
    U = ctx.part(f"{side}UpperLeg")
    L = ctx.part(f"{side}LowerLeg")
    F = ctx.part(f"{side}Foot")
    lw, ld = ctx.leg_w, ctx.leg_d
    U.box((0, 0, 0), (lw, 0.82, ld), upper, bevel=0.30, segs=3)
    U.sphere((0, 0.41, 0), (lw - 0.02, 0.46, ld - 0.02), upper, segs=18, rings=8)
    if stripe:
        sm, sw = stripe
        U.box((sx * (lw / 2 + 0.005), 0.0, 0.0), (sw, 0.72, ld * 0.52), sm, bevel=0.42, segs=2)
    if plate:
        pm, psz = plate
        U.box((0, -0.05, -(ld / 2 - 0.025)), psz, pm, bevel=0.36, segs=2)
    L.box((0, 0, 0), (lw - 0.05, 0.72, ld - 0.05), lower, bevel=0.30, segs=3)
    L.sphere((0, 0.35, 0), (lw - 0.08, 0.40, ld - 0.10), lower, segs=16, rings=8)
    if boot_cuff:
        cm, csz = boot_cuff
        L.box((0, 0.31, 0), (lw + 0.03, csz, ld + 0.03), cm, bevel=0.38, segs=2)
    if knee:
        km, ksz = knee
        L.box((0, 0.24, -(ld / 2 - 0.03)), ksz, km, bevel=0.40, segs=2)
    if shin_glow:
        L.box((0, -0.08, -(ld / 2 - 0.02)), (lw * 0.34, 0.46, 0.06), shin_glow, bevel=0.42, segs=2)
    F.box((0, -0.035, -0.04), (lw + 0.06, 0.22, 1.04), shoe, bevel=0.36, segs=3)
    F.sphere((0, -0.03, -0.44), (lw + 0.04, 0.24, 0.42), shoe, segs=18, rings=8)
    F.sphere((0, 0.13, 0.12), (lw - 0.12, 0.36, ld - 0.10), lower, segs=16, rings=8)
    F.box((0, -0.145, -0.04), (lw + 0.08, 0.075, 1.06), sole, bevel=0.32, segs=2)
    F.box((0, 0.045, -0.25), (lw * 0.55, 0.06, 0.26), accent, bevel=0.42, segs=2)
    if extra:
        extra(U, L, F, sx)


def _torso_shell(ctx, P, mat="body", neck_mat="body_dark", shoulder_mat=None):
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    P.box((0, 0, 0), (cw - 0.04, ch - 0.04, cd - 0.04), mat, bevel=0.20, segs=3)
    P.cyl((0, ch / 2 + 0.10, 0), (0.46, 0.46), 0.36, neck_mat, verts=18)
    for sx in (-1, 1):
        P.sphere((sx * (cw / 2 - 0.09), ch / 2 - 0.16, 0), (0.60, 0.50, 0.62), shoulder_mat or mat, segs=18, rings=10)


def _pelvis_box(ctx, P, mat="pants"):
    pw, ph, pd = ctx.pelvis_w, ctx.pelvis_h, ctx.pelvis_d
    P.box((0, 0, 0), (pw - 0.04, ph - 0.04, pd - 0.04), mat, bevel=0.24, segs=3)


def _belt(ctx, P, mat, buckle_mat, buckle_size=(0.24, 0.15, 0.085)):
    pw, pd = ctx.pelvis_w, ctx.pelvis_d
    P.box((0, 0.265, 0), (pw + 0.01, 0.10, pd + 0.01), mat, bevel=0.32, segs=2)
    P.box((0, 0.265, -(pd / 2 + 0.012)), buckle_size, buckle_mat, bevel=0.38, segs=2)


def _diamond(P, center, size, frame_mat, glow_mat, depth=0.075):
    P.box(center, (size, size, depth), frame_mat, bevel=0.28, rot=(0, 0, 45), segs=2)
    P.box((center[0], center[1], center[2] - depth * 0.35), (size * 0.66, size * 0.66, depth), glow_mat, bevel=0.28, rot=(0, 0, 45), segs=2)


def _glow_v(P, fz, mat="glow", y=0.30, spread=0.19, length=0.42, thickness=0.06):
    for sx in (-1, 1):
        P.box((sx * spread, y, fz - 0.005), (thickness, length, 0.075), mat, bevel=0.42, segs=2, rot=(0, 0, -sx * 30))


def _back_sword(ctx, P, blade_mat, edge_mat, guard_mat, hilt_mat, pommel_mat, angle=34.0,
                length=1.9, width=0.24, cx=0.46, cy=0.46, thick=0.07):
    deg = float(angle)
    ang = __import__("math").radians(-deg)
    c, s = __import__("math").cos(ang), __import__("math").sin(ang)
    cz = ctx.chest_d / 2 + 0.36

    def at(x, y, z):
        return (cx + c * x - s * y, cy + s * x + c * y, cz + z)

    rot = (0, 0, -deg)
    P.box(at(0, -0.36, 0), (width, length, thick), blade_mat, bevel=0.26, segs=2, rot=rot)
    P.box(at(0, -0.36, thick * 0.55), (width * 0.22, length * 0.86, thick * 0.5), edge_mat, bevel=0.42, segs=2, rot=rot)
    P.box(at(0, -0.36, -thick * 0.55), (width * 0.22, length * 0.86, thick * 0.5), edge_mat, bevel=0.42, segs=2, rot=rot)
    tip_y = -0.36 - length * 0.5
    P.frustum(at(0, tip_y - 0.10, 0), 0.012, width * 0.42, 0.26, blade_mat, rot=(-90, 0, -deg), aspect=0.34, verts=8, smooth=False)
    P.box(at(0, 0.66, 0), (width * 2.5, 0.12, 0.17), guard_mat, bevel=0.36, segs=2, rot=rot)
    P.box(at(0, 0.94, 0), (0.14, 0.46, 0.14), hilt_mat, bevel=0.36, segs=2, rot=rot)
    P.sphere(at(0, 1.22, 0), (0.24, 0.24, 0.24), pommel_mat, segs=14, rings=8)


def _ears(ctx, P, mat="skin"):
    hw, hd = ctx.head_w / 2, ctx.head_d / 2
    for sx in (-1, 1):
        P.sphere((sx * (hw - 0.004), 0.02, 0.08), (0.16, 0.27, 0.22), mat, segs=14, rings=8)


# ============================ G1: Newsstand Golem (p1, The Sound of Your Heart) ============================
def _g1(ctx):
    P = ctx.part("HumanoidRootPart")
    P.box((0, 0, 0), (0.34, 0.34, 0.34), "body_dark", bevel=0.3, segs=1)

    # --- Head: big cartoon face with a red newsboy cap ---
    H = ctx.part("Head")
    hw, hh, hd = ctx.head_w / 2, ctx.head_h / 2, ctx.head_d / 2
    front = -(hd - 0.02)
    H.box((0, 0, 0), (ctx.head_w - 0.05, ctx.head_h - 0.06, ctx.head_d - 0.05), "body_light", bevel=0.26, segs=3)
    _ears(ctx, H, "skin")
    for sx in (-1, 1):
        H.sphere((sx * 0.235, 0.035, front + 0.012), (0.20, 0.25, 0.075), "dark", segs=16, rings=10)
        H.sphere((sx * 0.235 - 0.04, 0.085, front - 0.016), (0.058, 0.068, 0.034), "glow", segs=12, rings=8)
        H.sphere((sx * 0.235 + 0.04, -0.012, front - 0.016), (0.028, 0.032, 0.024), "glow", segs=10, rings=6)
        H.box((sx * 0.25, 0.275, front - 0.012), (0.31, 0.075, 0.06), "hair", bevel=0.42, rot=(0, 0, sx * -10))
        H.sphere((sx * 0.39, -0.145, front + 0.045), (0.21, 0.105, 0.075), "skin_dark", segs=14, rings=8)
        H.box((sx * (hw - 0.02), 0.06, -0.10), (0.12, 0.36, 0.26), "hair", bevel=0.45, segs=2)
    H.sphere((0, -0.085, front + 0.005), (0.16, 0.15, 0.15), "skin_dark", segs=14, rings=8)
    H.box((0, -0.285, front - 0.006), (0.54, 0.20, 0.075), "mouth", bevel=0.42, segs=2)
    H.box((0, -0.245, front - 0.030), (0.44, 0.085, 0.06), "accent", bevel=0.42, segs=2)
    # Newsboy cap (top at y = +0.90 local -> 5.0 nominal = 7.0 studs after scale)
    H.box((0, 0.645, 0.02), (ctx.head_w + 0.24, 0.32, ctx.head_d + 0.18), "trim", bevel=0.48, segs=3, rot=(-6, 0, 0))
    H.box((0, 0.50, front - 0.10), (ctx.head_w - 0.20, 0.105, 0.54), "trim_dark", bevel=0.45, segs=2, rot=(-11, 0, 0))
    H.box((0, 0.615, front + 0.015), (ctx.head_w - 0.26, 0.25, 0.16), "trim_dark", bevel=0.44, segs=2)
    H.box((-0.30, 0.615, front - 0.01), (0.16, 0.20, 0.12), "glow2", bevel=0.42, rot=(0, 0, 8))
    H.box((0.30, 0.615, front - 0.01), (0.16, 0.20, 0.12), "glow2", bevel=0.42, rot=(0, 0, -8))
    H.sphere((0, 0.82, 0.03), (0.22, 0.15, 0.22), "glow2", segs=14, rings=8)

    # --- Torso: yellow newsstand box with a red awning and a front-page panel ---
    T = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    _torso_shell(ctx, T, "body", "body_dark")
    T.box((0, 0.30, fz + 0.01), (cw * 0.94, 0.24, 0.10), "trim", bevel=0.42, segs=2)
    for i in range(5):
        x = (i - 2) * cw * 0.175
        T.box((x, 0.145, fz + 0.01), (cw * 0.15, 0.14, 0.095), "trim" if i % 2 == 0 else "accent", bevel=0.44, segs=2)
    T.box((0, -0.17, fz + 0.005), (cw * 0.60, 0.42, 0.09), "accent", bevel=0.20, segs=2)
    T.box((-0.10, -0.05, fz - 0.04), (cw * 0.36, 0.085, 0.05), "hair", bevel=0.4, segs=2)
    T.box((0.0, -0.155, fz - 0.04), (cw * 0.46, 0.045, 0.04), "hair", bevel=0.4, segs=2)
    T.box((0.0, -0.245, fz - 0.04), (cw * 0.36, 0.045, 0.04), "hair", bevel=0.4, segs=2)
    T.box((cw * 0.18, -0.20, fz - 0.045), (0.17, 0.17, 0.05), "glow", bevel=0.3, segs=2)
    T.box((0, 0.455, fz + 0.02), (cw * 0.66, 0.13, 0.11), "trim_dark", bevel=0.42, segs=2)
    _diamond(T, (0, 0.045, fz - 0.06), 0.30, "dark", "glow", depth=0.075)
    # Stack of newspapers and a rolled paper club on the back (hilt over the right shoulder)
    T.box((0, 0.02, cd / 2 + 0.17), (cw * 0.74, 0.84, 0.30), "accent", bevel=0.20, segs=2)
    T.box((0, 0.27, cd / 2 + 0.17), (cw * 0.77, 0.11, 0.32), "trim", bevel=0.42, segs=2)
    T.box((0, 0.02, cd / 2 + 0.17), (cw * 0.77, 0.10, 0.32), "glow", bevel=0.42, segs=2)
    T.box((0, -0.24, cd / 2 + 0.17), (cw * 0.77, 0.10, 0.32), "hair", bevel=0.42, segs=2)
    ang = -34.0
    rad = __import__("math").radians(ang)
    ax, ay = __import__("math").sin(rad), -__import__("math").cos(rad)
    cxr, cyr, czr = 0.40, 0.48, cd / 2 + 0.45
    T.cyl((cxr, cyr, czr), (0.34, 0.34), 1.75, "accent", rot=(90, 0, ang), verts=14)
    for off in (-0.42, 0.40):
        T.cyl((cxr + ax * off, cyr + ay * off, czr), (0.39, 0.39), 0.13, "trim", rot=(90, 0, ang), verts=14)
    T.sphere((cxr - ax * 0.92, cyr - ay * 0.92, czr), (0.38, 0.38, 0.38), "trim_dark", segs=14, rings=8)
    T.sphere((cxr + ax * 0.92, cyr + ay * 0.92, czr), (0.30, 0.30, 0.30), "glow2", segs=14, rings=8)

    # --- Lower torso ---
    L = ctx.part("LowerTorso")
    _pelvis_box(ctx, L, "pants")
    _belt(ctx, L, "trim_dark", "glow", (0.26, 0.16, 0.09))

    # --- Arms and legs ---
    def arm_extra(U, Lr, Hd, sx):
        Lr.box((0, 0.10, -(ctx.arm_d / 2 - 0.02)), (ctx.arm_w * 0.66, 0.07, 0.05), "hair", bevel=0.42, segs=2)
        Lr.box((0, -0.06, -(ctx.arm_d / 2 - 0.02)), (ctx.arm_w * 0.50, 0.06, 0.05), "hair", bevel=0.42, segs=2)
        Hd.box((0, 0.06, -0.24), (0.30, 0.08, 0.08), "glow", bevel=0.42, segs=2)

    for side in ("Left", "Right"):
        _arm(ctx, side, sleeve="body", forearm="accent", cuff="trim", cuff_glow="glow", hand="hands",
             pad=("trim", (ctx.arm_w + 0.34, 0.34, ctx.arm_d + 0.30)), pad_glow="glow2",
             band=("trim_dark", 0.02), extra=arm_extra)
        _leg(ctx, side, upper="pants", lower="pants", shoe="shoes", sole="sole", accent="glow",
             knee=("trim", (ctx.leg_w * 0.72, 0.26, 0.16)), stripe=("accent", 0.11),
             extra=lambda U, Lr, F, sx: U.box((0, -0.10, -(ctx.leg_d / 2 - 0.02)), (ctx.leg_w * 0.6, 0.30, 0.08), "trim_dark", bevel=0.36, segs=2))


# ============================ G2: Hallway Tyrant (p2, Lookism) ============================
def _g2(ctx):
    P = ctx.part("HumanoidRootPart")
    P.box((0, 0, 0), (0.34, 0.34, 0.34), "pants", bevel=0.3, segs=1)

    # --- Head: sunglasses, angry brows, lime pompadour ---
    H = ctx.part("Head")
    hw, hh, hd = ctx.head_w / 2, ctx.head_h / 2, ctx.head_d / 2
    front = -(hd - 0.02)
    H.box((0, 0, 0), (ctx.head_w - 0.07, ctx.head_h - 0.06, ctx.head_d - 0.07), "skin", bevel=0.22, segs=3)
    _ears(ctx, H, "skin")
    H.box((0, 0.72, 0.04), (ctx.head_w + 0.08, 0.32, ctx.head_d + 0.06), "hair", bevel=0.46, segs=3)
    H.box((0.06, 0.60, front - 0.02), (ctx.head_w - 0.30, 0.30, 0.34), "hair", bevel=0.42, segs=3, rot=(-20, 0, 5))
    H.box((-0.34, 0.86, 0.04), (0.18, 0.05, 0.86), "glow", bevel=0.42, segs=2)
    H.box((0, 0.90, 0.20), (ctx.head_w - 0.42, 0.15, 0.46), "hair", bevel=0.46, segs=2, rot=(-8, 0, 0))
    for sx in (-1, 1):
        H.box((sx * (hw - 0.03), 0.14, -0.12), (0.13, 0.46, 0.28), "hair", bevel=0.45, segs=2)
        # sunglasses: dark frame, lime lens
        H.box((sx * 0.27, 0.04, front - 0.028), (0.46, 0.25, 0.075), "dark", bevel=0.42, segs=3)
        H.box((sx * 0.27, 0.04, front - 0.060), (0.36, 0.155, 0.055), "glow", bevel=0.42, segs=2)
        H.box((sx * (hw + 0.012), 0.07, -0.20), (0.055, 0.075, 0.70), "dark", bevel=0.42, segs=2)
        H.box((sx * 0.25, 0.245, front - 0.03), (0.36, 0.085, 0.07), "hair", bevel=0.42, rot=(0, 0, sx * 17))
    H.box((0, 0.06, front - 0.045), (0.15, 0.075, 0.07), "dark", bevel=0.42, segs=2)
    H.sphere((0, -0.10, front + 0.005), (0.13, 0.15, 0.15), "skin_dark", segs=14, rings=8)
    H.box((0.03, -0.29, front - 0.008), (0.30, 0.065, 0.06), "mouth", bevel=0.42, rot=(0, 0, 8))

    # --- Torso: lime gakuran jacket, white shirt, crimson tie, crest ---
    T = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    _torso_shell(ctx, T, "body", "body_dark")
    T.box((0, 0.17, fz + 0.005), (cw * 0.34, 0.62, 0.085), "accent", bevel=0.22, segs=2)
    for sx in (-1, 1):
        T.box((sx * 0.30, 0.19, fz), (0.17, 0.64, 0.10), "body_dark", bevel=0.32, segs=2, rot=(0, 0, -sx * 15))
        T.box((sx * 0.20, 0.455, fz - 0.01), (0.34, 0.14, 0.10), "accent", bevel=0.42, segs=3, rot=(0, 0, -sx * 26))
    T.box((0, 0.40, fz - 0.045), (0.16, 0.16, 0.075), "trim", bevel=0.3, segs=2, rot=(0, 0, 45))
    T.box((0, 0.18, fz - 0.045), (0.17, 0.44, 0.07), "trim", bevel=0.3, segs=2)
    for i in range(4):
        T.sphere((0.14, 0.34 - i * 0.16, fz - 0.045), (0.095, 0.095, 0.065), "dark", segs=12, rings=8)
    T.box((-0.46, 0.24, fz - 0.025), (0.24, 0.26, 0.075), "body_dark", bevel=0.3, segs=2)
    _diamond(T, (-0.46, 0.24, fz - 0.065), 0.15, "dark", "glow", depth=0.045)
    T.box((0, 0.475, cd * 0.38 + 0.02), (cw * 0.54, 0.15, 0.16), "accent", bevel=0.42, segs=2)
    # wooden practice sword on the back
    _back_sword(ctx, T, "trim_dark", "glow", "dark", "dark", "glow", angle=33.0, length=1.85, width=0.25, cx=0.46, cy=0.48, thick=0.11)

    L = ctx.part("LowerTorso")
    _pelvis_box(ctx, L, "body_dark")
    _belt(ctx, L, "dark", "glow", (0.28, 0.16, 0.09))

    def arm_extra(U, Lr, Hd, sx):
        # crimson band on the LEFT upper arm only (design: 'crimson left-arm band')
        if sx < 0:
            U.box((0, -0.02, 0), (ctx.arm_w + 0.07, 0.17, ctx.arm_d + 0.07), "trim", bevel=0.38, segs=2)
        Hd.box((0, 0.06, -0.24), (0.30, 0.08, 0.08), "glow", bevel=0.42, segs=2)

    for side in ("Left", "Right"):
        _arm(ctx, side, sleeve="body", forearm="body_dark", cuff="accent", cuff_glow="glow", hand="hands",
             pad=("body_dark", (ctx.arm_w + 0.38, 0.36, ctx.arm_d + 0.34)), pad_glow="glow",
             plate=("body", (ctx.arm_w * 0.68, 0.34, 0.09)), extra=arm_extra)
        _leg(ctx, side, upper="pants", lower="pants", shoe="accent", sole="glow", accent="body_dark",
             knee=("body", (ctx.leg_w * 0.70, 0.28, 0.18)), stripe=("glow", 0.115))


# ============================ G3: Courier Cyclone (p3, Wind Breaker) ============================
def _g3(ctx):
    P = ctx.part("HumanoidRootPart")
    P.box((0, 0, 0), (0.34, 0.34, 0.34), "pants", bevel=0.3, segs=1)

    # --- Head: aero cycling helmet with a cyan visor ---
    H = ctx.part("Head")
    hw, hh, hd = ctx.head_w / 2, ctx.head_h / 2, ctx.head_d / 2
    front = -(hd - 0.02)
    H.box((0, 0.02, 0), (ctx.head_w + 0.05, ctx.head_h + 0.02, ctx.head_d + 0.06), "trim", bevel=0.36, segs=3)
    H.box((0, 0.14, 0.03), (0.36, ctx.head_h + 0.04, ctx.head_d + 0.10), "body", bevel=0.36, segs=3)
    H.box((0, 0.03, front + 0.005), (ctx.head_w - 0.20, 0.38, 0.10), "dark", bevel=0.36, segs=2)
    H.box((0, 0.03, front - 0.042), (ctx.head_w - 0.34, 0.25, 0.06), "glow", bevel=0.32, segs=2)
    for sx in (-1, 1):
        H.box((sx * 0.30, 0.62, 0.02), (0.20, 0.08, 0.62), "dark", bevel=0.42, segs=2, rot=(-6, 0, 0))
        H.box((sx * (hw + 0.03), -0.10, 0.0), (0.14, 0.30, 0.44), "body", bevel=0.42, segs=2)
    H.box((0, -0.36, front + 0.12), (ctx.head_w * 0.64, 0.20, 0.26), "body", bevel=0.4, segs=2)
    H.box((0, -0.30, front - 0.02), (ctx.head_w * 0.40, 0.08, 0.10), "glow", bevel=0.42, segs=2)
    H.box((0, 0.64, 0.26), (0.20, 0.22, 0.84), "trim", bevel=0.4, segs=2, rot=(14, 0, 0))
    H.box((0, 0.735, 0.23), (0.105, 0.075, 0.80), "body", bevel=0.42, segs=2, rot=(14, 0, 0))

    # --- Torso: coral windbreaker, white chevron, back cargo box with a spare wheel ---
    T = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    _torso_shell(ctx, T, "body", "dark")
    for sx in (-1, 1):
        T.box((sx * 0.36, 0.19, fz - 0.015), (0.58, 0.19, 0.085), "trim", bevel=0.42, segs=2, rot=(0, 0, sx * 26))
    T.box((0, -0.05, fz - 0.01), (0.085, 0.74, 0.08), "dark", bevel=0.42, segs=2)
    T.box((0, 0.455, fz + 0.02), (cw * 0.62, 0.13, 0.11), "glow", bevel=0.42, segs=2)
    T.box((-0.50, 0.14, fz - 0.03), (0.28, 0.28, 0.075), "trim", bevel=0.3, segs=2, rot=(0, 0, 45))
    T.box((-0.50, 0.14, fz - 0.065), (0.15, 0.26, 0.06), "glow", bevel=0.3, segs=2, rot=(0, 0, 24))
    # cargo box
    T.box((0, 0.02, cd / 2 + 0.26), (cw * 0.80, 0.82, 0.42), "trim", bevel=0.18, segs=2)
    T.box((0, 0.36, cd / 2 + 0.26), (cw * 0.82, 0.12, 0.44), "body", bevel=0.42, segs=2)
    T.box((0, -0.32, cd / 2 + 0.26), (cw * 0.82, 0.12, 0.44), "body", bevel=0.42, segs=2)
    T.box((0, 0.19, cd / 2 + 0.485), (cw * 0.50, 0.12, 0.05), "glow", bevel=0.42, segs=2)
    T.cyl((0, -0.10, cd / 2 + 0.50), (0.66, 0.66), 0.12, "dark", verts=22)
    T.cyl((0, -0.10, cd / 2 + 0.53), (0.44, 0.44), 0.13, "trim", verts=20)
    T.cyl((0, -0.10, cd / 2 + 0.56), (0.20, 0.20), 0.14, "glow", verts=16)
    for ang in (0, 60, 120):
        T.box((0, -0.10, cd / 2 + 0.585), (0.07, 0.44, 0.05), "body_dark", bevel=0.42, rot=(0, 0, ang))

    L = ctx.part("LowerTorso")
    _pelvis_box(ctx, L, "pants")
    _belt(ctx, L, "dark", "glow", (0.26, 0.15, 0.09))

    def arm_extra(U, Lr, Hd, sx):
        # glowing wrist/forearm lines on BOTH arms (design: 'glowing shin and wrist lines')
        Lr.box((0, 0.02, -(ctx.arm_d / 2 + 0.01)), (0.30, 0.22, 0.07), "glow", bevel=0.36, segs=2)
        Lr.box((0, 0.02, -(ctx.arm_d / 2 + 0.055)), (0.20, 0.12, 0.05), "dark", bevel=0.36, segs=2)
        Hd.box((0, 0.06, -0.24), (0.30, 0.08, 0.08), "glow", bevel=0.42, segs=2)

    for side in ("Left", "Right"):
        _arm(ctx, side, sleeve="trim", forearm="body", cuff="trim", cuff_glow="glow", hand="hands",
             pad=("trim", (ctx.arm_w + 0.32, 0.32, ctx.arm_d + 0.28)), pad_glow="glow",
             band=("body", 0.06), plate=("trim", (ctx.arm_w * 0.64, 0.32, 0.085)), extra=arm_extra)
        _leg(ctx, side, upper="pants", lower="pants", shoe="trim", sole="body", accent="glow",
             knee=("body", (ctx.leg_w * 0.72, 0.26, 0.18)), stripe=("trim", 0.115), shin_glow="glow")


# ============================ G4: Midnight Regent (p4, Noblesse) ============================
def _g4(ctx):
    P = ctx.part("HumanoidRootPart")
    P.box((0, 0, 0), (0.34, 0.34, 0.34), "body_dark", bevel=0.3, segs=1)

    # --- Head: pale noble face, crimson glowing eyes, swept silver hair ---
    H = ctx.part("Head")
    hw, hh, hd = ctx.head_w / 2, ctx.head_h / 2, ctx.head_d / 2
    front = -(hd - 0.015)
    H.box((0, 0, 0), (ctx.head_w - 0.10, ctx.head_h - 0.06, ctx.head_d - 0.07), "skin", bevel=0.22, segs=3)
    _ears(ctx, H, "skin")
    H.sphere((0, 0.70, 0.03), (ctx.head_w + 0.10, 0.34, ctx.head_d + 0.07), "hair", segs=18, rings=10)
    H.box((-0.14, 0.53, front + 0.02), (ctx.head_w - 0.24, 0.25, 0.21), "hair", bevel=0.42, segs=2, rot=(0, 0, 10))
    H.box((0.35, 0.51, front + 0.04), (0.36, 0.21, 0.19), "hair", bevel=0.42, segs=2, rot=(0, 0, -21))
    H.box((0, 0.10, hd - 0.02), (ctx.head_w + 0.06, 1.00, 0.27), "hair", bevel=0.40, segs=2)
    for sx in (-1, 1):
        H.box((sx * (hw - 0.01), 0.10, -0.06), (0.14, 0.74, 0.30), "hair", bevel=0.44, segs=2)
        H.sphere((sx * 0.235, 0.04, front + 0.012), (0.18, 0.115, 0.065), "glow2", segs=16, rings=10)
        H.sphere((sx * 0.235, 0.04, front - 0.014), (0.055, 0.06, 0.03), "glow", segs=10, rings=6)
        H.box((sx * 0.24, 0.20, front - 0.02), (0.30, 0.055, 0.06), "hair", bevel=0.42, rot=(0, 0, sx * 15))
        H.box((sx * 0.125, -0.27, front - 0.02), (0.055, 0.085, 0.045), "accent", bevel=0.42)
    H.box((0.20, 0.86, 0.08), (0.14, 0.045, 0.84), "hair_hi", bevel=0.42)
    H.box((0.18, 0.05, hd + 0.12), (0.13, 0.86, 0.035), "hair_hi", bevel=0.42)
    H.sphere((0, -0.08, front + 0.005), (0.11, 0.14, 0.14), "skin_dark", segs=14, rings=8)
    H.box((0.02, -0.265, front - 0.008), (0.22, 0.05, 0.06), "mouth", bevel=0.42, rot=(0, 0, 6))

    # --- Torso: midnight tailcoat, high collar, crimson cravat, ice-blue gem, mantle ---
    T = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    _torso_shell(ctx, T, "body", "body_dark")
    T.box((0, 0.18, fz + 0.005), (cw * 0.30, 0.56, 0.085), "shirt", bevel=0.24, segs=2)
    for sx in (-1, 1):
        T.box((sx * 0.30, 0.19, fz), (0.17, 0.62, 0.09), "body_dark", bevel=0.32, segs=2, rot=(0, 0, -sx * 15))
        T.box((sx * 0.34, 0.64, 0.06), (0.25, 0.48, 0.46), "body_dark", bevel=0.30, segs=2, rot=(0, 0, sx * -12))
        T.box((sx * 0.34, 0.86, 0.06), (0.27, 0.07, 0.48), "trim", bevel=0.42, segs=2, rot=(0, 0, sx * -12))
    T.sphere((0, 0.39, fz - 0.04), (0.17, 0.17, 0.09), "glow2", segs=14, rings=8)
    T.box((0, 0.17, fz - 0.045), (0.18, 0.38, 0.07), "glow2", bevel=0.32, segs=2)
    T.sphere((0, 0.385, fz - 0.085), (0.085, 0.085, 0.06), "trim", segs=12, rings=8)
    for i in range(3):
        T.sphere((0.16, 0.20 - i * 0.16, fz - 0.045), (0.085, 0.085, 0.06), "trim", segs=12, rings=8)
    _diamond(T, (-0.46, 0.22, fz - 0.06), 0.25, "dark", "glow", depth=0.07)
    _glow_v(T, fz - 0.01, "glow", y=0.30, spread=0.17, length=0.38)
    # shoulder mantle with crimson lining
    T.box((0, 0.35, 0.05), (cw + 0.14, 0.22, cd + 0.16), "body_dark", bevel=0.34, segs=3)
    T.box((0, 0.235, fz - 0.02), (cw * 0.74, 0.065, 0.075), "accent", bevel=0.42, segs=2)
    T.box((0, 0.47, 0.05), (cw + 0.16, 0.055, cd + 0.18), "trim", bevel=0.42, segs=2)
    # back cape
    T.box((0, 0.0, cd / 2 + 0.19), (cw * 0.86, 1.00, 0.16), "body_dark", bevel=0.18, segs=2)
    T.box((0, -0.47, cd / 2 + 0.19), (cw * 0.86, 0.085, 0.18), "accent", bevel=0.42, segs=2)
    T.box((0, 0.475, cd / 2 + 0.20), (cw * 0.88, 0.07, 0.18), "trim", bevel=0.42, segs=2)

    L = ctx.part("LowerTorso")
    _pelvis_box(ctx, L, "pants")
    _belt(ctx, L, "body_dark", "trim", (0.24, 0.15, 0.085))
    # long coat tails (rigid on the pelvis, like the unit long coat)
    pw, pd = ctx.pelvis_w, ctx.pelvis_d
    L.box((0, 0.30 - 0.925, pd / 2 + 0.065), (pw + 0.06, 1.85, 0.16), "body", bevel=0.22, segs=2, rot=(-3, 0, 0))
    for sx in (-1, 1):
        L.box((sx * (pw / 2 + 0.065), 0.30 - 0.925, 0.02), (0.15, 1.85, pd - 0.04), "body", bevel=0.32, segs=2, rot=(0, 0, sx * 3.0))
        L.box((sx * (pw / 2 + 0.075), 0.30 - 0.925, -(pd / 2 - 0.07)), (0.17, 1.76, 0.10), "accent", bevel=0.32, segs=2, rot=(0, 0, sx * 3.0))
    L.box((0, -1.34, pd / 2 + 0.08), (pw + 0.08, 0.085, 0.185), "trim", bevel=0.42, segs=2)

    def arm_extra(U, Lr, Hd, sx):
        # gold epaulette with fringe on the shoulder
        U.box((sx * 0.04, 0.60, 0.0), (ctx.arm_w + 0.18, 0.09, ctx.arm_d + 0.16), "trim", bevel=0.38, segs=2)
        for off in (-0.20, 0.0, 0.20):
            U.box((sx * 0.04 + off, 0.505, -ctx.arm_d * 0.42), (0.065, 0.20, 0.065), "trim", bevel=0.42, segs=2)
        Lr.box((0, 0.16, 0), (ctx.arm_w + 0.02, 0.085, ctx.arm_d + 0.02), "trim", bevel=0.4, segs=2)
        Hd.box((0, 0.06, -0.24), (0.26, 0.08, 0.08), "glow", bevel=0.42, segs=2)

    for side in ("Left", "Right"):
        _arm(ctx, side, sleeve="body", forearm="body_dark", cuff="body_dark", cuff_glow="glow", hand="hands",
             pad=("body_dark", (ctx.arm_w + 0.34, 0.28, ctx.arm_d + 0.30)), pad_glow="trim",
             plate=("trim", (ctx.arm_w * 0.66, 0.12, 0.075)), extra=arm_extra)
        _leg(ctx, side, upper="pants", lower="pants", shoe="shoes", sole="body_light", accent="trim",
             stripe=("body_light", 0.10), boot_cuff=("trim", 0.10),
             extra=lambda U, Lr, F, sx: Lr.box((0, -0.06, -(ctx.leg_d / 2 - 0.02)), (ctx.leg_w * 0.30, 0.44, 0.06), "body_light", bevel=0.42, segs=2))


# ============================ G5: Tower Warden (p5, Tower of God) ============================
def _g5(ctx):
    P = ctx.part("HumanoidRootPart")
    P.box((0, 0, 0), (0.34, 0.34, 0.34), "body_dark", bevel=0.3, segs=1)

    # --- Head: stone turret with crenellations and glowing amber eyes ---
    H = ctx.part("Head")
    hw, hh, hd = ctx.head_w / 2, ctx.head_h / 2, ctx.head_d / 2
    front = -(hd - 0.015)
    H.box((0, 0, 0), (ctx.head_w - 0.02, ctx.head_h - 0.04, ctx.head_d - 0.02), "body_dark", bevel=0.20, segs=3)
    H.box((0, 0.315, 0), (ctx.head_w + 0.05, 0.14, ctx.head_d + 0.05), "trim", bevel=0.34, segs=2)
    H.box((0, 0.02, front + 0.0), (ctx.head_w * 0.74, 0.36, 0.11), "dark", bevel=0.30, segs=2)
    for sx in (-1, 1):
        H.box((sx * 0.245, 0.025, front - 0.05), (0.24, 0.17, 0.065), "eye", bevel=0.36, segs=2)
        H.box((sx * (hw + 0.02), 0.08, 0.0), (0.22, 0.22, 0.16), "trim", bevel=0.4, segs=2)
        H.box((sx * 0.36, -0.28, front - 0.005), (0.22, 0.20, 0.10), "body_light", bevel=0.34, segs=2)
    H.box((0, 0.02, front - 0.05), (0.12, 0.34, 0.08), "trim", bevel=0.4, segs=2)
    H.box((0, -0.29, front + 0.0), (ctx.head_w * 0.46, 0.18, 0.12), "body_light", bevel=0.34, segs=2)
    H.box((0, -0.29, front - 0.055), (ctx.head_w * 0.26, 0.055, 0.06), "glow", bevel=0.42, segs=2)
    # crenellations (top at y = +0.87 local -> 4.97 nominal)
    for x in (-0.42, 0.0, 0.42):
        H.box((x, 0.70, 0), (0.30, 0.22, ctx.head_d * 0.80), "body_dark", bevel=0.28, segs=2)
        H.box((x, 0.82, 0), (0.33, 0.07, ctx.head_d * 0.84), "trim", bevel=0.36, segs=2)
        H.box((x, 0.68, front - 0.045), (0.10, 0.12, 0.06), "glow", bevel=0.42, segs=2)

    # --- Torso: stacked basalt blocks, gold bands, amber core, tower shield on the back ---
    T = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    _torso_shell(ctx, T, "body", "body_dark")
    T.box((0, 0.30, 0.0), (cw + 0.015, 0.075, cd + 0.015), "trim", bevel=0.30, segs=2)
    T.box((0, -0.28, 0.0), (cw + 0.015, 0.075, cd + 0.015), "trim", bevel=0.30, segs=2)
    _diamond(T, (0, 0.04, fz - 0.07), 0.42, "dark", "glow2", depth=0.08)
    for sx in (-1, 1):
        T.box((sx * 0.60, 0.24, fz - 0.01), (0.28, 0.20, 0.09), "body_light", bevel=0.30, segs=2)
        T.box((sx * 0.60, -0.06, fz - 0.01), (0.28, 0.16, 0.09), "body_light", bevel=0.30, segs=2)
        T.box((sx * 0.20, 0.04, fz - 0.015), (0.07, 0.30, 0.08), "trim", bevel=0.42, segs=2, rot=(0, 0, -sx * 32))
    # back shield
    T.box((0, 0.02, cd / 2 + 0.17), (cw * 0.88, 1.04, 0.16), "body_dark", bevel=0.14, segs=2)
    T.box((0, 0.52, cd / 2 + 0.18), (cw * 0.90, 0.085, 0.18), "trim", bevel=0.4, segs=2)
    T.box((0, -0.48, cd / 2 + 0.18), (cw * 0.90, 0.085, 0.18), "trim", bevel=0.4, segs=2)
    for sx in (-1, 1):
        T.box((sx * (cw * 0.42), 0.02, cd / 2 + 0.18), (0.085, 1.04, 0.18), "trim", bevel=0.4, segs=2)
    _diamond(T, (0, 0.06, cd / 2 + 0.27), 0.40, "dark", "glow2", depth=0.075)

    L = ctx.part("LowerTorso")
    _pelvis_box(ctx, L, "body_dark")
    pw, pd = ctx.pelvis_w, ctx.pelvis_d
    L.box((0, 0.265, 0), (pw + 0.03, 0.14, pd + 0.03), "trim", bevel=0.32, segs=2)
    L.box((0, 0.265, -(pd / 2 + 0.02)), (0.28, 0.19, 0.10), "dark", bevel=0.38, segs=2)
    L.box((0, 0.265, -(pd / 2 + 0.05)), (0.17, 0.17, 0.075), "glow2", bevel=0.3, rot=(0, 0, 45), segs=2)
    L.box((0, -0.26, -(pd / 2 + 0.035)), (pw * 0.64, 0.57, 0.13), "body_light", bevel=0.26, segs=2)
    L.box((0, -0.55, -(pd / 2 + 0.045)), (pw * 0.66, 0.07, 0.145), "trim", bevel=0.42, segs=2)
    L.box((0, -0.27, pd / 2 + 0.05), (pw * 0.74, 0.62, 0.13), "body", bevel=0.26, segs=2)

    for side in ("Left", "Right"):
        _arm(ctx, side, sleeve="body", forearm="body_light", cuff="trim", cuff_glow="glow", hand="hands",
             pad=("body_light", (ctx.arm_w + 0.42, 0.40, ctx.arm_d + 0.38)),
             pad_top=("trim", (ctx.arm_w + 0.44, 0.085, ctx.arm_d + 0.40)),
             band=("trim", 0.04), plate=("trim", (ctx.arm_w * 0.74, 0.18, 0.09)))
        _leg(ctx, side, upper="body", lower="body_light", shoe="shoes", sole="trim", accent="glow",
             knee=("trim", (ctx.leg_w * 0.76, 0.22, 0.16)), shin_glow="glow",
             plate=("body_dark", (ctx.leg_w * 0.70, 0.34, 0.10)))


# ============================ G6: Shadow Gatekeeper (p6, Solo Leveling) ============================
def _g6(ctx):
    P = ctx.part("HumanoidRootPart")
    P.box((0, 0, 0), (0.34, 0.34, 0.34), "body_dark", bevel=0.3, segs=1)

    # --- Head: horned obsidian helm with a glowing cyan visor slit ---
    H = ctx.part("Head")
    hw, hh, hd = ctx.head_w / 2, ctx.head_h / 2, ctx.head_d / 2
    front = -(hd - 0.015)
    H.box((0, 0, 0), (ctx.head_w - 0.02, ctx.head_h - 0.02, ctx.head_d - 0.02), "body", bevel=0.22, segs=3)
    H.box((0, 0.22, front - 0.03), (ctx.head_w - 0.10, 0.11, 0.10), "accent", bevel=0.40, segs=2)
    H.box((0, 0.02, front + 0.0), (ctx.head_w * 0.76, 0.28, 0.11), "dark", bevel=0.30, segs=2)
    H.box((0, 0.02, front - 0.05), (ctx.head_w * 0.58, 0.11, 0.065), "glow", bevel=0.30, segs=2)
    for sx in (-1, 1):
        H.box((sx * 0.21, 0.02, front - 0.075), (0.13, 0.09, 0.05), "eye", bevel=0.36, segs=2)
        H.box((sx * 0.42, -0.18, front + 0.07), (0.24, 0.42, 0.20), "accent", bevel=0.34, segs=2)
        H.box((sx * 0.40, 0.34, 0.04), (0.20, 0.20, 0.30), "trim", bevel=0.4, segs=2)
        H.frustum((sx * 0.60, 0.30, 0.04), 0.19, 0.025, 0.56, "accent", rot=(-78, 0, sx * -30), verts=10, smooth=True)
        H.frustum((sx * 0.47, 0.42, 0.04), 0.11, 0.02, 0.34, "trim", rot=(-80, 0, sx * -24), verts=8, smooth=True)
    H.box((0, 0.02, front - 0.06), (0.085, 0.30, 0.07), "accent", bevel=0.42, segs=2)
    H.frustum((0, 0.60, 0.14), 0.15, 0.025, 0.48, "trim", rot=(-90, 0, 0), verts=8, smooth=True)
    H.box((0, -0.32, front + 0.06), (ctx.head_w * 0.42, 0.14, 0.16), "body_light", bevel=0.34, segs=2)

    # --- Torso: jagged obsidian armour, cyan core, violet collar, shadow mantle and greatsword ---
    T = ctx.part("UpperTorso")
    cw, ch, cd = ctx.chest_w, ctx.chest_h, ctx.chest_d
    fz = -(cd / 2 - 0.035)
    _torso_shell(ctx, T, "body", "body_dark")
    _diamond(T, (0, 0.10, fz - 0.07), 0.36, "body_dark", "glow", depth=0.08)
    _glow_v(T, fz - 0.01, "glow", y=0.30, spread=0.19, length=0.42)
    T.box((0, 0.455, fz + 0.02), (cw * 0.70, 0.13, 0.11), "trim", bevel=0.40, segs=2)
    for sx in (-1, 1):
        T.box((sx * 0.44, 0.30, fz - 0.01), (0.30, 0.14, 0.09), "accent", bevel=0.38, segs=2, rot=(0, 0, sx * 22))
        T.box((sx * 0.55, -0.10, fz - 0.005), (0.22, 0.40, 0.085), "body_light", bevel=0.32, segs=2, rot=(0, 0, sx * 8))
        T.box((sx * 0.30, -0.22, fz - 0.015), (0.32, 0.075, 0.08), "trim", bevel=0.42, segs=2, rot=(0, 0, -sx * 24))
    # tattered shadow mantle
    T.box((0, 0.02, cd / 2 + 0.17), (cw * 0.88, 0.92, 0.14), "body_dark", bevel=0.16, segs=2)
    T.box((0, 0.455, cd / 2 + 0.18), (cw * 0.90, 0.075, 0.17), "trim", bevel=0.42, segs=2)
    for i, (tx, tl) in enumerate(((-0.50, 0.34), (0.0, 0.46), (0.50, 0.30))):
        T.box((tx, -0.46 - tl * 0.5, cd / 2 + 0.17), (0.34, tl, 0.13), "body", bevel=0.30, segs=2, rot=(-6, 0, (i - 1) * 7))
        T.box((tx, -0.46 - tl + 0.03, cd / 2 + 0.17), (0.35, 0.06, 0.14), "glow", bevel=0.42, segs=2, rot=(-6, 0, (i - 1) * 7))
    _back_sword(ctx, T, "body_light", "glow", "trim", "body_dark", "glow2", angle=35.0, length=2.1, width=0.27, cx=0.46, cy=0.46, thick=0.085)

    L = ctx.part("LowerTorso")
    _pelvis_box(ctx, L, "body_dark")
    pw, pd = ctx.pelvis_w, ctx.pelvis_d
    _belt(ctx, L, "body_light", "glow", (0.26, 0.16, 0.09))
    for sx in (-1, 1):
        L.box((sx * (pw / 2 - 0.08), -0.10, -(pd / 2 + 0.01)), (0.34, 0.42, 0.11), "body", bevel=0.28, segs=2, rot=(0, 0, sx * 10))
        L.box((sx * (pw / 2 - 0.10), -0.29, -(pd / 2 + 0.02)), (0.30, 0.06, 0.12), "trim", bevel=0.42, segs=2, rot=(0, 0, sx * 10))
    L.box((0, -0.45, pd / 2 + 0.06), (pw * 0.78, 0.93, 0.13), "body", bevel=0.24, segs=2, rot=(-4, 0, 0))
    L.box((0, -0.90, pd / 2 + 0.09), (pw * 0.79, 0.065, 0.14), "glow", bevel=0.42, segs=2, rot=(-4, 0, 0))

    def arm_extra(U, Lr, Hd, sx):
        # shoulder spikes and a forearm blade fin
        U.frustum((sx * 0.24, 0.74, 0.0), 0.14, 0.02, 0.40, "accent", rot=(-90, 0, sx * -28), verts=8, smooth=True)
        U.frustum((sx * -0.04, 0.68, 0.16), 0.11, 0.02, 0.32, "trim", rot=(-90, 0, sx * -8), verts=8, smooth=True)
        Lr.box((sx * (ctx.arm_w / 2 - 0.01), -0.10, 0.02), (0.075, 0.46, ctx.arm_d * 0.62), "accent", bevel=0.40, segs=2, rot=(0, 0, sx * -8))
        for off in (-0.12, 0.10):
            Hd.frustum((sx * 0.16, -0.24, -0.26 + off), 0.085, 0.012, 0.24, "accent", rot=(160, 0, 0), verts=8, smooth=True)
        Hd.box((0, 0.06, -0.24), (0.30, 0.085, 0.085), "glow", bevel=0.42, segs=2)

    for side in ("Left", "Right"):
        _arm(ctx, side, sleeve="body", forearm="body_light", cuff="body", cuff_glow="glow", hand="hands",
             pad=("body_light", (ctx.arm_w + 0.36, 0.36, ctx.arm_d + 0.34)), pad_glow="trim",
             plate=("body", (ctx.arm_w * 0.66, 0.30, 0.085)), extra=arm_extra)
        _leg(ctx, side, upper="body", lower="body_light", shoe="shoes", sole="trim", accent="glow",
             knee=("accent", (ctx.leg_w * 0.68, 0.24, 0.16)), shin_glow="glow",
             extra=lambda U, Lr, F, sx: Lr.frustum((sx * (ctx.leg_w / 2 - 0.02), 0.10, -0.05), 0.10, 0.02, 0.30, "trim", rot=(-70, 0, sx * 40), verts=8, smooth=True))


BUILDERS = {
    "newsstand": _g1,
    "hallway": _g2,
    "courier": _g3,
    "noble": _g4,
    "warden": _g5,
    "shadow": _g6,
}


def build_all(ctx):
    """Build every R15 part into ctx.parts and return the part order."""
    kind = (ctx.spec.get("kind") or "").lower()
    if kind not in BUILDERS:
        raise ValueError(f"unknown guardian kind '{kind}' (use {', '.join(BUILDERS)})")
    BUILDERS[kind](ctx)
    missing = [n for n in R15 if n not in ctx.parts]
    if missing:
        raise RuntimeError(f"parts not built: {missing}")
    return R15
