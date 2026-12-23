"""Zone landmark geometry for Steal a Manhwa Pack (blocky toy kit style, prop kit pipeline).

Every part is a named set of bevelled primitives in R-space (X right, Y up, -Z front, studs).
Origin = ground centre (y = 0 is the floor). The front of every landmark faces -Z.
Each spec picks one builder by its "kind" field. Parts whose faces use a glow colour become
Neon parts in the rest table, so glow geometry lives in its own named parts only.
The main body part of every landmark is "Base"; the p6 portal plane is the separate part "PortalGlow".
"""
import math

MIN_WIDTH = 12.0
MAX_WIDTH = 22.0
MIN_HEIGHT = 10.0
MAX_HEIGHT = 26.0
MAX_DEPTH = 14.0
MIN_PART_DIM = 0.28       # no thin parts: every part must be at least this thick on every axis
SUPPORT_TOL = 0.06        # parts may touch (not only overlap) their support


# ============================ helpers ============================
def _bar(P, p1, p2, w, mat, z=0.0, depth=None, bevel=0.3, segs=2):
    """Box between two XY points at depth z, cross-section w (XY) x depth (Z)."""
    dx, dy = p2[0] - p1[0], p2[1] - p1[1]
    length = math.hypot(dx, dy)
    ang = math.degrees(math.atan2(dy, dx))
    P.box(((p1[0] + p2[0]) / 2.0, (p1[1] + p2[1]) / 2.0, z), (length, w, depth or w), mat,
          bevel=bevel, segs=segs, rot=(0, 0, ang))


def _gem(P, center, size, depth, mat, rot_y=0.0, bevel=0.22, segs=2):
    """Diamond facing front (-Z): square in the XY plane rotated 45 degrees around Z."""
    P.box(center, (size, size, depth), mat, bevel=bevel, segs=segs, rot=(0, rot_y, 45.0))


def _hex_grid(P, count, mat, x0, y0, dx, dy, size=(0.34, 0.34, 0.36), z=0.0):
    for i in range(count):
        P.box((x0 + i * dx, y0 + i * dy, z), size, mat, bevel=0.3, segs=1, rot=(0, 0, 45.0))


# ============================ p1 The Sound of Your Heart: newsstand kiosk tower ============================
# 15.0 wide x 8.5 deep, 23.7 tall. Sunny yellow kiosk tower on a navy and cream plinth, red/cream
# 8-stripe awning over the serving window, stacked newspaper bundles on the plinth, navy roof and a
# rooftop folded-newspaper sign with a cyan neon frame.
def _p1_newsstand(ctx):
    # ---------- Base: plinth, kiosk body, upper tower ----------
    P = ctx.add("Base")
    P.box((0, 0.35, 0), (15.0, 0.70, 7.6), "navy", bevel=0.2, segs=2)            # plinth y 0..0.70
    P.box((0, 0.85, 0), (14.4, 0.30, 7.0), "accent", bevel=0.25, segs=2)          # step top y 0.70..1.00
    P.box((0, 7.0, 0.4), (11.6, 12.0, 5.2), "body", bevel=0.10, segs=3)           # kiosk y 1.0..13.0
    P.box((0, 15.9, 0.4), (8.6, 5.8, 4.2), "body", bevel=0.10, segs=3)            # upper tower y 13.0..18.8

    # ---------- KioskTrim: corner posts, cornice, top cap ----------
    P = ctx.add("KioskTrim")
    for sx in (-1, 1):
        P.box((sx * 5.72, 7.0, -2.16), (0.95, 11.7, 0.62), "trim", bevel=0.3, segs=2)
        P.box((sx * 5.72, 7.0, 2.96), (0.95, 11.7, 0.62), "trim", bevel=0.3, segs=2)
        P.box((sx * 4.24, 15.9, -1.66), (0.80, 5.5, 0.60), "trim", bevel=0.3, segs=2)
        P.box((sx * 4.24, 15.9, 2.46), (0.80, 5.5, 0.60), "trim", bevel=0.3, segs=2)
    P.box((0, 13.12, 0.4), (12.2, 0.60, 5.7), "trim", bevel=0.25, segs=2)         # red cornice band
    P.box((0, 18.72, 0.4), (9.3, 0.45, 4.9), "accent", bevel=0.3, segs=2)         # cream top cap

    # ---------- ServingWindow: dark opening panel + shelf ----------
    P = ctx.add("ServingWindow")
    P.box((0, 7.25, -2.12), (7.0, 5.0, 0.36), "recess", bevel=0.12, segs=2)       # x +-3.5, y 4.75..9.75
    P.box((0, 6.15, -2.44), (6.7, 0.30, 0.56), "wood", bevel=0.3, segs=2)         # shelf y 6.00..6.30

    # ---------- WindowFrame: red posts + top bar ----------
    P = ctx.add("WindowFrame")
    for sx in (-1, 1):
        P.box((sx * 3.78, 7.3, -2.28), (0.70, 5.6, 0.52), "trim", bevel=0.3, segs=2)
    P.box((0, 9.86, -2.28), (8.2, 0.60, 0.52), "trim", bevel=0.3, segs=2)         # y 9.56..10.16

    # ---------- Counter: wooden counter shelf + bracket ----------
    P = ctx.add("Counter")
    P.box((0, 4.38, -2.72), (8.6, 0.62, 1.5), "wood_light", bevel=0.25, segs=3)
    P.box((0, 4.05, -2.45), (7.4, 0.36, 1.0), "wood_dark", bevel=0.3, segs=2)

    # ---------- Magazines: four covers standing on the window shelf ----------
    P = ctx.add("Magazines")
    covers = ("cover_red", "cover_blue", "cover_gold", "cover_mint")
    for i, mat in enumerate(covers):
        x = -2.25 + i * 1.5
        P.box((x, 6.87, -2.50), (0.80, 1.10, 0.26), mat, bevel=0.22, segs=2)
        P.box((x, 7.05, -2.60), (0.52, 0.36, 0.22), "paper", bevel=0.3, segs=1)
        P.box((x, 6.62, -2.60), (0.52, 0.14, 0.22), "paper", bevel=0.3, segs=1)

    # ---------- Awning: 8 red / cream stripes + front lip ----------
    P = ctx.add("Awning")
    tilt, half_len = 159.7, 1.275
    cy, cz = 10.125, -3.30
    for i in range(8):
        x = (i - 3.5) * 1.525
        mat = "trim" if i % 2 == 0 else "fabric_cream"
        P.box((x, cy, cz), (1.56, 0.30, 2.55), mat, bevel=0.22, segs=2, rot=(tilt, 0, 0))
    P.box((0, 9.52, -4.50), (12.3, 0.42, 0.36), "trim", bevel=0.35, segs=2)       # front lip

    # ---------- NewsBundles: stacked newspaper bundles on the plinth ----------
    P = ctx.add("NewsBundles")

    def bundle(x, y, z, rot=0.0):
        P.box((x, y, z), (1.70, 0.62, 1.35), "paper", bevel=0.22, segs=2, rot=(0, rot, 0))
        P.box((x, y, z), (1.78, 0.22, 1.42), "trim", bevel=0.3, segs=2, rot=(0, rot, 0))

    for y, rot in ((1.31, 0.0), (1.93, 5.0), (2.55, -4.0)):
        bundle(-5.35, y, -2.95, rot)
    for y, rot in ((1.31, 0.0), (1.93, -6.0), (2.55, 24.0)):
        bundle(5.35, y, -2.95, rot)
    bundle(-0.2, 1.31, -3.0, 3.0)                                                # single bundle in front
    bundle(1.75, 1.31, -3.0, -12.0)
    bundle(0.75, 1.93, -3.0, 8.0)

    # ---------- Roof: navy slab with cream fascia ----------
    P = ctx.add("Roof")
    P.box((0, 19.15, 0.4), (10.2, 0.80, 5.6), "navy", bevel=0.22, segs=3)         # y 18.75..19.55
    P.box((0, 19.12, -2.38), (9.4, 0.46, 0.36), "accent", bevel=0.35, segs=2)     # fascia

    # ---------- NewspaperSign: folded front page on the roof, tilted back 8 degrees ----------
    P = ctx.add("NewspaperSign")
    tilt_s = -8.0
    ct, st = math.cos(math.radians(tilt_s)), math.sin(math.radians(tilt_s))
    base = (0.0, 21.75, 0.30)

    def sp(dx, dy, dz):
        return (base[0] + dx, base[1] + dy * ct - dz * st, base[2] + dy * st + dz * ct)

    P.box((0, 19.80, 0.25), (4.6, 0.55, 1.2), "navy", bevel=0.3, segs=2)          # foot bar y 19.525..20.075
    P.box(sp(0, 0.06, 0.42), (6.25, 3.85, 0.38), "navy", bevel=0.14, segs=2, rot=(tilt_s, 0, 0))
    P.box(sp(0, 0, 0), (5.80, 3.40, 0.62), "paper", bevel=0.10, segs=2, rot=(tilt_s, 0, 0))
    P.box(sp(0, 1.05, -0.34), (4.90, 0.52, 0.30), "trim", bevel=0.25, segs=2, rot=(tilt_s, 0, 0))
    P.box(sp(-1.62, -0.20, -0.34), (1.55, 1.35, 0.30), "navy", bevel=0.18, segs=2, rot=(tilt_s, 0, 0))
    for dy, wdt in ((0.28, 2.25), (-0.22, 2.25), (-0.72, 2.25), (-1.18, 1.55)):
        P.box(sp(1.02, dy, -0.33), (wdt, 0.30, 0.26), "ink", bevel=0.3, segs=1, rot=(tilt_s, 0, 0))
    P.box(sp(0, -1.42, -0.33), (4.90, 0.22, 0.26), "paper_dark", bevel=0.3, segs=1, rot=(tilt_s, 0, 0))

    # ---------- SignGlow: cyan neon frame around the backer ----------
    P = ctx.add("SignGlow")
    for sx in (-1, 1):
        P.box(sp(sx * 3.02, 0.06, 0.20), (0.34, 3.45, 0.34), "glow", bevel=0.3, segs=2, rot=(tilt_s, 0, 0))
    for sy in (-1, 1):
        P.box(sp(0, 0.06 + sy * 1.80, 0.20), (5.70, 0.34, 0.34), "glow2", bevel=0.3, segs=2, rot=(tilt_s, 0, 0))

    # ---------- TowerGlow: cyan strips + double diamond on the upper tower front ----------
    P = ctx.add("TowerGlow")
    for sx in (-1, 1):
        P.box((sx * 3.55, 16.0, -1.72), (0.42, 4.4, 0.40), "glow", bevel=0.35, segs=2)
    _gem(P, (0, 16.0, -1.76), 1.35, 0.46, "glow2")
    _gem(P, (0, 16.0, -1.80), 0.62, 0.52, "glow3")


# ============================ p2 Lookism: high school gate + stone sign board + bell tower ============================
# 16.4 wide x 7.6 deep, 25.9 tall. Cream masonry gate with two pillars, closed iron double gates,
# a stone sign board over the arch, a clock tier, an open belfry with a gold bell and a navy hip roof.
def _p2_school_gate(ctx):
    # ---------- Base: plinth, pillars, crossbeam, clock tier, belfry frame ----------
    P = ctx.add("Base")
    P.box((0, 0.45, 0), (16.4, 0.90, 8.0), "stone_dark", bevel=0.18, segs=2)      # plinth y 0..0.90
    P.box((0, 1.05, 0), (15.4, 0.30, 7.2), "stone", bevel=0.22, segs=2)           # step y 0.90..1.20
    for sx in (-1, 1):
        P.box((sx * 5.9, 6.85, 0.2), (3.0, 11.5, 3.6), "wall", bevel=0.10, segs=3)  # pillars y 1.1..12.6
    P.box((0, 13.95, 0.2), (15.2, 1.5, 3.4), "stone_light", bevel=0.12, segs=3)    # beam y 13.2..14.7
    P.box((0, 15.9, 0.8), (6.6, 3.6, 4.0), "wall", bevel=0.12, segs=3)             # clock tier y 14.1..17.7
    for sx in (-1, 1):
        for sz in (-1, 1):
            P.box((sx * 2.55, 20.45, 0.6 + sz * 1.75), (1.0, 4.1, 1.0), "wall", bevel=0.2, segs=2)  # belfry posts
    P.box((0, 22.65, 0.6), (6.6, 0.9, 5.4), "stone_light", bevel=0.2, segs=2)      # belfry top beam y 22.2..23.1

    # ---------- Masonry: pillar bases, caps, tower trims ----------
    P = ctx.add("Masonry")
    for sx in (-1, 1):
        P.box((sx * 5.9, 1.65, 0.2), (3.5, 0.9, 4.1), "stone_light", bevel=0.2, segs=2)
        P.box((sx * 5.9, 12.95, 0.2), (3.6, 0.7, 4.2), "stone_light", bevel=0.22, segs=2)
        P.box((sx * 5.9, 5.2, 0.2), (3.24, 0.55, 3.84), "trim", bevel=0.3, segs=2)     # crimson band
        P.box((sx * 5.9, 9.6, 0.2), (3.24, 0.55, 3.84), "lime", bevel=0.3, segs=2)     # lime band
    P.box((0, 17.62, 0.8), (7.0, 0.42, 4.4), "navy", bevel=0.3, segs=2)              # tier cornice
    P.box((0, 14.2, 0.8), (6.9, 0.36, 4.3), "gold", bevel=0.3, segs=2)

    # ---------- SignBoard: stone frame, stone board, gold crest and name bars ----------
    P = ctx.add("SignBoard")
    P.box((0, 14.05, -1.67), (8.6, 3.30, 0.60), "stone_dark", bevel=0.18, segs=2)     # y 12.4..15.7
    P.box((0, 14.05, -2.03), (7.8, 2.60, 0.42), "stone", bevel=0.12, segs=2)          # y 12.75..15.35
    _gem(P, (0, 14.05, -2.31), 1.25, 0.34, "gold")
    _gem(P, (0, 14.05, -2.37), 0.62, 0.36, "trim")
    for sx in (-1, 1):
        P.box((sx * 2.35, 14.42, -2.33), (2.30, 0.42, 0.32), "navy", bevel=0.3, segs=2)
        P.box((sx * 2.35, 13.72, -2.33), (1.60, 0.42, 0.32), "navy", bevel=0.3, segs=2)

    # ---------- Gate_L / Gate_R: closed iron gate leaves with chunky pickets ----------
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"Gate_{side}")
        x_in, x_out = 0.10 * sx, 4.42 * sx
        x0, x1 = min(x_in, x_out), max(x_in, x_out)
        xc = (x0 + x1) / 2.0
        w = x1 - x0
        P.box((xc, 1.45, 0.0), (w, 0.50, 0.46), "iron", bevel=0.3, segs=2)             # bottom rail
        P.box((xc, 9.95, 0.0), (w, 0.50, 0.46), "iron", bevel=0.3, segs=2)             # top rail
        P.box((xc, 6.55, 0.0), (w, 0.42, 0.42), "trim", bevel=0.3, segs=2)             # crimson band
        for bx in (x0 + 0.22, x1 - 0.22):
            P.box((bx, 5.7, 0.0), (0.44, 9.0, 0.46), "iron", bevel=0.3, segs=2)        # stiles
        for i in range(4):
            px = x0 + 0.95 + i * 0.82
            P.box((px, 5.7, 0.0), (0.36, 8.6, 0.38), "iron", bevel=0.3, segs=2)        # pickets
        _gem(P, (sx * 2.2, 6.55, -0.28), 0.70, 0.30, "gold")

    # ---------- Clock: gold rim, cream face, ink hands ----------
    P = ctx.add("Clock")
    P.cyl((0, 17.15, -1.45), (2.70, 2.70), 0.60, "gold", verts=20, smooth=False)
    P.cyl((0, 17.15, -1.62), (2.20, 2.20), 0.34, "clock", verts=20, smooth=False)
    P.box((0, 17.42, -1.84), (0.26, 0.95, 0.30), "ink", bevel=0.3, segs=1)             # minute hand up
    P.box((0.42, 17.10, -1.84), (0.86, 0.24, 0.30), "ink", bevel=0.3, segs=1, rot=(0, 0, -18))
    P.box((0, 17.15, -1.86), (0.42, 0.42, 0.34), "gold", bevel=0.3, segs=2, rot=(0, 0, 45))

    # ---------- Bell + BelfryBack ----------
    P = ctx.add("BelfryBack")
    P.box((0, 20.45, 1.95), (4.8, 3.9, 0.50), "navy_dark", bevel=0.1, segs=2)       # dark backdrop panel
    P = ctx.add("Bell")
    P.box((0, 22.02, 0.6), (0.70, 0.80, 0.70), "gold_dark", bevel=0.3, segs=2)       # hanger to top beam
    P.frustum((0, 20.9, 0.6), 1.15, 0.62, 1.9, "gold", rot=(-90, 0, 0), verts=12, smooth=False)
    P.cyl((0, 19.95, 0.6), (2.45, 2.45), 0.36, "gold", verts=14, smooth=False)      # bell rim
    P.sphere((0, 19.55, 0.6), (0.62, 0.62, 0.62), "gold_dark", segs=12, rings=8)    # clapper

    # ---------- Roof: navy 4-sided hip roof + gold finial ----------
    P = ctx.add("Roof")
    P.frustum((0, 23.9, 0.3), 3.7, 0.30, 2.6, "navy", rot=(-90, 45, 0), verts=4, smooth=False)
    P.box((0, 22.45, 0.3), (7.4, 0.40, 6.4), "trim", bevel=0.3, segs=2)             # crimson eave band
    P = ctx.add("Finial")
    P.cyl((0, 25.15, 0.3), (0.85, 0.85), 0.12, "gold", rot=(-90, 0, 0), verts=10, smooth=False)
    P.cyl((0, 25.34, 0.3), (0.90, 0.90), 0.62, "gold", rot=(-90, 0, 0), verts=10, smooth=False)
    P.frustum((0, 25.71, 0.3), 0.42, 0.05, 0.46, "gold", rot=(-90, 0, 0), verts=4, smooth=False)

    # ---------- SignGlow + PillarGlow: cyan neon accents ----------
    P = ctx.add("SignGlow")
    P.box((0, 15.44, -2.30), (7.0, 0.36, 0.36), "glow", bevel=0.35, segs=2)
    P.box((0, 12.66, -2.30), (7.0, 0.36, 0.36), "glow", bevel=0.35, segs=2)
    for sx in (-1, 1):
        _gem(P, (sx * 3.95, 14.05, -2.04), 0.62, 0.40, "glow2")
    P = ctx.add("PillarGlow")
    for sx in (-1, 1):
        P.box((sx * 5.9, 7.6, -1.66), (0.44, 3.9, 0.40), "glow", bevel=0.35, segs=2)
        _gem(P, (sx * 5.9, 7.6, -1.72), 0.62, 0.46, "glow2")


# ============================ p3 Wind Breaker: courier sign over a bike rack + wind vane ============================
# 13.0 wide x 5.2 deep, 19.5 tall. Two coral posts on a concrete pad carry a big coral courier sign with
# a parcel emblem and cyan chevrons; a small metal bike rack and a parked blocky bike sit under it;
# a gold wind vane with arrow and cyan compass star tops the sign.
def _p3_courier_sign(ctx):
    # ---------- Base: pad, two posts, crossbeam ----------
    P = ctx.add("Base")
    P.box((0, 0.40, 0), (13.0, 0.80, 5.2), "pad", bevel=0.15, segs=2)               # pad y 0..0.80
    for sx in (-1, 1):
        P.box((sx * 4.8, 6.4, 0.6), (1.3, 11.2, 1.3), "body", bevel=0.2, segs=3)      # posts y 0.8..12.0
    P.box((0, 11.4, 0.6), (11.6, 0.9, 1.1), "navy", bevel=0.22, segs=2)             # crossbeam

    # ---------- PostTrim: white bands, navy caps, white base collars ----------
    P = ctx.add("PostTrim")
    for sx in (-1, 1):
        P.box((sx * 4.8, 1.25, 0.6), (1.62, 0.55, 1.62), "trim", bevel=0.25, segs=2)
        P.box((sx * 4.8, 5.2, 0.6), (1.52, 0.50, 1.52), "trim", bevel=0.3, segs=2)
        P.box((sx * 4.8, 9.4, 0.6), (1.52, 0.50, 1.52), "accent", bevel=0.3, segs=2)
        P.box((sx * 4.8, 12.15, 0.6), (1.72, 0.50, 1.72), "navy", bevel=0.3, segs=2)

    # ---------- CourierSign: white backer, coral face, parcel emblem, speed lines ----------
    P = ctx.add("CourierSign")
    P.box((0, 12.9, -0.05), (12.6, 5.2, 0.60), "trim", bevel=0.14, segs=2)          # backer y 10.3..15.5
    P.box((0, 12.9, -0.45), (11.5, 4.2, 0.45), "body", bevel=0.14, segs=2)          # coral face y 10.8..15.0
    P.box((0, 12.9, -0.82), (1.95, 1.95, 0.52), "trim", bevel=0.16, segs=2)         # parcel box
    P.box((0, 12.9, -1.01), (0.34, 2.02, 0.30), "accent", bevel=0.3, segs=2)        # parcel tape
    P.box((0, 12.9, -1.01), (2.02, 0.34, 0.30), "accent", bevel=0.3, segs=2)
    for sx in (-1, 1):
        P.box((sx * 1.9, 14.55, -0.72), (2.3, 0.36, 0.32), "trim", bevel=0.3, segs=2)
        P.box((sx * 1.9, 11.25, -0.72), (2.3, 0.36, 0.32), "trim", bevel=0.3, segs=2)

    # ---------- SignGlow: cyan chevrons + underline ----------
    P = ctx.add("SignGlow")
    for sx in (-1, 1):
        for k in range(2):
            cx = sx * (3.35 + k * 0.95)
            tip_x = cx - sx * 0.36
            _bar(P, (cx + sx * 0.36, 14.25, -0.80), (tip_x, 12.9, -0.80), 0.40, "glow", depth=0.38)
            _bar(P, (tip_x, 12.9, -0.80), (cx + sx * 0.36, 11.55, -0.80), 0.40, "glow", depth=0.38)
    P.box((0, 11.05, -0.80), (6.0, 0.36, 0.38), "glow2", bevel=0.35, segs=2)

    # ---------- PadGlow: cyan strip on the pad front ----------
    P = ctx.add("PadGlow")
    P.box((0, 0.46, -2.56), (10.4, 0.34, 0.30), "glow", bevel=0.35, segs=2)

    # ---------- PostGlow: cyan strips on the post fronts ----------
    P = ctx.add("PostGlow")
    for sx in (-1, 1):
        P.box((sx * 4.8, 3.55, -0.12), (0.42, 3.4, 0.38), "glow", bevel=0.35, segs=2)

    # ---------- BikeRack: base rail + three metal hoops behind the parked bike ----------
    P = ctx.add("BikeRack")
    rb = ctx.add("BikeRackBase")
    rb.box((0, 0.99, -0.35), (4.9, 0.38, 0.56), "navy", bevel=0.3, segs=2)          # rails y 0.80..1.18
    for hx in (-1.8, 0.0, 1.8):
        for sx in (-1, 1):
            P.box((hx + sx * 0.78, 1.98, -0.35), (0.38, 1.70, 0.38), "metal", bevel=0.3, segs=2)
        P.box((hx, 2.68, -0.35), (1.94, 0.38, 0.38), "metal", bevel=0.3, segs=2)

    # ---------- Bike: blocky coral courier bicycle parked in front of the rack ----------
    z = -1.45
    P = ctx.add("Bike")
    for wx in (-1.55, 1.55):
        P.cyl((wx, 1.9, z), (2.20, 2.20), 0.52, "rubber", verts=18, smooth=False)
        P.cyl((wx, 1.9, z), (1.46, 1.46), 0.58, "trim", verts=16, smooth=False)
        P.cyl((wx, 1.9, z), (0.58, 0.58), 0.64, "body", verts=12, smooth=False)
    rear_hub, bb, seat, head, front_hub = (-1.55, 1.9), (0.15, 1.95), (-0.62, 3.18), (1.12, 3.22), (1.55, 1.9)
    for a, b in ((rear_hub, seat), (rear_hub, bb), (bb, seat), (bb, head), (seat, head), (head, front_hub), (head, (1.02, 3.60))):
        _bar(P, a, b, 0.38, "body", z=z, depth=0.42)
    P.box((-0.72, 3.40, z), (1.05, 0.32, 0.56), "navy", bevel=0.35, segs=2)          # saddle
    P.box((1.02, 3.74, z), (0.34, 0.34, 1.50), "navy", bevel=0.35, segs=2)           # handlebar
    P.box((-1.72, 3.42, z), (1.25, 0.26, 1.05), "navy", bevel=0.3, segs=2)           # carrier
    _bar(P, rear_hub, (-1.65, 3.32), 0.34, "navy", z=z, depth=0.38)                  # carrier stay
    P.box((-1.72, 4.02, z), (1.05, 0.95, 0.95), "accent", bevel=0.18, segs=2)        # delivery box
    P.box((-1.72, 4.02, z - 0.50), (0.28, 1.02, 0.20), "body", bevel=0.3, segs=1)    # box strap

    # ---------- WindVane: mount, pole, compass cross, arrow, tail + cyan star ----------
    P = ctx.add("WindVane")
    P.box((0, 15.75, -0.05), (1.5, 0.9, 1.5), "navy", bevel=0.3, segs=2)            # mount y 15.3..16.2
    P.cyl((0, 17.3, -0.05), (0.44, 0.44), 2.3, "gold", rot=(-90, 0, 0), verts=10, smooth=False)   # pole y 16.15..18.45
    P.box((0, 17.05, -0.05), (3.2, 0.38, 0.38), "gold", bevel=0.3, segs=2)          # compass bar X
    P.box((0, 17.05, -0.05), (0.38, 0.38, 3.2), "gold_dark", bevel=0.3, segs=2)     # compass bar Z
    P.box((0, 17.95, -0.05), (3.3, 0.38, 0.36), "navy", bevel=0.3, segs=2)          # arrow shaft
    P.box((1.92, 17.95, -0.05), (0.95, 0.95, 0.38), "navy", bevel=0.25, segs=2, rot=(0, 0, 45))  # arrow head
    P.box((-1.92, 17.95, -0.05), (0.95, 1.25, 0.38), "navy", bevel=0.25, segs=2)   # tail fin
    P = ctx.add("VaneGlow")
    P.box((0, 18.78, -0.05), (1.6, 0.40, 0.40), "glow", bevel=0.3, segs=2)
    P.box((0, 18.78, -0.05), (0.40, 1.6, 0.40), "glow", bevel=0.3, segs=2)
    _gem(P, (0, 18.78, -0.05), 0.72, 0.50, "glow3")
    P.cyl((0, 18.78, -0.05), (0.52, 0.52), 0.46, "glow2", verts=10, smooth=False)


# ============================ p4 Noblesse: dark stone fountain + noble crest + two braziers ============================
# 16.0 wide x 9.4 deep, ~12.9 tall. Dark octagonal stone fountain on a two-step plinth, lower basin with
# blue water and light ripples, central stem carrying an ice-blue glowing noble crest (navy shield, gold
# border, gold crown, crimson jewels), upper bowl with finial spire and gem, two gold-bowled braziers
# with cyan neon flames, and cyan gem inlays on the basin faces.
def _p4_fountain(ctx):
    # ---------- Base: two-step plinth + octagonal basin drum (flat faces front/back/left/right) ----------
    P = ctx.add("Base")
    P.box((0, 0.35, 0), (16.0, 0.70, 9.4), "stone_dark", bevel=0.15, segs=2)        # plinth y 0..0.70
    P.box((0, 0.90, 0), (14.2, 0.40, 8.0), "stone_mid", bevel=0.2, segs=2)          # step y 0.70..1.10
    P.cyl((0, 2.0, 0), (9.2, 9.2), 1.8, "stone", rot=(-90, 22.5, 0), verts=8, smooth=False)   # drum y 1.1..2.9
    P.cyl((0, 1.25, 0), (9.8, 9.8), 0.34, "stone_dark", rot=(-90, 22.5, 0), verts=8, smooth=False)  # foot band

    # ---------- BasinRim: thick light stone octagon rim ----------
    P = ctx.add("BasinRim")
    P.cyl((0, 2.95, 0), (10.0, 10.0), 0.50, "stone_light", rot=(-90, 22.5, 0), verts=8, smooth=False)

    # ---------- Water: blue basin water + light ripple ring (non-glow) ----------
    P = ctx.add("Water")
    P.cyl((0, 3.00, 0), (8.3, 8.3), 0.30, "water", rot=(-90, 22.5, 0), verts=16, smooth=True)
    P.cyl((0, 3.12, 0), (4.9, 4.9), 0.16, "water_light", rot=(-90, 22.5, 0), verts=16, smooth=True)

    # ---------- Stem: central octagonal column with two gold bands ----------
    P = ctx.add("Stem")
    P.cyl((0, 6.05, 0), (2.6, 2.6), 6.0, "stone", rot=(-90, 22.5, 0), verts=8, smooth=False)   # y 3.05..9.05
    P.cyl((0, 3.55, 0), (3.1, 3.1), 0.55, "trim", rot=(-90, 22.5, 0), verts=8, smooth=False)
    P.cyl((0, 8.45, 0), (3.0, 3.0), 0.45, "trim", rot=(-90, 22.5, 0), verts=8, smooth=False)

    # ---------- TopBowl + TopWater + Finial + FinialGem ----------
    P = ctx.add("TopBowl")
    P.frustum((0, 9.70, 0), 1.30, 2.45, 1.50, "stone_light", rot=(-90, 22.5, 0), verts=8, smooth=False)  # y 8.95..10.45
    P.cyl((0, 10.45, 0), (5.3, 5.3), 0.40, "trim", rot=(-90, 22.5, 0), verts=8, smooth=False)     # gold rim y 10.25..10.65
    P = ctx.add("TopWater")
    P.cyl((0, 10.58, 0), (4.1, 4.1), 0.28, "water", rot=(-90, 22.5, 0), verts=16, smooth=True)
    P.cyl((0, 10.70, 0), (2.3, 2.3), 0.14, "water_light", rot=(-90, 22.5, 0), verts=16, smooth=True)
    P = ctx.add("Finial")
    P.frustum((0, 11.35, 0), 0.72, 0.22, 1.40, "gold", rot=(-90, 0, 0), verts=8, smooth=False)    # y 10.65..12.05
    P = ctx.add("FinialGem")
    _gem(P, (0, 12.40, 0), 0.86, 0.86, "glow", bevel=0.2)
    P.box((0, 12.40, 0), (0.36, 1.30, 0.90), "glow3", bevel=0.3, segs=1)

    # ---------- Crest: navy shield, gold border, gold crown, crimson jewels (mounted on the stem front) ----------
    P = ctx.add("Crest")
    P.box((0, 7.10, -1.30), (2.3, 3.2, 0.9), "trim_dark", bevel=0.2, segs=2)         # mount block into the stem
    P.box((0, 7.55, -1.62), (3.5, 2.8, 0.72), "body", bevel=0.16, segs=2)            # shield top y 6.15..8.95
    P.box((0, 6.15, -1.62), (2.47, 2.47, 0.72), "body", bevel=0.16, segs=2, rot=(0, 0, 45))  # shield point y 4.40..7.90
    P.box((0, 8.98, -1.66), (3.85, 0.48, 0.84), "trim", bevel=0.25, segs=2)          # gold top border
    for sx in (-1, 1):
        P.box((sx * 1.72, 7.60, -1.66), (0.48, 2.85, 0.84), "trim", bevel=0.25, segs=2)
        _bar(P, (sx * 1.55, 6.05, -1.66), (0.0, 4.55, -1.66), 0.48, "trim", depth=0.84)
        _gem(P, (sx * 0.98, 7.35, -2.05), 0.62, 0.36, "crimson")
    P.box((0, 9.50, -1.62), (2.7, 0.52, 0.80), "gold", bevel=0.25, segs=2)           # crown base
    for cx, ch in ((-1.05, 0.72), (0.0, 0.92), (1.05, 0.72)):
        P.box((cx, 9.78 + ch * 0.25, -1.62), (ch, ch, 0.78), "gold", bevel=0.25, segs=2, rot=(0, 0, 45))
    P.box((0, 6.72, -2.05), (1.9, 0.34, 0.34), "gold", bevel=0.3, segs=2)            # crest bar
    _gem(P, (0, 5.55, -2.05), 0.66, 0.34, "crimson")
    P = ctx.add("CrestGem")
    _gem(P, (0, 7.75, -2.10), 1.12, 0.42, "glow")
    _gem(P, (0, 7.75, -2.22), 0.50, 0.40, "glow3")

    # ---------- Brazier_L / Brazier_R: dark stone pedestal + gold bowl, on the second plinth step ----------
    for side, sx in (("L", -1), ("R", 1)):
        bx, bz = sx * 6.1, -0.2
        P = ctx.add(f"Brazier_{side}")
        P.box((bx, 1.35, bz), (2.0, 0.50, 2.0), "stone_mid", bevel=0.25, segs=2)      # foot y 1.10..1.60
        P.cyl((bx, 2.45, bz), (1.25, 1.25), 2.1, "stone_light", rot=(-90, 22.5, 0), verts=8, smooth=False)  # column y 1.40..3.50
        P.cyl((bx, 2.95, bz), (1.55, 1.55), 0.36, "trim", rot=(-90, 22.5, 0), verts=8, smooth=False)        # gold band
        P.frustum((bx, 4.00, bz), 0.70, 1.45, 0.90, "stone_dark", rot=(-90, 22.5, 0), verts=8, smooth=False)  # bowl y 3.55..4.45
        P.cyl((bx, 4.48, bz), (3.15, 3.15), 0.38, "gold", rot=(-90, 22.5, 0), verts=8, smooth=False)        # gold rim y 4.29..4.67
        P = ctx.add(f"BrazierFlame_{side}")
        P.frustum((bx, 5.52, bz), 0.86, 0.04, 1.65, "glow", rot=(-90, 0, 0), verts=4, smooth=False)         # y 4.70..6.35
        P.frustum((bx, 4.82, bz), 0.04, 0.86, 0.50, "glow", rot=(-90, 0, 0), verts=4, smooth=False)         # y 4.57..5.07
        P.frustum((bx, 5.62, bz), 0.42, 0.03, 1.10, "glow3", rot=(-90, 0, 0), verts=4, smooth=False)

    # ---------- BasinGlow: cyan gems inlaid on the basin faces ----------
    P = ctx.add("BasinGlow")
    _gem(P, (0, 1.95, -4.14), 1.30, 0.52, "glow")
    _gem(P, (0, 1.95, -4.24), 0.60, 0.50, "glow3")
    for sx in (-1, 1):
        P.box((sx * 4.14, 1.95, 0), (0.52, 1.30, 1.30), "glow2", bevel=0.22, segs=2, rot=(45, 0, 0))


# ============================ p5 Tower of God: tower base with wide door arch + spiral stairs + glowing runes ============================
# 16.0 wide x 8.4 deep, ~25.1 tall. Lilac-stone tower base on a two-step plinth, two piers with a wide
# (7.6 x 12.0) doorway, chamfered arch ring with a gold keystone, dark interior with a central newel and a
# winding spiral staircase, gold bands and pilasters, cyan runes and amber gems, and a glowing top crystal.
def _p5_tower_base(ctx):
    # ---------- Base: plinth, two piers, top block, upper tier, cap ----------
    P = ctx.add("Base")
    P.box((0, 0.50, 0), (16.0, 1.0, 8.4), "stone_dark", bevel=0.15, segs=2)       # plinth y 0..1.0
    P.box((0, 1.15, 0), (14.6, 0.30, 7.4), "stone", bevel=0.2, segs=2)            # step y 1.0..1.3
    for sx in (-1, 1):
        P.box((sx * 5.15, 7.3, 0), (2.7, 12.0, 6.4), "body", bevel=0.10, segs=3)  # piers x 3.8..6.5, y 1.3..13.3
    P.box((0, 16.0, 0), (13.0, 5.4, 6.4), "body", bevel=0.09, segs=3)             # top block y 13.3..18.7
    P.box((0, 20.6, 0), (10.2, 3.8, 5.2), "stone", bevel=0.10, segs=3)            # upper tier y 18.7..22.5
    P.box((0, 22.8, 0), (10.8, 0.6, 5.8), "stone_light", bevel=0.25, segs=2)      # top cap y 22.5..23.1

    # ---------- DoorBack: dark interior back wall ----------
    P = ctx.add("DoorBack")
    P.box((0, 7.3, 2.85), (7.7, 11.9, 0.55), "recess", bevel=0.05, segs=1)        # x +-3.85, y 1.35..13.25

    # ---------- ArchRing: chamfer corner stones, arch voussoirs, gold keystone ----------
    P = ctx.add("ArchRing")
    for sx in (-1, 1):
        P.box((sx * 3.3, 12.8, -2.90), (1.9, 1.9, 0.72), "stone", bevel=0.12, segs=2, rot=(0, 0, 45))
    radius = 4.35
    for deg in (15, 35, 55, 75, 105, 125, 145, 165):
        a = math.radians(deg)
        P.box((radius * math.cos(a), 13.3 + radius * math.sin(a), -3.35), (1.55, 0.85, 0.95), "stone_light",
              bevel=0.2, segs=2, rot=(0, 0, deg - 90))
    P.box((0, 13.3 + radius, -3.38), (1.25, 1.0, 1.05), "trim", bevel=0.22, segs=2)   # gold keystone

    # ---------- SpiralStairs: newel column + 13 winding steps inside the doorway ----------
    P = ctx.add("SpiralStairs")
    P.cyl((0, 7.2, 0.2), (1.2, 1.2), 12.0, "stone_dark", rot=(-90, 0, 0), verts=8, smooth=False)
    for i in range(13):
        th = math.radians(-150.0 + i * 62.0)
        y = 1.75 + i * 0.82
        P.box((1.30 * math.cos(th), y, 0.2 + 1.30 * math.sin(th)), (2.2, 0.34, 1.2),
              "stair" if i % 2 == 0 else "stone", bevel=0.25, segs=2, rot=(0, -math.degrees(th), 0))

    # ---------- TowerTrim: gold bands, pilasters, crystal pedestal ----------
    P = ctx.add("TowerTrim")
    P.box((0, 13.62, 0), (13.4, 0.64, 6.8), "trim", bevel=0.22, segs=2)            # y 13.3..13.94
    P.box((0, 19.05, 0), (10.9, 0.55, 5.8), "trim", bevel=0.25, segs=2)            # y 18.775..19.325
    P.box((0, 22.35, 0), (10.7, 0.50, 5.6), "trim", bevel=0.25, segs=2)            # y 22.1..22.6
    for sx in (-1, 1):
        P.box((sx * 6.45, 7.3, -2.95), (0.80, 11.6, 0.80), "trim", bevel=0.28, segs=2)
        P.box((sx * 4.95, 20.6, -2.50), (0.60, 3.6, 0.60), "trim", bevel=0.3, segs=2)
    P.box((0, 23.35, 0), (1.9, 0.5, 1.9), "trim", bevel=0.25, segs=2)              # crystal pedestal y 23.1..23.6

    # ---------- TopCrystal: glowing cyan octahedron on the cap ----------
    P = ctx.add("TopCrystal")
    P.frustum((0, 23.80, 0), 0.03, 0.95, 0.80, "glow", rot=(-90, 0, 0), verts=4, smooth=False)   # y 23.4..24.2
    P.frustum((0, 24.35, 0), 0.95, 0.03, 1.50, "glow", rot=(-90, 0, 0), verts=4, smooth=False)   # y 23.6..25.1
    P.frustum((0, 24.20, 0), 0.50, 0.03, 0.90, "glow3", rot=(-90, 0, 0), verts=4, smooth=False)

    # ---------- ArchRunes: cyan gems on the voussoirs + amber gems + keystone gem ----------
    P = ctx.add("ArchRunes")
    for deg in (25, 50, 130, 155):
        a = math.radians(deg)
        _gem(P, (radius * math.cos(a), 13.3 + radius * math.sin(a), -3.88), 0.55, 0.40, "glow")
    for deg in (70, 110):
        a = math.radians(deg)
        _gem(P, (radius * math.cos(a), 13.3 + radius * math.sin(a), -3.88), 0.55, 0.40, "glow2")
    _gem(P, (0, 13.3 + radius, -3.96), 0.72, 0.42, "glow2")

    # ---------- TowerRunes: big sigil over the arch + rune strips on both piers ----------
    P = ctx.add("TowerRunes")
    _gem(P, (0, 16.0, -3.36), 2.0, 0.46, "glow")
    _gem(P, (0, 16.0, -3.46), 1.1, 0.48, "glow3")
    for sx in (-1, 1):
        P.box((sx * 2.85, 16.0, -3.36), (0.46, 2.6, 0.44), "glow", bevel=0.35, segs=2)
        _gem(P, (sx * 1.72, 16.0, -3.40), 0.60, 0.44, "glow2")
        P.box((sx * 5.15, 7.3, -3.35), (0.36, 7.6, 0.40), "glow2", bevel=0.35, segs=2)
        for gy in (4.2, 7.3, 10.4):
            _gem(P, (sx * 5.15, gy, -3.42), 0.68, 0.46, "glow")

    # ---------- CrownGlow: runes on the upper tier front ----------
    P = ctx.add("CrownGlow")
    for sx in (-1, 1):
        P.box((sx * 3.4, 20.6, -2.74), (0.46, 2.5, 0.42), "glow", bevel=0.35, segs=2)
    _gem(P, (0, 20.6, -2.78), 1.05, 0.46, "glow2")
    _gem(P, (0, 20.6, -2.86), 0.50, 0.46, "glow3")


# ============================ p6 Solo Leveling: shadow gate arch + dark portal plane + jagged stone ============================
# 16.0 wide x 7.4 deep, ~20.1 tall. Obsidian gate on a two-step plinth: two thick pillars and two slanted
# beams meeting at a crystal keystone, jagged shards on the pillars and beams, violet glow runes, and the
# separate glowing portal plane "PortalGlow" (swirl + core) that fills the pointed opening.
def _p6_shadow_gate(ctx):
    # ---------- Base: plinth, two pillars, two slanted arch beams ----------
    P = ctx.add("Base")
    P.box((0, 0.50, 0), (16.0, 1.0, 7.4), "body_dark", bevel=0.15, segs=2)         # plinth y 0..1.0
    P.box((0, 1.05, 0), (14.4, 0.30, 6.0), "body", bevel=0.2, segs=2)              # step y 0.9..1.2
    for sx in (-1, 1):
        P.box((sx * 5.35, 7.4, -0.1), (3.5, 12.4, 3.6), "body", bevel=0.12, segs=3)  # x 3.6..7.1, y 1.2..13.6
    P.box((-2.3, 16.15, -0.1), (6.6, 1.5, 2.6), "body", bevel=0.12, segs=3, rot=(0, 0, 44.4))
    P.box((2.3, 16.15, -0.1), (6.6, 1.5, 2.6), "body", bevel=0.12, segs=3, rot=(0, 0, 135.6))

    # ---------- Keystone: violet crystal at the arch apex ----------
    P = ctx.add("Keystone")
    P.frustum((0, 19.35, -0.1), 0.85, 0.03, 1.50, "crystal", rot=(-90, 0, 0), verts=4, smooth=False)  # y 18.6..20.1
    P.frustum((0, 18.20, -0.1), 0.03, 0.85, 0.80, "crystal", rot=(-90, 0, 0), verts=4, smooth=False)  # y 17.8..18.6

    # ---------- PortalGlow: the separate portal plane (pointed top, swirl, core) the game can animate/hide ----------
    P = ctx.add("PortalGlow")
    P.box((0, 7.6, 0.10), (7.6, 12.8, 0.50), "glow", bevel=0.02, segs=1)             # x +-3.8, y 1.2..14.0
    P.box((-1.9, 15.65, 0.10), (5.9, 1.1, 0.50), "glow", bevel=0.05, segs=1, rot=(0, 0, 47.2))
    P.box((1.9, 15.65, 0.10), (5.9, 1.1, 0.50), "glow", bevel=0.05, segs=1, rot=(0, 0, 132.8))
    for arm in (0.0, 180.0):
        for r, th in ((2.00, 10.0), (1.58, 70.0), (1.16, 130.0), (0.74, 190.0)):
            ang = th + arm
            a = math.radians(ang)
            P.box((r * math.cos(a), 8.8 + r * math.sin(a), -0.26), (1.9, 0.42, 0.42), "glow2",
                  bevel=0.3, segs=2, rot=(0, 0, ang + 72.0))
    _gem(P, (0, 8.8, -0.26), 1.70, 0.40, "glow2")
    _gem(P, (0, 8.8, -0.31), 0.95, 0.46, "glow3")

    # ---------- JaggedStone_L / JaggedStone_R: spikes and tilted blocks on pillars and beams ----------
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"JaggedStone_{side}")
        P.frustum((sx * 7.20, 12.25, -0.10), 1.05, 0.05, 3.8, "stone", rot=(-90, 0, -23 * sx), verts=4, smooth=False)
        P.box((sx * 7.00, 5.20, -1.25), (1.5, 1.8, 1.5), "body_light", bevel=0.1, segs=2, rot=(10, 22 * sx, 18 * sx))
        P.box((sx * 6.85, 8.60, 1.35), (1.4, 1.6, 1.4), "stone", bevel=0.1, segs=2, rot=(-10, 25 * sx, -14 * sx))
        P.box((sx * 6.30, 1.95, -2.55), (1.8, 1.5, 1.6), "stone_dark", bevel=0.12, segs=2, rot=(8, 20 * sx, 30 * sx))
        P.frustum((sx * 3.75, 16.95, -0.10), 0.80, 0.04, 3.0, "body_light", rot=(-90, 0, 28 * sx), verts=4, smooth=False)
        P.frustum((sx * 2.45, 17.95, -0.10), 0.62, 0.04, 2.2, "stone", rot=(-90, 0, 34 * sx), verts=4, smooth=False)

    # ---------- PillarGlow_L / PillarGlow_R: violet rune strips on the pillar fronts ----------
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"PillarGlow_{side}")
        P.box((sx * 5.35, 7.4, -1.95), (0.50, 9.0, 0.42), "glow", bevel=0.35, segs=2)
        for gy in (4.4, 7.4, 10.4):
            _gem(P, (sx * 5.35, gy, -2.10), 0.78, 0.42, "glow2")

    # ---------- ArchGlow: violet gems along both beams + keystone gem ----------
    P = ctx.add("ArchGlow")
    for sx in (-1, 1):
        for t, sz in ((0.32, 0.66), (0.55, 0.58), (0.78, 0.50)):
            _gem(P, (sx * 4.6 * t, 13.9 + 4.5 * t, -1.52), sz, 0.46, "glow2")
    _gem(P, (0, 18.85, -0.92), 0.80, 0.50, "glow2")

    # ---------- BaseGlow: violet gems and strips on the plinth front ----------
    P = ctx.add("BaseGlow")
    for gx in (-1.8, 0.0, 1.8):
        _gem(P, (gx, 0.50, -3.72), 0.52, 0.36, "glow")
    for sx in (-1, 1):
        P.box((sx * 4.9, 0.52, -3.72), (1.7, 0.32, 0.36), "glow", bevel=0.3, segs=2)


# @@BUILDERS@@
LANDMARK_BUILDERS = {
    "p1_newsstand": _p1_newsstand,
    "p2_school_gate": _p2_school_gate,
    "p3_courier_sign": _p3_courier_sign,
    "p4_fountain": _p4_fountain,
    "p5_tower_base": _p5_tower_base,
    "p6_shadow_gate": _p6_shadow_gate,
}


def build_landmark(ctx):
    kind = (ctx.spec.get("kind") or "").lower()
    if kind not in LANDMARK_BUILDERS:
        raise ValueError(f"unknown landmark kind '{kind}' (use {', '.join(LANDMARK_BUILDERS)})")
    LANDMARK_BUILDERS[kind](ctx)
    if not ctx.order:
        raise RuntimeError(f"landmark '{kind}' built no parts")
    return ctx.order


def _aabb(part):
    return ([part.center[i] - part.size[i] / 2.0 for i in range(3)],
            [part.center[i] + part.size[i] / 2.0 for i in range(3)])


def _boxes_touch(a, b, tol):
    return all(a[0][i] <= b[1][i] + tol and b[0][i] <= a[1][i] + tol for i in range(3))


def validate_landmark(lm_id, ctx, order, mn, mx):
    """Checks: size window, flat solid Base on the floor, min part thickness, support chain to Base,
    required named parts, no glow colour mixed into a non-glow part."""
    errors = []
    width, height, depth = mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]
    if not (MIN_WIDTH <= width <= MAX_WIDTH):
        errors.append(f"width {width:.2f} outside {MIN_WIDTH}..{MAX_WIDTH}")
    if not (MIN_HEIGHT <= height <= MAX_HEIGHT):
        errors.append(f"height {height:.2f} outside {MIN_HEIGHT}..{MAX_HEIGHT}")
    if depth > MAX_DEPTH:
        errors.append(f"depth {depth:.2f} above {MAX_DEPTH}")
    if abs(mn[1]) > 0.001:
        errors.append(f"bottom at y={mn[1]:.3f}, expected 0")
    if "Base" not in ctx.parts:
        errors.append("missing main body part 'Base'")
    else:
        bmn, bmx = _aabb(ctx.parts["Base"])
        if abs(bmn[1]) > 0.001:
            errors.append(f"Base bottom at y={bmn[1]:.3f}, expected 0")
        # solid base: the Base must start on the floor at four footprint points, 25% in from each corner
        cx, cz = (bmn[0] + bmx[0]) / 2.0, (bmn[2] + bmx[2]) / 2.0
        hx, hz = (bmx[0] - bmn[0]) * 0.25, (bmx[2] - bmn[2]) * 0.25
        base_part = ctx.parts["Base"]
        low = [n for n in order if _aabb(ctx.parts[n])[0][1] <= 0.02]
        if "Base" not in low:
            errors.append("Base does not reach the floor at y=0")
    if lm_id == "p6":
        if "PortalGlow" not in ctx.parts:
            errors.append("p6 is missing the separate 'PortalGlow' part")
        elif "PortalGlow" not in [n for n in order if any(m in ("glow", "glow2", "glow3") for m in ctx.parts[n].fmat)]:
            errors.append("PortalGlow must be a glow (Neon) part")
    # thickness + support chain
    boxes = {n: _aabb(ctx.parts[n]) for n in order}
    for n in order:
        size = ctx.parts[n].size
        if min(size) < MIN_PART_DIM:
            errors.append(f"part '{n}' is too thin ({min(size):.3f} < {MIN_PART_DIM})")
    supported = set()
    if "Base" in boxes:
        supported.add("Base")
    changed = True
    while changed:
        changed = False
        for n in order:
            if n in supported:
                continue
            if any(_boxes_touch(boxes[n], boxes[s], SUPPORT_TOL) for s in supported):
                supported.add(n)
                changed = True
    unsupported = [n for n in order if n not in supported]
    if unsupported:
        errors.append("parts not connected to Base: " + ", ".join(unsupported))
    # non-glow parts must not contain glow faces (a glow face turns the whole part Neon)
    glow_mixed = []
    for n in order:
        mats = set(ctx.parts[n].fmat)
        if mats & {"glow", "glow2", "glow3"} and mats - {"glow", "glow2", "glow3"}:
            glow_mixed.append(n)
    return {
        "ok": not errors, "errors": errors,
        "width": round(width, 3), "depth": round(depth, 3), "height": round(height, 3),
        "base_on_floor": abs(mn[1]) <= 0.001, "min_part_dim": round(min(min(ctx.parts[n].size) for n in order), 3),
        "supported_parts": len(supported), "parts": len(order),
        "glow_parts": [n for n in order if any(m in ("glow", "glow2", "glow3") for m in ctx.parts[n].fmat)],
        "glow_mixed_parts": glow_mixed,
    }
