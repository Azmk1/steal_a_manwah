#!/usr/bin/env python3
"""build_qctrees.py - QC Trees & Nature V80 (0.82.0) design table and single source of truth.

Run from the repo root:
  python3 devtools/qctreesv80/build_qctrees.py

Reads (read-only):
  devtools/qctreesv80/audit_v80.json              snapshot of every old tree/bush part + anchors
  terrain_v78/textures/asset_ids.json             the only allowed texture pool (no uploads)

Writes:
  devtools/qctreesv80/qctrees_v80.json            spec used by apply_qctreesv80.luau, the tests
                                                  and the renderer

What it builds (stage 1 shapes + stage 2 texture/colour per zone):
  * 4 tree variants (300..900 triangles each, 12..22 studs tall), parts only: Blocks (12 tris)
    and Cylinders (96 tris). No Ball parts (the old 432-triangle spheres are what is being replaced).
  * 3 bush variants, 2 rock variants.
  * 6 zone skins: leaf / accent / blossom / bark / stone colours and one texture per role from the
    terrain_v78 pool. Nothing is uploaded and no asset id is written.
  * Placements at the existing Yard.Trees anchors (12 trees, 14 bushes) + 6 rocks near the removed
    palm anchors. All 251 old parts are removed by exact path; the new set uses fewer parts (net < 0).

Triangle rule (Roblox Part primitives, devforum "BasePart shapes" list):
  Block 12, Cylinder 96 (Ball 432, not used here).

Rotation convention (shared by the Luau builder and the Blender renderer):
  Block:    R = Ry(yaw) @ Rx(pitch) @ Rz(roll)          (degrees)
  Cylinder: axis from `from` to `to`; local X (the cylinder axis) is turned from +Y onto the
            direction by the shortest rotation, after the base Rz(90) that lays X along +Y.
"""

from __future__ import annotations

import json
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
AUDIT = HERE / "audit_v80.json"
ASSET_IDS = REPO / "terrain_v78" / "textures" / "asset_ids.json"
OUT = HERE / "qctrees_v80.json"

VERSION = "0.82.0"
MARKER = "QCTreesV80"
FOLDER = "Workspace.MapAdditions.Yard.Trees"
R15_HEIGHT = 5.4572
R15_WIDTH = 2.0
YARD_Y = 16.1
TRIS = {"Block": 12, "Cylinder": 96}
CAP_PARTS = 3000
RUNTIME_PARTS = 893
REPO_WS_BASELINE = 2050          # Place1.rbxl on main (0.81.0 place; ZoneDressV80 is pending)
ZONEDRESS_NEW_PARTS = 36         # 0.82.0 live place after ZoneDressV80
# perfv44 counts the Terrain object as one saved part; measure_v67 skips it.
PERFV44_EXTRA = 1

TREE_TRI_MIN, TREE_TRI_MAX = 300, 900
TREE_H_MIN, TREE_H_MAX = 12.0, 22.0
BURIAL_MAX = 0.40   # a part may sink up to this many studs into the yard floor (old bushes sank 0.3..0.4)

# ---------------------------------------------------------------------------- zone skins (stage 2)
# Colours follow TERRAIN_V78 zone palettes (docs/TERRAIN_V78.md section 4.2) and the locked GUI
# palette (navy #051428..#0a1932, cyan #00d4ff, blue #1e90ff) stays untouched.
ZONES = [
    {
        "id": "p1", "title": "Newsstand Alley", "manhwa": "The Sound of Your Heart",
        "accent": "#FF8A2B", "second": "#FFD24A",
        "theme": "warm dusk market: burnt-orange and gold autumn canopy, paper blossom, plum-brown bark",
        "skin": {
            "leafDark": "#B85A1E", "leafMid": "#E8842A", "leafLight": "#FFC24A",
            "accent": "#FF8A2B", "blossom": "#FFE9C2",
            "bark": "#6B4128", "barkDark": "#4A2C1B", "stone": "#6E6478", "stoneDark": "#54495E",
            "leafTex": "asphalt_road", "barkTex": "slab_apron", "accentTex": "path_p1",
            "blossomTex": "plot_pad", "stoneTex": "slab_apron", "barkTintHex": "#6B4128",
        },
    },
    {
        "id": "p2", "title": "Bookstore Row", "manhwa": "Lookism",
        "accent": "#00D4FF", "second": "#F2F7FF",
        "theme": "blue-hour book row: deep teal canopy with cyan tips, white blossom, navy-slate bark",
        "skin": {
            "leafDark": "#155A78", "leafMid": "#1F8FB0", "leafLight": "#5AD8F2",
            "accent": "#00D4FF", "blossom": "#F2F7FF",
            "bark": "#2C3D5E", "barkDark": "#1E2B45", "stone": "#56637E", "stoneDark": "#414C64",
            "leafTex": "asphalt_road", "barkTex": "slab_apron", "accentTex": "path_p2",
            "blossomTex": "plot_pad", "stoneTex": "slab_apron", "barkTintHex": "#2C3D5E",
        },
    },
    {
        "id": "p3", "title": "Print House", "manhwa": "Wind Breaker",
        "accent": "#C8F53A", "second": "#FF6A3D",
        "theme": "fresh print floor: lime canopy with coral accents, paper blossom, olive-teal bark",
        "skin": {
            "leafDark": "#2E7A4E", "leafMid": "#5FA83A", "leafLight": "#C8F53A",
            "accent": "#FF6A3D", "blossom": "#F4EAD6",
            "bark": "#46523A", "barkDark": "#2F3927", "stone": "#5E7278", "stoneDark": "#47585D",
            "leafTex": "asphalt_road", "barkTex": "slab_apron", "accentTex": "path_p3",
            "blossomTex": "plot_pad", "stoneTex": "slab_apron", "barkTintHex": "#46523A",
        },
    },
    {
        "id": "p4", "title": "Webtoon Studio", "manhwa": "Noblesse",
        "accent": "#5B33D6", "second": "#E8C15A",
        "theme": "night gallery: violet canopy with lavender tips, paper blossom, deep violet bark",
        "skin": {
            "leafDark": "#3A2288", "leafMid": "#5B33D6", "leafLight": "#A98BFF",
            "accent": "#5B33D6", "blossom": "#F5EEFF",
            "bark": "#35275A", "barkDark": "#231A3D", "stone": "#6A6490", "stoneDark": "#524C74",
            "leafTex": "asphalt_road", "barkTex": "slab_apron", "accentTex": "path_p4",
            "blossomTex": "plot_pad", "stoneTex": "slab_apron", "barkTintHex": "#35275A",
        },
    },
    {
        "id": "p5", "title": "Archive Tower", "manhwa": "Tower of God",
        "accent": "#14C7B0", "second": "#FFC94A",
        "theme": "cool archive dusk: blue-teal canopy with amber blossom, steel-blue stone bark",
        "skin": {
            "leafDark": "#124A7A", "leafMid": "#1B78B8", "leafLight": "#35C8C0",
            "accent": "#FFC94A", "blossom": "#FFE7B0",
            "bark": "#4E6278", "barkDark": "#3A4A5C", "stone": "#5F7A8C", "stoneDark": "#465C6C",
            "leafTex": "asphalt_road", "barkTex": "curb_stone", "accentTex": "path_p5",
            "blossomTex": "plot_pad", "stoneTex": "curb_stone", "barkTintHex": "#FFFFFF",
        },
    },
    {
        "id": "p6", "title": "Finale Spire", "manhwa": "Solo Leveling",
        "accent": "#F0384B", "second": "#8B4DFF",
        "theme": "crimson-violet finale: obsidian-violet canopy with gold ember blossom, black-violet bark",
        "skin": {
            "leafDark": "#241448", "leafMid": "#4A2E9A", "leafLight": "#8B4DFF",
            "accent": "#F0384B", "blossom": "#FFBE3C",
            "bark": "#1A1428", "barkDark": "#120D1C", "stone": "#4F4868", "stoneDark": "#3B3550",
            "leafTex": "asphalt_road", "barkTex": "slab_apron", "accentTex": "path_p6",
            "blossomTex": "plot_pad", "stoneTex": "slab_apron", "barkTintHex": "#1A1428",
        },
    },
]


# ---------------------------------------------------------------------------- variant part helpers
def blk(role, size, at, yaw=0.0, pitch=0.0, roll=0.0, tone=None, tex=True):
    return {"role": role, "shape": "Block", "size": list(size), "at": list(at),
            "yaw": yaw, "pitch": pitch, "roll": roll, "tone": tone, "tex": tex}


def cyl(role, frm, to, dia, tone=None, tex=True):
    return {"role": role, "shape": "Cylinder", "from": list(frm), "to": list(to), "diameter": dia,
            "tone": tone, "tex": tex}


def tree_a():
    """Manhwa Oak: broad layered crown on a two-part trunk with two forked branches."""
    parts = [
        # roots (root flares)
        blk("root", (1.3, 1.0, 3.2), (0.0, 0.85, 1.8), yaw=0, pitch=12),
        blk("root", (1.3, 1.0, 3.2), (1.56, 0.85, -0.9), yaw=120, pitch=12),
        blk("root", (1.3, 1.0, 3.2), (-1.56, 0.85, -0.9), yaw=240, pitch=12),
        # trunk + branches (cylinders carry the triangle count)
        cyl("bark", (0.0, 0.0, 0.0), (0.15, 6.2, 0.05), 2.0),
        cyl("bark", (0.15, 5.8, 0.05), (0.55, 10.2, 0.25), 1.45),
        cyl("bark", (0.30, 8.6, 0.10), (-3.2, 11.0, 1.0), 0.8),
        cyl("bark", (0.40, 8.9, 0.15), (3.5, 11.4, -0.8), 0.75),
        # canopy tier 1 (dark, wide diamond slabs)
        blk("leaf", (6.4, 1.1, 6.0), (-1.2, 11.6, 0.3), yaw=22, roll=4, tone="dark"),
        blk("leaf", (5.4, 1.0, 5.2), (1.8, 11.9, -0.6), yaw=48, roll=-5, tone="dark"),
        # canopy tier 2 (mid)
        blk("leaf", (5.2, 1.2, 4.8), (-0.5, 14.0, 0.6), yaw=10, roll=3, tone="mid"),
        blk("leaf", (4.6, 1.1, 4.4), (2.2, 14.4, 0.8), yaw=35, pitch=6, tone="mid"),
        blk("leaf", (3.8, 1.2, 3.6), (-3.0, 13.4, 1.2), yaw=60, pitch=-8, tone="mid"),
        # canopy tier 3 (light) + accent ribbon + blossom tuft + crown cap
        blk("leaf", (3.8, 1.2, 3.6), (0.2, 16.1, 0.1), yaw=25, roll=5, tone="light"),
        blk("leaf", (3.0, 1.0, 2.8), (1.6, 16.8, -0.8), yaw=55, tone="light"),
        blk("accent", (2.6, 0.9, 2.4), (-1.2, 17.0, 0.9), yaw=40),
        blk("blossom", (1.5, 0.8, 1.5), (3.6, 15.9, 1.0), yaw=30, pitch=15),
        blk("leaf", (2.2, 0.9, 2.0), (0.4, 18.0, 0.0), yaw=18, tone="light"),
    ]
    return {"id": "A", "name": "Manhwa Oak", "kind": "tree",
            "look": "broad layered crown, two-part tapering trunk, two forked branch cylinders, root flares",
            "parts": parts}


def tree_b():
    """Spire Poplar: tall narrow four-tier crown (tallest variant, 21+ studs)."""
    parts = [
        blk("root", (1.1, 0.9, 2.6), (1.21, 0.78, 0.70), yaw=60, pitch=11),
        blk("root", (1.1, 0.9, 2.6), (0.0, 0.78, -1.40), yaw=180, pitch=11),
        blk("root", (1.1, 0.9, 2.6), (-1.21, 0.78, 0.70), yaw=300, pitch=11),
        cyl("bark", (0.0, 0.0, 0.0), (0.10, 8.0, 0.0), 1.75),
        cyl("bark", (0.10, 7.6, 0.0), (0.35, 14.2, 0.1), 1.2),
        cyl("bark", (0.20, 10.4, 0.0), (-2.2, 12.6, 0.6), 0.65),
        cyl("bark", (0.25, 12.0, 0.05), (2.3, 13.8, -0.5), 0.6),
        # narrow tiers
        blk("leaf", (4.8, 1.0, 4.6), (0.1, 13.6, 0.1), yaw=20, tone="dark"),
        blk("leaf", (3.6, 1.0, 3.4), (-1.3, 15.0, 0.6), yaw=44, roll=8, tone="dark"),
        blk("leaf", (4.2, 1.1, 4.0), (0.5, 15.8, -0.2), yaw=8, roll=-4, tone="mid"),
        blk("leaf", (3.4, 1.0, 3.2), (1.4, 16.9, 0.5), yaw=33, pitch=6, tone="mid"),
        blk("leaf", (3.0, 1.0, 2.9), (-0.8, 17.6, 0.4), yaw=58, roll=6, tone="mid"),
        blk("leaf", (2.9, 1.1, 2.7), (0.3, 18.8, -0.2), yaw=15, tone="light"),
        blk("leaf", (2.4, 0.9, 2.2), (0.9, 19.7, 0.3), yaw=40, tone="light"),
        blk("accent", (2.0, 0.8, 1.9), (-0.3, 20.2, 0.2), yaw=27),
        blk("leaf", (1.5, 0.9, 1.4), (0.25, 20.8, 0.0), yaw=12, tone="light"),
    ]
    return {"id": "B", "name": "Spire Poplar", "kind": "tree",
            "look": "tall narrow four-tier spire crown, straight two-part trunk, two short branch cylinders",
            "parts": parts}


def tree_c():
    """Leaning Fork: S-curved trunk with two uneven crowns (shortest tree variant)."""
    parts = [
        blk("root", (1.2, 1.0, 2.8), (0.25, 0.85, 1.50), yaw=30, pitch=12),
        blk("root", (1.2, 1.0, 2.8), (-0.25, 0.85, -1.50), yaw=210, pitch=12),
        cyl("bark", (0.0, 0.0, 0.0), (1.0, 5.2, 0.2), 1.9),
        cyl("bark", (1.0, 4.8, 0.2), (-0.6, 9.0, -0.3), 1.3),
        cyl("bark", (0.2, 7.4, 0.0), (3.6, 9.6, 0.9), 0.8),
        cyl("bark", (-0.4, 8.4, -0.2), (-3.4, 11.0, -0.6), 0.7),
        # left (higher) crown
        blk("leaf", (4.2, 1.0, 3.8), (-2.6, 11.4, -0.4), yaw=25, roll=8, tone="dark"),
        blk("leaf", (3.4, 1.0, 3.2), (-3.6, 12.9, -0.2), yaw=50, roll=-6, tone="mid"),
        blk("leaf", (2.4, 0.9, 2.2), (-2.4, 14.1, -0.5), yaw=18, tone="light"),
        # right crown
        blk("leaf", (3.8, 1.0, 3.6), (3.2, 10.2, 1.2), yaw=12, pitch=8, tone="dark"),
        blk("leaf", (3.0, 1.0, 2.9), (3.8, 11.5, 0.9), yaw=38, pitch=-6, tone="mid"),
        blk("leaf", (2.2, 0.8, 2.0), (3.0, 12.6, 1.0), yaw=62, tone="light"),
        # bridge accent + blossom tuft
        blk("accent", (2.2, 0.8, 2.0), (-1.0, 13.0, -0.2), yaw=30),
        blk("blossom", (1.6, 0.8, 1.5), (0.2, 14.8, -0.6), yaw=20),
    ]
    return {"id": "C", "name": "Leaning Fork", "kind": "tree",
            "look": "S-curved two-part trunk, two forked branch cylinders, two uneven crowns",
            "parts": parts}


def tree_d():
    """Frond Palm: three-part curved trunk with two tiers of long frond blades."""
    parts = [
        blk("root", (1.0, 0.8, 2.4), (1.13, 0.65, 0.41), yaw=70, pitch=10),
        blk("root", (1.0, 0.8, 2.4), (-1.13, 0.65, -0.41), yaw=250, pitch=10),
        cyl("bark", (0.0, 0.0, 0.0), (-0.4, 5.4, 0.2), 1.9),
        cyl("bark", (-0.4, 5.2, 0.2), (0.3, 10.6, 0.5), 1.4),
        cyl("bark", (0.3, 10.4, 0.5), (1.1, 14.8, 0.3), 1.0),
    ]
    crown = (1.1, 14.7, 0.3)
    # lower tier: 4 blades, 26 deg droop; upper tier: 4 blades, 8 deg droop, one accent ribbon
    for k, ang in enumerate((20, 110, 200, 290)):
        a = math.radians(ang)
        r = 3.0
        parts.append(blk("leaf" if k % 2 == 0 else "leaf", (1.9, 0.4, 6.4),
                         (crown[0] + math.sin(a) * r, crown[1] - math.sin(math.radians(26)) * r - 0.25, crown[2] + math.cos(a) * r),
                         yaw=ang, pitch=26, tone="dark" if k % 2 == 0 else "mid"))
    for k, ang in enumerate((65, 155, 245, 335)):
        a = math.radians(ang)
        r = 2.6
        role = "accent" if k == 1 else "leaf"
        parts.append(blk(role, (1.8, 0.4, 6.2),
                         (crown[0] + math.sin(a) * r, crown[1] - math.sin(math.radians(8)) * r + 0.15, crown[2] + math.cos(a) * r),
                         yaw=ang, pitch=8, tone="mid" if k % 2 == 0 else "light"))
    parts.append(blk("leaf", (2.0, 1.0, 2.0), (crown[0], crown[1] + 0.2, crown[2]), yaw=20, tone="dark"))
    parts.append(blk("blossom", (1.4, 0.8, 1.4), (crown[0], crown[1] + 0.9, crown[2]), yaw=45))
    return {"id": "D", "name": "Frond Palm", "kind": "tree",
            "look": "three-part curved trunk, two tiers of four long frond blades (one accent), crown cap + blossom",
            "parts": parts}


def bush_a():
    """Bush A: three-block clump (3 parts)."""
    return {"id": "BA", "name": "Clump Bush", "kind": "bush",
            "look": "wide low base block, one raised crown block, one light side block",
            "parts": [
                blk("leaf", (3.0, 1.3, 2.6), (0.0, 0.85, 0.0), yaw=18, roll=4, tone="dark"),
                blk("leaf", (2.0, 1.1, 1.8), (0.9, 1.35, 0.4), yaw=48, pitch=8, tone="mid"),
                blk("leaf", (1.5, 0.9, 1.4), (-0.8, 1.20, -0.4), yaw=70, roll=-8, tone="light"),
            ]}


def bush_b():
    """Bush B: two-block twin (2 parts)."""
    return {"id": "BB", "name": "Twin Bush", "kind": "bush",
            "look": "tall dark base block and one tilted light block",
            "parts": [
                blk("leaf", (2.8, 1.5, 2.4), (0.0, 0.90, 0.0), yaw=30, roll=5, tone="dark"),
                blk("leaf", (1.9, 1.2, 1.7), (-0.7, 1.40, 0.4), yaw=65, pitch=-10, tone="light"),
            ]}


def bush_c():
    """Bush C: blossom bush (4 parts)."""
    return {"id": "BC", "name": "Blossom Bush", "kind": "bush",
            "look": "three-block leafy base with one textured blossom block on top",
            "parts": [
                blk("leaf", (2.6, 1.2, 2.4), (0.0, 0.75, 0.0), yaw=12, tone="dark"),
                blk("leaf", (1.8, 1.0, 1.6), (0.8, 1.20, 0.3), yaw=40, tone="mid"),
                blk("leaf", (1.3, 0.8, 1.2), (-0.7, 1.10, -0.3), yaw=72, tone="light"),
                blk("blossom", (0.9, 0.7, 0.9), (0.3, 1.75, 0.1), yaw=25),
            ]}


def rock_a():
    """Rock A: boulder pair (2 parts)."""
    return {"id": "RA", "name": "Boulder Pair", "kind": "rock",
            "look": "one tilted main boulder and one small side stone",
            "parts": [
                blk("stone", (2.6, 1.9, 2.2), (0.0, 1.00, 0.0), yaw=24, pitch=8, roll=12, tone="mid"),
                blk("stone", (1.5, 1.1, 1.3), (1.3, 0.55, 0.7), yaw=58, roll=-10, tone="dark"),
            ]}


def rock_b():
    """Rock B: flat slab (1 part)."""
    return {"id": "RB", "name": "Flat Slab", "kind": "rock",
            "look": "one flat tilted slab stone",
            "parts": [
                blk("stone", (2.6, 0.9, 1.9), (0.0, 0.46, 0.0), yaw=30, roll=6, pitch=-6, tone="mid"),
            ]}


TREE_VARIANTS = [tree_a(), tree_b(), tree_c(), tree_d()]
BUSH_VARIANTS = [bush_a(), bush_b(), bush_c()]
ROCK_VARIANTS = [rock_a(), rock_b()]

# ---------------------------------------------------------------------------- placements
# anchor = old prop key in Yard.Trees (table key uses the old numbering: 1-based for palms,
# 18..26 for broadleaf trees, 27..40 for bushes). rocks sit near removed palm anchors.
TREE_PLAN = [
    # (anchor, variant, skin, yaw)
    ("Tree_18", "A", "p1", 0), ("Tree_19", "B", "p2", 35), ("Tree_20", "C", "p3", 70),
    ("Palm_1", "D", "p4", 15), ("Tree_21", "A", "p5", 50), ("Tree_22", "B", "p6", 85),
    ("Tree_23", "C", "p1", 25), ("Palm_7", "D", "p2", 60), ("Tree_24", "A", "p3", 5),
    ("Tree_25", "B", "p4", 40), ("Tree_26", "C", "p5", 75), ("Palm_13", "D", "p6", 20),
]
BUSH_PLAN = [
    ("Bush_27", "BA", "p1", 20), ("Bush_28", "BB", "p2", 55), ("Bush_29", "BC", "p3", 10),
    ("Bush_30", "BA", "p4", 70), ("Bush_31", "BB", "p5", 35), ("Bush_32", "BC", "p6", 0),
    ("Bush_33", "BA", "p1", 45), ("Bush_34", "BB", "p2", 15), ("Bush_35", "BC", "p3", 60),
    ("Bush_36", "BA", "p4", 25), ("Bush_37", "BB", "p5", 5), ("Bush_38", "BC", "p6", 50),
    ("Bush_39", "BA", "p1", 30), ("Bush_40", "BB", "p2", 65),
]
ROCK_PLAN = [
    # (x, z, variant, skin, yaw)
    (-393.0, 476.0, "RA", "p1", 15), (-397.0, 700.0, "RB", "p2", 40),
    (-146.0, 455.0, "RA", "p3", 65), (119.0, 546.0, "RB", "p4", 10),
    (33.0, 745.0, "RA", "p5", 50), (118.0, 752.0, "RB", "p6", 25),
]


# ---------------------------------------------------------------------------- geometry
def rot_y(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]]


def rot_x(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [[1.0, 0.0, 0.0], [0.0, c, -s], [0.0, s, c]]


def rot_z(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [[c, -s, 0.0], [s, c, 0.0], [0.0, 0.0, 1.0]]


def mm(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def mv(m, v):
    return [sum(m[i][k] * v[k] for k in range(3)) for i in range(3)]


def vadd(a, b):
    return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]


def vsub(a, b):
    return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]


def vnorm(v):
    n = math.sqrt(sum(c * c for c in v))
    return [c / n for c in v]


def vcross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def vdot(a, b):
    return sum(a[i] * b[i] for i in range(3))


def rodrigues(axis, angle):
    """Rotation matrix for a unit axis and angle (radians)."""
    x, y, z = axis
    c, s = math.cos(angle), math.sin(angle)
    C = 1.0 - c
    return [
        [c + x * x * C, x * y * C - z * s, x * z * C + y * s],
        [y * x * C + z * s, c + y * y * C, y * z * C - x * s],
        [z * x * C - y * s, z * y * C + x * s, c + z * z * C],
    ]


def cylinder_rotation(frm, to):
    """Same formula as apply_qctreesv80.luau: shortest turn from +Y onto the axis, after Rz(90)."""
    d = vnorm(vsub(to, frm))
    y = [0.0, 1.0, 0.0]
    if abs(d[1] - 1.0) < 1e-9:
        r = [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]
    elif abs(d[1] + 1.0) < 1e-9:
        r = rot_x(180.0)
    else:
        axis = vnorm(vcross(y, d))
        r = rodrigues(axis, math.acos(max(-1.0, min(1.0, vdot(y, d)))))
    return mm(r, rot_z(90.0))


def hex_to_rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


# ---------------------------------------------------------------------------- skin -> part look
def resolve_look(role, tone, skin, texture_meta):
    """Return (colour hex, material, list of textures {key, assetId, face, tint, tileU, tileV})."""
    if role == "leaf":
        col = {"dark": skin["leafDark"], "mid": skin["leafMid"], "light": skin["leafLight"]}[tone or "mid"]
        key = skin["leafTex"]
        return col, "SmoothPlastic", [{"key": key, "face": "Top", "tint": col, "tileU": 2.2, "tileV": 2.2}]
    if role == "accent":
        key = skin["accentTex"]
        return skin["accent"], "SmoothPlastic", [{"key": key, "face": "Top", "tint": "#FFFFFF", "tileU": 2.0, "tileV": 2.0},
                                                 {"key": key, "face": "Front", "tint": "#FFFFFF", "tileU": 2.0, "tileV": 2.0}]
    if role == "blossom":
        key = skin["blossomTex"]
        return skin["blossom"], "SmoothPlastic", [{"key": key, "face": "Top", "tint": skin["blossom"], "tileU": 1.6, "tileV": 1.6}]
    if role == "bark":
        key = skin["barkTex"]
        tint = skin["barkTintHex"]
        return skin["bark"], "SmoothPlastic", [{"key": key, "face": "Front", "tint": tint, "tileU": 1.6, "tileV": 3.2}]
    if role == "root":
        key = "slab_apron"
        return skin["barkDark"], "SmoothPlastic", [{"key": key, "face": "Top", "tint": skin["barkDark"], "tileU": 1.4, "tileV": 1.4}]
    if role == "stone":
        key = skin["stoneTex"]
        col = skin["stoneDark"] if tone == "dark" else skin["stone"]
        tint = "#FFFFFF" if key == "curb_stone" else col
        return col, "Slate", [{"key": key, "face": "Top", "tint": tint, "tileU": 1.8, "tileV": 1.8},
                              {"key": key, "face": "Front", "tint": tint, "tileU": 1.8, "tileV": 1.8}]
    raise ValueError("unknown role " + role)


def world_part(prop_name, variant_part, anchor, prop_yaw, skin, texture_meta, index):
    """Turn a local variant part into a world-space spec part (with textures resolved)."""
    shape = variant_part["shape"]
    colour, material, texs = resolve_look(variant_part["role"], variant_part.get("tone"), skin, texture_meta)
    if not variant_part.get("tex", True):
        texs = []
    for t in texs:
        meta = texture_meta[t["key"]]
        t["assetId"] = "rbxassetid://" + str(meta["assetId"])
        t["tinted"] = bool(meta.get("tinted"))
        assert meta.get("assetId"), "texture has no uploaded id: " + t["key"]
        assert meta.get("state") == "Active", "texture not active: " + t["key"]
    suffix = {
        "root": "Root", "leaf": "Leaf", "accent": "Accent", "blossom": "Blossom",
        "bark": "Bark", "stone": "Stone",
    }[variant_part["role"]]
    name = "%s_%s%d" % (prop_name, suffix, index)
    ry = rot_y(prop_yaw)
    if shape == "Block":
        at = vadd(anchor, mv(ry, variant_part["at"]))
        out = {
            "name": name, "shape": "Block", "role": variant_part["role"], "tone": variant_part.get("tone"),
            "size": [round(v, 4) for v in variant_part["size"]],
            "pos": [round(v, 4) for v in at],
            "yaw": round((variant_part.get("yaw", 0.0) + prop_yaw) % 360.0, 4),
            "pitch": round(variant_part.get("pitch", 0.0), 4),
            "roll": round(variant_part.get("roll", 0.0), 4),
            "colour": colour, "material": material, "textures": texs,
        }
        r = mm(ry, mm(rot_y(variant_part.get("yaw", 0.0)), mm(rot_x(variant_part.get("pitch", 0.0)), rot_z(variant_part.get("roll", 0.0)))))
        out["_rot"] = r
        return out
    if shape == "Cylinder":
        frm = vadd(anchor, mv(ry, variant_part["from"]))
        to = vadd(anchor, mv(ry, variant_part["to"]))
        length = math.sqrt(sum((to[i] - frm[i]) ** 2 for i in range(3)))
        mid = [(frm[i] + to[i]) / 2.0 for i in range(3)]
        out = {
            "name": name, "shape": "Cylinder", "role": variant_part["role"], "tone": variant_part.get("tone"),
            "size": [round(length, 4), round(variant_part["diameter"], 4), round(variant_part["diameter"], 4)],
            "pos": [round(v, 4) for v in mid],
            "from": [round(v, 4) for v in frm], "to": [round(v, 4) for v in to],
            "diameter": variant_part["diameter"],
            "colour": colour, "material": material, "textures": texs,
        }
        out["_rot"] = cylinder_rotation(frm, to)
        return out
    raise ValueError("shape not allowed in the new set: " + shape)


def aabb_of(part):
    """Exact AABB: block corners, or 24 sampled points on each cylinder rim."""
    r = part["_rot"]
    p = part["pos"]
    pts = []
    if part["shape"] == "Block":
        sx, sy, sz = [v / 2.0 for v in part["size"]]
        for dx in (-sx, sx):
            for dy in (-sy, sy):
                for dz in (-sz, sz):
                    pts.append(vadd(p, mv(r, [dx, dy, dz])))
    else:
        half = part["size"][0] / 2.0
        rad = part["diameter"] / 2.0
        for sx in (-half, half):
            for k in range(24):
                a = 2.0 * math.pi * k / 24.0
                pts.append(vadd(p, mv(r, [sx, math.cos(a) * rad, math.sin(a) * rad])))
    xs = [q[0] for q in pts]
    ys = [q[1] for q in pts]
    zs = [q[2] for q in pts]
    return min(xs), min(ys), min(zs), max(xs), max(ys), max(zs)


# ---------------------------------------------------------------------------- build
def main():
    audit = json.loads(AUDIT.read_text())
    assets = json.loads(ASSET_IDS.read_text())["textures"]
    errors = []

    def check(cond, msg):
        if not cond:
            errors.append(msg)

    units = {u["key"]: u for u in audit["yardTrees"]["units"]}
    old_totals = audit["yardTrees"]["totals"]
    zone_by_id = {z["id"]: z for z in ZONES}

    # anchors from the audit: tree/bush anchor = trunk / first bush block position, base y = YARD_Y
    anchors = {}
    for key, u in units.items():
        fam = u["family"]
        if fam == "Tree":
            p = next(q for q in u["parts"] if q["name"].startswith("TreeTrunk_"))
        elif fam == "Palm":
            p = next(q for q in u["parts"] if q["name"].startswith("PalmTrunk_"))
        else:
            p = next(q for q in u["parts"] if q["name"].endswith("_1"))
        anchors[key] = {"x": round(p["pos"][0], 4), "z": round(p["pos"][2], 4),
                        "baseY": YARD_Y, "oldMinY": round(u["minY"], 4), "oldTopY": round(u["topY"], 4),
                        "family": fam}

    # ----- old removals: every one of the 251 old parts, exact paths
    removals = []
    for key, u in units.items():
        for part in u["parts"]:
            removals.append({
                "path": FOLDER + "." + part["name"], "part": part["name"], "anchor": key,
                "family": u["family"], "shape": part["shape"], "tris": part["tris"],
            })
    removals.sort(key=lambda r: r["path"])
    check(len(removals) == 251, "expected 251 old Yard.Trees parts, audit has %d" % len(removals))
    check(old_totals["parts"] == 251 and old_totals["tris"] == 49716,
          "audit totals changed: %s parts / %s tris" % (old_totals["parts"], old_totals["tris"]))

    all_variants = {v["id"]: v for v in TREE_VARIANTS + BUSH_VARIANTS + ROCK_VARIANTS}
    variant_rows = []
    for v in TREE_VARIANTS + BUSH_VARIANTS + ROCK_VARIANTS:
        tris = sum(TRIS[p["shape"]] for p in v["parts"])
        shapes = {}
        for p in v["parts"]:
            shapes[p["shape"]] = shapes.get(p["shape"], 0) + 1
            check(p["shape"] in ("Block", "Cylinder"), "%s: shape %s not allowed" % (v["id"], p["shape"]))
            if p["role"] == "bark":
                check(p["shape"] == "Cylinder", "%s: bark part must be a cylinder" % v["id"])
        row = {"id": v["id"], "name": v["name"], "kind": v["kind"], "look": v["look"],
               "parts": len(v["parts"]), "triangles": tris, "shapes": shapes,
               "texturedParts": sum(1 for p in v["parts"] if p.get("tex", True)),
               "localParts": v["parts"]}
        variant_rows.append(row)
        if v["kind"] == "tree":
            check(TREE_TRI_MIN <= tris <= TREE_TRI_MAX, "%s: %d tris outside %d..%d" % (v["id"], tris, TREE_TRI_MIN, TREE_TRI_MAX))
        elif v["kind"] == "bush":
            check(tris <= 60, "%s: bush %d tris over 60" % (v["id"], tris))
            check(len(v["parts"]) <= 4, "%s: bush %d parts over 4" % (v["id"], len(v["parts"])))
        else:
            check(tris <= 36, "%s: rock %d tris over 36" % (v["id"], tris))
            check(len(v["parts"]) <= 2, "%s: rock %d parts over 2" % (v["id"], len(v["parts"])))
    check(len(TREE_VARIANTS) == 4 and len(BUSH_VARIANTS) == 3 and len(ROCK_VARIANTS) == 2,
          "variant counts must be 4 trees / 3 bushes / 2 rocks")

    # ----- placements -> world props
    props = []
    used_anchors = set()
    prop_names = set()

    def add_prop(kind, variant_id, skin_id, anchor_key, x, z, base_y, yaw, index_label):
        v = all_variants[variant_id]
        skin = zone_by_id[skin_id]["skin"]
        prop_name = index_label
        check(prop_name not in prop_names, "duplicate prop name " + prop_name)
        prop_names.add(prop_name)
        anchor = [x, base_y, z]
        wparts = []
        idx = {}
        for vp in v["parts"]:
            suffix_key = {"root": "Root", "leaf": "Leaf", "accent": "Accent", "blossom": "Blossom", "bark": "Bark", "stone": "Stone"}[vp["role"]]
            idx[suffix_key] = idx.get(suffix_key, 0) + 1
            wp = world_part(prop_name, vp, anchor, yaw, skin, assets, idx[suffix_key])
            wparts.append(wp)
        xs0, ys0, zs0, xs1, ys1, zs1 = 1e9, 1e9, 1e9, -1e9, -1e9, -1e9
        for wp in wparts:
            a = aabb_of(wp)
            xs0, ys0, zs0 = min(xs0, a[0]), min(ys0, a[1]), min(zs0, a[2])
            xs1, ys1, zs1 = max(xs1, a[3]), max(ys1, a[4]), max(zs1, a[5])
            del wp["_rot"]
        h = ys1 - ys0
        row = {
            "name": prop_name, "kind": kind, "variant": variant_id, "variantName": v["name"],
            "skin": skin_id, "anchor": anchor_key,
            "folder": FOLDER + "." + prop_name,
            "x": round(x, 4), "y": round(base_y, 4), "z": round(z, 4), "yaw": yaw,
            "parts": len(wparts), "triangles": sum(TRIS[p["shape"]] for p in wparts),
            "bounds": {"minX": round(xs0, 3), "maxX": round(xs1, 3), "minY": round(ys0, 3), "maxY": round(ys1, 3),
                       "minZ": round(zs0, 3), "maxZ": round(zs1, 3)},
            "width": round(xs1 - xs0, 3), "depth": round(zs1 - zs0, 3), "height": round(h, 3),
            "heightRatio": round(h / R15_HEIGHT, 3),
            "worldParts": wparts,
        }
        props.append(row)
        return row

    for i, (anchor_key, variant_id, skin_id, yaw) in enumerate(TREE_PLAN, start=1):
        a = anchors.get(anchor_key)
        check(a is not None, "tree anchor missing in audit: " + anchor_key)
        check(anchor_key not in used_anchors, "anchor used twice: " + anchor_key)
        used_anchors.add(anchor_key)
        r = add_prop("tree", variant_id, skin_id, anchor_key, a["x"], a["z"], a["baseY"], yaw, "QCTree_%02d" % i)
        check(TREE_H_MIN <= r["height"] <= TREE_H_MAX, "%s: height %.3f outside %.1f..%.1f" % (r["name"], r["height"], TREE_H_MIN, TREE_H_MAX))
        check(a["baseY"] - r["bounds"]["minY"] <= BURIAL_MAX, "%s: buried %.3f studs (max %.2f)" % (r["name"], a["baseY"] - r["bounds"]["minY"], BURIAL_MAX))
        check(r["width"] <= 13.0, "%s: width %.2f over 13 studs" % (r["name"], r["width"]))
        check(a["family"] in ("Tree", "Palm"), "tree anchor %s is a %s" % (anchor_key, a["family"]))
    k = 0
    for i, (anchor_key, variant_id, skin_id, yaw) in enumerate(BUSH_PLAN, start=1):
        a = anchors.get(anchor_key)
        check(a is not None, "bush anchor missing in audit: " + anchor_key)
        check(anchor_key not in used_anchors, "anchor used twice: " + anchor_key)
        used_anchors.add(anchor_key)
        r = add_prop("bush", variant_id, skin_id, anchor_key, a["x"], a["z"], a["baseY"], yaw, "QCBush_%02d" % i)
        check(1.4 <= r["height"] <= 2.6, "%s: bush height %.3f outside 1.4..2.6" % (r["name"], r["height"]))
        check(a["baseY"] - r["bounds"]["minY"] <= BURIAL_MAX, "%s: buried %.3f studs (max %.2f)" % (r["name"], a["baseY"] - r["bounds"]["minY"], BURIAL_MAX))
        check(a["baseY"] - r["bounds"]["maxY"] < 0.0, "%s: below the floor" % r["name"])
        k += 1
    for i, (x, z, variant_id, skin_id, yaw) in enumerate(ROCK_PLAN, start=1):
        # rocks sit near removed palm anchors; make sure they are on the yard floor and inside the walls
        check(-505.0 <= x <= 145.0 and 398.0 <= z <= 770.0, "rock %d outside the yard: %.1f, %.1f" % (i, x, z))
        r = add_prop("rock", variant_id, skin_id, "rock_site_%d" % i, x, z, YARD_Y, yaw, "QCRock_%02d" % i)
        check(0.6 <= r["height"] <= 2.8, "%s: rock height %.3f outside 0.6..2.8" % (r["name"], r["height"]))
        check(YARD_Y - r["bounds"]["minY"] <= BURIAL_MAX, "%s: buried %.3f studs (max %.2f)" % (r["name"], YARD_Y - r["bounds"]["minY"], BURIAL_MAX))

    # every tree anchor kept must be an old tree/palm anchor; removed anchors = the rest
    tree_anchors = [p[0] for p in TREE_PLAN]
    bush_anchors = [p[0] for p in BUSH_PLAN]
    old_tree_keys = sorted(k for k, u in units.items() if u["family"] in ("Tree", "Palm"))
    old_bush_keys = sorted(k for k, u in units.items() if u["family"] == "Bush")
    removed_tree_anchors = [a for a in old_tree_keys if a not in tree_anchors]
    removed_bush_anchors = [a for a in old_bush_keys if a not in bush_anchors]
    check(all(a in old_tree_keys for a in tree_anchors), "a tree plan anchor is not an old tree/palm anchor")
    check(all(a in old_bush_keys for a in bush_anchors), "a bush plan anchor is not an old bush anchor")
    check(len(bush_anchors) == len(old_bush_keys), "every old bush anchor must keep a bush")
    check(len(tree_anchors) == 12, "expected 12 new trees")

    zones_by_skin_count = {z["id"]: 0 for z in ZONES}
    for p in props:
        if p["kind"] == "tree":
            zones_by_skin_count[p["skin"]] += 1
    check(all(v == 2 for v in zones_by_skin_count.values()), "each zone skin needs 2 trees, got %s" % zones_by_skin_count)

    # ----- textures: only keys from asset_ids.json, ids copied, never null, never new
    used_tex = {}
    for p in props:
        for wp in p["worldParts"]:
            for t in wp["textures"]:
                key = t["key"]
                check(key in assets, "texture key not in terrain_v78 pool: " + key)
                meta = assets[key]
                check(t["assetId"] == "rbxassetid://" + str(meta["assetId"]), "asset id mismatch for " + key)
                check(isinstance(meta["assetId"], int) and meta["assetId"] > 0, "bad asset id for " + key)
                check(meta["state"] == "Active", "texture state not Active: " + key)
                check(t["tinted"] == bool(meta.get("tinted")), "tinted flag mismatch for " + key)
                used_tex.setdefault(key, {"key": key, "assetId": str(meta["assetId"]), "rbxassetid": meta["rbxassetid"],
                                          "file": meta["file"], "tinted": bool(meta.get("tinted")),
                                          "uses": 0})
                used_tex[key]["uses"] += 1

    # ----- budget
    old_parts = len(removals)
    old_tris = sum(r["tris"] for r in removals)
    new_parts = sum(p["parts"] for p in props)
    new_tris = sum(p["triangles"] for p in props)
    net_parts = new_parts - old_parts
    net_tris = new_tris - old_tris
    count_old = sum(1 for r in removals if r["family"] == "Palm")
    check(new_parts <= old_parts, "new set adds parts: %d new vs %d old" % (new_parts, old_parts))
    live_ws = REPO_WS_BASELINE + ZONEDRESS_NEW_PARTS
    ws_after_repo = REPO_WS_BASELINE + net_parts
    ws_after_live = live_ws + net_parts
    budget = {
        "oldParts": old_parts, "oldTriangles": old_tris, "newParts": new_parts, "newTriangles": new_tris,
        "netParts": net_parts, "netTriangles": net_tris,
        "trees": sum(1 for p in props if p["kind"] == "tree"),
        "bushes": sum(1 for p in props if p["kind"] == "bush"),
        "rocks": sum(1 for p in props if p["kind"] == "rock"),
        "treeParts": sum(p["parts"] for p in props if p["kind"] == "tree"),
        "bushParts": sum(p["parts"] for p in props if p["kind"] == "bush"),
        "rockParts": sum(p["parts"] for p in props if p["kind"] == "rock"),
        "treeTriangles": sum(p["triangles"] for p in props if p["kind"] == "tree"),
        "bushTriangles": sum(p["triangles"] for p in props if p["kind"] == "bush"),
        "rockTriangles": sum(p["triangles"] for p in props if p["kind"] == "rock"),
        "workspacePartsBeforeRepo": REPO_WS_BASELINE, "workspacePartsAfterRepo": ws_after_repo,
        "workspacePartsBeforeLive": live_ws, "workspacePartsAfterLive": ws_after_live,
        "runtimeParts": RUNTIME_PARTS,
        "partsTotalBeforeRepo": REPO_WS_BASELINE + RUNTIME_PARTS,
        "partsTotalAfterRepo": ws_after_repo + RUNTIME_PARTS,
        "partsTotalBeforeLive": live_ws + RUNTIME_PARTS,
        "partsTotalAfterLive": ws_after_live + RUNTIME_PARTS,
        "perfv44BeforeLive": live_ws + RUNTIME_PARTS + PERFV44_EXTRA,
        "perfv44AfterLive": ws_after_live + RUNTIME_PARTS + PERFV44_EXTRA,
        "cap": CAP_PARTS,
        "marginAfterLive": CAP_PARTS - (ws_after_live + RUNTIME_PARTS),
        "marginAfterLivePerfv44": CAP_PARTS - (ws_after_live + RUNTIME_PARTS + PERFV44_EXTRA),
        "textureChildren": sum(len(wp["textures"]) for p in props for wp in p["worldParts"]),
        "removedPalmAnchors": [a for a in removed_tree_anchors if a.startswith("Palm_")],
        "removedTreeAnchors": [a for a in removed_tree_anchors if a.startswith("Tree_")],
        "keptTreeAnchors": tree_anchors,
        "keptBushAnchors": bush_anchors,
    }
    check(budget["partsTotalAfterLive"] <= CAP_PARTS, "live parts total over cap")
    check(budget["perfv44AfterLive"] <= CAP_PARTS, "perfv44 parts total over cap")
    check(old_parts - count_old > 0, "palm removal accounting broken")

    if errors:
        print("BUILD FAILED: %d error(s)" % len(errors))
        for e in errors:
            print("  - " + e)
        raise SystemExit(1)

    spec = {
        "schema": 1, "pass": "QC Trees & Nature V80", "version": VERSION, "marker": MARKER,
        "folder": FOLDER, "game": "Steal a Manhwa Pack",
        "r15": {"height": R15_HEIGHT, "shoulderWidth": R15_WIDTH},
        "triRule": TRIS,
        "limits": {"treeTriangles": [TREE_TRI_MIN, TREE_TRI_MAX], "treeHeight": [TREE_H_MIN, TREE_H_MAX],
                   "bushTriangles": 60, "rockTriangles": 36},
        "zones": ZONES,
        "variants": variant_rows,
        "placements": {"trees": [p["name"] for p in props if p["kind"] == "tree"],
                       "bushes": [p["name"] for p in props if p["kind"] == "bush"],
                       "rocks": [p["name"] for p in props if p["kind"] == "rock"]},
        "props": props,
        "removals": removals,
        "uniqueTextures": sorted(used_tex.values(), key=lambda t: t["key"]),
        "budget": budget,
        "rules": {
            "partsOnly": True, "shapesAllowed": ["Block", "Cylinder"], "ballPartsUsed": 0,
            "noUploads": True, "noNewAssetIds": True, "noOverwriteAssetIds": True,
            "swapByExactPath": True, "idempotentMarker": "%s on Workspace.MapAdditions.Yard.Trees" % MARKER,
            "r15RigsOnly": True, "titlesPlainTextOnly": True, "freePacksOnly": True, "noPvp": True,
            "navyGlassPaletteUntouched": True, "placeNotEditedByThisPass": True,
        },
    }
    OUT.write_text(json.dumps(spec, indent=1, sort_keys=False) + "\n")

    print("QC TREES V80 build OK -> %s" % OUT.relative_to(REPO))
    for v in variant_rows:
        print("  %-3s %-14s %-5s parts=%2d tris=%3d shapes=%s textured=%d" % (
            v["id"], v["name"], v["kind"], v["parts"], v["triangles"], v["shapes"], v["texturedParts"]))
    print("  trees : %d props, %d parts, %d tris (H %.2f..%.2f studs = %.2f..%.2f x R15)" % (
        budget["trees"], budget["treeParts"], budget["treeTriangles"],
        min(p["height"] for p in props if p["kind"] == "tree"), max(p["height"] for p in props if p["kind"] == "tree"),
        min(p["heightRatio"] for p in props if p["kind"] == "tree"), max(p["heightRatio"] for p in props if p["kind"] == "tree")))
    print("  bushes: %d props, %d parts, %d tris" % (budget["bushes"], budget["bushParts"], budget["bushTriangles"]))
    print("  rocks : %d props, %d parts, %d tris" % (budget["rocks"], budget["rockParts"], budget["rockTriangles"]))
    print("  swap  : old %d parts / %d tris -> new %d parts / %d tris (net %+d parts, %+d tris)" % (
        old_parts, old_tris, new_parts, new_tris, net_parts, net_tris))
    print("  budget: workspace %d -> %d (repo) | %d -> %d (live), total %d -> %d / %d, perfv44 %d -> %d / %d" % (
        budget["workspacePartsBeforeRepo"], budget["workspacePartsAfterRepo"],
        budget["workspacePartsBeforeLive"], budget["workspacePartsAfterLive"],
        budget["partsTotalBeforeLive"], budget["partsTotalAfterLive"], CAP_PARTS,
        budget["perfv44BeforeLive"], budget["perfv44AfterLive"], CAP_PARTS))
    print("  textures: %d used (%s), %d Texture children, 0 uploads" % (
        len(used_tex), ", ".join(sorted(used_tex)), budget["textureChildren"]))
    print("  removed anchors: %d trees (%d palms, %d broadleaf) -> %s" % (
        len(removed_tree_anchors), len(budget["removedPalmAnchors"]), len(budget["removedTreeAnchors"]),
        ", ".join(removed_tree_anchors)))


if __name__ == "__main__":
    main()
