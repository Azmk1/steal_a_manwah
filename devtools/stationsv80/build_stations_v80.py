#!/usr/bin/env python3
"""Economy Stations Look Pass (0.80.0 / STATIONS_V80) - spec builder and validator.

Reads : devtools/stationsv80/scene_before.json  (read-only dump of Place1.rbxl at 0.83.0)
        sections_v78/sections_v78.json           (0.78.0 locked anchors, read-only)
Writes: devtools/stationsv80/stations_v80.json   (single source of truth for the apply script + tests)

Every station is defined in world coordinates. Locked 0.78 anchors are never removed, moved or resized.
Run from the REPO ROOT:  python3 devtools/stationsv80/build_stations_v80.py
"""
from __future__ import annotations

import json
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
OUT = HERE / "stations_v80.json"
BEFORE = HERE / "scene_before.json"
SECTIONS = REPO / "sections_v78" / "sections_v78.json"

VERSION = "0.80.0"
MARKER = "StationsV80"
CAP = 3000
RUNTIME_PARTS = 893

# ---------------------------------------------------------------------------- palette (navy glass set)
PALETTE = {
    "navy1": {"hex": "#051428", "rgb": [5, 20, 40], "note": "deep navy glass: screen faces, inset panels, roof slabs"},
    "navy2": {"hex": "#0a1932", "rgb": [10, 25, 50], "note": "main frame: posts, pillars, stall bodies, sign boards"},
    "navy3": {"hex": "#142c56", "rgb": [20, 44, 86], "note": "raised trim: steps, counters, rails, shelf bars (existing navy 3)"},
    "cyan": {"hex": "#00d4ff", "rgb": [0, 212, 255], "note": "edge glow, screen light, lantern caps, frame lines"},
    "blue": {"hex": "#1e90ff", "rgb": [30, 144, 255], "note": "secondary accent: roof trim, rails, belt slats, base band"},
    "ice": {"hex": "#f5faff", "rgb": [245, 250, 255], "note": "orb core highlight only"},
    "gold": {"hex": "#f2b93b", "rgb": [242, 185, 59], "note": "shrine bowl rim and lantern seats, stall goods"},
    "tier_common": {"hex": "#8e98a6", "rgb": [142, 152, 166], "note": "Common tier marker"},
    "tier_rare": {"hex": "#4a8be0", "rgb": [74, 139, 224], "note": "Rare tier marker / belt slats / mart pack box A"},
    "tier_epic": {"hex": "#9b5cf0", "rgb": [155, 92, 240], "note": "Epic tier marker / pad post 2"},
    "tier_legendary": {"hex": "#f2b93b", "rgb": [242, 185, 59], "note": "Legendary tier marker / pad post 3"},
    "tier_mythic": {"hex": "#e0362f", "rgb": [224, 54, 47], "note": "Mythic tier marker (trail rows only)"},
}
NAVY1 = PALETTE["navy1"]["rgb"]
NAVY2 = PALETTE["navy2"]["rgb"]
NAVY3 = PALETTE["navy3"]["rgb"]
CYAN = PALETTE["cyan"]["rgb"]
BLUE = PALETTE["blue"]["rgb"]
ICE = PALETTE["ice"]["rgb"]
GOLD = PALETTE["gold"]["rgb"]
T_RARE = PALETTE["tier_rare"]["rgb"]
T_EPIC = PALETTE["tier_epic"]["rgb"]
T_LEG = PALETTE["tier_legendary"]["rgb"]


def part(name, x, y, z, sx, sy, sz, rgb, material="SmoothPlastic", tr=0.0, collide=False,
         rx=0.0, ry=0.0, rz=0.0, shape="Block", parent=None):
    assert sum(1 for a in (rx, ry, rz) if abs(a) > 1e-6) <= 1, "one axis per part: " + name
    p = {
        "name": name, "x": round(x, 3), "y": round(y, 3), "z": round(z, 3),
        "sx": round(sx, 3), "sy": round(sy, 3), "sz": round(sz, 3),
        "rx": rx, "ry": ry, "rz": rz, "shape": shape,
        "r": rgb[0], "g": rgb[1], "b": rgb[2], "material": material,
        "transparency": tr, "collide": collide,
    }
    if parent:
        p["parent"] = parent
    return p


def cyl(name, x, y, z, height, dia, rgb, material="SmoothPlastic", tr=0.0, collide=False):
    """Flat cylinder: local X (height) is turned vertical by roll 90; diameter = min(Y, Z)."""
    return part(name, x, y, z, height, dia, dia, rgb, material, tr, collide, rz=90, shape="Cylinder")


def shear(parts, anchor, yaw):
    """Rotate local (x, z) parts around the anchor by yaw degrees (0 or -90)."""
    rad = math.radians(yaw)
    c, s = math.cos(rad), math.sin(rad)
    out = []
    for p in parts:
        q = dict(p)
        lx, lz = p["x"], p["z"]
        q["x"] = round(anchor[0] + lx * c + lz * s, 3)
        q["z"] = round(anchor[2] - lx * s + lz * c, 3)
        q["y"] = round(anchor[1] + p["y"], 3)
        q["ry"] = yaw
        out.append(q)
    return out


# ---------------------------------------------------------------------------- 1. Rebirth Altar
def altar():
    """Shrine gate over the locked dais + orb. Ground 16.16, dais centre (72, 700), gate at z 703.3."""
    gx, gz = 72.0, 703.3  # gate centre line
    add = [
        cyl("AltarDaisLow", 72, 16.41, 700, 0.50, 10.60, NAVY2, collide=True),
        cyl("AltarDaisHigh", 72, 17.01, 700, 0.70, 7.40, NAVY3, "Marble", collide=True),
        cyl("AltarStem", 72, 18.335, 700, 1.95, 2.20, NAVY2, collide=True),
        cyl("AltarBowl", 72, 19.54, 700, 0.46, 3.20, NAVY3, "Marble", collide=True),
        cyl("AltarBowlRim", 72, 19.72, 700, 0.09, 3.34, GOLD, "Neon"),
        # shrine gate pillars rise straight from the upper dais top 17.36
        part("ShrinePillarL", 70.5, 21.335, gz, 0.90, 7.95, 0.90, NAVY2, collide=True),
        part("ShrinePillarR", 73.5, 21.335, gz, 0.90, 7.95, 0.90, NAVY2, collide=True),
        part("ShrinePillarGlowL", 70.5, 21.60, gz - 0.50, 0.22, 4.60, 0.10, CYAN, "Neon"),
        part("ShrinePillarGlowR", 73.5, 21.60, gz - 0.50, 0.22, 4.60, 0.10, CYAN, "Neon"),
        # lintel + roof beam (top 25.31..26.15)
        part("ShrineLintel", gx, 25.56, gz, 5.00, 0.50, 0.86, NAVY2, collide=True),
        part("ShrineRoofBeam", gx, 25.98, gz, 6.90, 0.34, 1.40, NAVY1, collide=True),
        part("ShrineRoofGlow", gx, 26.00, gz - 0.74, 6.30, 0.10, 0.10, CYAN, "Neon"),
        # gold seats that carry the 0.78 AltarFlame_L / _R blocks (bottom 26.30)
        part("ShrineLanternSeatL", 70.5, 26.22, gz, 1.15, 0.16, 1.15, GOLD, "Neon"),
        part("ShrineLanternSeatR", 73.5, 26.22, gz, 1.15, 0.16, 1.15, GOLD, "Neon"),
        # approach lanterns flanking the front of the dais
        part("ApproachLanternL", 66.95, 17.26, 695.0, 0.42, 2.20, 0.42, CYAN, "Neon"),
        part("ApproachLanternR", 77.05, 17.26, 695.0, 0.42, 2.20, 0.42, CYAN, "Neon"),
    ]
    # DaisTrimLow / DaisTrimHigh are 0.78 restyled parts (V78Touched): reused as the two neon step rings.
    edits = [
        {"name": "DaisTrimLow", "set": {"x": 72.0, "y": 16.44, "z": 700.0, "sx": 0.10, "sy": 10.72, "sz": 10.72,
                                        "rx": 0.0, "ry": 0.0, "rz": 90.0, "r": CYAN[0], "g": CYAN[1], "b": CYAN[2],
                                        "material": "Neon", "transparency": 0.10, "collide": False}},
        {"name": "DaisTrimHigh", "set": {"x": 72.0, "y": 17.31, "z": 700.0, "sx": 0.10, "sy": 7.56, "sz": 7.56,
                                         "rx": 0.0, "ry": 0.0, "rz": 90.0, "r": BLUE[0], "g": BLUE[1], "b": BLUE[2],
                                         "material": "Neon", "transparency": 0.0, "collide": False}},
    ]
    remove = (["AltarArchL", "AltarArchR", "AltarArchTop", "OrbCore", "PurpleGlowRing", "PurpleRingMask"]
              + ["AltarHalo_%d" % i for i in range(1, 21)]
              + ["PillarCap"] * 4 + ["PillarRuneHigh"] * 4 + ["PillarRuneLow"] * 4 + ["RunePillar"] * 4)
    return add, remove, edits, {"PropReplaced": "true"}


# ---------------------------------------------------------------------------- 2. Helper Stand
def helper_stand():
    """Studio storefront around the locked counter, board and tier orbs. Ground 16.16."""
    add = [
        part("HelpPostL", 37.3, 20.38, 689.0, 0.70, 8.44, 0.70, NAVY2, collide=True),
        part("HelpPostR", 46.7, 20.38, 689.0, 0.70, 8.44, 0.70, NAVY2, collide=True),
        part("HelpRoof", 42.0, 24.72, 690.0, 11.00, 0.50, 4.80, NAVY1, collide=True),
        part("HelpRoofTrim", 42.0, 24.72, 687.57, 11.00, 0.18, 0.14, BLUE, "Neon"),
        part("HelpAwning", 42.0, 23.14, 687.95, 9.60, 0.14, 2.20, NAVY3, collide=True),
    ]
    # CounterTrim / CounterTrimLow are 0.78 restyled parts (V78Touched): kept and repositioned.
    edits = [
        {"name": "CounterTrim", "set": {"x": 42.0, "y": 18.44, "z": 688.65, "sx": 8.44, "sy": 0.14, "sz": 0.10,
                                         "r": BLUE[0], "g": BLUE[1], "b": BLUE[2], "material": "Neon",
                                         "transparency": 0.0, "collide": False}},
        {"name": "CounterTrimLow", "set": {"x": 42.0, "y": 16.28, "z": 688.64, "sx": 8.00, "sy": 0.12, "sz": 0.10,
                                            "r": CYAN[0], "g": CYAN[1], "b": CYAN[2], "material": "Neon",
                                            "transparency": 0.0, "collide": False}},
    ]
    remove = ["HelpPad", "HelpPostL", "HelpPostR", "HelpRoof", "HelpRoofTrim"]
    return add, remove, edits, {"PropReplaced": "true"}


# ---------------------------------------------------------------------------- 3. Treadmill Deck
def treadmill(cx):
    """Gym deck around the locked TreadmillDeck at (cx+14.2, 16.4, 674.75).

    TreadmillDeck is yawed 90 degrees in the place: world 9.0 (X, belt) x 5.2 (Z), top 16.70.
    Ground 16.10. Handrails run along both Z edges (z +- 2.85) on one navy2 post each; the
    console totem stands on the deck's east end with its screen on the west face toward the runner.
    """
    x = cx + 14.2
    z = 674.75
    add = [
        # two wide Rare-blue belt strips across the deck
        part("Slat1", cx + 12.83, 16.73, z, 3.70, 0.06, 1.55, T_RARE, ry=90),
        part("Slat2", cx + 15.57, 16.73, z, 3.70, 0.06, 1.55, T_RARE, ry=90),
        # handrail posts: ground 16.10 to the rail underside 19.18, at the deck mid-length
        part("RailPostL", x, 17.64, z + 2.85, 0.24, 3.08, 0.24, NAVY2, collide=True),
        part("RailPostR", x, 17.64, z - 2.85, 0.24, 3.08, 0.24, NAVY2, collide=True),
        # console totem on the deck's east end; screen centre 4.35 above ground = R15 eye line
        part("Console", cx + 18.20, 18.825, z, 0.62, 4.25, 2.70, NAVY2, collide=True),
        part("ConsoleScreen", cx + 17.88, 20.45, z, 0.08, 0.82, 2.30, CYAN, "Neon"),
    ]
    # SideStripL/R (0.78 restyle, plot accent colour) become the belt edge lines just outside the
    # deck's Z edges; RailL/R become the handrail top bars. SpeedLine1..6 stay as they are.
    edits = [
        {"name": "SideStripL", "set": {"x": round(x, 3), "y": 16.54, "z": z + 2.64, "sx": 8.40, "sy": 0.10, "sz": 0.08,
                                        "ry": 0.0, "transparency": 0.15, "collide": False}},
        {"name": "SideStripR", "set": {"x": round(x, 3), "y": 16.54, "z": z - 2.64, "sx": 8.40, "sy": 0.10, "sz": 0.08,
                                        "ry": 0.0, "transparency": 0.15, "collide": False}},
        {"name": "RailL", "set": {"x": round(x, 3), "y": 19.30, "z": z + 2.85, "sx": 8.60, "sy": 0.24, "sz": 0.24,
                                   "ry": 0.0, "r": NAVY3[0], "g": NAVY3[1], "b": NAVY3[2], "material": "SmoothPlastic",
                                   "transparency": 0.0, "collide": True}},
        {"name": "RailR", "set": {"x": round(x, 3), "y": 19.30, "z": z - 2.85, "sx": 8.60, "sy": 0.24, "sz": 0.24,
                                   "ry": 0.0, "r": NAVY3[0], "g": NAVY3[1], "b": NAVY3[2], "material": "SmoothPlastic",
                                   "transparency": 0.0, "collide": True}},
    ]
    remove = ["Console", "ConsoleScreen", "Slat1", "Slat2", "Slat3", "Slat4"]
    return add, remove, edits, {"PropReplaced": "true"}


# ---------------------------------------------------------------------------- 4. Helper Station
def helper_station(cx):
    """Roof hood over the locked Base + glowing BackPanel. Ground 16.10. Helper feet at y 17.10."""
    x = cx + 16.9
    add = [
        # one navy roof hood seated on the locked BackPanel (top 19.50); top 21.30
        part("BoothHood", x, 20.40, 683.50, 4.60, 1.80, 1.80, NAVY1, collide=True),
    ]
    return add, [], [], {}


# ---------------------------------------------------------------------------- 5. Upgrade Board
def upgrade_board():
    """Manhwa status-window board around the locked slab, post, step and sign anchor. Ground 16.10.

    BoardScreen is 6.20 x 5.50 studs so the PropClient BoardScreenGui canvas (640 x 568 px, fixed
    size) maps 1:1 with no text stretch. The cyan frame hugs the screen; BoardTop / BoardGlow /
    BoardGlow2 are kept 0.78 restyled parts (V78Touched) reshaped around it.
    """
    add = [
        part("BoardScreen", -261.42, 24.85, 656.0, 6.20, 5.50, 0.16, NAVY1, ry=-90),
        part("BoardFrameTop", -261.40, 27.70, 656.0, 0.20, 0.22, 6.44, CYAN, "Neon"),
        # two tall legs flank the screen (screen bottom 22.10, legs top 23.25)
        part("BoardLegL", -262.0, 19.675, 650.9, 1.10, 7.15, 1.00, NAVY2, collide=True),
        part("BoardLegR", -262.0, 19.675, 661.1, 1.10, 7.15, 1.00, NAVY2, collide=True),
    ]
    remove = ["BoardFace"]
    edits = [
        {"name": "BoardTop", "set": {"r": CYAN[0], "g": CYAN[1], "b": CYAN[2], "material": "Neon",
                                      "transparency": 0.0, "collide": False}},
        {"name": "BoardGlow", "set": {"x": -261.40, "y": 24.85, "z": 652.80, "sx": 0.20, "sy": 5.72, "sz": 0.22,
                                       "r": CYAN[0], "g": CYAN[1], "b": CYAN[2], "material": "Neon",
                                       "transparency": 0.0, "collide": False}},
        {"name": "BoardGlow2", "set": {"x": -261.40, "y": 24.85, "z": 659.20, "sx": 0.20, "sy": 5.72, "sz": 0.22,
                                        "r": CYAN[0], "g": CYAN[1], "b": CYAN[2], "material": "Neon",
                                        "transparency": 0.0, "collide": False}},
    ]
    return add, remove, edits, {"PropReplaced": "true"}


# ---------------------------------------------------------------------------- 6. Trails Stop
def trails_stop():
    """Roofed sign post around the locked TrailsStop board at (-203, 19.5, 540). Ground 16.16."""
    add = [
        part("TrailPostL", -203.42, 19.83, 537.50, 0.30, 7.34, 0.30, NAVY2, collide=True),
        part("TrailPostR", -203.42, 19.83, 542.50, 0.30, 7.34, 0.30, NAVY2, collide=True),
        part("TrailRoof", -203.30, 23.65, 540.0, 1.90, 0.30, 6.20, NAVY1, collide=True),
        part("TrailRoofGlow", -202.32, 23.52, 540.0, 0.10, 0.10, 5.60, CYAN, "Neon"),
    ]
    return add, [], [], {}


# ---------------------------------------------------------------------------- 7. Summon Pads
def summon_pads():
    """Tier posts + crowned summon board over the 0.78 SummonPads folder. Ground 16.16."""
    add = [
        part("PadPost1", -315.95, 16.72, 559.2, 0.34, 1.00, 0.34, T_RARE, "Neon"),
        part("PadPost2", -315.95, 16.72, 566.0, 0.34, 1.00, 0.34, T_EPIC, "Neon"),
        part("PadPost3", -315.95, 16.72, 572.8, 0.34, 1.00, 0.34, T_LEG, "Neon"),
        part("SummonCrown", -322.0, 21.75, 566.0, 1.15, 0.50, 10.80, CYAN, "Neon"),
    ]
    return add, [], [], {}


# ---------------------------------------------------------------------------- 8/9. Market stalls
def stall(anchor, yaw, sign_name, goods):
    """Roofed manhwa market stall. Local coords: +X right, +Z back; front = -Z; ground = 16.10."""
    local_edits = {
        "BackPanel": {"x": 0.0, "y": 22.85, "z": 2.45, "sx": 5.40, "sy": 2.10, "sz": 0.16,
                      "r": NAVY2[0], "g": NAVY2[1], "b": NAVY2[2], "material": "SmoothPlastic",
                      "transparency": 0.0, "collide": False},
        "CounterBase": {"x": 0.0, "y": 17.60, "z": -1.60, "sx": 5.90, "sy": 3.00, "sz": 1.50,
                        "r": NAVY2[0], "g": NAVY2[1], "b": NAVY2[2], "material": "SmoothPlastic",
                        "transparency": 0.0, "collide": True},
        "CounterTop": {"x": 0.0, "y": 19.21, "z": -1.60, "sx": 6.30, "sy": 0.22, "sz": 1.85,
                       "r": NAVY3[0], "g": NAVY3[1], "b": NAVY3[2], "material": "SmoothPlastic",
                       "transparency": 0.0, "collide": True},
        "RoofRidge": {"x": 0.0, "y": 24.19, "z": 0.0, "sx": 7.40, "sy": 0.38, "sz": 5.70,
                      "r": NAVY1[0], "g": NAVY1[1], "b": NAVY1[2], "material": "SmoothPlastic",
                      "transparency": 0.0, "collide": True},
    }
    local_new = [
        part("CounterGlow", 0.0, 19.10, -2.49, 5.90, 0.12, 0.08, CYAN, "Neon"),
        part("PostFL", -2.83, 20.05, -2.53, 0.34, 7.90, 0.34, NAVY2, collide=True),
        part("PostFR", 2.83, 20.05, -2.53, 0.34, 7.90, 0.34, NAVY2, collide=True),
        part("RoofTrimFront", 0.0, 24.08, -2.74, 7.00, 0.16, 0.16, CYAN, "Neon"),
    ] + [part(*g) for g in goods]
    for q in local_new:
        q["y"] = round(q["y"] - anchor[1], 3)
    # transform edits into world space (deltas only for pos, yaw added)
    rad = math.radians(yaw)
    c, s = math.cos(rad), math.sin(rad)
    edits = []
    for name, e in local_edits.items():
        lx, lz = e["x"], e["z"]
        edits.append({"name": name, "set": {
            "x": round(anchor[0] + lx * c + lz * s, 3), "y": e["y"], "z": round(anchor[2] - lx * s + lz * c, 3),
            "sx": e["sx"], "sy": e["sy"], "sz": e["sz"],
            "rx": 0.0, "ry": yaw, "rz": 0.0,
            "r": e["r"], "g": e["g"], "b": e["b"], "material": e["material"],
            "transparency": e["transparency"], "collide": e["collide"],
        }})
    add = shear(local_new, anchor, yaw)
    return add, [], edits, {"PropReplaced": "true"}


def mart():
    goods = [
        ("PackBoxA", -1.50, 19.60, -1.60, 0.85, 0.55, 0.50, T_RARE, "SmoothPlastic", 0.0),
    ]
    return stall((-120.0, 16.10, 464.2), 0, "V78MartSign", goods)


def books():
    goods = [
        ("BookStackA", -1.50, 19.43, -1.60, 1.05, 0.22, 0.72, T_RARE, "SmoothPlastic", 0.0),
    ]
    return stall((-212.0, 16.10, 512.0), -90, "V78BookSign", goods)


PLOT_X = [-200.0, -152.0, -104.0, -56.0, -8.0]
S78 = "MapAdditions/SectionsV78/Stations"


def stations():
    out = []

    add, remove, edits, attrs = altar()
    out.append({
        "key": "rebirth_altar", "name": "Rebirth Altar", "family": "Rebirth Altar",
        "home": "MapAdditions/RebirthAltar", "kind": "Model", "ground": 16.16, "copies": 1,
        "companions": [S78 + "/AltarFlames"],
        "locked": ["MapAdditions/RebirthAltar/DaisStep1", "MapAdditions/RebirthAltar/DaisStep2",
                   "MapAdditions/RebirthAltar/CrystalOrb", "MapAdditions/RebirthAltar/AltarSignAnchor",
                   S78 + "/AltarFlames/AltarFlame_L", S78 + "/AltarFlames/AltarFlame_R"],
        "hiddenFromBounds": ["DaisStep1", "DaisStep2", "AltarSignAnchor"],
        "remove": remove, "edits": edits, "add": add, "attrs": attrs,
    })

    add, remove, edits, attrs = helper_stand()
    out.append({
        "key": "helper_stand", "name": "Helper Stand (Studio Assistants)", "family": "Helper Stand",
        "home": "MapAdditions/HelperStand", "kind": "Model", "ground": 16.16, "copies": 1,
        "companions": [S78 + "/HelperBeacon"],
        "locked": ["MapAdditions/HelperStand/Board", "MapAdditions/HelperStand/Counter",
                   "MapAdditions/HelperStand/CounterTop", S78 + "/HelperBeacon/HelperBeacon"],
        "hiddenFromBounds": [],
        "remove": remove, "edits": edits, "add": add, "attrs": attrs,
    })

    for i, cx in enumerate(PLOT_X, start=1):
        add, remove, edits, attrs = treadmill(cx)
        out.append({
            "key": "treadmill_deck_%d" % i, "name": "Treadmill Deck (Plot %d)" % i, "family": "Treadmill Deck",
            "home": "MapAdditions/PlotYard/Plot%d/Treadmill" % i, "kind": "Model", "ground": 16.10, "copies": 1,
            "companions": [],
            "locked": ["MapAdditions/PlotYard/Plot%d/Treadmill/TreadmillDeck" % i],
            "hiddenFromBounds": ["PlateAnchor"],
            "remove": remove, "edits": edits, "add": add, "attrs": attrs,
        })

    for i, cx in enumerate(PLOT_X, start=1):
        add, remove, edits, attrs = helper_station(cx)
        out.append({
            "key": "helper_station_%d" % i, "name": "Helper Station (Plot %d)" % i, "family": "Helper Station",
            "home": "MapAdditions/PlotYard/Plot%d/HelperStation" % i, "kind": "Model", "ground": 16.10, "copies": 1,
            "companions": [],
            "locked": ["MapAdditions/PlotYard/Plot%d/HelperStation/Base" % i,
                       "MapAdditions/PlotYard/Plot%d/HelperStation/BackPanel" % i],
            "hiddenFromBounds": [],
            "remove": remove, "edits": edits, "add": add, "attrs": attrs,
        })

    add, remove, edits, attrs = upgrade_board()
    out.append({
        "key": "upgrade_board", "name": "Upgrade Board", "family": "Upgrade Board",
        "home": "MapAdditions/Yard/Props/UpgradeBoardModel", "kind": "Model", "ground": 16.10, "copies": 1,
        "companions": [S78 + "/BoardFinial"],
        "locked": ["MapAdditions/Yard/Props/UpgradeBoardModel/BoardPost",
                   "MapAdditions/Yard/Props/UpgradeBoardModel/BoardSign",
                   "MapAdditions/Yard/Props/UpgradeBoardModel/BoardSlab",
                   "MapAdditions/Yard/Props/UpgradeBoardModel/BoardStep",
                   S78 + "/BoardFinial/BoardFinial"],
        "hiddenFromBounds": ["BoardSign"],
        "remove": remove, "edits": edits, "add": add, "attrs": attrs,
    })

    add, remove, edits, attrs = trails_stop()
    out.append({
        "key": "trails_stop", "name": "Trails Stop", "family": "Trails Stop",
        "home": "MapAdditions/StationsV80/TrailsStop", "kind": "Model", "ground": 16.16, "copies": 1,
        "companions": [S78 + "/TrailsStop"],
        "locked": [S78 + "/TrailsStop/TrailsStop"],
        "hiddenFromBounds": [],
        "remove": remove, "edits": edits, "add": add, "attrs": attrs,
    })

    add, remove, edits, attrs = summon_pads()
    out.append({
        "key": "summon_pads", "name": "Summon Pads", "family": "Summon Pads",
        "home": "MapAdditions/StationsV80/SummonPads", "kind": "Model", "ground": 16.16, "copies": 1,
        "companions": [S78 + "/SummonPads"],
        "locked": [S78 + "/SummonPads/SummonBoard", S78 + "/SummonPads/SummonPad_1",
                   S78 + "/SummonPads/SummonPad_2", S78 + "/SummonPads/SummonPad_3"],
        "hiddenFromBounds": [],
        "remove": remove, "edits": edits, "add": add, "attrs": attrs,
    })

    add, remove, edits, attrs = mart()
    out.append({
        "key": "market_mart", "name": "Manhwa Mart Stall", "family": "Market Mart",
        "home": "MapAdditions/LaneProps/ManhwaStall_1", "kind": "Model", "ground": 16.10, "copies": 1,
        "companions": [],
        "locked": [],
        "hiddenFromBounds": [],
        "remove": remove, "edits": edits, "add": add, "attrs": attrs,
    })

    add, remove, edits, attrs = books()
    out.append({
        "key": "market_books", "name": "Book Stall", "family": "Book Stall",
        "home": "MapAdditions/LaneProps/ManhwaStall_2", "kind": "Model", "ground": 16.10, "copies": 1,
        "companions": [],
        "locked": [],
        "hiddenFromBounds": [],
        "remove": remove, "edits": edits, "add": add, "attrs": attrs,
    })
    return out


# ---------------------------------------------------------------------------- geometry helpers
def rot_matrix(rx, ry, rz):
    """Roblox CFrame.Angles(x, y, z): Rx * Ry * Rz (degrees), one axis non-zero by construction."""
    ax, ay, az = math.radians(rx), math.radians(ry), math.radians(rz)
    cx, sx = math.cos(ax), math.sin(ax)
    cy, sy = math.cos(ay), math.sin(ay)
    cz, sz = math.cos(az), math.sin(az)
    Rx = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    Ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    Rz = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]

    def mul(A, B):
        return [[sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]

    return mul(mul(Rx, Ry), Rz)


def half_extents(p):
    """Conservative world AABB half extents of a part (cylinder uses min(Y,Z) diameter, X length)."""
    sx, sy, sz = p["sx"] / 2.0, p["sy"] / 2.0, p["sz"] / 2.0
    if p.get("shape") == "Cylinder":
        dia = min(p["sy"], p["sz"]) / 2.0
        sx, sy, sz = p["sx"] / 2.0, dia, dia
    elif p.get("shape") == "Ball":
        d = min(p["sx"], p["sy"], p["sz"]) / 2.0
        sx = sy = sz = d
    # scene_before.json parts carry right/up/look vectors (real CFrame basis); spec parts use rx/ry/rz
    if "look" in p and "right" in p and "up" in p:
        rr, uu, ll = p["right"], p["up"], p["look"]
        h = (sx, sy, sz)
        return tuple(abs(rr[i]) * h[0] + abs(uu[i]) * h[1] + abs(ll[i]) * h[2] for i in range(3))
    R = rot_matrix(p.get("rx", 0.0), p.get("ry", p.get("yaw", 0.0)), p.get("rz", 0.0))
    h = (sx, sy, sz)
    return tuple(abs(R[i][0]) * h[0] + abs(R[i][1]) * h[1] + abs(R[i][2]) * h[2] for i in range(3))


def bounds_of(parts_in, skip_names=()):
    lo = [1e9, 1e9, 1e9]
    hi = [-1e9, -1e9, -1e9]
    n = 0
    for p in parts_in:
        if p["transparency"] >= 1.0 or p["name"] in skip_names:
            continue
        hx, hy, hz = half_extents(p)
        for i, (c, h) in enumerate(zip((p["x"], p["y"], p["z"]), (hx, hy, hz))):
            lo[i] = min(lo[i], c - h)
            hi[i] = max(hi[i], c + h)
        n += 1
    if n == 0:
        return None
    return {"xMin": round(lo[0], 2), "xMax": round(hi[0], 2), "yMin": round(lo[1], 2), "yMax": round(hi[1], 2),
            "zMin": round(lo[2], 2), "zMax": round(hi[2], 2), "w": round(hi[0] - lo[0], 2),
            "h": round(hi[1] - lo[1], 2), "d": round(hi[2] - lo[2], 2), "n": n}


def fmt_stats(b):
    return {"size": [b["w"], b["h"], b["d"]], "top": b["yMax"], "bottom": b["yMin"], "visibleParts": b["n"]}


def main():
    before = json.loads(BEFORE.read_text())["parts"]
    sections = json.loads(SECTIONS.read_text())
    locked = {lp["path"]: lp for lp in sections["locked"]}

    all_paths = []
    for p in before:
        rel = p["path"]
        if rel.startswith("Workspace/"):
            rel = rel[len("Workspace/"):]
        all_paths.append((rel, p))

    def under(prefix):
        return [p for path, p in all_paths if path == prefix or path.startswith(prefix + "/")]

    per_station = []
    total_new = total_removed = total_edited = 0
    new_visible = removed_visible = 0
    for st in stations():
        home = st["home"]
        comps = st["companions"]
        home_before = under(home)
        comp_before = []
        for c in comps:
            comp_before += under(c)
        all_before = home_before + comp_before
        vis_before = [p for p in all_before if p["transparency"] < 1.0]

        # simulate apply
        removed_counts = {}
        for n in st["remove"]:
            removed_counts[n] = removed_counts.get(n, 0) + 1
        remaining = []
        used = {}
        for p in home_before:
            n = p["name"]
            if removed_counts.get(n, 0) > used.get(n, 0):
                used[n] = used.get(n, 0) + 1
                continue
            remaining.append(dict(p))
        if used != removed_counts:
            for n, c in removed_counts.items():
                assert used.get(n, 0) == c, "%s/%s: remove matched %d of %d" % (st["key"], n, used.get(n, 0), c)
        # edits
        for e in st["edits"]:
            hit = [p for p in remaining if p["name"] == e["name"]]
            assert len(hit) == 1, "%s/%s: edit anchor not unique (%d)" % (st["key"], e["name"], len(hit))
            p = hit[0]
            for stale in ("right", "up", "look"):
                p.pop(stale, None)
            s = e["set"]
            for src, dst in (("x", "x"), ("y", "y"), ("z", "z"), ("sx", "sx"), ("sy", "sy"), ("sz", "sz"),
                             ("rx", "rx"), ("ry", "ry"), ("rz", "rz"), ("r", "r"), ("g", "g"), ("b", "b"),
                             ("material", "material"), ("transparency", "transparency"), ("collide", "collide")):
                if src in s:
                    p[dst] = s[src]
        for a in st["add"]:
            ap = dict(a)
            ap.setdefault("rx", 0.0)
            ap.setdefault("ry", 0.0)
            ap.setdefault("rz", 0.0)
            ap.setdefault("transparency", 0.0)
            ap.setdefault("collide", False)
            ap.setdefault("material", "SmoothPlastic")
            ap.setdefault("shape", "Block")
            remaining.append(ap)
        after_home = remaining
        after_all = after_home + [dict(p) for p in comp_before]

        # checks: locked anchors untouched
        for lp in st["locked"]:
            rec = locked.get(lp)
            matches = under(lp)
            part_before = matches[0] if matches else None
            if part_before is None:
                continue  # not a 0.78 locked anchor (e.g. HelperStation Base is locked only by plotmachinesv51)
            # ensure it is not removed
            assert lp.split("/")[-1] not in [r for r in st["remove"]], "%s removes locked %s" % (st["key"], lp)
            if rec:
                assert all(abs(part_before[k] - round(v, 3)) < 0.02 for k, v in zip(("x", "y", "z"), rec["pos"])), lp
                assert all(abs(part_before[k] - round(v, 3)) < 0.02 for k, v in zip(("sx", "sy", "sz"), rec["size"])), lp
        # hidden legacy poles: never edited or removed
        for hn in st["hiddenFromBounds"]:
            assert hn not in st["remove"], "%s removes hidden anchor %s" % (st["key"], hn)
            assert all(e["name"] != hn for e in st["edits"]), "%s edits hidden anchor %s" % (st["key"], hn)

        ground = st["ground"]
        b_before = bounds_of(vis_before, tuple(st["hiddenFromBounds"]))
        # after bounds: skip transparent anchors + hidden legacy poles + locked peak companion if listed
        b_after = bounds_of(after_all, tuple(st["hiddenFromBounds"]))
        b_new = bounds_of(st["add"], ())
        assert b_after is not None and b_new is not None, st["key"]
        assert b_new["yMax"] <= ground + 12.0 + 0.01, "%s new parts too tall: %.2f above ground" % (st["key"], b_new["yMax"] - ground)
        assert max(b_after["w"], b_after["d"]) >= 4.0 and min(b_after["w"], b_after["d"]) >= 1.0, "%s footprint too small" % st["key"]
        assert b_after["yMax"] >= ground + 4.5, "%s silhouette too low" % st["key"]

        st["before"] = {"parts": len(all_before), "visible": len(vis_before), "bounds": fmt_stats(b_before)}
        st["after"] = {"parts": len(after_all), "visible": len([p for p in after_all if p["transparency"] < 1.0]),
                       "bounds": fmt_stats(b_after), "newBounds": fmt_stats(b_new)}
        st["counts"] = {"new": len(st["add"]), "removed": len(st["remove"]), "edited": len(st["edits"]),
                        "kept": len(home_before) - len(st["remove"]), "after": len(after_all),
                        "net": len(after_all) - len(all_before),
                        "maxHeightAboveGround": round(b_after["yMax"] - ground, 2),
                        "newMaxHeightAboveGround": round(b_new["yMax"] - ground, 2)}
        assert len(st["add"]) < 60, "%s adds %d parts (limit 60)" % (st["key"], len(st["add"]))
        per_station.append(st)
        total_new += len(st["add"])
        total_removed += len(st["remove"])
        total_edited += len(st["edits"])
        new_visible += len([a for a in st["add"] if a.get("transparency", 0.0) < 1.0])
        removed_visible += len([p for p in home_before if p["transparency"] < 1.0 and
                                removed_counts.get(p["name"], 0) > 0 and
                                sum(1 for q in home_before if q["name"] == p["name"] and q["transparency"] < 1.0 and removed_counts.get(q["name"], 0) > 0) > 0])

    # precise visible-removed count
    removed_visible = 0
    for st in per_station:
        home = st["home"]
        home_before = under(home)
        vis = [p for p in home_before if p["transparency"] < 1.0]
        rc = {}
        for n in st["remove"]:
            rc[n] = rc.get(n, 0) + 1
        for p in vis:
            if rc.get(p["name"], 0) > 0:
                rc[p["name"]] -= 1
                removed_visible += 1

    # Official 0.83.0 baseline from devtools/perfv67/measure_v67.luau --json (the gate formula).
    ws_parts_before = 2086
    ws_visible_before = 1991
    ws_surface_before = 63
    ws_billboard_before = 24
    ws_images_before = 12
    net = total_new - total_removed
    ws_parts_after = ws_parts_before + net
    ws_visible_after = ws_visible_before - removed_visible + new_visible
    parts_total_before = ws_parts_before + RUNTIME_PARTS
    parts_total_after = ws_parts_after + RUNTIME_PARTS
    proxies_before = ws_visible_before + RUNTIME_PARTS + ws_surface_before + ws_billboard_before + ws_images_before + 9
    proxies_after = ws_visible_after + RUNTIME_PARTS + ws_surface_before + ws_billboard_before + ws_images_before + 9
    assert parts_total_before == 2979 and proxies_before == 2992, "baseline drifted"
    assert parts_total_after <= CAP, "parts cap exceeded: %d" % parts_total_after
    assert proxies_after <= CAP, "proxy cap exceeded: %d" % proxies_after

    budget = {
        "cap": CAP, "runtimeParts": RUNTIME_PARTS,
        "wsPartsBefore": ws_parts_before, "wsPartsAfter": ws_parts_after,
        "partsTotalBefore": parts_total_before, "partsTotalAfter": parts_total_after,
        "wsVisibleBefore": ws_visible_before, "wsVisibleAfter": ws_visible_after,
        "drawCallProxiesBefore": proxies_before, "drawCallProxiesAfter": proxies_after,
        "newParts": total_new, "removedParts": total_removed, "editedParts": total_edited, "netParts": net,
        "newVisibleParts": new_visible, "removedVisibleParts": removed_visible,
        "newSurfaceGuis": 0, "newBillboardGuis": 0, "newAssetIds": 0,
        "headroomParts": CAP - parts_total_after, "headroomProxies": CAP - proxies_after,
    }
    data = {
        "version": VERSION, "marker": MARKER, "pass": "Economy Stations Look Pass (STATIONS_V80)",
        "generatedBy": "devtools/stationsv80/build_stations_v80.py",
        "note": "Before = Place1.rbxl at 0.83.0 (scene_before.json). After = this data applied by apply_stations_v80.luau.",
        "palette": PALETTE, "budget": budget,
        "newContainers": [
            {"path": "MapAdditions/StationsV80", "kind": "Folder"},
            {"path": "MapAdditions/StationsV80/TrailsStop", "kind": "Model"},
            {"path": "MapAdditions/StationsV80/SummonPads", "kind": "Model"},
        ],
        "stations": per_station,
    }
    OUT.write_text(json.dumps(data, indent=1))
    print("wrote", OUT.name, "stations", len(per_station))
    print("budget: wsParts %d -> %d | partsTotal %d -> %d (cap %d, headroom %d)" % (
        ws_parts_before, ws_parts_after, parts_total_before, parts_total_after, CAP, CAP - parts_total_after))
    print("        proxies %d -> %d (cap %d, headroom %d) | new %d removed %d edited %d net %+d" % (
        proxies_before, proxies_after, CAP, CAP - proxies_after, total_new, total_removed, total_edited, net))
    for st in per_station:
        c = st["counts"]
        bs, asz = st["before"]["bounds"]["size"], st["after"]["bounds"]["size"]
        print("  %-20s parts %2d -> %2d (new %2d rem %2d edit %d)  size %.1fx%.1fx%.1f -> %.1fx%.1fx%.1f  top %.2f (new %.2f) ground %.2f" % (
            st["key"], st["before"]["parts"], st["after"]["parts"], c["new"], c["removed"], c["edited"],
            bs[0], bs[1], bs[2], asz[0], asz[1], asz[2], st["after"]["bounds"]["top"], st["after"]["newBounds"]["top"], st["ground"]))


if __name__ == "__main__":
    main()
