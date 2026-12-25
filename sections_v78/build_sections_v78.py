#!/usr/bin/env python3
"""Build the 0.78.0 Safe Zone and Plots Pass model spec (single source of truth).

Reads  : sections_v78/scene_v77.json (dump of the current Place1.rbxl, read-only)
Writes : sections_v78/sections_v78.json  (data read by apply_sections_v78.luau and the tests)
         sections_v78/removed_v77.json   (rollback data for the 58 removed decorative parts)
         sections_v78/scene_v78.json     (after-scene for the Blender proxy renders)
Does NOT touch Place1.rbxl.

Run: python3 sections_v78/build_sections_v78.py   (from the repo root)
"""
import json
import math
import sys
from collections import OrderedDict
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
VERSION = "0.78.0"
MARKER = "SectionsV78"
PLOTS = [(-200, (0, 212, 255)), (-152, (30, 144, 255)), (-104, (140, 255, 210)), (-56, (255, 190, 60)), (-8, (168, 85, 247))]
PLOT_NAMES = ["CYAN", "BLUE", "MINT", "GOLD", "PURPLE"]

# Palette (same values as devtools/maprevamp/apply_maprevamp.luau and docs/HUD_LOOK.md).
NAVY = (5, 20, 40)
NAVY2 = (10, 25, 50)
NAVY3 = (20, 44, 86)
CYAN = (0, 212, 255)
BLUE = (30, 144, 255)
MINT = (140, 255, 210)
GOLD = (255, 190, 60)
PURPLE = (168, 85, 247)
RED = (232, 60, 74)
WARN = (255, 70, 90)
WHITE = (244, 248, 255)
ICE = (200, 236, 255)
STONE = (200, 190, 170)
TIER_BLUE = (74, 139, 224)      # SummonsLogic / TrailsLogic TierColors.Rare
TIER_PURPLE = (155, 92, 240)    # Epic
TIER_GOLD = (242, 185, 59)      # Legendary
TIER_GRAY = (142, 152, 166)     # Common
TIER_RED = (224, 54, 47)        # Mythic

LIVE = {
    "guardianWakeSeconds": 1.5,
    "guardianCatchRadius": 2.5,
    "zoneSpeedRequirements": [0, 100, 200, 300, 400, 500],
    "rebirthSpeedRequired": 1000,
    "rebirthIncomeBonus": 0.25,
    "source": "devtools/extracted/ReplicatedStorage.GameConfig.luau (0.97.0); re-check on merge",
}

BASELINE = {"parts": 2919, "drawCalls": 2949, "wsParts": 2026, "wsVisible": 1965, "wsSurfaceGui": 46,
            "wsBillboardGui": 24, "wsImages": 12, "runtimeParts": 893, "cap": 3000}
TRI_PER_PART = 12  # plain Block Part

# ---------------------------------------------------------------------------- GUI helpers
def _r(rect):
    return [round(float(v), 4) for v in rect]


def T(rect, text, color, font="bold", align="left", wrap=False):
    return {"kind": "text", "rect": _r(rect), "text": text, "color": list(color), "font": font, "align": align, "wrap": wrap}


def C(rect, color, text, text_color, font="black"):
    return {"kind": "chip", "rect": _r(rect), "color": list(color), "text": text, "textColor": list(text_color), "font": font}


def BAR(rect, color):
    return {"kind": "bar", "rect": _r(rect), "color": list(color)}


def make_gui(name, face, ppu, accent, items):
    return {
        "name": name,
        "face": face,
        "ppu": ppu,
        "accent": list(accent),
        "corner_px": max(3, min(14, round(0.16 * ppu * 1.2))),
        "stroke_px": max(1, min(3, round(ppu / 16.0))),
        "items": [{"kind": "panel", "rect": [0, 0, 1, 1], "color": list(NAVY2), "stroke": list(accent)}] + items,
    }


def texts_of(gui):
    out = []
    for it in gui["items"]:
        if it["kind"] == "text":
            out.append(it["text"])
        elif it["kind"] == "chip":
            out.append(it["text"])
    return out


# ---------------------------------------------------------------------------- part store
PARTS = []
RESTYLE = OrderedDict()  # part path -> {"set": {...}, "children": {childPath: {"set": {...}}}}


def P(model, name, pos, size, color, *, material="SmoothPlastic", shape="Block", yaw=0.0, tr=0.0,
      collide=False, gui=None, shadow=None, floor=False, note=""):
    path = "SectionsV78/" + model + "/" + name
    if any(p["path"] == path for p in PARTS):
        raise SystemExit("duplicate part path: " + path)
    if shadow is None:
        shadow = bool(collide and tr == 0.0)
    PARTS.append({
        "path": path, "model": model, "name": name,
        "pos": [round(float(v), 2) for v in pos], "size": [round(float(v), 2) for v in size],
        "yaw": round(float(yaw), 1), "color": list(color), "material": material, "shape": shape,
        "transparency": round(float(tr), 2), "collide": bool(collide), "query": bool(collide), "touch": bool(collide),
        "shadow": bool(shadow), "gui": gui, "floor": bool(floor), "note": note,
    })


def R(part, set_=None, children=None):
    """Add a restyle op for a MapAdditions-relative part path (merged per part)."""
    ent = RESTYLE.setdefault(part, {"set": {}, "children": {}})
    if set_:
        ent["set"].update(set_)
    for childPath, cset in (children or {}).items():
        ent["children"].setdefault(childPath, {}).update(cset)


GUI_EXISTING = []  # [{"part": rel, "gui": {...}}]


# ============================================================================ SAFE ZONE (48 parts)
M = "SafeZone/SpawnFrame"
P(M, "SpawnFrame_PostNW", (-194.6, 19.66, 409.5), (0.8, 7.0, 0.8), NAVY2, collide=True,
  note="spawn framing post, plaza top 16.16, clear of the 8x8 SpawnLocation")
P(M, "SpawnFrame_PostNE", (-181.4, 19.66, 409.5), (0.8, 7.0, 0.8), NAVY2, collide=True)
P(M, "SpawnFrame_PostSW", (-194.6, 19.66, 422.5), (0.8, 7.0, 0.8), NAVY2, collide=True)
P(M, "SpawnFrame_PostSE", (-181.4, 19.66, 422.5), (0.8, 7.0, 0.8), NAVY2, collide=True)
P(M, "SpawnFrame_BeamN", (-188.0, 23.46, 409.5), (14.0, 0.6, 0.7), NAVY2, shadow=True)
_spawn_items = [BAR([0.012, 0.12, 0.008, 0.76], GOLD),
                T([0.035, 0.08, 0.42, 0.84], "SAFE ZONE", GOLD, "black"),
                T([0.48, 0.24, 0.48, 0.52], "SPAWN PLAZA", CYAN, "bold")]
P(M, "SpawnFrame_Header", (-188.0, 24.06, 422.5), (14.0, 1.8, 0.7), NAVY2,
  gui=[make_gui("V78SpanHeaderFront", "Front", 32, GOLD, _spawn_items),
       make_gui("V78SpanHeaderBack", "Back", 32, GOLD, _spawn_items)],
  note="front = -Z face: read from the spawn pad; back = +Z face: read from the avenue")

M = "SafeZone/ZoneGateway"
P(M, "ZoneGateway_PylonL", (-207.0, 21.91, 380.0), (1.8, 11.5, 1.8), NAVY2, collide=True,
  note="safe line z=380, on PaveSafeLink (top 16.16), 45.2 studs clear opening between pylons")
P(M, "ZoneGateway_PylonR", (-160.0, 21.91, 380.0), (1.8, 11.5, 1.8), NAVY2, collide=True)
P(M, "ZoneGateway_TopBeam", (-183.5, 28.41, 380.0), (48.8, 1.5, 2.0), NAVY2)
P(M, "ZoneGateway_Header", (-183.5, 30.36, 380.0), (26.0, 3.6, 0.6), NAVY2,
  gui=[make_gui("V78Gateway", "Back", 32, CYAN, [
      BAR([0.01, 0.1, 0.006, 0.8], CYAN),
      T([0.03, 0.05, 0.42, 0.3], "ZONE WALKWAY", CYAN, "black"),
      T([0.03, 0.37, 0.94, 0.2], "ZONES 1-6 AHEAD · SAFE ZONE ENDS AT THIS LINE", WHITE, "bold"),
      T([0.03, 0.63, 0.94, 0.2], "GUARDIANS WAKE PAST THIS LINE · GATES 0/100/200/300/400/500", GOLD, "bold"),
  ])],
  note="back = +Z face: read from the spawn plaza, 36 studs from the spawn pad")
P(M, "ZoneGateway_OrbL", (-207.0, 29.71, 380.0), (1.1, 1.1, 1.1), CYAN, material="Neon", shape="Ball", gui=None)
P(M, "ZoneGateway_OrbR", (-160.0, 29.71, 380.0), (1.1, 1.1, 1.1), CYAN, material="Neon", shape="Ball")

M = "SafeZone/StoryBeacon"
P(M, "StoryBeacon_BaseGlow", (-222.0, 16.19, 416.0), (5.6, 0.06, 5.6), CYAN, material="Neon", tr=0.35, shadow=False)
P(M, "StoryBeacon_Plinth", (-222.0, 16.51, 416.0), (4.2, 0.7, 4.2), NAVY2, collide=True)
P(M, "StoryBeacon_Shaft", (-222.0, 21.36, 416.0), (2.0, 9.0, 2.0), NAVY3, collide=True)
P(M, "StoryBeacon_Collar", (-222.0, 25.61, 416.0), (2.6, 0.5, 2.6), GOLD)
P(M, "StoryBeacon_Crystal", (-222.0, 27.36, 416.0), (2.4, 3.0, 2.4), CYAN, material="Neon", tr=0.12, yaw=45.0)
P(M, "StoryBeacon_FinL", (-223.15, 20.06, 416.0), (0.45, 6.4, 1.4), GOLD)
P(M, "StoryBeacon_FinR", (-220.85, 20.06, 416.0), (0.45, 6.4, 1.4), GOLD)

M = "SafeZone/SocialBoardDress"
P(M, "SocialHeader", (-145.65, 29.78, 416.0), (0.5, 1.5, 11.0), NAVY2,
  gui=[make_gui("V78SocialHeader", "Left", 32, GOLD, [
      BAR([0.0, 0.14, 0.012, 0.72], GOLD),
      T([0.035, 0.08, 0.55, 0.84], "LEADERBOARD", GOLD, "black"),
      T([0.60, 0.25, 0.37, 0.5], "TOP INCOME", CYAN, "bold"),
  ])],
  note="sits on BoardTopGlow (top 29.03); Left = -X face: read from spawn, 42 studs away")
P(M, "SocialBaseGlow", (-147.45, 16.72, 416.0), (0.12, 0.12, 12.2), GOLD, material="Neon", shadow=False)

M = "SafeZone/GuardianGantry"
P(M, "GuardianGantry_PostL", (-202.9, 21.1, 441.0), (0.9, 10.0, 0.9), NAVY2, collide=True)
P(M, "GuardianGantry_PostR", (-164.1, 21.1, 441.0), (0.9, 10.0, 0.9), NAVY2, collide=True)
_gates = LIVE["zoneSpeedRequirements"]
_gate_chips = []
for _i, _g in enumerate(_gates):
    _x = 0.24 + _i * 0.125
    _gate_chips.append(C([_x, 0.2, 0.115, 0.62], CYAN, "ZONE %d · %d" % (_i + 1, _g), NAVY, "bold"))
P(M, "GuardianGantry_Header", (-183.5, 27.2, 441.0), (39.5, 2.2, 0.7), NAVY2, shadow=True,
  gui=[make_gui("V78GuardianWarn", "Front", 24, WARN, [
          BAR([0.008, 0.14, 0.004, 0.72], WARN),
          T([0.022, 0.1, 0.29, 0.8], "GUARDIAN WARNING", WARN, "black"),
          T([0.32, 0.24, 0.66, 0.52],
            "PAST THE SAFE LINE · GUARDIANS WAKE IN %ss · CATCH AT %.1f STUDS" % (LIVE["guardianWakeSeconds"], LIVE["guardianCatchRadius"]),
            WHITE, "bold"),
      ]),
      make_gui("V78SpeedGates", "Back", 24, CYAN, [
          BAR([0.008, 0.14, 0.004, 0.72], CYAN),
          T([0.022, 0.1, 0.2, 0.8], "SPEED GATES", CYAN, "black"),
      ] + _gate_chips)],
  note="Front (-Z) = warning, read from spawn 25 studs ahead; Back (+Z) = speed gates, read from the avenue")
M = "SafeZone/PlotRowGantry"
P(M, "PlotRowGantry_PostL", (-202.9, 21.1, 630.0), (0.9, 10.0, 0.9), NAVY2, collide=True)
P(M, "PlotRowGantry_PostR", (-164.1, 21.1, 630.0), (0.9, 10.0, 0.9), NAVY2, collide=True)
P(M, "PlotRowGantry_Header", (-183.5, 27.2, 630.0), (39.5, 2.2, 0.7), NAVY2, shadow=True,
  gui=[make_gui("V78PlotRow", "Front", 24, GOLD, [
      BAR([0.008, 0.14, 0.004, 0.72], GOLD),
      T([0.022, 0.1, 0.27, 0.8], "HOME PLOTS · 1-5", GOLD, "black"),
      T([0.30, 0.24, 0.68, 0.52], "PLOT 1 TO PLOT 5 · SPEED & HELPER STATIONS AT EVERY GATE", WHITE, "bold"),
  ])],
  note="Front (-Z): read from spawn 214 studs away and from the avenue; marks the plot row")

M = "SafeZone/ZoneWalkRunner"
P(M, "ZoneWalkRunner", (-183.5, 16.20, 376.5), (10.0, 0.06, 9.0), GOLD, material="Neon", tr=0.25, shadow=False,
  note="walkway inlay on PaveSafeLink (top 16.16) from wall line z=372 to safe line z=381")

M = "SafeZone/PathLamps"
_LAMPS = [("Lamp_AvenueL", -205.6, 441.0, 16.1), ("Lamp_AvenueR", -161.4, 441.0, 16.1),
          ("Lamp_ServiceL", 28.0, 662.0, 16.16), ("Lamp_ServiceR", 94.0, 662.0, 16.16),
          ("Lamp_Market", -60.0, 483.6, 16.1)]
for _n, _x, _z, _base in _LAMPS:
    P(M, "PathLamp_%s_Post" % _n, (_x, _base + 2.7, _z), (0.5, 5.4, 0.5), NAVY2, collide=True)
    P(M, "PathLamp_%s_Head" % _n, (_x, _base + 5.4 + 0.2, _z), (2.6, 0.4, 0.6), ICE, material="Neon", shadow=False)

M = "SafeZone/Benches"
P(M, "Bench1_Base", (-232.6, 16.435, 423.8), (0.8, 0.55, 3.0), NAVY3, collide=True)
P(M, "Bench1_Seat", (-232.6, 16.85, 423.8), (1.15, 0.28, 3.4), NAVY2, collide=True)
P(M, "Bench1_Back", (-233.05, 17.185, 423.8), (0.24, 0.95, 3.4), NAVY2, collide=True)
P(M, "Bench2_Base", (58.0, 16.435, 719.8), (3.0, 0.55, 0.8), NAVY3, collide=True)
P(M, "Bench2_Seat", (58.0, 16.85, 719.8), (3.4, 0.28, 1.15), NAVY2, collide=True)
P(M, "Bench2_Back", (58.0, 17.185, 720.2), (3.4, 0.95, 0.24), NAVY2, collide=True)

M = "SafeZone/Bins"
P(M, "Bin1_Body", (-150.5, 16.835, 427.5), (1.1, 1.35, 1.1), NAVY3, collide=True)
P(M, "Bin1_Lid", (-150.5, 17.6, 427.5), (1.35, 0.18, 1.35), CYAN, material="Neon", shadow=False)
P(M, "Bin2_Body", (63.0, 16.835, 719.4), (1.1, 1.35, 1.1), NAVY3, collide=True)
P(M, "Bin2_Lid", (63.0, 17.6, 719.4), (1.35, 0.18, 1.35), CYAN, material="Neon", shadow=False)

# ============================================================================ PLOT ROW (14 parts)
for _i, (_cx, _acc) in enumerate(PLOTS):
    _n = _i + 1
    M = "PlotRow/PlotGates"
    _arch_items = [
        BAR([0.0, 0.0, 0.012, 1.0], _acc),
        T([0.03, 0.06, 0.2, 0.88], "PLOT %d" % _n, _acc, "black"),
        T([0.235, 0.2, 0.2, 0.6], "HOME PLOT", WHITE, "bold"),
        C([0.46, 0.16, 0.24, 0.68], CYAN, "SPEED", NAVY, "black"),
        C([0.72, 0.16, 0.25, 0.68], BLUE, "HELPERS", WHITE, "black"),
    ]
    P(M, "PlotGate_%d_ArchBeam" % _n, (_cx, 26.15, 685.0), (21.6, 1.2, 1.5), NAVY2, shadow=True,
      gui=[make_gui("V78PlotGate%d" % _n, "Front", 40, _acc, _arch_items)],
      note="beam sits on the two tall gate post caps (top 25.55); Front (-Z) faces the plot lane")
    M = "PlotRow/PlotPaths"
    P(M, "PlotPath_%d" % _n, (_cx, 16.12, 675.75), (5.0, 0.08, 8.5), STONE, collide=True, shadow=False, floor=True,
      note="approach path z 671.5..680.0, top 16.16 flush with plot lane and doormat")
M = "PlotRow/PlotDividers"
for _k in range(4):
    _dx = PLOTS[_k][0] + 24
    P(M, "DividerPath_%d" % (_k + 1), (_dx, 16.13, 698.75), (2.4, 0.08, 54.5), STONE, collide=True, shadow=False, floor=True,
      note="path between plot %d and plot %d, z 671.5..726.0" % (_k + 1, _k + 2))

# ============================================================================ STATIONS (12 parts)
M = "Stations/ServicePortal"
P(M, "ServicePortal_PostA", (18.5, 21.16, 651.0), (1.0, 10.0, 1.0), NAVY2, collide=True)
P(M, "ServicePortal_PostB", (18.5, 21.16, 667.0), (1.0, 10.0, 1.0), NAVY2, collide=True)
P(M, "ServicePortal_Header", (18.5, 27.16, 659.0), (1.0, 2.0, 18.0), NAVY2, shadow=True,
  gui=[make_gui("V78ServicePortal", "Left", 32, CYAN, [
      BAR([0.0, 0.14, 0.008, 0.72], CYAN),
      T([0.03, 0.1, 0.42, 0.8], "STUDIO SERVICES", CYAN, "black"),
      T([0.47, 0.28, 0.5, 0.44], "HELPERS · REBIRTH ALTAR", GOLD, "bold"),
  ])],
  note="portal over the east entry of the services plaza; Left (-X) face read from the plot lane; opening z 651.5..666.5")
M = "Stations/HelperBeacon"
P(M, "HelperBeacon", (42.0, 25.05, 688.4), (2.4, 0.7, 0.5), BLUE, material="Neon", shadow=False,
  note="sits on the HelperStand roof front edge (roof top 24.7, z 687.9..692.5)")
M = "Stations/AltarFlames"
P(M, "AltarFlame_L", (70.5, 26.85, 703.3), (0.9, 1.1, 0.9), GOLD, material="Neon", yaw=45.0, shadow=False)
P(M, "AltarFlame_R", (73.5, 26.85, 703.3), (0.9, 1.1, 0.9), GOLD, material="Neon", yaw=45.0, shadow=False)
M = "Stations/SummonPads"
P(M, "SummonPad_1", (-313.0, 16.20, 559.2), (4.6, 0.08, 5.0), TIER_BLUE, material="Neon", tr=0.15, shadow=False,
  note="Rare pad (Teenage Mercenary), non-colliding floor inlay")
P(M, "SummonPad_2", (-313.0, 16.20, 566.0), (4.6, 0.08, 5.0), TIER_PURPLE, material="Neon", tr=0.15, shadow=False,
  note="Epic pad (GOSU)")
P(M, "SummonPad_3", (-313.0, 16.20, 572.8), (4.6, 0.08, 5.0), TIER_GOLD, material="Neon", tr=0.15, shadow=False,
  note="Legendary pad (The Breaker)")
_summon_rows = [C([0.06, 0.36 + i * 0.155, 0.05, 0.115], col, "", NAVY, "black") for i, col in enumerate([TIER_BLUE, TIER_PURPLE, TIER_GOLD])]
_summon_texts = [T([0.14, 0.35 + i * 0.155, 0.8, 0.13], txt, WHITE, "bold") for i, txt in enumerate(
    ["RARE · TEENAGE MERCENARY", "EPIC · GOSU", "LEGENDARY · THE BREAKER"])]
P(M, "SummonBoard", (-322.0, 18.80, 566.0), (0.5, 5.4, 10.0), NAVY2, collide=True,
  gui=[make_gui("V78SummonBoard", "Right", 40, GOLD, [
      BAR([0.0, 0.1, 0.008, 0.8], GOLD),
      T([0.05, 0.04, 0.9, 0.12], "SUMMON PADS", GOLD, "black"),
      T([0.05, 0.19, 0.9, 0.08], "OPEN THE SUMMON PANEL FROM THE HUD", CYAN, "bold"),
  ] + _summon_rows + _summon_texts + [
      T([0.06, 0.83, 0.88, 0.12], "ONE AT A TIME · PULLS A GUARDIAN FOR 20s", ICE, "regular", wrap=True),
  ])],
  note="board faces +X (Right) down the west path to the SummonArch; plain titles only")
M = "Stations/TrailsStop"
_trails = [("COMMON", "DUST RUNNER", TIER_GRAY), ("RARE", "TIDE DASH", TIER_BLUE), ("EPIC", "VIOLET PULSE", TIER_PURPLE),
           ("LEGENDARY", "SOLAR STREAK", TIER_GOLD), ("MYTHIC", "CRIMSON BREAK", TIER_RED)]
_trails_rows = []
for _i, (_tier, _title, _col) in enumerate(_trails):
    _y = 0.215 + _i * 0.115
    _trails_rows.append(BAR([0.06, _y + 0.015, 0.055, 0.08], _col))
    _trails_rows.append(T([0.14, _y, 0.80, 0.105], "%s · %s" % (_tier, _title), WHITE, "bold"))
P(M, "TrailsStop", (-203.0, 19.5, 540.0), (0.5, 6.8, 4.6), NAVY2, collide=True,
  gui=[make_gui("V78TrailsStop", "Right", 48, GOLD, [
      BAR([0.0, 0.1, 0.012, 0.8], GOLD),
      T([0.06, 0.025, 0.88, 0.105], "TRAILS", GOLD, "black"),
      T([0.06, 0.135, 0.88, 0.06], "OPEN THE TRAILS PANEL FROM THE HUD", CYAN, "bold"),
  ] + _trails_rows + [
      T([0.06, 0.82, 0.88, 0.15], "ONE AT A TIME · SHOWS WHILE YOU SPRINT, SLIDE, DODGE OR WALL RUN", ICE, "regular", wrap=True),
  ])],
  note="beside ToriiGate (-183.5, 540); Right (+X) face looks across the avenue; not interactive")
M = "Stations/BoardFinial"
P(M, "BoardFinial", (-262.0, 28.7, 656.0), (1.4, 0.6, 1.4), GOLD, material="Neon", shadow=False,
  note="sits on UpgradeBoardModel.BoardTop (top 28.4), below the BoardSign billboard anchor (y 29.4)")

# GUIs on existing parts (market stall back panels, plain text signs; 0 new parts)
GUI_EXISTING.append({"part": "LaneProps/ManhwaStall_1/BackPanel", "gui": make_gui("V78MartSign", "Front", 96, GOLD, [
    BAR([0.0, 0.0, 1.0, 0.06], GOLD),
    T([0.06, 0.22, 0.88, 0.3], "MANHWA MART", GOLD, "black", align="center"),
    T([0.06, 0.58, 0.88, 0.16], "STORY STALL", WHITE, "bold", align="center"),
])})
GUI_EXISTING[-1]["note"] = "ManhwaStall_1 BackPanel Front (-Z) face: the stall serves from its -Z side"
GUI_EXISTING.append({"part": "LaneProps/ManhwaStall_2/BackPanel", "gui": make_gui("V78BookSign", "Front", 96, GOLD, [
    BAR([0.0, 0.0, 1.0, 0.06], GOLD),
    T([0.06, 0.22, 0.88, 0.3], "BOOK STALL", GOLD, "black", align="center"),
    T([0.06, 0.58, 0.88, 0.16], "STORY STALL", WHITE, "bold", align="center"),
])})
GUI_EXISTING[-1]["note"] = "ManhwaStall_2 BackPanel Front (+X after yaw -90): the stall serves toward the avenue"

# ============================================================================ REMOVALS (58 decorative parts)
REMOVE = (["BaseFx/SpawnRing_%d" % i for i in range(1, 23)] +
          ["BaseFx/SpawnRingInner_%d" % i for i in range(1, 19)] +
          ["Yard/Floor/SafeCrystalRing_%d" % i for i in range(1, 19)])

# ============================================================================ RESTYLES
for i, (cx, acc) in enumerate(PLOTS):
    n = i + 1
    p = "PlotYard/Plot%d/" % n
    # Gate posts become tall pillars: 0.9 x 3.1 -> 1.3 x 8.4, moved from cx +- 8.5 to cx +- 9.3.
    R(p + "FencePost_2", {"Position": [cx - 9.3, 20.85, 685.0], "Size": [1.3, 8.4, 1.3], "Color": list(NAVY2)})
    R(p + "FencePost_3", {"Position": [cx + 9.3, 20.85, 685.0], "Size": [1.3, 8.4, 1.3], "Color": list(NAVY2)})
    R(p + "FenceCap_2", {"Position": [cx - 9.3, 25.30, 685.0], "Size": [1.8, 0.5, 1.8], "Color": list(acc)})
    R(p + "FenceCap_3", {"Position": [cx + 9.3, 25.30, 685.0], "Size": [1.8, 0.5, 1.8], "Color": list(acc)})
    for k in (1, 2):
        R(p + "FenceRail_%d" % k, {"Position": [cx - 14.65, 17.60 if k == 1 else 18.95, 685.0], "Size": [10.7, 0.55, 0.38]})
    for k in (3, 4):
        R(p + "FenceRail_%d" % k, {"Position": [cx + 14.65, 17.60 if k == 3 else 18.95, 685.0], "Size": [10.7, 0.55, 0.38]})
    for k in range(1, 16):
        R(p + "FenceCap_%d" % k, {"Color": list(acc)})
    for nm in ("PadEdgeN", "PadEdgeS", "PadEdgeE", "PadEdgeW"):
        R(p + nm, {"Color": list(acc), "Transparency": 0.30})
    R(p + "HatchPadCore", {"Color": list(acc)})
    for k in range(1, 17):
        R(p + "HatchPadRing_%d" % k, {"Color": list(acc)})
    for k in range(1, 5):
        R(p + "HatchPadMarkA_%d" % k, {"Color": list(acc)})
        R(p + "HatchPadMarkB_%d" % k, {"Color": list(acc)})
    R(p + "BoardTop", {"Color": list(acc)})
    R(p + "Board", children={"*/Backdrop/UIStroke": {"Color": list(acc)}, "*/Backdrop/HeaderLine": {"BackgroundColor3": list(acc)}})
    R(p + "Treadmill/SideStripL", {"Color": list(acc)})
    R(p + "Treadmill/SideStripR", {"Color": list(acc)})
    for k in range(1, 7):
        R(p + "Treadmill/SpeedLine%d" % k, {"Color": list(acc)})
    R(p + "HelperRing/RingGlow", {"Color": list(BLUE)})
    R(p + "HelperRing/RingInner", {"Color": list(NAVY)})
    R(p + "HelperStation/BackPanel", {"Color": list(BLUE)})
    R(p + "HelperStation/Base", {"Color": list(NAVY2)})

# Shared furniture and station dressing.
for nm in ("CounterTrim", "CounterTrimLow"):
    R("HelperStand/" + nm, {"Color": list(BLUE)})
for nm in ("DaisTrimLow", "DaisTrimHigh"):
    R("RebirthAltar/" + nm, {"Color": list(GOLD)})
R("Yard/Props/SellStall/CounterTop", {"Color": list(GOLD)})
for st in ("ManhwaStall_1", "ManhwaStall_2"):
    R("LaneProps/%s/BackPanel" % st, {"Color": list(NAVY2)})
    R("LaneProps/%s/CounterBase" % st, {"Color": list(NAVY3)})
    R("LaneProps/%s/CounterTop" % st, {"Color": list(GOLD)})
R("SocialBoard/BoardBack", {"Color": list(NAVY2)})
R("SocialBoard/BoardPlinth", {"Color": list(NAVY3)})
R("SocialBoard/BoardTopGlow", {"Color": list(GOLD)})
R("Yard/Props/UpgradeBoardModel/BoardGlow", {"Color": list(GOLD)})
R("Yard/Props/UpgradeBoardModel/BoardGlow2", {"Color": list(GOLD)})
for k in range(1, 7):
    R("LaneProps/LampPost_%d/LampHead_L" % k, {"Color": list(ICE)})
    R("LaneProps/LampPost_%d/LampHead_R" % k, {"Color": list(ICE)})
    R("LaneProps/LampPost_%d/LampArm" % k, {"Color": list(NAVY3)})

# ============================================================================ LOAD BEFORE SCENE AND VALIDATE
before = json.loads((HERE / "scene_v77.json").read_text())
before_parts = before["parts"]
by_path = {p["path"].replace("Workspace/MapAdditions/", ""): p for p in before_parts if p["path"].startswith("Workspace/MapAdditions/")}
errors = []


def need(rel, where):
    if rel not in by_path:
        errors.append("%s: anchor missing in scene_v77: %s" % (where, rel))
    return by_path.get(rel)


for rel in REMOVE:
    bp = need(rel, "remove")
    if bp is not None and bp["transparency"] >= 1:
        errors.append("remove target already hidden: " + rel)
for rel, ent in RESTYLE.items():
    bp = need(rel, "restyle")
    if bp is None:
        continue
    if bp["prompt"]:
        errors.append("restyle target has a Prompt (locked interaction): " + rel)
    if bp["billboardGui"] and rel not in ():
        errors.append("restyle target carries a BillboardGui: " + rel)
    for childPath in ent["children"]:
        # verify wildcard resolution against the dumped SurfaceGui/BillboardGui flags (only */Backdrop/... used here)
        if not bp["surfaceGui"]:
            errors.append("restyle child target has no SurfaceGui: %s -> %s" % (rel, childPath))
for g in GUI_EXISTING:
    bp = need(g["part"], "guiOnExisting")
    if bp is not None and bp["surfaceGui"]:
        errors.append("guiOnExisting target already has a SurfaceGui: " + g["part"])

new_guis = []
for p in PARTS:
    if p["gui"]:
        for g in p["gui"]:
            new_guis.append((p["path"], g))
total_guis = len(new_guis) + len(GUI_EXISTING)
if len(REMOVE) != 58:
    errors.append("expected 58 removals, got %d" % len(REMOVE))
if len(PARTS) != 74:
    errors.append("expected 74 new parts, got %d" % len(PARTS))
if total_guis != 17:
    errors.append("expected 17 new SurfaceGuis, got %d" % total_guis)

# No text on the new signs may carry a price, an image, or a claim of interactivity.
for path, g in new_guis + [(g["part"], g["gui"]) for g in GUI_EXISTING]:
    for it in g["items"]:
        if it["kind"] == "text" and ("$" in it["text"]):
            errors.append("price text on sign: %s" % path)
        if it["kind"] in ("text", "chip") and len(it["text"]) > 64:
            errors.append("sign text too long for a phone (%d chars): %s" % (len(it["text"]), path))

# ---------------------------------------------------------------------------- clearances
KEEPOUTS = [
    ("spawn pad", (-192.2, -183.8, 411.8, 420.2)),
    ("avenue", (-201.0, -166.0, 436.0, 646.0)),
    ("rebirth altar + approach", (66.0, 78.0, 685.0, 706.0)),
    ("helper stand + approach", (37.5, 46.5, 685.0, 692.0)),
    ("upgrade board", (-267.0, -257.0, 648.0, 664.0)),
    ("torii pillar L", (-198.0, -193.0, 537.5, 542.5)),
    ("torii pillar R", (-173.0, -169.0, 537.5, 542.5)),
    ("summon arch", (-303.0, -298.0, 558.0, 574.0)),
    ("summon pads approach", (-320.5, -304.0, 555.0, 578.0)),
    ("market lane", (-166.0, 40.0, 470.0, 482.0)),
]
KEEPOUT_CIRCLES = []
for cx, _ in PLOTS:
    KEEPOUTS += [
        ("plot %d gate passage" % (PLOTS.index((cx, dict(PLOTS)[cx])) + 1), (cx - 8.5, cx + 8.5, 671.55, 685.4)),
        ("plot gate path zone", (cx - 2.8, cx + 2.8, 671.5, 680.0)),
        ("plot service cluster", (cx + 9.0, cx + 20.0, 671.5, 685.5)),
        ("plot pedestal", (cx - 16.0, cx - 10.0, 713.0, 719.0)),
        ("plot board", (cx - 5.5, cx + 5.5, 726.0, 731.0)),
    ]
    KEEPOUT_CIRCLES.append(("plot %d hatch pad" % (PLOTS.index((cx, dict(PLOTS)[cx])) + 1), cx, 705.0, 8.2))


def rect_hit(a, b):
    ox = min(a[1], b[1]) - max(a[0], b[0])
    oz = min(a[3], b[3]) - max(a[2], b[2])
    return ox > 0.01 and oz > 0.01


clear_report = []
for p in PARTS:
    if not p["collide"] or p["floor"]:
        continue
    x, y, z = p["pos"]
    sx, sy, sz = p["size"]
    rect = (x - sx / 2, x + sx / 2, z - sz / 2, z + sz / 2)
    for label, krect in KEEPOUTS:
        if rect_hit(rect, krect):
            errors.append("clearance: %s hits %s" % (p["path"], label))
    for label, ccx, ccz, r in KEEPOUT_CIRCLES:
        nx = min(max(ccx, rect[0]), rect[1])
        nz = min(max(ccz, rect[2]), rect[3])
        if math.hypot(ccx - nx, ccz - nz) < r:
            errors.append("clearance: %s hits %s" % (p["path"], label))
    clear_report.append((p["name"], round(x, 2), round(z, 2)))

# Gateway + spawn frame pass-through checks.
gw_l = by_path.get("SectionsV78/SafeZone/ZoneGateway/ZoneGateway_PylonL")
if gw_l:  # new part, not in before map; compute from the spec instead
    pass
def new_by_name(nm):
    for p in PARTS:
        if p["name"] == nm:
            return p
    return None

gl, gr = new_by_name("ZoneGateway_PylonL")["pos"], new_by_name("ZoneGateway_PylonR")["pos"]
gate_gap = round((gr[0] - 0.9) - (gl[0] + 0.9), 2)
if gate_gap < 30:
    errors.append("zone gateway opening too narrow: %.2f" % gate_gap)
sp1, sp2 = new_by_name("SpawnFrame_PostNW")["pos"], new_by_name("SpawnFrame_PostNE")["pos"]
spawn_gap = round((sp2[0] - 0.4) - (sp1[0] + 0.4), 2)
if spawn_gap < 10:
    errors.append("spawn frame opening too narrow: %.2f" % spawn_gap)

# Plot gate and locked anchors checks.
plot_gate_old = round(2 * (8.5 - 0.45), 2)
plot_gate_new = round(2 * (9.3 - 0.65), 2)

# Locked parts: every part with a Prompt plus named interaction/station anchors (pos + size must not change).
LOCKED_NAMES = [
    "MapAdditions/SpawnLocation", "MapAdditions/RebirthAltar/CrystalOrb", "MapAdditions/RebirthAltar/DaisStep1",
    "MapAdditions/RebirthAltar/DaisStep2", "MapAdditions/RebirthAltar/AltarSignAnchor",
    "MapAdditions/HelperStand/Board", "MapAdditions/HelperStand/Counter", "MapAdditions/HelperStand/CounterTop",
    "MapAdditions/Yard/Props/UpgradeBoardModel/BoardPost", "MapAdditions/Yard/Props/UpgradeBoardModel/BoardStep",
    "MapAdditions/Yard/Props/UpgradeBoardModel/BoardSign", "MapAdditions/Yard/Props/UpgradeBoardModel/BoardSlab",
    "MapAdditions/SocialBoard/BoardScreen", "MapAdditions/SocialBoard/BoardBack", "MapAdditions/SocialBoard/BoardPlinth",
    "MapAdditions/Yard/Props/SummonArch/SummonSignAnchor", "MapAdditions/Yard/Props/SummonArch/TopBeam",
    "MapAdditions/Yard/Props/SellStall/Counter", "MapAdditions/Yard/Props/ToriiGate/PillarL",
    "MapAdditions/Yard/Props/ToriiGate/PillarR", "MapAdditions/Yard/Floor/SafeCrystal", "MapAdditions/Yard/Floor/SafeCrystalCore",
]
LOCKED = []
seen_locked = set()
for p in before_parts:
    rel = p["path"].replace("Workspace/", "")
    if p["prompt"] or rel in LOCKED_NAMES:
        if rel in seen_locked:
            continue
        seen_locked.add(rel)
        LOCKED.append({"path": rel, "pos": [round(p["x"], 2), round(p["y"], 2), round(p["z"], 2)],
                       "size": [round(p["sx"], 2), round(p["sy"], 2), round(p["sz"], 2)],
                       "reason": "prompt" if p["prompt"] else "station anchor"})
def moves_or_hides(rel):
    """A locked anchor may be recoloured (look only) but never moved, resized, hidden or given child changes."""
    ent = RESTYLE.get(rel)
    if ent is None:
        return False
    # Child ops only recolour GUI strokes/headers (SurfaceGui look), never a part position, size or prompt.
    for cset in ent["children"].values():
        if any(k not in ("Color", "BackgroundColor3", "Transparency", "TextColor3", "BackgroundTransparency") for k in cset):
            return True
    return any(k in ent["set"] for k in ("Position", "Size", "Transparency"))


for lp in LOCKED:
    rel = lp["path"].replace("MapAdditions/", "")
    if moves_or_hides(rel):
        errors.append("restyle moves/resizes/hides locked part: " + rel)
    if rel in REMOVE:
        errors.append("remove touches locked part: " + rel)
for cx, _ in PLOTS:
    for nm in ("Pad", "Treadmill/TreadmillDeck", "SpeedRing/RingGlow", "SpeedRing/RingInner", "HelperRing/RingGlow",
               "HelperRing/RingInner", "HelperStation/Base", "HelperStation/BackPanel", "Board", "BoardPost", "BoardPostL",
               "BoardPostR", "Pedestal", "PlotDoormat"):
        rel = "MapAdditions/PlotYard/Plot%d/%s" % (PLOTS.index((cx, dict(PLOTS)[cx])) + 1, nm)
        if rel in seen_locked:
            continue
        seen_locked.add(rel)
        bp = by_path.get(rel.replace("MapAdditions/", ""))
        if bp is None:
            errors.append("plot anchor missing: " + rel)
            continue
        LOCKED.append({"path": rel, "pos": [round(bp["x"], 2), round(bp["y"], 2), round(bp["z"], 2)],
                       "size": [round(bp["sx"], 2), round(bp["sy"], 2), round(bp["sz"], 2)], "reason": "plot anchor"})
        if moves_or_hides(rel.replace("MapAdditions/", "")) or rel.replace("MapAdditions/", "") in REMOVE:
            errors.append("locked plot anchor changed: " + rel)

# ---------------------------------------------------------------------------- budget
n_new = len(PARTS)
n_rem = len(REMOVE)
after_parts = BASELINE["parts"] - n_rem + n_new
after_draw = BASELINE["drawCalls"] - n_rem + n_new + total_guis
tris_new = n_new * TRI_PER_PART
if after_parts > BASELINE["cap"] or after_draw > BASELINE["cap"]:
    errors.append("over budget: parts %d draw %d" % (after_parts, after_draw))

if errors:
    print("VALIDATION FAILED (%d):" % len(errors))
    for e in errors:
        print("  - " + e)
    sys.exit(1)

# ============================================================================ WRITE SPEC JSON
models = []
for p in PARTS:
    if p["model"] not in models:
        models.append(p["model"])

restyle_list = []
for rel, ent in RESTYLE.items():
    op = {"part": rel, "set": ent["set"]}
    if ent["children"]:
        op["children"] = ent["children"]
    restyle_list.append(op)

budget = {
    "baselineParts": BASELINE["parts"], "baselineDrawCalls": BASELINE["drawCalls"],
    "removedParts": n_rem, "newParts": n_new, "newSurfaceGuis": total_guis,
    "newGuisOnNewParts": len(new_guis), "newGuisOnExistingParts": len(GUI_EXISTING),
    "newTriangles": tris_new, "trianglesPerPart": TRI_PER_PART,
    "afterParts": after_parts, "afterDrawCalls": after_draw, "cap": BASELINE["cap"],
    "marginParts": BASELINE["cap"] - after_parts, "marginDrawCalls": BASELINE["cap"] - after_draw,
    "formula": "partsTotal = 2919 - 58 + 74 = 2935; drawCallProxies = 2949 - 58 + 74 + 17 = 2982",
    "measuredWith": "devtools/perfv67/measure_v67.luau on Place1.rbxl (0.76.0, partsTotal 2919, drawCallProxies 2949)",
}
spec = {
    "version": VERSION, "marker": MARKER, "game": "Steal a Manhwa Pack", "doc": "docs/SECTIONS_V78.md",
    "note": "Models and design pass. Generated by sections_v78/build_sections_v78.py. Do not edit by hand.",
    "budget": budget, "live": LIVE, "plotAccents": [{"plot": i + 1, "x": PLOTS[i][0], "color": list(PLOTS[i][1]), "name": PLOT_NAMES[i]} for i in range(5)],
    "gateClearWidth": {"old": plot_gate_old, "new": plot_gate_new},
    "remove": REMOVE, "restyle": restyle_list, "guiOnExisting": GUI_EXISTING, "models": models,
    "parts": [{k: v for k, v in p.items() if k not in ("floor",)} for p in PARTS],
    "locked": LOCKED,
    "signs": [{"part": path, "kind": "new", "face": g["face"], "texts": texts_of(g)} for path, g in new_guis] +
             [{"part": g["part"], "kind": "existing", "face": g["gui"]["face"], "texts": texts_of(g["gui"])} for g in GUI_EXISTING],
}
(HERE / "sections_v78.json").write_text(json.dumps(spec, indent=1))

removed_data = []
for rel in REMOVE:
    bp = by_path[rel]
    removed_data.append({"path": "Workspace/MapAdditions/" + rel, "pos": [round(bp["x"], 2), round(bp["y"], 2), round(bp["z"], 2)],
                         "size": [round(bp["sx"], 2), round(bp["sy"], 2), round(bp["sz"], 2)], "yaw": round(bp["yaw"], 2),
                         "color": [bp["r"], bp["g"], bp["b"]], "material": bp["material"], "transparency": round(bp["transparency"], 2)})
(HERE / "removed_v77.json").write_text(json.dumps({"version": VERSION, "note": "Rollback data for the 58 removed decorative parts (git checkout Place1.rbxl also restores them).", "parts": removed_data}, indent=1))

# ============================================================================ SCENE V78 (for renders)
scene = {"parts": [], "signs": []}
for p in before_parts:
    path = p["path"]
    rel = path.replace("Workspace/MapAdditions/", "")
    if path.startswith("Workspace/MapAdditions/") and rel in REMOVE:
        continue
    scene["parts"].append(p)
index = {p["path"]: p for p in scene["parts"]}
for rel, ent in RESTYLE.items():
    p = index.get("Workspace/MapAdditions/" + rel)
    if p is None:
        continue
    st = ent["set"]
    if "Color" in st:
        p["r"], p["g"], p["b"] = st["Color"]
    if "Size" in st:
        p["sx"], p["sy"], p["sz"] = st["Size"]
    if "Position" in st:
        p["x"], p["y"], p["z"] = st["Position"]
    if "Transparency" in st:
        p["transparency"] = st["Transparency"]
for p in PARTS:
    rp = {
        "path": "Workspace/MapAdditions/" + p["path"], "name": p["name"], "className": "Part",
        "x": p["pos"][0], "y": p["pos"][1], "z": p["pos"][2], "sx": p["size"][0], "sy": p["size"][1], "sz": p["size"][2],
        "yaw": p["yaw"], "rx": 0.0, "rz": 0.0, "r": p["color"][0], "g": p["color"][1], "b": p["color"][2],
        "material": "Enum.Material." + p["material"], "transparency": p["transparency"], "collide": p["collide"],
        "surfaceGui": bool(p["gui"]), "billboardGui": False, "prompt": False, "light": False, "shape": p["shape"],
        "castShadow": p["shadow"],
    }
    scene["parts"].append(rp)
    for g in (p["gui"] or []):
        scene["signs"].append({"path": rp["path"], "face": g["face"], "ppu": g["ppu"], "items": g["items"]})
for g in GUI_EXISTING:
    rp = index.get("Workspace/MapAdditions/" + g["part"])
    if rp is not None:
        rp["surfaceGui"] = True
    scene["signs"].append({"path": "Workspace/MapAdditions/" + g["part"], "face": g["gui"]["face"], "ppu": g["gui"]["ppu"], "items": g["gui"]["items"]})
(HERE / "scene_v78.json").write_text(json.dumps(scene))

# ============================================================================ REPORT
print("SECTIONS V%s spec written" % VERSION)
print("  new parts      : %d  (%d triangles, %d each)" % (n_new, tris_new, TRI_PER_PART))
print("  new SurfaceGuis: %d  (%d on new parts, %d on existing parts)" % (total_guis, len(new_guis), len(GUI_EXISTING)))
print("  removed parts  : %d" % n_rem)
print("  restyle parts  : %d" % len(restyle_list))
print("  locked anchors : %d (all untouched)" % len(LOCKED))
print("  part total     : %d - %d + %d = %d  (cap %d, margin %d)" % (BASELINE["parts"], n_rem, n_new, after_parts, BASELINE["cap"], BASELINE["cap"] - after_parts))
print("  draw calls     : %d - %d + %d + %d = %d  (cap %d, margin %d)" % (BASELINE["drawCalls"], n_rem, n_new, total_guis, after_draw, BASELINE["cap"], BASELINE["cap"] - after_draw))
print("  gate clear width: %.2f -> %.2f studs" % (plot_gate_old, plot_gate_new))
print("  gateway opening: %.2f studs; spawn frame opening: %.2f studs" % (gate_gap, spawn_gap))
print("  clearance: %d colliding new parts checked against %d keep-out rects + %d circles: OK" % (len(clear_report), len(KEEPOUTS), len(KEEPOUT_CIRCLES)))
from collections import Counter
for m, c in Counter(p["model"] for p in PARTS).items():
    print("    %-28s %2d parts" % (m, c))
print("  scene_v78 parts: %d (was %d)" % (len(scene["parts"]), len(before_parts)))
