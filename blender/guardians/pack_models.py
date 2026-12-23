"""Buried card pack model geometry (static props, one per zone).

Each pack is a card-sized slab (2.0 x 2.8 x 0.22 studs, the same size as the BuriedCard_pN
anchor Part it replaces) with a zone medal, a zone rank emblem, rank pips and a rubble ring
around its base. Origin = slab centre, front = -Z, ground line at local y = -0.7 (the anchor
Part sits at floor + 0.7, so the bottom of the slab is 0.7 studs under the floor).
"""
import math
import random

import sys
from pathlib import Path

BLENDER_DIR = Path(__file__).resolve().parent.parent
if str(BLENDER_DIR) not in sys.path:
    sys.path.insert(0, str(BLENDER_DIR))

from guardian_common import GuardianCtx  # noqa: E402
from unit_geom import PartMesh  # noqa: E402

RANK_PIP_COUNT = 6


def _glyph_specs(kind, glow, glow2):
    """Zone emblem glyphs: list of (suffix, center, size, mat, rot_z_deg)."""
    if kind == "star":
        return [
            ("A", (0.0, 0.18, -0.25), (0.56, 0.17, 0.075), glow, 0),
            ("B", (0.0, 0.18, -0.25), (0.17, 0.56, 0.075), glow, 0),
            ("C", (0.0, 0.18, -0.253), (0.44, 0.15, 0.075), glow2, 45),
            ("D", (0.0, 0.18, -0.253), (0.44, 0.15, 0.075), glow2, -45),
        ]
    if kind == "chevron":
        return [
            ("A", (-0.12, 0.25, -0.25), (0.46, 0.16, 0.075), glow, 32),
            ("B", (0.12, 0.25, -0.25), (0.46, 0.16, 0.075), glow, -32),
            ("C", (0.0, 0.05, -0.25), (0.17, 0.34, 0.075), glow2, 0),
        ]
    if kind == "bolt":
        return [
            ("A", (-0.08, 0.30, -0.25), (0.17, 0.40, 0.075), glow, 24),
            ("B", (0.02, 0.18, -0.25), (0.34, 0.15, 0.075), glow2, 0),
            ("C", (0.09, 0.04, -0.25), (0.17, 0.40, 0.075), glow, 24),
        ]
    if kind == "crown":
        return [
            ("A", (0.0, 0.06, -0.25), (0.32, 0.32, 0.075), glow2, 45),
            ("B", (0.0, 0.36, -0.25), (0.62, 0.13, 0.075), glow, 0),
            ("C", (-0.26, 0.48, -0.25), (0.13, 0.24, 0.075), glow, 0),
            ("D", (0.0, 0.52, -0.25), (0.13, 0.28, 0.075), glow, 0),
            ("E", (0.26, 0.48, -0.25), (0.13, 0.24, 0.075), glow, 0),
        ]
    if kind == "tower":
        return [
            ("A", (0.0, -0.06, -0.25), (0.50, 0.15, 0.075), glow, 0),
            ("B", (0.0, 0.10, -0.25), (0.38, 0.15, 0.075), glow2, 0),
            ("C", (0.0, 0.26, -0.25), (0.26, 0.15, 0.075), glow, 0),
            ("D", (-0.11, 0.40, -0.25), (0.09, 0.14, 0.075), glow2, 0),
            ("E", (0.11, 0.40, -0.25), (0.09, 0.14, 0.075), glow2, 0),
        ]
    if kind == "gate":
        return [
            ("A", (0.0, 0.12, -0.25), (0.36, 0.36, 0.075), glow, 45),
            ("B", (-0.25, 0.36, -0.25), (0.14, 0.38, 0.075), glow2, 28),
            ("C", (0.25, 0.36, -0.25), (0.14, 0.38, 0.075), glow2, -28),
        ]
    raise ValueError(f"unknown emblem kind '{kind}'")


GLYPH_ORDER = ["A", "B", "C", "D", "E"]


def build_pack(ctx):
    """Build every part of one buried pack into ctx.parts and return the part order in names."""
    spec = ctx.spec
    zone = int(spec.get("zone", 1))
    kind = spec.get("emblem", "star")
    rng = random.Random(zone * 7919 + 13)
    order = []

    def part(name):
        if name not in ctx.parts:
            ctx.parts[name] = PartMesh(name, (0.0, 0.0, 0.0), ctx.pal)
            order.append(name)
        return ctx.parts[name]

    # --- Slab, border and front inset (card-sized, same as the BuriedCard anchor Part) ---
    P = part("Slab")
    P.box((0, 0, 0), (2.0, 2.8, 0.22), "body", bevel=0.16, segs=2)
    P = part("SlabBorder")
    P.box((0, 0, 0.075), (2.10, 2.90, 0.10), "trim", bevel=0.22, segs=2)
    P = part("SlabInset")
    P.box((0, 0, -0.115), (1.62, 2.40, 0.065), "body_light", bevel=0.16, segs=2)
    P = part("TopBand")
    P.box((0, 0.94, -0.135), (1.62, 0.30, 0.06), "accent", bevel=0.36, segs=2)
    P = part("BottomBand")
    P.box((0, -1.02, -0.135), (1.62, 0.20, 0.06), "accent", bevel=0.36, segs=2)

    for i, (sx, sy) in enumerate(((-1, 1), (1, 1), (-1, -1), (1, -1)), start=1):
        P = part(f"Corner_{i}")
        P.sphere((sx * 0.82, sy * 1.20, -0.085), (0.22, 0.22, 0.20), "trim", segs=12, rings=8)

    # --- Zone medal and rank emblem ---
    P = part("EmblemBase")
    P.cyl((0, 0.20, -0.160), (1.04, 1.04), 0.10, "trim", verts=6)
    P = part("EmblemCore")
    P.cyl((0, 0.20, -0.215), (0.80, 0.80), 0.075, "dark", verts=6)
    glyphs = {suffix: (center, size, mat, rot) for suffix, center, size, mat, rot in _glyph_specs(kind, "glow", "glow2")}
    used = [suffix for suffix in GLYPH_ORDER if suffix in glyphs]
    ctx.spec["_glyph_used"] = used
    for suffix in used:
        center, size, mat, rot = glyphs[suffix]
        P = part(f"EmblemGlyph_{suffix}")
        P.box(center, size, mat, bevel=0.36, segs=2, rot=(0, 0, rot))

    # --- Rank pips: zone index 1..6 ---
    pips = max(1, min(RANK_PIP_COUNT, zone))
    for i in range(pips):
        x = (i - (pips - 1) / 2.0) * 0.22
        P = part(f"RankPip_{i + 1}")
        P.box((x, -0.50, -0.165), (0.13, 0.13, 0.075), "glow", bevel=0.28, segs=2, rot=(0, 0, 45))

    # --- Glowing side strips ---
    for side, sx in (("L", -1), ("R", 1)):
        P = part(f"GlowStrip_{side}")
        P.box((sx * 0.745, 0.0, -0.140), (0.065, 2.20, 0.055), "glow", bevel=0.36, segs=2)
    P = part("GlowCrest")
    P.box((0.0, 0.94, -0.172), (0.62, 0.075, 0.05), "glow", bevel=0.36, segs=2)

    # --- Buried foot (sinks below the floor line at local y = -0.7) ---
    P = part("BuriedFoot")
    P.box((0, -1.44, 0.0), (1.70, 0.34, 0.30), "body_dark", bevel=0.20, segs=2)

    # --- Rubble ring around the slab base (ring of 9 chunky stones, radius 2.35..2.95) ---
    stone_mats = ("stone", "stone_dark", "stone_light", "body_dark")
    for i in range(9):
        ang = math.radians(i * 40.0 + 12.0 + rng.uniform(-7.0, 7.0))
        r = 2.35 + rng.uniform(0.0, 0.60)
        w = 0.95 + rng.uniform(0.0, 0.55)
        h = 0.42 + rng.uniform(0.0, 0.32)
        d = 0.72 + rng.uniform(0.0, 0.36)
        cy = -0.58 + rng.uniform(-0.10, 0.12)
        P = part(f"Rubble_{i + 1}")
        P.box((math.cos(ang) * r, cy, math.sin(ang) * r), (w, h, d), stone_mats[i % len(stone_mats)], bevel=0.34, segs=2,
              rot=(rng.uniform(-18, 18), math.degrees(-ang) + rng.uniform(-25, 25), rng.uniform(-16, 16)))

    # --- Three glowing crystal shards wedged in the rubble ring ---
    for i in range(3):
        ang = math.radians(i * 120.0 + 48.0 + rng.uniform(-10.0, 10.0))
        r = 2.18 + rng.uniform(0.0, 0.18)
        h = 0.70 + rng.uniform(0.0, 0.34)
        tilt = 10.0 + rng.uniform(0.0, 14.0)
        P = part(f"Crystal_{i + 1}")
        P.frustum((math.cos(ang) * r, -0.48 + h * 0.42, math.sin(ang) * r), 0.19, 0.025, h,
                  "glow" if i != 1 else "glow2", rot=(-80.0, 0.0, math.degrees(-ang) + tilt), verts=6, smooth=False)

    return order


PACK_GLOW_PARTS = ("EmblemGlyph_", "RankPip_", "GlowStrip_", "GlowCrest", "Crystal_")


def is_glow_part(name):
    return any(name == p or name.startswith(p) for p in PACK_GLOW_PARTS)


def make_pack_ctx(spec):
    return GuardianCtx(spec)
