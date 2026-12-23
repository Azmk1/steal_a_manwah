"""Geometry and checks for the 27 zone props (blocky toy kit style, propkit pipeline).

Every part is a named set of primitives in R-space (X right, Y up, -Z front, studs).
The origin is the ground centre of the model (y = 0 is the floor). The spec picks one
builder by its "kind" field. Parts whose faces use a glow colour (glow / glow2 / glow3)
become Neon parts in the rest table; every other part stays a normal vertex-coloured mesh.

Kinds:
  zone_sign          six zone entry signs, one shared frame shape, per-zone accent strips
  bin / bench / planter   street props, per-zone colour set, under 900 triangles each
  crate_stack        market crate stack
  sandwich_board     market A-frame sign with a blank front Panel
  safe_zone_emblem   flat shield floor plate, 10 studs wide
"""
import math

GLOW_KEYS = ("glow", "glow2", "glow3")
MIN_PART_DIM = 0.12        # no thin parts: every part is at least this thick on every axis
SUPPORT_TOL = 0.03         # parts may touch (not only overlap) their support
STREET_PROP_KINDS = ("bin", "bench", "planter")
STREET_TRI_LIMIT = 900
SIZE_TOL = 0.35            # spec sizeStuds vs measured size window (studs)


# ============================ zone entry sign (shared frame shape) ============================
# 4.40 wide x 5.73 tall x 1.36 deep. Base = foot + step + post. Frame = board, bezel, blank Panel,
# header cap, three Neon accent strips, crest diamond and two foot caps.
def _zone_sign(ctx):
    P = ctx.add("Base")
    P.box((0.0, 0.18, 0.0), (3.90, 0.36, 1.30), "body_dark", bevel=0.22, segs=2)      # foot y 0..0.36
    P.box((0.0, 0.46, 0.0), (2.90, 0.20, 0.96), "body", bevel=0.24, segs=2)            # step y 0.36..0.56
    P.box((0.0, 1.56, 0.0), (0.92, 2.30, 0.58), "body", bevel=0.18, segs=2)            # post y 0.41..2.71

    P = ctx.add("Frame")
    P.box((0.0, 3.98, 0.0), (4.40, 2.96, 0.58), "body", bevel=0.12, segs=2)            # y 2.50..5.46
    P = ctx.add("FrameBezel")
    P.box((0.0, 3.98, -0.265), (4.04, 2.54, 0.13), "trim", bevel=0.18, segs=2)         # z -0.33..-0.20
    P = ctx.add("Panel")
    P.box((0.0, 3.98, -0.345), (3.60, 2.10, 0.14), "screen", bevel=0.05, segs=1)       # z -0.415..-0.275

    P = ctx.add("SignHeader")
    P.box((0.0, 5.56, 0.0), (4.30, 0.34, 0.80), "body_dark", bevel=0.28, segs=2)       # y 5.39..5.73
    P = ctx.add("AccentStripTop")
    P.box((0.0, 5.56, -0.37), (3.50, 0.16, 0.16), "glow", bevel=0.30, segs=1)          # z -0.45..-0.29
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"AccentStrip_{side}")
        P.box((sx * 2.10, 3.98, -0.30), (0.20, 2.50, 0.16), "glow", bevel=0.30, segs=1)
        P = ctx.add(f"FootCap_{side}")
        P.box((sx * 1.62, 0.24, -0.56), (0.56, 0.30, 0.30), "accent", bevel=0.30, segs=2)
    P = ctx.add("CrestDiamond")
    P.box((0.0, 5.56, -0.46), (0.22, 0.22, 0.12), "accent", bevel=0.25, segs=1, rot=(0, 0, 45))


# ============================ street props (under 900 triangles each) ============================
def _bin(ctx):
    # 1.42 wide x 2.42 tall x 1.42 deep, 12-sided drum, slot plate on the front (-Z).
    P = ctx.add("Base")
    P.cyl((0.0, 0.11, 0.0), (1.42, 1.42), 0.22, "body_dark", rot=(-90, 0, 0), verts=12, smooth=False)
    P.cyl((0.0, 1.02, 0.0), (1.10, 1.10), 1.64, "body", rot=(-90, 0, 0), verts=12, smooth=False)
    P = ctx.add("BinBandLow")
    P.cyl((0.0, 0.34, 0.0), (1.22, 1.22), 0.18, "trim_dark", rot=(-90, 0, 0), verts=12, smooth=False)
    P = ctx.add("BinBandHigh")
    P.cyl((0.0, 1.70, 0.0), (1.24, 1.24), 0.18, "trim", rot=(-90, 0, 0), verts=12, smooth=False)
    P = ctx.add("BinRim")
    P.cyl((0.0, 1.88, 0.0), (1.34, 1.34), 0.16, "trim_dark", rot=(-90, 0, 0), verts=12, smooth=False)
    P = ctx.add("BinLid")
    P.frustum((0.0, 2.12, 0.0), 0.66, 0.32, 0.40, "body_dark", rot=(-90, 0, 0), verts=12, smooth=False)
    P = ctx.add("BinKnob")
    P.cyl((0.0, 2.36, 0.0), (0.42, 0.42), 0.12, "trim", rot=(-90, 0, 0), verts=10, smooth=False)
    P = ctx.add("BinSlot")
    P.box((0.0, 0.86, -0.545), (0.60, 0.36, 0.14), "dark", bevel=0.30, segs=1)
    P = ctx.add("BinAccent")
    P.cyl((0.0, 1.46, 0.0), (1.15, 1.15), 0.16, "glow", rot=(-90, 0, 0), verts=12, smooth=False)


def _bench(ctx):
    # 3.60 wide x 1.97 tall x 1.30 deep, seat front and strips face -Z.
    P = ctx.add("Base")
    P.box((0.0, 0.14, 0.0), (3.10, 0.28, 1.10), "body_dark", bevel=0.25, segs=1)
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"Leg_{side}")
        P.box((sx * 1.22, 0.64, 0.0), (0.38, 0.84, 0.92), "body", bevel=0.22, segs=1)
    P = ctx.add("Seat")
    P.box((0.0, 1.14, -0.04), (3.60, 0.30, 1.22), "body", bevel=0.28, segs=2)
    P = ctx.add("Backrest")
    P.box((0.0, 1.60, 0.50), (3.30, 0.74, 0.24), "body_light", bevel=0.25, segs=1)
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"BackPost_{side}")
        P.box((sx * 1.30, 1.44, 0.50), (0.28, 0.50, 0.30), "body_dark", bevel=0.25, segs=1)
    P = ctx.add("BenchDivider")
    P.box((0.0, 1.40, -0.04), (0.22, 0.34, 1.06), "trim_dark", bevel=0.30, segs=1)
    for side, sx in (("L", -1), ("R", 1)):
        P = ctx.add(f"FootCap_{side}")
        P.box((sx * 1.42, 0.16, 0.0), (0.32, 0.32, 1.16), "trim", bevel=0.28, segs=1)
    P = ctx.add("BenchAccent_Seat")
    P.box((0.0, 1.10, -0.61), (2.80, 0.14, 0.14), "glow", bevel=0.30, segs=1)
    P = ctx.add("BenchAccent_Back")
    P.box((0.0, 1.86, 0.35), (2.70, 0.12, 0.12), "glow", bevel=0.30, segs=1)


def _planter(ctx):
    # 2.44 wide x 2.59 tall x 2.44 deep, symmetric, low-poly shrub.
    P = ctx.add("Base")
    P.box((0.0, 0.10, 0.0), (2.44, 0.20, 2.44), "body_dark", bevel=0.22, segs=1)
    P.box((0.0, 0.66, 0.0), (2.20, 1.16, 2.20), "body", bevel=0.12, segs=1)
    P = ctx.add("PlanterRim")
    P.box((0.0, 1.28, 0.0), (2.36, 0.20, 2.36), "trim_dark", bevel=0.18, segs=1)
    P = ctx.add("Soil")
    P.box((0.0, 1.36, 0.0), (1.92, 0.16, 1.92), "soil", bevel=0.15, segs=1)
    P = ctx.add("Shrub")
    P.sphere((0.0, 1.86, 0.06), (1.56, 1.24, 1.56), "leaf", segs=8, rings=5)
    P.sphere((-0.46, 1.72, 0.42), (0.98, 0.90, 0.98), "leaf_dark", segs=8, rings=5)
    P.sphere((0.46, 1.76, -0.36), (1.02, 0.92, 1.02), "leaf_light", segs=8, rings=5)
    P = ctx.add("Flowers")
    for fx, fy, fz, mat in ((-0.34, 2.36, -0.30, "flower"), (0.38, 2.26, 0.34, "flower2"),
                            (0.02, 2.46, 0.12, "flower"), (-0.62, 2.08, 0.18, "flower2"),
                            (0.62, 2.02, -0.10, "flower")):
        P.sphere((fx, fy, fz), (0.34, 0.26, 0.34), mat, segs=6, rings=3)
    P = ctx.add("PlanterAccent")
    P.box((0.0, 0.86, 0.0), (2.27, 0.16, 2.27), "glow", bevel=0.22, segs=1)


# ============================ market crate stack ============================
def _crate_stack(ctx):
    # 2.38 wide x 2.78 tall x 2.40 deep, paper label on the front (-Z). No Neon parts.
    P = ctx.add("Base")
    for sx in (-1, 1):
        P.box((sx * 0.78, 0.09, 0.0), (0.34, 0.18, 2.40), "wood_dark", bevel=0.20, segs=1)
    P.box((0.0, 0.86, 0.0), (2.30, 1.40, 2.30), "wood", bevel=0.10, segs=1)
    P = ctx.add("CrateA_Bands")
    P.box((0.0, 0.36, 0.0), (2.38, 0.18, 2.38), "wood_dark", bevel=0.22, segs=1)
    P.box((0.0, 1.36, 0.0), (2.38, 0.18, 2.38), "wood_dark", bevel=0.22, segs=1)
    P = ctx.add("CrateA_Label")
    P.box((0.0, 0.86, -1.17), (0.96, 0.60, 0.12), "paper", bevel=0.22, segs=1)
    P = ctx.add("CrateB")
    P.box((-0.38, 2.14, 0.05), (1.70, 1.28, 1.70), "wood_light", bevel=0.12, segs=1)
    P = ctx.add("CrateB_Bands")
    P.box((-0.38, 1.68, 0.05), (1.78, 0.16, 1.78), "wood_dark", bevel=0.22, segs=1)
    P.box((-0.38, 2.60, 0.05), (1.78, 0.16, 1.78), "fabric_red", bevel=0.22, segs=1)
    P = ctx.add("CrateC")
    P.box((0.82, 1.94, 0.0), (0.64, 0.92, 1.50), "wood", bevel=0.14, segs=1)
    P = ctx.add("CrateC_Band")
    P.box((0.82, 2.26, 0.0), (0.70, 0.14, 1.56), "fabric_cream", bevel=0.22, segs=1)
    P = ctx.add("CrateTopBook")
    P.box((0.82, 2.46, 0.0), (0.52, 0.14, 0.72), "cover_red", bevel=0.20, segs=1)


# ============================ market sandwich board ============================
def _sandwich_board(ctx):
    # 3.14 wide x 3.66 tall x 2.40 deep. A-frame boards tilted 10 deg, blank front Panel (2.50 x 2.30).
    P = ctx.add("Base")
    P.box((0.0, 0.13, 0.0), (3.10, 0.26, 2.40), "body_dark", bevel=0.25, segs=1)
    P.box((0.0, 0.30, 0.0), (2.30, 0.14, 2.00), "body", bevel=0.30, segs=1)
    P = ctx.add("BoardFront")
    P.box((0.0, 1.86, -0.62), (3.00, 3.30, 0.26), "body", bevel=0.10, segs=1, rot=(10, 0, 0))
    P = ctx.add("BoardBack")
    P.box((0.0, 1.86, 0.62), (3.00, 3.30, 0.26), "body_dark", bevel=0.10, segs=1, rot=(-10, 0, 0))
    P = ctx.add("TopHinge")
    P.box((0.0, 3.52, 0.0), (3.14, 0.28, 0.86), "body_light", bevel=0.30, segs=1)
    P = ctx.add("PanelBezel")
    P.box((0.0, 1.89, -0.72), (2.76, 2.56, 0.12), "trim", bevel=0.12, segs=1, rot=(10, 0, 0))
    P = ctx.add("Panel")
    P.box((0.0, 1.89, -0.755), (2.50, 2.30, 0.14), "screen", bevel=0.05, segs=1, rot=(10, 0, 0))
    P = ctx.add("AccentStripTop")
    P.box((0.0, 3.52, -0.44), (2.40, 0.14, 0.14), "glow", bevel=0.30, segs=1)
    P = ctx.add("AccentStripBase")
    P.box((0.0, 0.13, -1.20), (2.50, 0.14, 0.14), "glow", bevel=0.30, segs=1)


# ============================ safe zone floor emblem ============================
# Flat shield plate, 10.0 studs wide. Shield space: x across (max |x| = 5.0), z along the floor
# (top edge at z = -5.0, shoulders at z = 0.20, tip toward +Z). Scaled layers are concentric about z = 0.42.
SHIELD = {"half_width": 5.0, "z_top": -5.00, "z_shoulder": 0.20, "z_tip": 5.20, "bar_w": 1.70, "zc": 0.42}


def _shield_bar_fit(hw, z_sh, z_tip, bar_w):
    """Solve the bar centre offset so the rotated bar's outer corner reaches exactly x = +-hw."""
    dz = z_sh - z_tip
    dz_abs = abs(dz)
    xt = hw - 0.5 * bar_w * dz_abs / math.hypot(hw, dz_abs)
    for _ in range(10):
        length = math.hypot(xt, dz)
        xt = hw - 0.5 * bar_w * dz_abs / length
    length = math.hypot(xt, dz)
    phi = math.degrees(math.atan2(xt, dz))
    return xt, length, phi


def _shield_axes(scale):
    s = SHIELD
    zc = s["zc"]
    return {
        "hw": s["half_width"] * scale,
        "w": s["bar_w"] * scale,
        "z_top": zc + (s["z_top"] - zc) * scale,
        "z_sh": zc + (s["z_shoulder"] - zc) * scale,
        "z_tip": zc + (s["z_tip"] - zc) * scale,
    }


def _shield_boxes(P, scale, y0, y1, mat, bevel=0.10, segs=1):
    """Solid shield layer: top slab + two angled V bars, thickness y1 - y0."""
    ax = _shield_axes(scale)
    xt, length, phi = _shield_bar_fit(ax["hw"], ax["z_sh"], ax["z_tip"], ax["w"])
    yc = (y0 + y1) / 2.0
    depth = (ax["z_sh"] + 0.5 * ax["w"] * abs(ax["z_sh"] - ax["z_tip"]) / length + 0.12) - ax["z_top"]
    P.box((0.0, yc, ax["z_top"] + depth / 2.0), (2.0 * ax["hw"], y1 - y0, depth), mat, bevel=bevel, segs=segs)
    for sign in (-1, 1):
        P.box((sign * xt / 2.0, yc, (ax["z_sh"] + ax["z_tip"]) / 2.0), (ax["w"], y1 - y0, length),
              mat, bevel=bevel, segs=segs, rot=(0, sign * phi, 0))


def _shield_outline(P, scale, y0, y1, mat, strip_w=0.34, bevel=0.20, segs=1):
    """Shield outline made of three narrow strips: top bar + two angled V bars."""
    ax = _shield_axes(scale)
    xt, length, phi = _shield_bar_fit(ax["hw"], ax["z_sh"], ax["z_tip"], strip_w)
    yc = (y0 + y1) / 2.0
    P.box((0.0, yc, ax["z_top"] + strip_w / 2.0), (2.0 * ax["hw"] - strip_w, y1 - y0, strip_w),
          mat, bevel=bevel, segs=segs)
    for sign in (-1, 1):
        P.box((sign * xt / 2.0, yc, (ax["z_sh"] + ax["z_tip"]) / 2.0), (strip_w, y1 - y0, length),
              mat, bevel=bevel, segs=segs, rot=(0, sign * phi, 0))


def _safe_zone_emblem(ctx):
    P = ctx.add("Base")
    _shield_boxes(P, 1.00, 0.00, 0.24, "body", bevel=0.10, segs=1)
    P = ctx.add("ShieldTrim")
    _shield_boxes(P, 0.90, 0.20, 0.36, "trim", bevel=0.10, segs=1)
    P = ctx.add("ShieldField")
    _shield_boxes(P, 0.78, 0.32, 0.46, "body_dark", bevel=0.10, segs=1)
    P = ctx.add("EmblemGlow")
    _shield_outline(P, 0.62, 0.42, 0.54, "glow", strip_w=0.34, bevel=0.20, segs=1)
    P = ctx.add("EmblemCore")
    _shield_boxes(P, 0.30, 0.42, 0.62, "accent", bevel=0.10, segs=1)


BUILDERS = {
    "zone_sign": _zone_sign,
    "bin": _bin,
    "bench": _bench,
    "planter": _planter,
    "crate_stack": _crate_stack,
    "sandwich_board": _sandwich_board,
    "safe_zone_emblem": _safe_zone_emblem,
}


def build_zoneprop(ctx, spec):
    kind = spec.get("kind")
    if kind not in BUILDERS:
        raise KeyError(f"unknown zoneprop kind '{kind}'")
    BUILDERS[kind](ctx)
    # builder order = insertion order of ctx.parts
    return list(ctx.parts.keys())


# ============================ checks ============================
def _aabb(part):
    return ([part.center[i] - part.size[i] / 2.0 for i in range(3)],
            [part.center[i] + part.size[i] / 2.0 for i in range(3)])


def _boxes_touch(a, b, tol):
    return all(a[0][i] <= b[1][i] + tol and b[0][i] <= a[1][i] + tol for i in range(3))


def _glow_parts(ctx, order):
    return [n for n in order if any(m in GLOW_KEYS for m in ctx.parts[n].fmat)]


def validate_zoneprop(ctx, spec, order, mn, mx):
    """Checks every model against the brief and its spec.

    Shared rules: Base exists and sits on the floor at y = 0; every part connects to Base;
    no part thinner than MIN_PART_DIM; no glow colour mixed into a non-glow part; Neon only on
    accent strip parts (name contains Accent or Glow, thinnest side <= 0.24 studs); triangles
    within the spec budget (and under 900 for street props); every primitive has COLOR_0.
    Kind rules: zone signs are 5 to 7 studs tall with a flat Panel >= 2 x 1 studs that is not
    Neon; the sandwich board has the same Panel contract; the emblem is 10 studs wide, flat,
    shield shaped, with a separate Neon outline and a non-Neon Base.
    """
    errors = []
    kind = spec.get("kind")
    width, height, depth = mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]
    tris = sum(ctx.parts[n].tris for n in order)
    budget = int(spec.get("triBudget", 0))

    # ---- size vs spec
    planned = spec.get("sizeStuds") or {}
    for key, value, measured in (("width", planned.get("width"), width), ("height", planned.get("height"), height),
                                 ("depth", planned.get("depth"), depth)):
        if value is not None and abs(value - measured) > SIZE_TOL:
            errors.append(f"{key} measured {measured:.2f} disagrees with spec {value:.2f}")

    # ---- floor and Base
    if abs(mn[1]) > 0.001:
        errors.append(f"bottom at y={mn[1]:.3f}, expected 0")
    if "Base" not in ctx.parts:
        errors.append("missing main part 'Base'")
    else:
        bmn, bmx = _aabb(ctx.parts["Base"])
        if abs(bmn[1]) > 0.001:
            errors.append(f"Base bottom at y={bmn[1]:.3f}, expected 0")

    # ---- thickness
    for n in order:
        if min(ctx.parts[n].size) < MIN_PART_DIM - 1e-6:
            errors.append(f"part '{n}' is too thin ({min(ctx.parts[n].size):.3f} < {MIN_PART_DIM})")

    # ---- support chain: every part touches or overlaps Base (directly or through another part)
    boxes = {n: _aabb(ctx.parts[n]) for n in order}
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

    # ---- Neon rules
    glow_parts = _glow_parts(ctx, order)
    for n in order:
        mats = set(ctx.parts[n].fmat)
        glow_mats = mats & set(GLOW_KEYS)
        if glow_mats and mats - set(GLOW_KEYS):
            errors.append(f"part '{n}' mixes glow and non-glow faces; a glow face turns the whole part Neon")
        if glow_mats:
            if not any(tag in n for tag in ("Accent", "Glow")):
                errors.append(f"Neon part '{n}' is not an accent strip part (name must contain Accent or Glow)")
            if min(ctx.parts[n].size) > 0.26:
                errors.append(f"Neon part '{n}' is not strip-like (thinnest side {min(ctx.parts[n].size):.2f} > 0.26)")

    # ---- triangle budget
    if budget and tris > budget:
        errors.append(f"triangles {tris} above budget {budget}")
    if kind in STREET_PROP_KINDS and tris >= STREET_TRI_LIMIT:
        errors.append(f"street prop triangles {tris} not under {STREET_TRI_LIMIT}")

    # ---- kind rules
    panel_info = None
    if kind in ("zone_sign", "sandwich_board"):
        if not (5.0 <= height <= 7.0) and kind == "zone_sign":
            errors.append(f"sign height {height:.2f} outside 5..7 studs")
        if "Panel" not in ctx.parts:
            errors.append("missing separate 'Panel' part")
        else:
            part = ctx.parts["Panel"]
            pmin, pmax = boxes["Panel"]
            sw, sh, sd = pmax[0] - pmin[0], pmax[1] - pmin[1], pmax[2] - pmin[2]
            panel_info = {"part": "Panel", "size": [round(sw, 3), round(sh, 3), round(sd, 3)],
                          "center": [round(part.center[i], 3) for i in range(3)],
                          "frontFace": "Front (-Z)", "minSide": round(min(sw, sh, sd), 3)}
            flat = min(sw, sh, sd) <= 0.22 or sd <= 0.35 * sh   # tilted A-frame panel keeps its 0.14 stud slab
            if not flat:
                errors.append(f"Panel is not flat ({sw:.2f} x {sh:.2f} x {sd:.2f})")
            if sw < 2.0 or sh < 1.0:
                errors.append(f"Panel {sw:.2f} x {sh:.2f} is smaller than 2 x 1 studs")
            if "Panel" in glow_parts:
                errors.append("Panel must not be a Neon part")
            want = (spec.get("panel") or {}).get("surfaceSize")
            if want and (abs(want[0] - sw) > 0.05 or abs(want[1] - sh) > 0.05):
                errors.append(f"Panel measured {sw:.2f} x {sh:.2f}, spec says {want[0]} x {want[1]}")
    if kind == "zone_sign":
        for required in ("Base", "Frame", "FrameBezel", "Panel", "SignHeader", "AccentStripTop",
                         "AccentStrip_L", "AccentStrip_R"):
            if required not in ctx.parts:
                errors.append(f"zone sign missing part '{required}'")
        if not glow_parts:
            errors.append("zone sign has no Neon accent strips")
    if kind == "safe_zone_emblem":
        if not (9.95 <= width <= 10.05):
            errors.append(f"emblem width {width:.3f} is not 10.0 studs")
        if height > 0.70:
            errors.append(f"emblem is not flat: height {height:.2f} > 0.70 studs")
        for required in ("Base", "EmblemGlow", "EmblemCore"):
            if required not in ctx.parts:
                errors.append(f"emblem missing part '{required}'")
        if "Base" in glow_parts:
            errors.append("emblem Base must not be Neon")
        if "EmblemGlow" not in glow_parts:
            errors.append("emblem needs the separate Neon EmblemGlow outline")
        if "EmblemCore" in glow_parts:
            errors.append("emblem EmblemCore must not be Neon")
    if kind in ("bin", "bench", "planter", "crate_stack", "sandwich_board"):
        if not glow_parts and kind != "crate_stack":
            errors.append(f"{kind} has no Neon accent strip part")
    if kind == "crate_stack" and glow_parts:
        errors.append("crate stack must not have Neon parts")

    min_dim = round(min(min(ctx.parts[n].size) for n in order), 3)
    return {
        "ok": not errors,
        "errors": errors,
        "kind": kind,
        "width": round(width, 3), "depth": round(depth, 3), "height": round(height, 3),
        "triangles": tris, "tri_budget": budget,
        "tri_status": f"{tris} / {budget} budget" + (" - under 900 street limit" if kind in STREET_PROP_KINDS else ""),
        "base_on_floor": abs(mn[1]) <= 0.001,
        "min_part_dim": min_dim,
        "supported_parts": len(supported), "parts": len(order),
        "glow_parts": glow_parts,
        "panel": panel_info,
    }
