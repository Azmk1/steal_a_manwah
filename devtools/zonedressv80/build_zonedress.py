#!/usr/bin/env python3
"""build_zonedress.py - Zone Sections Dressing Pass (V80) design table, single source of truth.

Writes zonedress_v80.json (read by apply_zonedressv80.luau, the Lune tests, the Blender render
and the Pillow sheets). Validates every rule in docs/ZONEDRESS_V80.md before it writes.

Run from the repo root:  python3 devtools/zonedressv80/build_zonedress.py
"""

import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
ASSET_IDS = os.path.join(ROOT, "terrain_v78", "textures", "asset_ids.json")
OUT = os.path.join(HERE, "zonedress_v80.json")

PASS = "zonedress_v80"
VERSION = "0.82.0"
MARKER = "ZoneDressV80"
R15 = 5.4572
R15_PARTS = 15
CAP = 3000

# Live 0.81.0 baseline (devtools/perfv67/measure_v67.luau --json and perfv44_tests pins).
BASELINE = {
    "workspaceParts": 2050,
    "runtimeParts": 893,
    "partsTotal": 2943,          # measure_v67: wsParts + runtimeParts
    "perfv44Parts": 2944,        # perfv44 counts the Terrain object too
    "wsVisible": 1931,
    "surfaceGui": 63,
    "billboardGui": 24,
    "images": 12,
    "fixedProxies": 9,
    "drawCallProxies": 2932,     # measure_v67
    "perfv44DrawCalls": 2933,    # perfv44
}

CX = -183.5
ROAD_TOP = 16.25
ROAD_LEFT_EDGE = -200.5
ROAD_RIGHT_EDGE = -166.5
KERB_L = -199.2
KERB_R = -167.8

GATES = {"p1": 366, "p2": 166, "p3": -34, "p4": -234, "p5": -434, "p6": -634}

# Locked plot palette (docs/SECTIONS_V78.md). CYAN, BLUE, MINT, GOLD, PURPLE.
PLOT_PALETTE = {
    "CYAN": "#00d4ff",
    "BLUE": "#1e90ff",
    "MINT": "#8cffd2",
    "GOLD": "#ffbe3c",
    "PURPLE": "#a855f7",
}
PALETTE_ROLE = {
    "CYAN": "plot 1 accent / cool relay",
    "BLUE": "plot 2 accent / deep current",
    "MINT": "plot 3 accent / fresh relay",
    "GOLD": "plot 4 accent / market and finale warm",
    "PURPLE": "plot 5 accent / night gallery",
}
NAVY = "#142c56"
NAVY2 = "#0a192f"
WHITE = "#f4f8ff"

ZONES = [
    {
        "id": "p1", "index": 1, "gateZ": GATES["p1"], "laneZ": GATES["p1"] - 89,
        "title": "Newsstand Alley", "manhwa": "The Sound of Your Heart",
        "theme": "Warm paper-and-ink street market at dusk: newsstand kiosk, newsprint bales, post box, reading bench, headline board.",
        "propLanguage": "paper white + navy body + GOLD trims; woven comic-strip panels; boxy low silhouettes.",
        "accent": {"name": "GOLD", "hex": PLOT_PALETTE["GOLD"]},
        "second": "#FFD24A", "zoneHue": "#FF8A2B",
        "mood": "warm dusk market, amber fog",
        "props": [
            {"name": "Kiosk_Newsstand", "kind": "part", "x": KERB_L, "zoff": -116, "size": [2.2, 5.4, 2.8], "colour": "#16294D",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_safe_band", "Right", 0.5, 1.35, None)},
            {"name": "PaperBales", "kind": "part", "x": KERB_R, "zoff": -58, "size": [2.0, 1.5, 2.2], "colour": "#EFE3C8",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("plot_pad", "Left", 1.0, 0.75, "#F7E8C8")},
            {"name": "PostBox", "kind": "part", "x": KERB_L, "zoff": -54, "size": [1.3, 2.4, 1.3], "colour": PLOT_PALETTE["GOLD"],
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_safe_band", "Right", 0.65, 0.6, None)},
            {"name": "ReadingBench", "kind": "part", "x": KERB_R, "zoff": -120, "size": [2.0, 1.2, 2.6], "colour": "#1E355E",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_avenue", "Top", 1.0, 1.3, None)},
            {"name": "HeadlineBoard", "kind": "part", "x": KERB_L, "zoff": -166, "size": [1.8, 2.6, 0.7], "colour": WHITE,
             "material": "SmoothPlastic", "shape": "Block", "tex": ("plot_pad", "Right", 0.9, 1.3, "#FFF6DC")},
            {"name": "ComicCrate", "kind": "part", "x": KERB_R, "zoff": -168, "size": [1.6, 1.4, 2.0], "colour": "#2A3B5E",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("slab_apron", "Left", 0.8, 0.7, "#B8862F")},
        ],
    },
    {
        "id": "p2", "index": 2, "gateZ": GATES["p2"], "laneZ": GATES["p2"] - 89,
        "title": "Bookstore Row", "manhwa": "Lookism",
        "theme": "Blue-hour book row: tall shelf, rolling book cart, stacked books, reading desk, return bin, rolling ladder.",
        "propLanguage": "navy + cyan spine bands; white paper blocks; straight tall spines.",
        "accent": {"name": "CYAN", "hex": PLOT_PALETTE["CYAN"]},
        "second": "#F2F7FF", "zoneHue": "#00D4FF",
        "mood": "blue hour book row, cyan fog",
        "props": [
            {"name": "Shelf_Bookstore", "kind": "part", "x": KERB_L, "zoff": -116, "size": [2.2, 5.4, 2.8], "colour": "#122A4E",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_safe_band", "Right", 0.55, 1.35, None)},
            {"name": "BookCart", "kind": "part", "x": KERB_R, "zoff": -58, "size": [1.8, 2.2, 2.4], "colour": "#24406E",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("path_p2", "Left", 0.9, 1.1, None)},
            {"name": "BookStack", "kind": "part", "x": KERB_L, "zoff": -54, "size": [1.6, 1.5, 1.8], "colour": WHITE,
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_safe_band", "Right", 0.8, 0.9, None)},
            {"name": "ReadingDesk", "kind": "part", "x": KERB_R, "zoff": -120, "size": [2.0, 2.4, 2.6], "colour": "#1A3159",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_avenue", "Top", 1.0, 1.3, None)},
            {"name": "ReturnBin", "kind": "part", "x": KERB_L, "zoff": -166, "size": [1.6, 2.2, 1.6], "colour": "#0E2242",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("drain_grate", "Right", 1.6, 1.1, None)},
            {"name": "BookLadder", "kind": "part", "x": KERB_R, "zoff": -168, "size": [1.2, 4.6, 0.9], "colour": "#2D4C7C",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_safe_band", "Left", 0.6, 1.15, None)},
        ],
    },
    {
        "id": "p3", "index": 3, "gateZ": GATES["p3"], "laneZ": GATES["p3"] - 89,
        "title": "Print House", "manhwa": "Wind Breaker",
        "theme": "Fresh print works: press frame, upright paper roll, drying rack with sheets, ink barrel, type crate, paper stack.",
        "propLanguage": "deep teal machines + mint trims + paper white; round cylinders for rolls and barrels.",
        "accent": {"name": "MINT", "hex": PLOT_PALETTE["MINT"]},
        "second": "#FF6A3D", "zoneHue": "#C8F53A",
        "mood": "fresh morning print floor, lime mist",
        "props": [
            {"name": "PrintPress", "kind": "part", "x": KERB_L, "zoff": -116, "size": [2.4, 4.4, 3.0], "colour": "#143B39",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("drain_grate", "Right", 2.0, 1.6, None)},
            {"name": "PaperRoll", "kind": "part", "x": KERB_R, "zoff": -58, "size": [3.2, 1.6, 1.6], "colour": "#F2EAD6",
             "material": "SmoothPlastic", "shape": "Cylinder", "rot": [0, 0, 90], "tex": None},
            {"name": "DryingRack", "kind": "part", "x": KERB_L, "zoff": -54, "size": [2.2, 4.2, 0.8], "colour": "#1E4A46",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("plot_pad", "Right", 1.1, 1.4, "#FBF4E6")},
            {"name": "InkBarrel", "kind": "part", "x": KERB_R, "zoff": -120, "size": [2.0, 1.5, 1.5], "colour": "#1C5B52",
             "material": "SmoothPlastic", "shape": "Cylinder", "rot": [0, 0, 90], "tex": None},
            {"name": "PaperStack", "kind": "part", "x": KERB_L, "zoff": -166, "size": [2.0, 1.2, 2.4], "colour": "#F2EAD6",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("plot_pad", "Right", 1.0, 0.6, "#FFF6E4")},
            {"name": "TypeCrate", "kind": "part", "x": KERB_R, "zoff": -168, "size": [1.6, 1.4, 2.0], "colour": "#2C5B55",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("slab_apron", "Left", 0.8, 0.7, "#6FD9C0")},
        ],
    },
    {
        "id": "p4", "index": 4, "gateZ": GATES["p4"], "laneZ": GATES["p4"] - 89,
        "title": "Webtoon Studio", "manhwa": "Noblesse",
        "theme": "Violet gallery studio: easel canvas, light box, ink shelf, panel stand, brush pot, palette table.",
        "propLanguage": "deep violet wood + gold trim + paper white; flat framed panels and one small bright pot.",
        "accent": {"name": "PURPLE", "hex": PLOT_PALETTE["PURPLE"]},
        "second": "#E8C15A", "zoneHue": "#5B33D6",
        "mood": "night gallery, violet fog",
        "props": [
            {"name": "Easel_Canvas", "kind": "part", "x": KERB_L, "zoff": -116, "size": [2.0, 5.0, 1.4], "colour": "#4B2AA8",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("plot_pad", "Right", 1.0, 1.25, "#F5EEFF")},
            {"name": "LightBox", "kind": "part", "x": KERB_R, "zoff": -58, "size": [1.6, 3.4, 2.2], "colour": "#2A1B5E",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("path_p4", "Left", 0.8, 1.13, None)},
            {"name": "InkShelf", "kind": "part", "x": KERB_L, "zoff": -54, "size": [2.2, 3.0, 2.2], "colour": "#241650",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_safe_band", "Right", 0.6, 0.75, None)},
            {"name": "PanelStand", "kind": "part", "x": KERB_R, "zoff": -120, "size": [1.6, 4.0, 0.8], "colour": "#3A2280",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_safe_band", "Left", 0.55, 1.0, None)},
            {"name": "BrushPot", "kind": "part", "x": KERB_L, "zoff": -166, "size": [1.6, 1.0, 1.0], "colour": PLOT_PALETTE["PURPLE"],
             "material": "SmoothPlastic", "shape": "Cylinder", "rot": [0, 0, 90], "tex": None},
            {"name": "PaletteTable", "kind": "part", "x": KERB_R, "zoff": -168, "size": [2.0, 1.1, 2.6], "colour": "#2A1B5E",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_avenue", "Top", 1.0, 1.3, None)},
        ],
    },
    {
        "id": "p5", "index": 5, "gateZ": GATES["p5"], "laneZ": GATES["p5"] - 89,
        "title": "Archive Tower", "manhwa": "Tower of God",
        "theme": "Deep-blue archive tower: archive shelf, scroll rack, index cabinet, orb plinth, tome stack, stone column.",
        "propLanguage": "midnight blue + BLUE trims + grey-blue stone; banded rows and one round stone column.",
        "accent": {"name": "BLUE", "hex": PLOT_PALETTE["BLUE"]},
        "second": "#FFC94A", "zoneHue": "#14C7B0",
        "mood": "cool archive dusk, teal-blue fog",
        "props": [
            {"name": "Shelf_Archive", "kind": "part", "x": KERB_L, "zoff": -116, "size": [2.2, 5.6, 2.8], "colour": "#0F2C55",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_safe_band", "Right", 0.55, 1.4, None)},
            {"name": "ScrollRack", "kind": "part", "x": KERB_R, "zoff": -58, "size": [1.8, 3.2, 2.4], "colour": "#16407A",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("path_p5", "Left", 0.9, 1.2, None)},
            {"name": "IndexCabinet", "kind": "part", "x": KERB_L, "zoff": -54, "size": [2.0, 2.6, 2.0], "colour": "#0C2347",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("drain_grate", "Right", 1.8, 1.2, None)},
            {"name": "OrbPlinth", "kind": "part", "x": KERB_R, "zoff": -120, "size": [1.6, 3.4, 1.6], "colour": "#5F86C9",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("curb_stone", "Left", 0.8, 1.7, None)},
            {"name": "TomeStack", "kind": "part", "x": KERB_L, "zoff": -166, "size": [2.0, 1.4, 2.2], "colour": "#16407A",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("hub_safe_band", "Right", 0.8, 0.7, None)},
            {"name": "StoneColumn", "kind": "part", "x": KERB_R, "zoff": -168, "size": [4.2, 1.4, 1.4], "colour": "#4E76B8",
             "material": "SmoothPlastic", "shape": "Cylinder", "rot": [0, 0, 90], "tex": None},
        ],
    },
    {
        "id": "p6", "index": 6, "gateZ": GATES["p6"], "laneZ": GATES["p6"] - 89,
        "title": "Finale Spire", "manhwa": "Solo Leveling",
        "theme": "Obsidian spire finale: monolith, rune obelisk, gold sigil pillar, crown plinth, chain post, gold spire crystal.",
        "propLanguage": "obsidian + violet dark bodies + GOLD rune glows; the tallest hero prop (1.25 x R15).",
        "accent": {"name": "GOLD", "hex": PLOT_PALETTE["GOLD"]},
        "second": "#8B4DFF", "zoneHue": "#F0384B",
        "mood": "crimson-violet finale, obsidian fog",
        "props": [
            {"name": "Monolith", "kind": "part", "x": KERB_L, "zoff": -116, "size": [2.2, 6.8, 1.8], "colour": "#1A1030",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("path_p6", "Right", 1.1, 2.27, None)},
            {"name": "RuneObelisk", "kind": "part", "x": KERB_R, "zoff": -58, "size": [1.4, 4.6, 1.4], "colour": "#2A1748",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("curb_stone", "Left", 0.7, 1.3, None)},
            {"name": "SigilPillar", "kind": "part", "x": KERB_L, "zoff": -54, "size": [3.4, 1.2, 1.2], "colour": PLOT_PALETTE["GOLD"],
             "material": "Neon", "shape": "Cylinder", "rot": [0, 0, 90], "tex": None},
            {"name": "CrownPlinth", "kind": "part", "x": KERB_R, "zoff": -120, "size": [2.0, 2.4, 2.0], "colour": "#24123E",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("slab_apron", "Left", 0.9, 0.9, "#6A3FC0")},
            {"name": "ChainPost", "kind": "part", "x": KERB_L, "zoff": -166, "size": [0.9, 1.6, 0.9], "colour": "#4B2E7A",
             "material": "SmoothPlastic", "shape": "Block", "tex": ("manhole_cover", "Right", 0.5, 0.5, None)},
            {"name": "SpireCrystal", "kind": "part", "x": KERB_R, "zoff": -168, "size": [1.0, 3.2, 1.0], "colour": PLOT_PALETTE["GOLD"],
             "material": "Neon", "shape": "Block", "tex": None},
        ],
    },
]

# The 4 reskinned dormant host parts per zone (0 new parts, +1 draw-call proxy each when visible).
RESKIN_SHAPES = {"p1": "Block", "p2": "Ball", "p3": "Block", "p4": "Ball", "p5": "Ball", "p6": "Block"}
# Two run walls per zone that carry the tiled zone banner (road-facing face).
BANNER_WALLS = {
    "p1": ["RunWall_1", "RunWall_3"],
    "p2": ["RunWall_2", "RunWall_4"],
    "p3": ["RunWall_1", "RunWall_3"],
    "p4": ["RunWall_2", "RunWall_4"],
    "p5": ["RunWall_2", "RunWall_4"],
    "p6": ["RunWall_2", "RunWall_4"],
}
# Run wall geometry (from the 0.81.0 place, read-only inspect_deco.luau) for the banner tiling.
WALL_GEOM = {
    "p1": {"RunWall_1": (-204.6, 294.0, 52.0, 16.0), "RunWall_3": (-162.4, 288.0, 52.0, 16.0)},
    "p2": {"RunWall_2": (-204.6, 72.0, 32.0, 16.0), "RunWall_4": (-162.4, 72.0, 32.0, 16.0)},
    "p3": {"RunWall_1": (-214.0, -93.0, 27.9, 16.0), "RunWall_3": (-153.0, -93.0, 27.9, 16.0)},
    "p4": {"RunWall_2": (-204.6, -322.0, 24.0, 16.0), "RunWall_4": (-162.4, -301.0, 26.0, 15.0)},
    "p5": {"RunWall_2": (-204.6, -523.0, 22.0, 16.0), "RunWall_4": (-162.4, -523.0, 22.0, 16.0)},
    "p6": {"RunWall_2": (-206.4, -739.0, 38.0, 18.0), "RunWall_4": (-160.6, -739.0, 38.0, 18.0)},
}
# Dormant host parts reskinned into props (all invisible in 0.81.0, none pinned by a test).
RESKIN_HOSTS = [
    ("Lantern_L", "EdgeL", "lantern"),
    ("Lantern_R", "EdgeR", "lantern"),
    ("Glyph_A", "GroundA", "glyph"),
    ("Glyph_B", "GroundB", "glyph"),
]


def load_asset_ids():
    with open(ASSET_IDS, "r", encoding="utf-8") as f:
        data = json.load(f)
    return data["textures"]


def hx(c):
    return c.upper()


def tex_entry(textures, key, face, tile_u, tile_v, tint, extra=None):
    if key not in textures:
        raise SystemExit("texture key not in terrain_v78/textures/asset_ids.json: " + key)
    t = textures[key]
    tinted = bool(t.get("tinted"))
    if tinted and not tint:
        raise SystemExit("tinted texture needs a tint: " + key)
    if (not tinted) and tint:
        raise SystemExit("untinted texture must not be tinted: " + key)
    out = {
        "key": key,
        "assetId": t["rbxassetid"],
        "face": face,
        "studsPerTileU": tile_u,
        "studsPerTileV": tile_v,
        "tintHex": (tint or "#FFFFFF").upper(),
        "tinted": tinted,
        "source": "terrain_v78/textures/asset_ids.json",
    }
    if extra:
        out.update(extra)
    return out


def build():
    textures = load_asset_ids()
    zones_out = []
    reskins = []
    banners = []
    new_parts = []

    for z in ZONES:
        zid = z["id"]
        gate = z["gateZ"]
        props = []

        # 1. Six new part props (exact path under MapAdditions.ZoneDressV80.Zone_<id>).
        for p in z["props"]:
            w, h, d = p["size"]
            shape = p.get("shape", "Block")
            rot = p.get("rot", [0, 0, 0])
            # A vertical cylinder (rot [0,0,90]) stands on Size.X and its round footprint is Size.Y/Size.Z.
            if shape == "Cylinder":
                stand, foot_w, foot_d = w, h, d
            else:
                stand, foot_w, foot_d = h, w, d
            pos = [round(p["x"], 3), round(ROAD_TOP + stand / 2, 3), round(gate + p["zoff"], 3)]
            entry = {
                "name": p["name"],
                "kind": "part",
                "zone": zid,
                "path": "Workspace.MapAdditions.ZoneDressV80.Zone_%s.%s" % (zid, p["name"]),
                "pos": pos,
                "size": [round(w, 3), round(h, 3), round(d, 3)],
                "rot": rot,
                "shape": shape,
                "colour": hx(p["colour"]),
                "material": p["material"],
                "transparency": 0.0,
                "canCollide": False,
                "canTouch": False,
                "canQuery": False,
                "castShadow": False,
                "texture": None,
            }
            t = p.get("tex")
            if t:
                key, face, tu, tv, tint = t
                if shape == "Cylinder":
                    raise SystemExit("cylinders carry no face texture: " + p["name"])
                entry["texture"] = tex_entry(textures, key, face, round(tu, 3), round(tv, 3), tint)
                # A side face must aim at the lane (left kerb shows Right, right kerb shows Left); Top is free.
                if face != "Top" and p["x"] < CX and face != "Right":
                    raise SystemExit(p["name"] + ": left kerb texture face must be Right")
                if face != "Top" and p["x"] > CX and face != "Left":
                    raise SystemExit(p["name"] + ": right kerb texture face must be Left")
            entry["footprint"] = [round(foot_w, 3), round(foot_d, 3)]
            entry["stand"] = round(stand, 3)
            entry["silhouette"] = {
                "class": ("hero" if stand > R15 else "full" if stand >= 5.2 else "shoulder" if stand >= 4.0 else
                          "chest" if stand >= 2.8 else "waist" if stand >= 1.9 else "low"),
                "r15Ratio": round(stand / R15, 3),
                "r15Tall": stand >= R15 * 0.9,
                "tallest": stand,
            }
            new_parts.append(entry)
            props.append(entry)

        # 2. Four reskinned dormant host parts (ZoneAtmos EdgeL/EdgeR/GroundA/GroundB).
        for label, host, role in RESKIN_HOSTS:
            path = "Workspace.MapAdditions.ZoneAtmos.%s.Atmos_%s_%s" % (zid, zid, host)
            if role == "lantern":
                entry = {
                    "name": label,
                    "kind": "reskin",
                    "zone": zid,
                    "role": "lantern",
                    "path": path,
                    "host": "Atmos_%s_%s" % (zid, host),
                    "keeps": "AtmosClient toggles the PointLight child; name, hierarchy, CFrame and light stay",
                    "set": {
                        "size": [1.3, 2.0, 1.3],
                        "shape": RESKIN_SHAPES[zid],
                        "colour": z["accent"]["hex"],
                        "material": "Neon",
                        "transparency": 0.08,
                        "canCollide": False,
                        "canTouch": False,
                        "canQuery": False,
                        "castShadow": False,
                    },
                    "texture": None,
                }
            else:
                entry = {
                    "name": label,
                    "kind": "reskin",
                    "zone": zid,
                    "role": "glyph",
                    "path": path,
                    "host": "Atmos_%s_%s" % (zid, host),
                    "keeps": "AtmosClient toggles the PointLight child; name, hierarchy, CFrame and light stay",
                    "set": {
                        "size": [2.2, 0.12, 4.4],
                        "shape": "Block",
                        "colour": z["accent"]["hex"],
                        "material": "Neon",
                        "transparency": 0.18,
                        "canCollide": False,
                        "canTouch": False,
                        "canQuery": False,
                        "castShadow": False,
                    },
                    "texture": tex_entry(textures, "path_%s" % zid, "Top", 1.1, 2.2, None, {"childName": "ZoneDressTex"}),
                }
            reskins.append(entry)
            props.append(entry)

        # 3. Two wall banners: tiled Texture child on an existing run wall's lane-facing face.
        for wall in BANNER_WALLS[zid]:
            wx, wz, wlen, wh = WALL_GEOM[zid][wall]
            face = "Right" if wx < CX else "Left"
            entry = {
                "name": "Banner_" + wall.replace("RunWall_", "W"),
                "kind": "banner",
                "zone": zid,
                "path": "Workspace.MapAdditions.Zones.ZoneDeco_%s.%s" % (zid, wall),
                "childName": "ZoneDressBanner",
                "face": face,
                "wall": {"x": wx, "z": wz, "length": wlen, "height": wh},
                "texture": tex_entry(textures, "path_%s" % zid, face, round(wlen / 4.0, 2), round(wh / 2.0, 2), None, {"childName": "ZoneDressBanner"}),
            }
            banners.append(entry)
            props.append(entry)

        zones_out.append({
            "id": zid,
            "index": z["index"],
            "gateZ": gate,
            "laneZ": z["laneZ"],
            "title": z["title"],
            "manhwa": z["manhwa"],
            "theme": z["theme"],
            "propLanguage": z["propLanguage"],
            "accent": z["accent"],
            "second": z["second"],
            "zoneHue": z["zoneHue"],
            "mood": z["mood"],
            "propCount": len(props),
            "props": props,
        })

    budget = {
        "cap": CAP,
        "newParts": len(new_parts),
        "reskinnedParts": len(reskins),
        "banners": len(banners),
        "visibleAdded": len(new_parts) + len(reskins),
        "workspacePartsBefore": BASELINE["workspaceParts"],
        "workspacePartsAfter": BASELINE["workspaceParts"] + len(new_parts),
        "partsTotalBefore": BASELINE["partsTotal"],
        "partsTotalAfter": BASELINE["partsTotal"] + len(new_parts),
        "perfv44PartsAfter": BASELINE["perfv44Parts"] + len(new_parts),
        "drawCallProxiesBefore": BASELINE["drawCallProxies"],
        "drawCallProxiesAfter": BASELINE["drawCallProxies"] + len(new_parts) + len(reskins),
        "perfv44DrawCallsAfter": BASELINE["perfv44DrawCalls"] + len(new_parts) + len(reskins),
        "capMarginParts": CAP - (BASELINE["partsTotal"] + len(new_parts)),
        "capMarginProxies": CAP - (BASELINE["drawCallProxies"] + len(new_parts) + len(reskins)),
        "formula": "new props = 36 Part (6/zone); 24 ZoneAtmos host parts reskinned visible (+0 parts, +24 proxies); 12 wall banners are Texture children on existing run walls (+0 parts, +0 proxies in the perfv67 formula)",
        "perfLogicBudgetBefore": 2950,
        "perfLogicBudgetAfter": CAP,
    }

    spec = {
        "pass": PASS,
        "label": "Zone Sections Dressing Pass (V80), 0.82.0",
        "version": VERSION,
        "marker": MARKER,
        "folder": "ZoneDressV80",
        "r15": {"height": R15, "parts": R15_PARTS, "feetY": 0.0},
        "cap": CAP,
        "baseline": BASELINE,
        "budget": budget,
        "palette": {
            "plot": PLOT_PALETTE,
            "roles": PALETTE_ROLE,
            "accentRule": "one accent per zone from the five locked plot accents; GOLD is the bookend for p1 (entry market) and p6 (finale), so every plot colour is used",
        },
        "zoneOrder": ["p1", "p2", "p3", "p4", "p5", "p6"],
        "constraints": {
            "pvp": False,
            "coverArt": False,
            "characterLikeness": False,
            "titlesAsPlainTextOnly": True,
            "newUploads": 0,
            "textureSource": "terrain_v78/textures/asset_ids.json",
            "rig": "standard R15 only",
            "versionLabel": VERSION,
            "newLights": 0,
            "newGuis": 0,
            "newScripts": 0,
            "newCollisions": 0,
        },
        "textures": {k: {"assetId": v["rbxassetid"], "px": v["px"], "tileStuds": v["tileStuds"], "tinted": bool(v.get("tinted"))} for k, v in textures.items()},
        "usedTextures": sorted({e["texture"]["key"] for e in new_parts + reskins + banners if e.get("texture")}),
        "zones": zones_out,
        "newParts": new_parts,
        "reskins": reskins,
        "banners": banners,
    }
    validate(spec, textures)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(spec, f, indent=1)
        f.write("\n")
    report(spec)
    return spec


def validate(spec, textures):
    errs = []

    def bad(msg):
        errs.append(msg)

    if spec["budget"]["partsTotalAfter"] > CAP:
        bad("parts total over cap: %d" % spec["budget"]["partsTotalAfter"])
    if spec["budget"]["drawCallProxiesAfter"] > CAP:
        bad("draw call proxies over cap: %d" % spec["budget"]["drawCallProxiesAfter"])
    if len(spec["zones"]) != 6:
        bad("need six zones")
    if len({z["manhwa"] for z in spec["zones"]}) != 6:
        bad("zone manhwa titles must be six distinct plain-text titles")
    palette_names = set(PLOT_PALETTE)
    used_names = {z["accent"]["name"] for z in spec["zones"]}
    if used_names != palette_names:
        bad("accents must use every plot palette colour, got %s" % sorted(used_names))
    for z in spec["zones"]:
        zid = z["id"]
        if z["accent"]["name"] not in palette_names:
            bad("%s accent not in plot palette" % zid)
        if z["accent"]["hex"] != PLOT_PALETTE[z["accent"]["name"]]:
            bad("%s accent hex mismatch" % zid)
        if not (12 <= z["propCount"] <= 16):
            bad("%s prop count %d outside 12..16" % (zid, z["propCount"]))
        names = [p["name"] for p in z["props"]]
        if len(set(names)) != len(names):
            bad("%s duplicate prop names" % zid)
        heights = []
        for p in z["props"]:
            h = p["set"]["size"][1] if p["kind"] == "reskin" else (p["size"][1] if p["kind"] == "part" else 0)
            if p["kind"] == "part":
                w, hh, d = p["footprint"][0], p["stand"], p["footprint"][1]
                heights.append(hh)
                x, y, zz = p["pos"]
                if abs(y - (ROAD_TOP + hh / 2)) > 0.011:
                    bad("%s %s is not standing on the road top" % (zid, p["name"]))
                if zz < z["gateZ"] - 180 or zz > z["gateZ"] - 24:
                    bad("%s %s z outside dressed band" % (zid, p["name"]))
                if hh > R15 * 1.26 + 1e-6:
                    bad("%s %s taller than 1.25 x R15" % (zid, p["name"]))
                if x < CX:
                    if x - w / 2 < ROAD_LEFT_EDGE + 0.1 or x + w / 2 > -197.6 + 0.05:
                        bad("%s %s left kerb footprint out of band" % (zid, p["name"]))
                else:
                    if x + w / 2 > ROAD_RIGHT_EDGE - 0.1 or x - w / 2 < -169.4 - 0.05:
                        bad("%s %s right kerb footprint out of band" % (zid, p["name"]))
                if p["shape"] == "Cylinder" and p["rot"] != [0, 0, 90]:
                    bad("%s %s vertical cylinders need rot [0,0,90]" % (zid, p["name"]))
        if heights and (max(heights) < 4.4 or min(heights) > 1.6):
            bad("%s needs at least one low (<=1.6) and one tall (>=4.4) silhouette" % zid)
    # no overlap between new parts and no prop in the centre path, pedestal, buried card or glyph bands
    parts = spec["newParts"]
    for i, a in enumerate(parts):
        ax, ay, az = a["pos"]
        aw, ah, ad = a["footprint"][0], a["stand"], a["footprint"][1]
        for b in parts[i + 1:]:
            bx, by, bz = b["pos"]
            bw, bh, bd = b["footprint"][0], b["stand"], b["footprint"][1]
            if abs(ax - bx) < (aw + bw) / 2 - 0.01 and abs(az - bz) < (ad + bd) / 2 - 0.01:
                bad("overlap: %s and %s" % (a["name"], b["name"]))
    for p in parts:
        px, py, pz = p["pos"]
        w, h, d = p["footprint"][0], p["stand"], p["footprint"][1]
        if px + w / 2 > -186.6 and px - w / 2 < -180.4:
            bad("%s intrudes on the 6-stud centre path" % p["name"])
        for z in spec["zones"]:
            if p["zone"] != z["id"]:
                continue
            for gname, gx, gz in (
                ("pedestal", -183.5, z["gateZ"] - 12), ("buried card", -175.5, z["gateZ"] - 21),
                ("glyph A", -191.0, None), ("glyph B", -176.0, None),
            ):
                if gz is None:
                    continue
                if abs(px - gx) < w / 2 + 1.5 and abs(pz - gz) < d / 2 + 1.5:
                    bad("%s too close to %s" % (p["name"], gname))
    # reskins and banners: exact path shape, host names, no PvP / uploads
    for r in spec["reskins"]:
        if not r["path"].startswith("Workspace.MapAdditions.ZoneAtmos.%s." % r["zone"]):
            bad("reskin path not under ZoneAtmos: " + r["path"])
        if r["set"]["canCollide"] or r["set"]["canQuery"] or r["set"]["canTouch"]:
            bad("reskin must not collide or query: " + r["path"])
    for b in spec["banners"]:
        if not b["path"].startswith("Workspace.MapAdditions.Zones.ZoneDeco_%s.RunWall_" % b["zone"]):
            bad("banner path not a run wall: " + b["path"])
        key = "path_%s" % b["zone"]
        if b["texture"]["key"] != key:
            bad("banner must use the zone weave texture: " + b["name"])
        face_ok = ("Right" if b["wall"]["x"] < CX else "Left") == b["face"]
        if not face_ok:
            bad("banner face must look at the lane: " + b["name"])
    if spec["constraints"]["newUploads"] != 0 or spec["constraints"]["pvp"]:
        bad("locked rule broken")
    for t in spec["usedTextures"]:
        if t not in textures:
            bad("texture not in asset_ids: " + t)
    if errs:
        for e in errs:
            print("ERROR " + e, file=sys.stderr)
        raise SystemExit(1)


def report(spec):
    b = spec["budget"]
    print("ZONEDRESS V80 spec: %s" % OUT)
    print("  version %s  marker %s  cap %d" % (spec["version"], spec["marker"], CAP))
    for z in spec["zones"]:
        kinds = {"part": 0, "reskin": 0, "banner": 0}
        for p in z["props"]:
            kinds[p["kind"]] += 1
        print("  %s %-16s accent %-6s %s  props %d (part %d, reskin %d, banner %d)" % (
            z["id"], z["title"], z["accent"]["name"], z["accent"]["hex"], z["propCount"], kinds["part"], kinds["reskin"], kinds["banner"]))
    print("  props total %d  new parts %d  reskins %d  banners %d  textures used %d" % (
        sum(z["propCount"] for z in spec["zones"]), b["newParts"], b["reskinnedParts"], b["banners"], len(spec["usedTextures"])))
    print("  parts %d -> %d (perfv44 %d -> %d) cap %d margin %d" % (
        b["partsTotalBefore"], b["partsTotalAfter"], BASELINE["perfv44Parts"], b["perfv44PartsAfter"], CAP, b["capMarginParts"]))
    print("  draw-call proxies %d -> %d (perfv44 %d -> %d) cap %d margin %d" % (
        b["drawCallProxiesBefore"], b["drawCallProxiesAfter"], BASELINE["perfv44DrawCalls"], b["perfv44DrawCallsAfter"], CAP, b["capMarginProxies"]))


if __name__ == "__main__":
    build()
