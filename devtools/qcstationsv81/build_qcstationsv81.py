#!/usr/bin/env python3
"""build_qcstationsv81.py - single source of truth for the Stations and Signs QC pass V81.

Reads devtools/qcstationsv81/audit_v81.json (read-only dump of Place1.rbxl) and writes
devtools/qcstationsv81/qcstations_v81.json with:
  * stage1 : anchor / surface / proportion edits (position and size only; 0 parts added or removed)
             plus one script edit block for PlotMachineLogic.Layout (FloorY and helper station Y)
  * stage2 : look edits (colour and material only) plus new trim / sign-frame parts on the
             existing stations and signs (0 new textures, 0 asset ids, 0 scripts)
  * stage3 : stretch plan only (text and icon polish, merge candidates) - NOT applied by this pass
  * budget : before / after counts checked against the 3,000 cap

Run from the repo root:  python3 devtools/qcstationsv81/build_qcstationsv81.py
"""
from __future__ import annotations

import json
import os
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
AUDIT_PATH = os.path.join(HERE, "audit_v81.json")
OUT_PATH = os.path.join(HERE, "qcstations_v81.json")

R15_HEIGHT = 5.4572
NAVY1, NAVY2, NAVY3 = [5, 20, 40], [10, 25, 50], [20, 44, 86]
CYAN, BLUE, GOLD = [0, 212, 255], [30, 144, 255], [242, 185, 59]
PALETTE = {"navy1": NAVY1, "navy2": NAVY2, "navy3": NAVY3, "cyan": CYAN, "blue": BLUE, "gold": GOLD}

PLOTS = [(1, -200.0), (2, -152.0), (3, -104.0), (4, -56.0), (5, -8.0)]
GATES = [
    (1, "ZoneGate_1_The_Sound_of_Your_Heart", 366.0),
    (2, "ZoneGate_2_Lookism", 166.0),
    (3, "ZoneGate_3_Wind_Breaker", -34.0),
    (4, "ZoneGate_4_Noblesse", -234.0),
    (5, "ZoneGate_5_Tower_of_God", -434.0),
    (6, "ZoneGate_6_Solo_Leveling", -634.0),
]

WS = "Workspace.MapAdditions."
HELPER = WS + "HelperStand"
ALTAR = WS + "RebirthAltar"
UPGRADE = WS + "Yard.Props.UpgradeBoardModel"
STATIONS = WS + "SectionsV78.Stations"
GATES_ROOT = WS + "Gates."
PLOT_ROOT = WS + "PlotYard.Plot"
ZONES = WS + "Zones"
DIVIDERS = WS + "SectionsV78.PlotRow.PlotDividers"
SPAWN_FRAME = WS + "SectionsV78.SafeZone.SpawnFrame"

# Ground / surface tops measured in Place1.rbxl.
GROUND = {
    "helper_stand": 16.16,   # PaveServicePlaza top
    "rebirth_altar": 16.16,  # PaveServicePlaza top; dais top 16.76
    "upgrade_board": 16.16,  # PaveBoardPad top
    "plot_pad": 16.60,       # PlotYard.PlotN.Pad top (16.10 + 0.50)
    "yard_floor": 16.10,     # YardFloor top behind the plots, under the plot board
    "gate_posts": 16.20,     # Ground_pN_Base top
    "gate_road": 16.22,      # Ground_pN_Road top
    "spawn": 16.16,          # PaveSpawnPlaza top
    "zone_road": 16.22,      # Ground_pN_Road top under the zone signs
}


ADDS = []


def r3(v):
    return round(float(v) + 0.0, 4)


def s1(path, pos=None, size=None, why="", family="", obj=""):
    e = {"path": path, "family": family, "object": obj, "why": why}
    if pos is not None:
        e["pos"] = [r3(x) for x in pos]
    if size is not None:
        e["size"] = [r3(x) for x in size]
    return e


def s2e(path, rgb=None, material=None, why="", family="", obj=""):
    e = {"path": path, "family": family, "object": obj, "why": why}
    if rgb is not None:
        e["rgb"] = rgb
    if material is not None:
        e["material"] = material
    return e


def add(parent, name, pos, size, rgb, material, family, role, why, shape="Block", collide=False, rot=None):
    a = {
        "parent": parent,
        "name": name,
        "shape": shape,
        "pos": [r3(x) for x in pos],
        "size": [r3(x) for x in size],
        "rgb": rgb,
        "material": material,
        "transparency": 0.0,
        "collide": collide,
        "query": collide,
        "touch": collide,
        "family": family,
        "role": role,
        "why": why,
    }
    if rot:
        a["rot"] = rot
    ADDS.append(a)
    return a


def build():
    with open(AUDIT_PATH, "r", encoding="utf-8") as f:
        audit = json.load(f)
    parts = {it["path"]: it for it in audit["items"] if it.get("isPart")}

    def expect(path):
        if path not in parts:
            raise SystemExit(f"audit does not contain part {path}")
        return parts[path]

    stage1, stage2 = [], []
    del ADDS[:]
    adds = ADDS

    def add_s1(path, pos=None, size=None, why="", family="", obj=""):
        expect(path)
        stage1.append(s1(path, pos, size, why, family, obj))

    def add_s2(path, rgb=None, material=None, why="", family="", obj=""):
        expect(path)
        stage2.append(s2e(path, rgb, material, why, family, obj))

    # ============================================================ 1. Helper stand
    fam = "helper_stand"
    g = GROUND["helper_stand"]
    cnt_top = g + 2.40                      # Counter 16.16..18.56
    ct_y, ct_h = cnt_top + 0.125, 0.25      # CounterTop 18.56..18.81
    ct_top = ct_y + ct_h / 2
    bd_h = 4.20                             # Board 7.40 x 4.20 x 0.40
    bd_y = ct_top + bd_h / 2
    bd_top = bd_y + bd_h / 2                # 23.01
    bc_h = 0.70
    bc_y = bd_top + bc_h / 2
    roof_h = 0.35
    roof_y = bd_top + bc_h + roof_h / 2     # roof bottom 23.71
    post_h = (roof_y - roof_h / 2) - g
    add_s1(HELPER + ".Board", pos=[42, bd_y, 690.9],
           why="Board bottom floated 0.015 above the CounterTop top; seat it on 18.81 (top 23.01)", family=fam, obj="helper_stand")
    add_s1(STATIONS + ".HelperBeacon.HelperBeacon", pos=[42, bc_y, 690.9], size=[7.4, bc_h, 0.5],
           why="HelperBeacon floated at 24.70..25.40 in mid air over nothing; re-seat it as a lit crown 0.70 tall on the Board top 23.01, 7.40 wide to match the Board, z back to the Board plane", family=fam, obj="helper_stand")
    add_s2(HELPER + ".Counter", rgb=NAVY2, why="Counter body to navy2 so the navy3 top reads as a raised trim", family=fam, obj="helper_stand")
    add_s2(HELPER + ".CounterTop", rgb=NAVY3, why="ice-white CounterTop (#eef4fc) is outside the navy glass palette; use navy3 raised trim", family=fam, obj="helper_stand")
    add(HELPER, "QcS2_StandPostL", [38.1, g + post_h / 2, 691.3], [0.4, post_h, 0.4], NAVY2, "SmoothPlastic", fam,
        "stand post", "canopy post from ground 16.16 to roof bottom 23.71, behind the Board")
    add(HELPER, "QcS2_StandPostR", [45.9, g + post_h / 2, 691.3], [0.4, post_h, 0.4], NAVY2, "SmoothPlastic", fam,
        "stand post", "canopy post from ground 16.16 to roof bottom 23.71, behind the Board")
    add(HELPER, "QcS2_StandRoof", [42, roof_y, 689.9], [8.6, roof_h, 3.4], NAVY1, "SmoothPlastic", fam,
        "stand roof", "flat navy1 canopy on the two posts; bottom sits on the posts and the beacon crown")
    add(HELPER, "QcS2_StandRoofTrim", [42, roof_y - 0.105, 688.14], [8.6, 0.12, 0.12], CYAN, "Neon", fam,
        "roof trim", "cyan front lip under the roof front edge (roof face z 688.20)")
    fr_y, fr_h = bd_y, bd_h
    add(HELPER, "QcS2_StandFrameL", [38.2, fr_y, 690.9], [0.18, fr_h, 0.5], NAVY3, "SmoothPlastic", fam,
        "board frame", "navy3 frame bar on the left edge of the 7.40 x 4.20 Board")
    add(HELPER, "QcS2_StandFrameR", [45.8, fr_y, 690.9], [0.18, fr_h, 0.5], NAVY3, "SmoothPlastic", fam,
        "board frame", "navy3 frame bar on the right edge of the Board")
    add(HELPER, "QcS2_StandFrameTop", [42, bd_top - 0.09, 690.9], [7.78, 0.18, 0.5], CYAN, "Neon", fam,
        "board frame", "cyan neon top bar of the Board frame, flush with the Board top")
    add(HELPER, "QcS2_StandFrameBottom", [42, ct_top + 0.09, 690.9], [7.78, 0.18, 0.5], NAVY3, "SmoothPlastic", fam,
        "board frame", "navy3 sill bar of the Board frame, seated on the CounterTop top 18.81")

    # ============================================================ 2. Rebirth altar + sign
    fam = "rebirth_altar"
    dais_y, dais_h = 16.46, 0.60
    dais_top = dais_y + dais_h / 2          # 16.76
    bowl_h = 0.46
    bowl_y = dais_top + bowl_h / 2          # 16.99
    bowl_top = bowl_y + bowl_h / 2          # 17.22
    orb_s = 1.50
    orb_y = bowl_top + 0.25 + orb_s / 2     # 18.22, hovers 0.25 above the bowl
    add_s1(ALTAR + ".DaisStep1", size=[0.60, 10.0, 10.0],
           why="DaisStep1 is a Cylinder whose axis is turned vertical (Roll 90, same as AltarBowl) but its Size is still 10 x 0.6 x 10 from the v78 section: the 10-stud length stands upright as a 10-tall, 0.6-thick blade from 11.46 to 21.46 that slices through the Bowl and the Orb. Swap to 0.6 x 10 x 10 = the flat round 10-diameter, 0.6-thick dais (16.16..16.76) the section doc describes", family=fam, obj="rebirth_altar")
    add_s1(ALTAR + ".AltarBowl", pos=[72, bowl_y, 700],
           why="AltarBowl floated at 19.31..19.77, 2.55 above the DaisStep1 top 16.76; seat it on the dais", family=fam, obj="rebirth_altar")
    add_s1(ALTAR + ".CrystalOrb", pos=[72, orb_y, 700],
           why="CrystalOrb floated at 20.65..22.15, 0.88 above the bowl; hover it 0.25 above the seated bowl (orb centre 18.22, eye line)", family=fam, obj="rebirth_altar")
    for side, fx in (("L", 70.5), ("R", 73.5)):
        add_s1(STATIONS + f".AltarFlames.AltarFlame_{side}", pos=[fx, dais_top + 1.10 / 2, 703.3],
               why=f"AltarFlame_{side} floated at 26.30..27.40, 9.54 above the ground with no support; seat it on the dais top 16.76", family=fam, obj="rebirth_altar")
        add_s2(STATIONS + f".AltarFlames.AltarFlame_{side}", rgb=GOLD,
               why="neon flame #ffbe3c is not a locked palette colour; use Legendary gold #f2b93b", family=fam, obj="rebirth_altar")
    sign_cy, sign_h, sign_w, sign_z = 23.60, 5.00, 8.80, 703.35
    sign_top = sign_cy + sign_h / 2         # 26.10
    add_s1(ALTAR + ".AltarSignAnchor", pos=[72, sign_cy, 702.85],
           why="AltarSign billboard hung from a hidden anchor 30.20 with no post or plate; centre it at 23.60, 0.30 in front of the new sign plate", family=fam, obj="rebirth_altar")
    add(ALTAR, "QcS2_AltarPlinthRing", [72, g + 0.05, 700], [0.1, 11.0, 11.0], CYAN, "Neon", fam,
        "dais base ring", "flat cyan neon plinth ring, d 11.0, 0.10 thick, bottom on ground 16.16",
        shape="Cylinder", rot="cylY")
    add(ALTAR, "QcS2_AltarSignPostL", [68.1, g + (sign_cy - sign_h / 2 - g) / 2, sign_z], [0.4, sign_cy - sign_h / 2 - g, 0.4], NAVY2, "SmoothPlastic", fam,
        "sign post", "left sign post from ground 16.16 to the sign plate bottom 21.10")
    add(ALTAR, "QcS2_AltarSignPostR", [75.9, g + (sign_cy - sign_h / 2 - g) / 2, sign_z], [0.4, sign_cy - sign_h / 2 - g, 0.4], NAVY2, "SmoothPlastic", fam,
        "sign post", "right sign post from ground 16.16 to the sign plate bottom 21.10")
    add(ALTAR, "QcS2_AltarSignPlate", [72, sign_cy, sign_z], [sign_w, sign_h, 0.4], NAVY2, "SmoothPlastic", fam,
        "sign plate", "navy2 backing plate for the 8.0 x 4.2 AltarSign billboard (plate 8.8 x 5.0, 0.15 behind the anchor)")
    add(ALTAR, "QcS2_AltarSignFrameTop", [72, sign_top + 0.08, sign_z], [sign_w, 0.16, 0.5], CYAN, "Neon", fam,
        "sign frame", "cyan neon cap bar on the sign plate top 26.10")

    # ============================================================ 3. Upgrade board
    fam = "upgrade_board"
    g = GROUND["upgrade_board"]
    post_h, post_w = 7.0, 1.2
    post_y = g + post_h / 2                 # 19.66, 16.16..23.16
    post_top = g + post_h
    scr_h, scr_w = 4.20, 6.20
    scr_y = post_top + scr_h / 2            # 25.26
    scr_top = scr_y + scr_h / 2             # 27.36
    fin_h, fin_s = 0.50, 1.40
    add_s1(UPGRADE + ".BoardPost", pos=[-262, post_y, 656],
           why="BoardPost bottom 16.10 was 0.06 inside the PaveBoardPad top 16.16; seat it on the pad (top 23.16)", family=fam, obj="upgrade_board")
    add_s1(UPGRADE + ".BoardScreen", pos=[-262, scr_y, 656], size=[scr_w, scr_h, 0.16],
           why="BoardScreen was 0.58 off-axis (x -261.42), started 1.0 inside the post and overlapped the post top; centre it on the post, bottom 23.16 on the post top, height 4.2", family=fam, obj="upgrade_board")
    add_s1(STATIONS + ".BoardFinial.BoardFinial", pos=[-262, scr_top + 0.22 + fin_h / 2, 656], size=[fin_s, fin_h, fin_s],
           why="BoardFinial floated over the old screen; seat it on the new screen top (27.36) + frame bar (0.22) = finial 27.58..28.08, ground + 11.92", family=fam, obj="upgrade_board")
    add_s1(UPGRADE + ".BoardSign", pos=[-262, scr_y, 655.75],
           why="BoardSign label anchor sat at 29.40 above every part; move it to the screen centre 25.26, 0.17 in front of the screen face", family=fam, obj="upgrade_board")
    add_s2(STATIONS + ".BoardFinial.BoardFinial", rgb=GOLD,
           why="neon finial #ffbe3c is not a locked palette colour; use gold #f2b93b", family=fam, obj="upgrade_board")
    add(UPGRADE, "QcS2_UpgradeFrameL", [-262 - scr_w / 2 - 0.01, scr_y, 656], [0.22, scr_h, 0.36], NAVY3, "SmoothPlastic", fam,
        "board frame", "navy3 left frame bar of the 6.2 x 4.2 upgrade screen")
    add(UPGRADE, "QcS2_UpgradeFrameR", [-262 + scr_w / 2 + 0.01, scr_y, 656], [0.22, scr_h, 0.36], NAVY3, "SmoothPlastic", fam,
        "board frame", "navy3 right frame bar of the upgrade screen")
    add(UPGRADE, "QcS2_UpgradeFrameTop", [-262, scr_top + 0.11, 656], [scr_w + 0.44, 0.22, 0.36], CYAN, "Neon", fam,
        "board frame", "cyan neon top bar, seated on the screen top 27.36; the finial sits on this bar at 27.58")
    add(UPGRADE, "QcS2_UpgradeFrameBottom", [-262, post_top - 0.11, 656], [scr_w + 0.44, 0.22, 0.36], CYAN, "Neon", fam,
        "board frame", "cyan neon bottom bar, 22.94..23.16, seated on the post top")

    # ============================================================ 4. Plot treadmill, rings, helper station
    for n, c in PLOTS:
        fam = "plot_yard"
        base = PLOT_ROOT + str(n)
        tm = base + ".Treadmill"
        debug = f"Plot{n}"
        pad_top = GROUND["plot_pad"]        # 16.60
        floor_top = GROUND["yard_floor"]    # 16.10: treadmill, rings and helper station stand in front of the pad
        deck_h = 0.60
        deck_top = floor_top + deck_h       # 16.70 (TreadmillDeck 16.10..16.70 sits on the YardFloor)
        # The deck is turned yaw 90: world X = belt run (c+9.7..c+18.7), world Z = belt width (672.15..677.35).
        add_s1(tm + ".SideStripL", pos=[c + 14.2, deck_top + 0.05, 677.27],
               why="SideStripL (8.40 x 0.10 x 0.08) ran along the deck south edge at z 677.39 but sat at 16.49..16.59, 0.11 inside the 16.10..16.70 deck, and 0.04 outside the deck edge 677.35; seat it on the belt top (y 16.75) flush with the edge (z 677.27..677.35), x/length unchanged", family=fam, obj=debug)
        add_s1(tm + ".SideStripR", pos=[c + 14.2, deck_top + 0.05, 672.23],
               why="SideStripR ran along the deck north edge at z 672.11 but sat at 16.49..16.59, 0.11 inside the deck, and 0.04 outside the deck edge 672.15; seat it on the belt top (y 16.75) flush with the edge (z 672.15..672.23), x/length unchanged", family=fam, obj=debug)
        for ring_name, ox in (("SpeedRing", 11.85), ("HelperRing", 16.9)):
            add_s1(base + f".{ring_name}.RingInner", pos=[c + ox, 16.22, 680.35],
                   why=f"{ring_name}.RingInner (0.08 thick, 2.30 dia) sat at 16.15..16.23, 0.03 inside the RingGlow top 16.18; stack it on the glow (16.18..16.26), x/z unchanged", family=fam, obj=debug)
        add(tm, "QcS2_TreadmillConsolePost", [c + 9.20, floor_top + 1.2, 674.75], [0.45, 2.4, 0.9], NAVY2, "SmoothPlastic", fam,
            "console post", "console totem at the west head of the belt (the deck's local +Z, the run direction, is world -X), bottom 16.10 on the YardFloor, top 18.50")
        add(tm, "QcS2_TreadmillConsoleScreen", [c + 9.45, floor_top + 1.90, 674.75], [0.08, 0.5, 0.78], CYAN, "Neon", fam,
            "console screen", "cyan neon screen on the east face of the console post, facing the runner on the belt")
        # ======================================================== 5. Plot fences, plot board and hatch pad
        rail_whys = {
            1: "front-left rail slab bottom 17.33 floated 0.73 above the Pad top 16.60; seat it on the pad (16.60..18.50)",
            2: "east rail slab bottom 17.33 floated 0.73 above the Pad top 16.60; seat it on the pad (16.60..18.50)",
            3: "front-right rail slab bottom 17.33 floated 0.73 above the Pad top 16.60; seat it on the pad",
            4: "back rail slab bottom 17.33 floated 0.73 above the Pad top 16.60; seat it on the pad",
            5: "west rail slab bottom 17.33 floated 0.73 above the Pad top 16.60; seat it on the pad",
        }
        for k in range(1, 6):
            p = expect(base + f".PerfV81_FenceRail_Plot{n}_{k}")
            add_s1(base + f".PerfV81_FenceRail_Plot{n}_{k}", pos=[p["pos"][0], pad_top + 1.90 / 2, p["pos"][2]],
                   why=rail_whys[k], family=fam, obj=debug)
            add_s2(base + f".PerfV81_FenceRail_Plot{n}_{k}", rgb=NAVY3,
                   why="ice-white rail panel (#f4f8ff, 10.7 x 1.9 x 0.38 / 40 x 1.9 x 0.38) reads as a white wall; navy3 #142c56 fence panel", family=fam, obj=debug)
        add_s1(base + ".BoardPost", pos=[c, 16.10 + 4.25, 728.5],
               why="BoardPost bottom 16.60 floated 0.50 above the YardFloor top 16.10 behind the plot; ground it", family=fam, obj=debug)
        add_s1(base + ".BoardPostL", pos=[c - 4.3, 16.10 + 3.1, 728.4],
               why="BoardPostL bottom 16.65 floated 0.55 above the YardFloor top 16.10; ground it on 16.10", family=fam, obj=debug)
        add_s1(base + ".BoardPostR", pos=[c + 4.3, 16.10 + 3.1, 728.4],
               why="BoardPostR bottom 16.65 floated 0.55 above the YardFloor top 16.10; ground it on 16.10", family=fam, obj=debug)
        add_s1(base + ".BoardTop", pos=[c, 25.55, 728.2],
               why="BoardTop bottom 25.25 overlapped the Board top 25.30 by 0.05 (z-fighting edge); seat it at 25.30..25.80", family=fam, obj=debug)
        add_s2(base + ".BoardTop", material="Neon", why="cyan BoardTop trim to Neon so it glows like the other sign caps", family=fam, obj=debug)
        add_s2(base + ".PlotDoormat", rgb=NAVY3, why="off-palette #33415f doormat to navy3", family=fam, obj=debug)
        for k in range(1, 16):
            add_s2(base + f".FenceCap_{k}", material="Neon",
                   why="cyan fence caps to Neon so the fence line reads at phone distance", family=fam, obj=debug)
        add_s1(base + ".HatchPadCore", pos=[c, pad_top + 0.02, 705.0],
               why="HatchPadCore disc sat at 16.61..16.65 (0.01 gap over the pad top 16.60); seat it 16.60..16.64", family=fam, obj=debug)
        for k in range(1, 17):
            p = expect(base + f".HatchPadRing_{k}")
            add_s1(base + f".HatchPadRing_{k}", pos=[p["pos"][0], pad_top + 0.025, p["pos"][2]], size=[2.36, 0.05, 0.55],
                   why="HatchPadRing segment sat at 16.595..16.645 (0.005 inside the pad top) and its 2.61 length overlapped the next segment (arc length 2.435); lift to 16.60..16.65 and shorten to 2.36 (0.075 joint)", family=fam, obj=debug)

    # ============================================================ 6. Zone gates + signs
    for n, gname, gz in GATES:
        fam = "gates"
        gp = GATES_ROOT + gname
        obj = f"gate{n}"
        gg = GROUND["gate_posts"]                       # 16.20
        post_h = 26.0
        post_top = gg + post_h                          # 42.20
        cap_h = 1.0
        cap_top = post_top + cap_h                      # 43.20
        orb_s = 1.8
        orb_y = cap_top + orb_s / 2                     # 44.10, orb 43.20..45.00
        beam_y, beam_h = 45.20, 1.80
        beam_bot = beam_y - beam_h / 2                  # 44.30
        ban_h = 11.0
        ban_y = beam_bot - ban_h / 2                    # 38.80, banner 33.30..44.30
        add_s1(gp + ".PostL", pos=[-263, gg + post_h / 2, gz],
               why="PostL bottom 16.10 was 0.10 inside the Ground_pN_Base top 16.20; seat it on the ground (top 42.20)", family=fam, obj=obj)
        add_s1(gp + ".PostR", pos=[-104, gg + post_h / 2, gz],
               why="PostR bottom 16.10 was 0.10 inside the ground top 16.20; seat it (top 42.20)", family=fam, obj=obj)
        add_s1(gp + ".GateXCapL", pos=[-263, post_top + cap_h / 2, gz],
               why="cap follows the post top 42.20: bottom 42.20, top 43.20", family=fam, obj=obj)
        add_s1(gp + ".GateXCapR", pos=[-104, post_top + cap_h / 2, gz],
               why="cap follows post R top 42.20: bottom 42.20, top 43.20", family=fam, obj=obj)
        add_s1(gp + ".GateXOrbL", pos=[-263, orb_y, gz],
               why="GateXOrbL bottom 43.40 floated 0.30 above the old cap top 43.10; seat it on the cap top 43.20 (43.20..45.00, 0.70 into the beam)", family=fam, obj=obj)
        add_s1(gp + ".GateXOrbR", pos=[-104, orb_y, gz],
               why="GateXOrbR floated 0.30 above the cap; seat it on cap R top 43.20", family=fam, obj=obj)
        add_s1(gp + ".TopBeam", size=[162.0, 1.8, 2.8],
               why="TopBeam was 168.0 wide, overhanging 3.0 past each post outer face; trim to 162.0 flush with the posts (x -264.5..-102.5)", family=fam, obj=obj)
        add_s1(gp + ".Banner", pos=[-183.5, ban_y, gz], size=[155.6, ban_h, 1.4],
               why="Banner top 44.10 hung 0.20 below the beam bottom 44.30 and its 160.0 width cut 2.0 into each post; seat it under the beam, 155.6 wide in the 156.0 clear span", family=fam, obj=obj)
        add_s1(gp + ".GateXBeamGlow", pos=[-183.5, beam_bot + 0.06, gz + 1.45], size=[155.6, 0.12, 0.10],
               why="GateXBeamGlow sat inside the TopBeam solid (z 365.75..366.25 inside 364.6..367.4) with a 0.025 gap under it; re-seat it as a 0.12 cyan under-line flush on the beam bottom 44.30, on the south face z 367.40..367.50", family=fam, obj=obj)
        add_s1(gp + ".SpeedReqAnchor", pos=[-183.5, 32.1, gz + 1.0],
               why="SpeedReq billboard text floated at 31.0 in the gateway opening with no plate; move it onto the new speed plate (centre 32.10, 0.10 in front of the plate face z gz+0.90)", family=fam, obj=obj)
        add_s2(gp + ".PostL", rgb=NAVY3, why="post #1c4a94 is off-palette; navy3 #142c56", family=fam, obj=obj)
        add_s2(gp + ".PostR", rgb=NAVY3, why="post #1c4a94 is off-palette; navy3 #142c56", family=fam, obj=obj)
        add(gp, "QcS2_GateSpeedPlate", [-183.5, 32.1, gz + 0.75], [15.0, 2.4, 0.30], NAVY2, "SmoothPlastic", fam,
            "speed plate", "navy2 plate under the Banner (top 33.30 = Banner bottom, 0.30 thick, z gz+0.60..gz+0.90: 0.10 lap into the banner and 0.20 proud of it) behind the speed requirement label")
        add(gp, "QcS2_GateTopTrim", [-183.5, beam_y, gz + 1.45], [162.0, 0.18, 0.1], BLUE, "Neon", fam,
            "beam trim", "blue neon lintel strip on the south face of the TopBeam (z 367.40..367.50), 162.0 wide")

    # ============================================================ 7. Zone label signs
    for n, gname, gz in GATES:
        fam = "zone_labels"
        z0 = gz - 76.0
        obj = f"zone{n}"
        zr = GROUND["zone_road"]                        # 16.22
        plate_y, plate_h, plate_w = 24.2, 10.4, 27.4
        plate_top = plate_y + plate_h / 2               # 29.40
        post_h = plate_y - zr                           # 7.98
        add(ZONES, f"QcS2_ZoneSignPlate_{n}", [-183.5, plate_y, z0 + 0.35], [plate_w, plate_h, 0.4], NAVY2, "SmoothPlastic", fam,
            "sign plate", "navy2 backing plate for the 27 x 10 zone billboard (19.0..29.4, 0.15 behind the anchor)")
        add(ZONES, f"QcS2_ZoneSignPostL_{n}", [-194.5, zr + post_h / 2, z0 + 0.75], [0.6, post_h, 0.6], NAVY2, "SmoothPlastic", fam,
            "sign post", "left leg from the road top 16.22 to 24.20, lapped 0.10 into the plate back")
        add(ZONES, f"QcS2_ZoneSignPostR_{n}", [-172.5, zr + post_h / 2, z0 + 0.75], [0.6, post_h, 0.6], NAVY2, "SmoothPlastic", fam,
            "sign post", "right leg from the road top 16.22 to 24.20, lapped 0.10 into the plate back")
        add(ZONES, f"QcS2_ZoneSignTopBar_{n}", [-183.5, plate_top + 0.08, z0 + 0.35], [plate_w, 0.16, 0.5], CYAN, "Neon", fam,
            "sign frame", "cyan neon cap bar on the plate top 29.40")

    # ============================================================ 8. Spawn sign frame
    fam = "spawn_sign"
    add(SPAWN_FRAME, "QcS2_SpawnRailE", [-181.4, 23.41, 416.0], [0.7, 0.5, 13.0], NAVY2, "SmoothPlastic", fam,
        "frame rail", "east side rail joining the NE and SE posts, bottom 23.16 on the post tops")
    add(SPAWN_FRAME, "QcS2_SpawnRailW", [-194.6, 23.41, 416.0], [0.7, 0.5, 13.0], NAVY2, "SmoothPlastic", fam,
        "frame rail", "west side rail joining the NW and SW posts, bottom 23.16 on the post tops")
    add(SPAWN_FRAME, "QcS2_SpawnHeaderGlow", [-188.0, 25.01, 422.5], [14.0, 0.1, 0.7], CYAN, "Neon", fam,
        "header trim", "cyan neon cap strip on the SpawnFrame_Header top 24.96")

    # ============================================================ 9. Plot divider paths
    fam = "plot_dividers"
    for k in range(1, 5):
        add_s2(DIVIDERS + f".DividerPath_{k}", rgb=NAVY3,
               why="off-palette slate #3d4e78 divider strip to navy3 so the dividers match the navy glass fence line", family=fam, obj="plot_dividers")

    # ============================================================ 10. no script edits
    # PlotMachineLogic.Layout (FloorY 16.1, BaseY 16.6, TopY 17.1, BackPanelY 18.3) already matches the
    # YardFloor 16.10 and the HelperStation Base 16.10..17.10 / BackPanel 17.10..19.50, so this pass
    # changes no script source at all. Gameplay scripts are untouched.
    scripts1 = []

    # ============================================================ validation
    slugset = set()
    seen1 = set()
    for e in stage1:
        if e["path"] in seen1:
            raise SystemExit(f"duplicate stage1 edit {e['path']}")
        seen1.add(e["path"])
        if not e.get("pos") and not e.get("size"):
            raise SystemExit(f"stage1 edit with no change {e['path']}")
    seen2 = set()
    for e in stage2:
        if e["path"] in seen2:
            raise SystemExit(f"duplicate stage2 edit {e['path']}")
        seen2.add(e["path"])
        if "rgb" not in e and "material" not in e:
            raise SystemExit(f"stage2 edit with no change {e['path']}")
    names = set()
    for a in adds:
        key = a["parent"] + "." + a["name"]
        if key in names:
            raise SystemExit(f"duplicate add {key}")
        names.add(key)
        if key in parts:
            raise SystemExit(f"add collides with an existing part {key}")

    # budget
    before_ws, before_total, before_proxies = 1926, 2819, 2830
    s2_adds = len(adds)
    after_ws = before_ws + s2_adds
    after_total = before_total + s2_adds
    after_proxies = before_proxies + s2_adds
    if after_proxies > 3000 or after_total > 3000 or after_ws > 3000:
        raise SystemExit(f"budget exceeded: ws={after_ws} total={after_total} proxies={after_proxies}")
    new_tris = sum(96 if a["shape"] == "Cylinder" else 12 for a in adds)

    spec = {
        "pass": "QC Stations V81",
        "id": "qc_stations_v81",
        "passVersion": "0.103.0",
        "liveVersion": "0.102.0",
        "robustVersion": "v97",
        "placeId": 135232626548054,
        "marker": "QcStationsV81",
        "markerValue": "V81-QC-S",
        "markerS2": "QcStationsV81S2",
        "markerS2Value": "V81-QC-S2",
        "r15Height": R15_HEIGHT,
        "palette": PALETTE,
        "ground": GROUND,
        "budget": {
            "cap": 3000,
            "before": {"workspaceParts": before_ws, "partsTotal": before_total, "drawCallProxies": before_proxies},
            "stage1": {"adds": 0, "removes": 0, "partEdits": len(stage1), "scriptEdits": 0},
            "stage2": {"adds": s2_adds, "removes": 0, "partEdits": len(stage2), "newTriangles": new_tris, "newTextures": 0, "newAssetIds": 0, "newScripts": 0},
            "after": {"workspaceParts": after_ws, "partsTotal": after_total, "drawCallProxies": after_proxies},
        },
        "stage1": {"partEdits": stage1, "scriptEdits": scripts1},
        "stage2": {"partEdits": stage2, "adds": adds},
        "stage3": {
            "status": "stretch - planned only, not built or applied by this pass",
            "textEdits": [
                {"path": "Workspace.MapAdditions.SectionsV78.SafeZone.SpawnFrame/SpawnFrame_Header/V78SpanHeaderFront", "what": "header bar and title colour #ffbe3c -> #00d4ff", "why": "gold is outside the locked navy glass palette"},
                {"path": "Workspace.MapAdditions.Yard.Props.UpgradeBoardModel/BoardSign/Label", "what": "billboard Size 300x60 px -> UDim2.fromScale(5.2, 0.95) studs; TextSize / Tracking", "why": "300 px text plate ignores the 6.2 x 4.2 board and is tiny at phone distance"},
                {"path": "Workspace.MapAdditions.Gates/ZoneGate_*/SpeedReqAnchor/Label", "what": "Size 300x44 px -> UDim2.fromScale(13.0, 1.8) studs", "why": "match the 15 x 2.4 speed plate"},
                {"path": "Workspace.MapAdditions.Signs/Label_ZoneLabel_p*/Window/NeedTag", "what": "shorten to '100 SPEED' style; Title tracking", "why": "the NeedTag box is 0.53 wide and clips long text at 27 studs"},
                {"path": "Workspace.MapAdditions.RebirthAltar/AltarSignAnchor/AltarSign/Window/Sub", "what": "size 0.92 x 0.36 -> 0.92 x 0.30, TextScaled stays", "why": "one line reads cleaner at phone distance"},
                {"path": "Workspace.MapAdditions.HelperStand/Board/WindowGui/Backdrop/Footer", "what": "shorten to 'Press E to hire or upgrade.'", "why": "fits the 0.12 row on the 7.4 wide board"},
            ],
            "mergeCandidates": [
                {"parts": "PlotYard.Plot1..5.FloorLineX_1..31 / FloorLineZ_1..31", "count": "40 per plot", "to": "1 part per plot (5)", "saves": 35, "risk": "decorative only, no script names them"},
                {"parts": "PlotYard.Plot1..5.HatchPadRing_1..16", "count": "16 per plot", "to": "cannot merge below 16 with stock Parts", "saves": 0, "risk": "each segment is rotated; one Block cannot form a ring"},
                {"parts": "PlotYard.Plot1..5.FenceCap_1..15", "count": "15 per plot", "to": "cannot merge", "saves": 0, "risk": "caps sit on posts at different x/z"},
            ],
        },
    }

    for i, e in enumerate(spec["stage1"]["partEdits"], 1):
        e["id"] = f"S1-{i:03d}"
    for i, e in enumerate(spec["stage2"]["partEdits"], 1):
        e["id"] = f"S2E-{i:03d}"
    for i, a in enumerate(spec["stage2"]["adds"], 1):
        a["id"] = f"S2A-{i:03d}"

    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(spec, f, indent=1)
        f.write("\n")
    print(f"[qc_stations_v81] spec written: {OUT_PATH}")
    print(f"  stage 1: {len(stage1)} part edits, 0 script edits, 0 adds, 0 removes")
    print(f"  stage 2: {len(stage2)} property edits, {len(adds)} adds, {new_tris} new triangles, 0 textures, 0 assets")
    print(f"  budget : workspace {before_ws} -> {after_ws}, total {before_total} -> {after_total}, proxies {before_proxies} -> {after_proxies} (cap 3000)")
    print("  stage 1 by family:", dict(Counter(e["family"] for e in stage1)))
    print("  stage 2 edits by family:", dict(Counter(e["family"] for e in stage2)))
    print("  stage 2 adds by family:", dict(Counter(a["family"] for a in adds)))
    return spec


if __name__ == "__main__":
    build()
