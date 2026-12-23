"""Static prop geometry for the Steal a Manhwa Pack prop kit (blocky toy kit style).

Every part is a named set of bevelled primitives in R-space (X right, Y up, -Z front, studs).
The origin is the ground centre of the prop (y = 0 is the floor). Each spec picks one builder
by its "kind" field. Parts whose faces use a glow colour become Neon parts in the rest table.
"""
import math

# ============================ Treadmill ============================
# 4.0 studs long (z -2.0 .. +1.93) x 2.5 studs wide (x -1.27 .. +1.27), 2.55 studs tall.
# Three upgrade tiers are separate parts named Tier1_*, Tier2_*, Tier3_* so the game can show or
# hide them by level: Tier1 = 1 chevron + blue rail strips, Tier2 = 2 chevrons + cyan rail-top
# strips, Tier3 = 3 chevrons + white skirt/console strips. The preview shows all three tiers.
TREADMILL_TIERS = {
    1: {"level": 1, "color": "glow", "chevron_z_tips": [-0.60]},
    2: {"level": 4, "color": "glow2", "chevron_z_tips": [-0.15, 0.30]},
    3: {"level": 8, "color": "glow3", "chevron_z_tips": [-1.50, -1.05, 0.75]},
}


def _chevron(P, x, y0, z_tip, mat, width=0.32):
    """Two angled bars meeting at (y0, z_tip), pointing toward -Z (the front of the treadmill)."""
    P.box((x, y0 + 0.105, z_tip + 0.105), (0.05, width, 0.09), mat, bevel=0.38, segs=2, rot=(45, 0, 0))
    P.box((x, y0 - 0.105, z_tip + 0.105), (0.05, width, 0.09), mat, bevel=0.38, segs=2, rot=(135, 0, 0))


def _treadmill(ctx):
    # --- deck, belt and slats ---
    P = ctx.add("DeckFrame")
    P.box((0, 0.36, -0.20), (2.20, 0.52, 3.30), "body_dark", bevel=0.16, segs=3)
    P = ctx.add("DeckSkirt")
    P.box((0, 0.20, -0.20), (2.28, 0.14, 3.36), "body", bevel=0.32, segs=2)
    P = ctx.add("FrontCap")
    P.box((0, 0.40, -1.88), (2.24, 0.50, 0.22), "body", bevel=0.36, segs=3)
    P.box((0, 0.40, -1.99), (0.26, 0.26, 0.06), "trim", bevel=0.3, segs=2, rot=(0, 0, 45))
    P = ctx.add("RearCap")
    P.box((0, 0.42, 1.40), (2.24, 0.46, 0.20), "body", bevel=0.36, segs=3)

    P = ctx.add("Belt")
    P.box((0, 0.625, -0.20), (1.74, 0.10, 3.06), "dark", bevel=0.10, segs=1)
    for i in range(6):
        P = ctx.add(f"BeltSlat{i + 1}")
        P.box((0, 0.705, -1.48 + i * 0.50), (1.56, 0.05, 0.26), "body_light", bevel=0.32, segs=2)

    # --- side rails ---
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"Rail_{side}")
        P.box((sx * 1.075, 0.80, -0.20), (0.31, 0.34, 3.36), "trim", bevel=0.34, segs=3)

    # --- console: risers, handle, body, neon display ---
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"ConsoleRiser_{side}")
        P.box((sx * 0.90, 1.16, 1.66), (0.26, 1.06, 0.32), "body_light", bevel=0.30, segs=3)
    P = ctx.add("ConsoleHandle")
    P.box((0, 1.30, 1.50), (2.16, 0.16, 0.16), "trim", bevel=0.45, segs=3)
    P = ctx.add("ConsoleBody")
    P.box((0, 1.98, 1.70), (2.30, 1.00, 0.46), "body", bevel=0.22, segs=3)
    P = ctx.add("ConsoleTop")
    P.box((0, 2.50, 1.70), (2.36, 0.10, 0.52), "trim", bevel=0.35, segs=2)
    P = ctx.add("DisplayBezel")
    P.box((0, 2.02, 1.455), (1.74, 0.80, 0.09), "screen_frame", bevel=0.28, segs=2)
    P = ctx.add("ConsoleDisplay")
    P.box((0, 2.04, 1.405), (1.54, 0.60, 0.07), "glow2", bevel=0.26, segs=2)
    P = ctx.add("DisplayBar_1")
    P.box((-0.34, 2.16, 1.362), (0.58, 0.085, 0.035), "screen", bevel=0.3, segs=1)
    P = ctx.add("DisplayBar_2")
    P.box((-0.42, 2.00, 1.362), (0.42, 0.07, 0.035), "screen", bevel=0.3, segs=1)
    P = ctx.add("DisplayBar_3")
    P.box((0.40, 2.12, 1.362), (0.52, 0.16, 0.035), "screen", bevel=0.3, segs=1)
    P = ctx.add("ConsoleButton_L")
    P.box((-0.48, 1.60, 1.44), (0.30, 0.10, 0.10), "glow3", bevel=0.42, segs=2)
    P = ctx.add("ConsoleButton_R")
    P.box((0.48, 1.60, 1.44), (0.30, 0.10, 0.10), "glow", bevel=0.42, segs=2)

    # --- upgrade tiers (separate parts, shown or hidden by the game) ---
    for tier, cfg in TREADMILL_TIERS.items():
        mat = cfg["color"]
        for side, sx in (("L", -1), ("R", 1)):
            P = ctx.add(f"Tier{tier}_GlowStrip_{side}")
            if tier == 1:
                P.box((sx * 1.245, 0.80, -0.20), (0.05, 0.13, 3.10), mat, bevel=0.35, segs=2)
            elif tier == 2:
                P.box((sx * 1.075, 0.995, -0.20), (0.17, 0.05, 3.10), mat, bevel=0.4, segs=2)
            else:
                P.box((sx * 1.155, 0.20, -0.20), (0.05, 0.10, 3.20), mat, bevel=0.35, segs=2)
                P.box((sx * 1.17, 1.98, 1.70), (0.05, 0.72, 0.30), mat, bevel=0.35, segs=2)
            P = ctx.add(f"Tier{tier}_SpeedChevron_{side}")
            for z_tip in cfg["chevron_z_tips"]:
                _chevron(P, sx * 1.145, 0.37, z_tip, mat)


# ============================ Rebirth Altar ============================
# Octagonal stone pedestal 6.0 studs wide, octagonal bowl, faceted stone ring cradled in the bowl
# and a floating cyan core with a white-hot heart and four orbiting sparks. 5.4 studs tall.
def _rebirth_altar(ctx):
    P = ctx.add("StepBase")
    P.cyl((0, 0.24, 0), (6.00, 6.00), 0.48, "stone_dark", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("StepMid")
    P.cyl((0, 0.65, 0), (5.00, 5.00), 0.38, "stone", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("StepTop")
    P.cyl((0, 0.99, 0), (3.90, 3.90), 0.34, "stone_light", rot=(-90, 0, 0), verts=8, smooth=False)

    P = ctx.add("AltarDrum")
    P.cyl((0, 1.48, 0), (2.40, 2.40), 0.68, "stone", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("AltarBand")
    P.cyl((0, 1.60, 0), (2.56, 2.56), 0.16, "trim", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("AltarBandLow")
    P.cyl((0, 1.22, 0), (2.54, 2.54), 0.12, "trim_dark", rot=(-90, 0, 0), verts=8, smooth=False)

    P = ctx.add("AltarBowl")
    P.frustum((0, 1.98, 0), 0.95, 1.38, 0.40, "stone_light", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("BowlRim")
    P.cyl((0, 2.22, 0), (2.95, 2.95), 0.12, "trim", rot=(-90, 0, 0), verts=8, smooth=False)

    # stone ring: 16 box segments in the XY plane, centre (0, 3.60, 0), radius 1.62
    cy, R = 3.60, 1.62
    P = ctx.add("Ring")
    for i in range(16):
        ang = math.radians(i * 22.5)
        x, y = R * math.cos(ang), cy + R * math.sin(ang)
        P.box((x, y, 0.0), (0.30, 0.68, 0.42), "stone" if i % 2 == 0 else "stone_light",
              bevel=0.22, segs=2, rot=(0, 0, i * 22.5), smooth=False)

    for i, deg in enumerate((45, 135, 225, 315), start=1):
        ang = math.radians(deg)
        P = ctx.add(f"RingRune_{i}")
        P.box((R * math.cos(ang), cy + R * math.sin(ang), -0.245), (0.28, 0.28, 0.08), "trim",
              bevel=0.3, segs=2, rot=(0, 0, 45 + deg))
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"RingGem_{side}")
        P.box((sx * 1.82, cy, 0.0), (0.26, 0.42, 0.26), "glow", bevel=0.32, segs=2)

    P = ctx.add("CoreGem")
    P.frustum((0, cy + 0.38, 0), 0.58, 0.03, 0.76, "glow", rot=(-90, 0, 0), verts=4, smooth=False)
    P.frustum((0, cy - 0.38, 0), 0.03, 0.58, 0.76, "glow", rot=(-90, 0, 0), verts=4, smooth=False)
    for i, deg in enumerate((45, 135, 225, 315), start=1):
        ang = math.radians(deg)
        P = ctx.add(f"CoreSpark_{i}")
        P.box((0.88 * math.cos(ang), cy + 0.88 * math.sin(ang), 0.0), (0.18, 0.18, 0.18), "glow3",
              bevel=0.3, segs=2, rot=(0, 0, 45))
    for i, deg in enumerate((45, 135, 225, 315), start=1):
        ang = math.radians(deg)
        P = ctx.add(f"AltarRune_{i}")
        P.box((1.62 * math.cos(ang), 1.18, 1.62 * math.sin(ang)), (0.26, 0.06, 0.26), "glow2",
              bevel=0.32, segs=2, rot=(0, 45, 0))


# ============================ Upgrade Board ============================
# Wall-standing sign frame 4.0 studs wide, 4.14 tall. BoardScreen is a blank dark front panel
# (3.0 x 2.66 studs, front face at z = -0.26) for the game to cover with a SurfaceGui.
def _upgrade_board(ctx):
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"BoardLeg_{side}")
        P.box((sx * 1.72, 1.72, 0.0), (0.36, 3.44, 0.40), "body", bevel=0.25, segs=3)
        P = ctx.add(f"BoardFoot_{side}")
        P.box((sx * 1.72, 0.12, 0.02), (0.62, 0.24, 0.95), "body_dark", bevel=0.32, segs=3)

    P = ctx.add("BoardBody")
    P.box((0, 1.98, 0.0), (3.30, 2.94, 0.30), "body", bevel=0.12, segs=3)
    P = ctx.add("BoardBezel")
    P.box((0, 1.98, -0.16), (3.30, 2.94, 0.10), "trim", bevel=0.15, segs=2)
    P = ctx.add("BoardScreen")
    P.box((0, 1.98, -0.225), (3.00, 2.66, 0.07), "screen", bevel=0.05, segs=1)

    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"BoardNeon_{side}")
        P.box((sx * 1.575, 1.98, -0.215), (0.06, 2.78, 0.05), "glow", bevel=0.4, segs=2)
        P = ctx.add(f"BoardBolt_{side}")
        P.sphere((sx * 1.575, 0.585, -0.235), (0.16, 0.16, 0.10), "accent", segs=12, rings=8)
    P = ctx.add("BoardNeonBottom")
    P.box((0, 0.585, -0.215), (3.00, 0.06, 0.05), "glow", bevel=0.4, segs=2)

    P = ctx.add("BoardHeader")
    P.box((0, 3.40, -0.02), (4.00, 0.42, 0.46), "body_dark", bevel=0.30, segs=3)
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"HeaderBar_{side}")
        P.box((sx * 1.48, 3.40, -0.262), (0.72, 0.10, 0.035), "glow", bevel=0.4, segs=2)
    P = ctx.add("HeaderCrest")
    P.box((0, 3.40, -0.265), (0.24, 0.24, 0.06), "accent", bevel=0.3, segs=2, rot=(0, 0, 45))
    P = ctx.add("BoardCrest")
    P.frustum((0, 3.96, 0), 0.24, 0.02, 0.36, "glow", rot=(-90, 0, 0), verts=4, smooth=False)
    P.frustum((0, 3.66, 0), 0.02, 0.24, 0.36, "glow", rot=(-90, 0, 0), verts=4, smooth=False)


# ============================ Lamp Post ============================
# 6.0 studs tall, 2.9 studs wide at the arms, octagonal navy post with cyan neon heads.
def _lamp_post(ctx):
    P = ctx.add("LampBase")
    P.cyl((0, 0.16, 0), (1.15, 1.15), 0.32, "body_dark", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("LampBaseTop")
    P.cyl((0, 0.40, 0), (0.82, 0.82), 0.22, "body", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("Post")
    P.cyl((0, 2.95, 0), (0.34, 0.34), 5.00, "body", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("PostBandLow")
    P.cyl((0, 1.05, 0), (0.50, 0.50), 0.18, "trim", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("PostBandHigh")
    P.cyl((0, 4.10, 0), (0.50, 0.50), 0.18, "trim", rot=(-90, 0, 0), verts=8, smooth=False)
    P = ctx.add("PostCollar")
    P.cyl((0, 5.42, 0), (0.62, 0.62), 0.22, "trim_dark", rot=(-90, 0, 0), verts=8, smooth=False)

    P = ctx.add("LampArm")
    P.box((0, 5.62, 0), (2.90, 0.20, 0.24), "body_light", bevel=0.35, segs=3)
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"ArmEnd_{side}")
        P.box((sx * 1.38, 5.62, 0), (0.22, 0.30, 0.34), "trim", bevel=0.4, segs=2)
    P = ctx.add("PostFinial")
    P.frustum((0, 5.86, 0), 0.22, 0.02, 0.36, "accent", rot=(-90, 0, 0), verts=4, smooth=False)
    P.frustum((0, 5.60, 0), 0.02, 0.22, 0.36, "accent", rot=(-90, 0, 0), verts=4, smooth=False)

    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"LampHead_{side}")
        P.box((sx * 1.25, 5.16, 0), (0.66, 0.60, 0.66), "glow", bevel=0.30, segs=3)
        P = ctx.add(f"LampCap_{side}")
        P.box((sx * 1.25, 5.46, 0), (0.82, 0.14, 0.82), "trim", bevel=0.35, segs=2)
        P = ctx.add(f"LampFinial_{side}")
        P.box((sx * 1.25, 4.78, 0), (0.28, 0.16, 0.28), "trim", bevel=0.4, segs=2)


# ============================ Wooden Manhwa Stall ============================
# 4.8 studs wide x 3.1 deep, 4.6 tall: plank counter, four posts, back shelf with six books,
# three counter stacks plus a leaning featured book, and an 8-stripe red/cream pitched roof.
def _rot_x(oy, oz, deg):
    a = math.radians(deg)
    return oy * math.cos(a) - oz * math.sin(a), oy * math.sin(a) + oz * math.cos(a)


def _manhwa_stall(ctx):
    P = ctx.add("CounterBase")
    P.box((0, 0.55, -0.05), (4.10, 1.10, 1.70), "wood_dark", bevel=0.10, segs=2)
    P = ctx.add("CounterTop")
    P.box((0, 1.20, -0.05), (4.34, 0.18, 1.94), "wood_light", bevel=0.22, segs=3)
    for i, x in enumerate((-1.28, 0.0, 1.28), start=1):
        P = ctx.add(f"FrontPlank_{i}")
        P.box((x, 0.58, -0.925), (1.18, 0.78, 0.08), "wood", bevel=0.20, segs=2)

    for name, x, z in (("PostFL", -2.08, -0.95), ("PostFR", 2.08, -0.95),
                       ("PostBL", -2.08, 0.95), ("PostBR", 2.08, 0.95)):
        P = ctx.add(name)
        P.box((x, 1.81, z), (0.24, 3.62, 0.24), "wood_dark", bevel=0.20, segs=2)
    P = ctx.add("FrontBeam")
    P.box((0, 3.50, -0.95), (4.20, 0.18, 0.26), "wood", bevel=0.30, segs=2)
    P = ctx.add("BackBeam")
    P.box((0, 3.50, 0.95), (4.20, 0.18, 0.26), "wood", bevel=0.30, segs=2)

    P = ctx.add("BackPanel")
    P.box((0, 2.40, 0.92), (3.95, 2.24, 0.12), "wood", bevel=0.10, segs=2)
    P = ctx.add("BackShelf")
    P.box((0, 2.14, 0.79), (3.80, 0.12, 0.34), "wood_light", bevel=0.25, segs=2)

    # --- six books standing on the back shelf (just above the counter, visible under the roof) ---
    shelf_covers = ("cover_red", "cover_blue", "cover_gold", "cover_mint", "cover_purple", "cover_pink")
    for i, mat in enumerate(shelf_covers, start=1):
        x = -1.50 + (i - 1) * 0.60
        P = ctx.add(f"Book_{i}")
        P.box((x, 2.49, 0.74), (0.42, 0.56, 0.10), mat, bevel=0.20, segs=2)
        P.box((x, 2.42, 0.683), (0.27, 0.20, 0.025), "paper", bevel=0.3, segs=1)

    # --- counter books: two flat stacks and one leaning featured book ---
    stack = [
        ("CounterBook_1", -1.25, 1.345, -0.25, "cover_blue", -8),
        ("CounterBook_2", -1.25, 1.455, -0.25, "cover_gold", 6),
        ("CounterBook_3", -1.25, 1.565, -0.25, "cover_mint", -4),
        ("CounterBook_4", 0.95, 1.345, -0.30, "cover_red", 7),
        ("CounterBook_5", 0.95, 1.455, -0.30, "cover_purple", -5),
    ]
    for name, x, y, z, mat, ry in stack:
        P = ctx.add(name)
        P.box((x, y, z), (0.78, 0.11, 1.02), mat, bevel=0.22, segs=2, rot=(0, ry, 0))
    P = ctx.add("CounterBook_6")
    P.box((-0.12, 1.74, 0.58), (0.72, 0.96, 0.10), "cover_gold", bevel=0.20, segs=2, rot=(22, 0, 0))
    ly, lz = _rot_x(0.12, -0.062, 22)
    P.box((-0.12, 1.74 + ly, 0.58 + lz), (0.50, 0.34, 0.03), "paper", bevel=0.3, segs=1, rot=(22, 0, 0))
    ly, lz = _rot_x(-0.20, -0.062, 22)
    P.box((-0.12, 1.74 + ly, 0.58 + lz), (0.36, 0.06, 0.03), "wood_dark", bevel=0.3, segs=1, rot=(22, 0, 0))

    # --- pitched striped roof ---
    ridge_y, eave_y, eave_z, thick = 4.28, 3.32, 1.46, 0.16
    dy = ridge_y - eave_y
    tilt = math.degrees(math.atan2(eave_z, dy))
    slope_len = math.hypot(eave_z, dy)
    ny, nz = eave_z / slope_len, dy / slope_len
    mid_y = (ridge_y + eave_y) / 2.0 + ny * thick / 2.0
    for i in range(8):
        x = (i - 3.5) * 0.60
        mat = "fabric_red" if i % 2 == 0 else "fabric_cream"
        P = ctx.add(f"RoofStripe_{i + 1}")
        P.box((x, mid_y, -eave_z / 2.0 - nz * thick / 2.0), (0.56, slope_len + 0.08, thick), mat,
              bevel=0.22, segs=2, rot=(tilt - 180.0, 0, 0))
        P.box((x, mid_y, eave_z / 2.0 + nz * thick / 2.0), (0.56, slope_len + 0.08, thick), mat,
              bevel=0.22, segs=2, rot=(180.0 - tilt, 0, 0))
    P = ctx.add("RoofRidge")
    P.box((0, 4.36, 0), (4.86, 0.20, 0.30), "wood_dark", bevel=0.4, segs=2)
    P = ctx.add("RoofValance_F")
    P.box((0, 3.22, -1.50), (4.80, 0.28, 0.10), "fabric_cream", bevel=0.35, segs=2)
    P = ctx.add("RoofValanceTrim")
    P.box((0, 3.10, -1.53), (4.80, 0.07, 0.06), "accent", bevel=0.4, segs=2)
    P = ctx.add("RidgeBook")
    P.box((0, 4.56, 0), (0.84, 0.14, 0.60), "cover_red", bevel=0.25, segs=2)
    P.box((0, 4.56, -0.305), (0.70, 0.10, 0.06), "paper", bevel=0.2, segs=1)
    P.box((0, 4.56, 0.02), (0.86, 0.15, 0.12), "accent", bevel=0.3, segs=2)


PROP_BUILDERS = {
    "treadmill": _treadmill,
    "rebirth_altar": _rebirth_altar,
    "upgrade_board": _upgrade_board,
    "lamp_post": _lamp_post,
    "manhwa_stall": _manhwa_stall,
}


def build_prop(ctx):
    kind = (ctx.spec.get("kind") or "").lower()
    if kind not in PROP_BUILDERS:
        raise ValueError(f"unknown prop kind '{kind}' (use {', '.join(PROP_BUILDERS)})")
    PROP_BUILDERS[kind](ctx)
    if not ctx.order:
        raise RuntimeError(f"prop '{kind}' built no parts")
    return ctx.order
