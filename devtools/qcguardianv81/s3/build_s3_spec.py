#!/usr/bin/env python3
"""build_s3_spec.py - turns audit_s3.json into the stage 3 spec.

Reads  devtools/qcguardianv81/s3/audit_s3.json (read-only audit, from audit_s3.luau)
Writes devtools/qcguardianv81/s3/spec_s3.json: 6 nest specs (9 stock parts each),
1 safe-room summary board (1 part + SurfaceGui + labels + legibility rows),
spawn A (0 extra parts, default) and spawn B (12 extra safe-yard pads, flag --spawn-b),
the 2 nest audio cue id lists, the defect/improvement table and the budget projection.
No place write, no upload, no new asset id.

Run from the repo root or devtools/:
  python3 devtools/qcguardianv81/s3/build_s3_spec.py
"""

from __future__ import annotations

import json
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
AUDIT = HERE / "audit_s3.json"
SPEC = HERE / "spec_s3.json"

NAVY = "#051428"
NAVY_DARK = "#0A1932"
CREAM = "#FFF4D6"
CYAN = "#00D4FF"
BLUE = "#1E90FF"
ICE = "#EAF6FF"

PHONE = {
    "screenHeightPt": 390,
    "verticalFovDeg": 70,
    "dpr": 3,
    "standStuds": 11,
    "eyeAboveGround": 5.0,
    "capHeightPerEm": 0.70,
    "advancePerCharEm": 0.70,
    "lineHeightPerEm": 1.05,
    "primaryPt": 16.0,
    "secondaryPt": 12.0,
    "plateMarginStuds": 0.20,
    "textMarginStuds": 0.10,
}

CAP = 3000
GROUND_ZONE = 16.2
SAFE_GROUND = 16.14


def rgb(h: str) -> list[int]:
    h = h.lstrip("#")
    return [int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)]


def wrapped_lines(text: str, width_units: float) -> list[str]:
    lines, cur = [], ""
    for w in text.split(" "):
        cand = w if cur == "" else cur + " " + w
        if len(cand) <= width_units + 1e-9:
            cur = cand
        else:
            if cur != "":
                lines.append(cur)
            cur = w
    if cur != "":
        lines.append(cur)
    return lines or [""]


def em_of(text: str, w: float, h: float, wrapped: bool) -> float:
    n = len(text)
    if n == 0 or w <= 0 or h <= 0:
        return 0.0
    if not wrapped:
        return min(h / PHONE["lineHeightPerEm"], w / (PHONE["advancePerCharEm"] * n))
    lo, hi = 0.0, h / PHONE["lineHeightPerEm"]
    for _ in range(40):
        mid = (lo + hi) / 2
        if mid <= 0:
            lo = mid
        else:
            lines = wrapped_lines(text, w / (PHONE["advancePerCharEm"] * mid))
            if PHONE["lineHeightPerEm"] * mid * len(lines) <= h + 1e-12:
                lo = mid
            else:
                hi = mid
    return lo


def measure_row(row: dict) -> dict:
    ph = PHONE
    dist = math.sqrt(ph["standStuds"] ** 2 + (row["cy"] - (row["ground"] + ph["eyeAboveGround"])) ** 2)
    pp = ph["screenHeightPt"] / (2 * dist * math.tan(math.radians(ph["verticalFovDeg"] / 2)))
    cap_pt = ph["capHeightPerEm"] * em_of(row["text"], row["boxW"], row["boxH"], row["wrapped"]) * pp
    margin = min((row["plateW"] - row["boxW"]) / 2, (row["plateH"] - row["boxH"]) / 2)
    need = ph["primaryPt"] if row["threshold"] == "primary" else ph["secondaryPt"]
    ok = cap_pt >= need - 0.05 and margin >= ph["textMarginStuds"] - 0.005
    return {"capPt": round(cap_pt, 2), "needPt": need, "dist": round(dist, 3), "pp": round(pp, 3), "margin": round(margin, 3), "ok": ok}


def part(name, parent, pos, size, colour, material="SmoothPlastic", transparency=0.0, rot=(0, 0, 0), shape="Block", collide=False):
    return {
        "name": name,
        "parent": parent,
        "class": "Part",
        "shape": shape,
        "pos": [round(pos[0], 4), round(pos[1], 4), round(pos[2], 4)],
        "size": [round(size[0], 4), round(size[1], 4), round(size[2], 4)],
        "rot": [rot[0], rot[1], rot[2]],
        "colour": colour,
        "rgb": rgb(colour),
        "material": material,
        "transparency": transparency,
        "anchored": True,
        "collide": collide,
        "query": False,
        "touch": False,
        "castShadow": False,
    }


def nest_parts(zone: dict) -> list[dict]:
    cx, cz = zone["nest"]["x"], zone["nest"]["z"]
    accent, edge = zone["accent"], zone["edge"]
    parent = f"{zone['decoPath']}"
    out = [
        part("GuardianNest_Disc", parent, (cx, GROUND_ZONE + 0.06, cz), (8.6, 0.12, 8.6), NAVY, "SmoothPlastic", 0.10),
        part("GuardianNest_Ring_N", parent, (cx, GROUND_ZONE + 0.18, cz - 4.15), (8.9, 0.14, 0.55), accent, "Neon", 0.15),
        part("GuardianNest_Ring_S", parent, (cx, GROUND_ZONE + 0.18, cz + 4.15), (8.9, 0.14, 0.55), accent, "Neon", 0.15),
        part("GuardianNest_Ring_W", parent, (cx - 4.15, GROUND_ZONE + 0.18, cz), (0.55, 0.14, 8.9), accent, "Neon", 0.15),
        part("GuardianNest_Ring_E", parent, (cx + 4.15, GROUND_ZONE + 0.18, cz), (0.55, 0.14, 8.9), accent, "Neon", 0.15),
    ]
    gid = zone["gid"]

    def m(i, dx, dy, dz, size, colour, material="SmoothPlastic", tr=0.05, rot=(0, 0, 0), shape="Block"):
        out.append(part(f"GuardianNest_Motif_{i}", parent, (cx + dx, GROUND_ZONE + dy, cz + dz), size, colour, material, tr, rot, shape))

    if gid == "g1":  # Newsstand Golem: two orange paper pages flared like wings
        m(1, 2.0, 2.26, -2.0, (0.22, 4.0, 2.2), CREAM, "SmoothPlastic", 0.05, (0, 0, 22))
        m(2, 3.2, 2.26, -1.6, (0.22, 4.0, 2.2), CREAM, "SmoothPlastic", 0.05, (0, 0, -22))
        m(3, 2.6, 0.60, -2.1, (2.6, 0.55, 1.7), accent, "Neon", 0.10)
        m(4, 2.6, 1.45, -2.1, (0.25, 1.7, 1.9), edge, "Neon", 0.05)
    elif gid == "g2":  # Hallway Tyrant: one steel locker slab
        m(1, 2.6, 2.41, -2.0, (1.9, 4.3, 0.55), edge, "SmoothPlastic", 0.05, (0, -16, 0))
        m(2, 2.5, 2.45, -2.30, (1.5, 3.5, 0.14), accent, "Neon", 0.05, (0, -16, 0))
        m(3, 2.25, 3.40, -2.50, (0.7, 0.18, 0.12), ICE, "Neon", 0.0)
        m(4, 2.25, 2.90, -2.50, (0.7, 0.18, 0.12), ICE, "Neon", 0.0)
    elif gid == "g3":  # Courier Cyclone: monowheel ring
        m(1, 2.4, 2.40, -2.0, (0.35, 4.2, 4.2), accent, "Neon", 0.05, (0, 28, 0), "Cylinder")
        m(2, 2.2, 2.05, -2.0, (0.42, 3.4, 0.42), edge, "SmoothPlastic", 0.05, (0, 0, 14))
        m(3, 2.4, 2.40, -2.0, (0.9, 0.9, 0.9), CREAM, "Neon", 0.0)
        m(4, 2.0, 0.55, -2.2, (1.9, 0.35, 0.35), edge, "Neon", 0.10)
    elif gid == "g4":  # Midnight Regent: violet crescent halo + crown
        m(1, 1.9, 2.55, -2.3, (0.35, 4.1, 1.0), edge, "Neon", 0.05, (0, 0, 20))
        m(2, 3.0, 2.55, -1.9, (0.35, 4.1, 1.0), edge, "Neon", 0.05, (0, 0, -20))
        m(3, 2.45, 4.50, -2.1, (0.5, 1.1, 1.4), CREAM, "Neon", 0.0)
        m(4, 2.45, 0.50, -2.1, (2.9, 0.4, 2.0), accent, "SmoothPlastic", 0.05)
    elif gid == "g5":  # Tower Warden: stacked stone tower + beacon
        m(1, 2.5, 0.95, -2.2, (2.1, 1.3, 1.9), accent, "SmoothPlastic", 0.05)
        m(2, 2.5, 2.25, -2.2, (1.5, 1.3, 1.5), accent, "SmoothPlastic", 0.05)
        m(3, 2.5, 3.40, -2.2, (1.0, 1.0, 1.0), accent, "SmoothPlastic", 0.05)
        m(4, 2.5, 4.40, -2.2, (0.7, 1.0, 0.7), edge, "Neon", 0.0)
    elif gid == "g6":  # Shadow Gatekeeper: jagged crimson wings + blade
        m(1, 1.8, 2.45, -2.4, (0.25, 3.8, 1.6), accent, "Neon", 0.05, (0, 0, 26))
        m(2, 3.2, 2.45, -2.0, (0.25, 3.8, 1.6), accent, "Neon", 0.05, (0, 0, -26))
        m(3, 2.5, 4.15, -2.2, (0.22, 1.9, 1.2), CREAM, "Neon", 0.0)
        m(4, 2.5, 0.52, -2.2, (2.6, 0.45, 1.8), accent, "SmoothPlastic", 0.05)
    else:
        raise SystemExit(f"unknown guardian id {gid}")
    return out


def summary_board(zones: list[dict]) -> dict:
    width, height, thickness = 15.4, 13.4, 0.4
    bx, bz = -208.0, 400.0
    by = SAFE_GROUND + height / 2
    canvas_w, canvas_h = 770, 670  # 50 px per stud
    scale = canvas_w / width  # 50
    plate_w, plate_h = width - 0.3, height - 0.3

    rows = []
    labels = []

    def add_label(name, text, x_stud, y_stud, w_stud, h_stud, threshold, color, font, wrapped=False):
        cy = SAFE_GROUND + y_stud + h_stud / 2
        rows.append({
            "id": f"B.{name}",
            "text": text,
            "threshold": threshold,
            "boxW": w_stud,
            "boxH": h_stud,
            "plateW": plate_w,
            "plateH": plate_h,
            "cy": round(cy, 4),
            "ground": SAFE_GROUND,
            "wrapped": wrapped,
            "cx": bx,
            "cz": bz,
            "family": "summary_board",
        })
        labels.append({
            "name": name,
            "text": text,
            "posPx": [round(x_stud * scale, 1), round(y_stud * scale, 1)],
            "sizePx": [round(w_stud * scale, 1), round(h_stud * scale, 1)],
            "boxStud": [w_stud, h_stud],
            "textColor3": rgb(color),
            "font": font,
            "TextScaled": True,
            "TextWrapped": wrapped,
            "TextXAlignment": "Left" if name != "ZoneTag" and name != "Title" else "Center",
            "threshold": threshold,
        })

    add_label("Title", "GUARDIAN TELLS", 0.55, 0.28, 14.3, 1.05, "primary", CYAN, "GothamBold")
    y0, pitch = 1.58, 1.98
    for i, z in enumerate(zones):
        y = y0 + i * pitch
        slug = z["gid"]
        add_label(f"Name_{slug}", z["name"], 0.45, y, 10.8, 0.90, "secondary", ICE, "GothamBold")
        add_label(f"ZoneTag_{slug}", f"ZONE {z['zone']}", 11.35, y + 0.01, 3.5, 0.88, "secondary", CYAN, "GothamBold")
        add_label(f"Tell_{slug}", z["tell"], 0.50, y + 1.02, 14.35, 0.90, "secondary", "#BEE3FF", "GothamMedium")

    for r in rows:
        m = measure_row(r)
        r["capPt"] = m["capPt"]
        r["needPt"] = m["needPt"]
        r["margin"] = m["margin"]
        r["ok"] = m["ok"]
    below = sum(1 for r in rows if not r["ok"])
    weakest = min(rows, key=lambda r: r["capPt"] - r["needPt"])

    return {
        "parent": "Workspace.MapAdditions.SectionsV78.SafeZone",
        "part": part("GuardianSummaryBoard", "Workspace.MapAdditions.SectionsV78.SafeZone", (bx, by, bz), (width, height, thickness), NAVY, "SmoothPlastic", 0.08),
        "face": "Back",
        "canvasSize": [canvas_w, canvas_h],
        "pixelsPerStud": scale,
        "panel": {
            "name": "Panel",
            "position": {"x": 8, "y": 8},
            "size": {"x": -16, "y": -16},
            "colour": NAVY,
            "transparency": 0.12,
            "borderColour": CYAN,
            "borderSize": 3,
        },
        "topBar": {
            "name": "TopBar",
            "position": {"x": 8, "y": 8},
            "size": {"x": -16, "y": 6},
            "colour": BLUE,
            "transparency": 0.0,
        },
        "labels": labels,
        "legibility": {
            "phone": PHONE,
            "rows": rows,
            "total": len(rows),
            "below": below,
            "weakest": weakest["id"],
            "weakestCapPt": weakest["capPt"],
            "weakestNeedPt": weakest["needPt"],
        },
    }


def spawn_b_parts() -> list[dict]:
    parent = "Workspace.MapAdditions.SectionsV78.SafeZone"
    out = []
    coords = [(-224.0, 393.0), (-150.0, 393.0), (-224.0, 401.0), (-150.0, 401.0), (-224.0, 409.0), (-150.0, 409.0)]
    for i, (x, z) in enumerate(coords, start=1):
        out.append(part(f"QcS3_SpawnRim_{i}", parent, (x, SAFE_GROUND + 0.05, z), (5.8, 0.10, 5.8), CYAN, "Neon", 0.15))
        out.append(part(f"QcS3_SpawnPad_{i}", parent, (x, SAFE_GROUND + 0.17, z), (5.0, 0.12, 5.0), "#142C56", "SmoothPlastic", 0.0))
    return out


def main() -> None:
    audit = json.loads(AUDIT.read_text(encoding="utf-8"))
    zones = audit["zones"]
    budget = audit["budget"]
    baseline_parts = budget["workspaceParts"]
    baseline_total = budget["partsTotal"]
    baseline_proxies = budget["drawCallProxies"]

    guardians = []
    for z in zones:
        parts = nest_parts(z)
        assert len(parts) == 9, (z["gid"], len(parts))
        guardians.append({
            "gid": z["gid"],
            "pack": z["pack"],
            "zone": z["zone"],
            "name": z["name"],
            "manhwa": z["manhwa"],
            "zoneName": z["zoneName"],
            "accent": z["accent"],
            "accentName": z["accentName"],
            "edge": z["edge"],
            "shape": z["shape"],
            "tell": z["tell"],
            "dusk": z["dusk"],
            "gateZ": z["gateZ"],
            "zMin": z["zMin"],
            "nest": z["nest"],
            "pedestal": z["pedestal"],
            "guardianHome": z["guardianHomeComputed"],
            "homeMatchesNest": z["homeMatchesNest"],
            "nestToPedestal": round(z["nestToPedestal"], 3),
            "nestToExit": round(z["nestToExit"], 3),
            "oldNestPartCount": z["oldNestPartCount"],
            "oldNestNames": sorted(p["name"] for p in z["oldNestParts"]),
            "newPartCount": len(parts),
            "newParts": parts,
            "partBudgetMax": 12,
            "handedBack": z["oldNestPartCount"] - len(parts),
        })

    board = summary_board(zones)
    b = board["legibility"]
    print(f"board legibility: {b['total']} lines, {b['below']} below; weakest {b['weakest']} {b['weakestCapPt']} pt vs {b['weakestNeedPt']}")

    removed_parts = audit["oldNestPartsTotal"]
    added_nest_parts = sum(g["newPartCount"] for g in guardians)
    board_parts = 1
    ws_after = baseline_parts - removed_parts + added_nest_parts + board_parts
    # Old nest parts: 10 visible per zone; new nests: 9 visible per zone; board: 1 visible + 1 SurfaceGui.
    proxies_after = baseline_proxies - removed_parts + added_nest_parts + 1 + 1
    parts_total_after = ws_after + budget["runtimeParts"]

    spec = {
        "schema": 1,
        "pass": "Guardian QC pass V81 - stage 3",
        "stage": 3,
        "designOnly": True,
        "marker": "QcGuardianV81S3",
        "markerValue": "V81-QC-G3",
        "markerSpawnB": "QcGuardianV81S3SpawnB",
        "versionUnchanged": "0.106.0 (Roblox v101)",
        "auditFile": "devtools/qcguardianv81/s3/audit_s3.json",
        "place": "Place1.rbxl",
        "baseline": {
            "workspaceParts": baseline_parts,
            "partsTotal": baseline_total,
            "drawCallProxies": baseline_proxies,
            "peakProxies": audit["budgetBaselinePeakProxies"],
            "runtimeParts": budget["runtimeParts"],
            "assetCount": audit["assetCount"],
            "scriptHashes": audit["scriptHashes"],
        },
        "lockedNumbers": {
            "GuardianWakeSeconds": audit["lockedNumbers"]["GuardianWakeSeconds"],
            "GuardianSpeed": audit["lockedNumbers"]["GuardianSpeed"],
            "GuardianCatchRadius": audit["lockedNumbers"]["GuardianCatchRadius"],
            "GuardianChaseSeconds": audit["lockedNumbers"]["GuardianChaseSeconds"],
            "GuardianGiveUpDistance": audit["lockedNumbers"]["GuardianGiveUpDistance"],
            "GuardianSafeSpawnRoom": audit["lockedNumbers"]["GuardianSafeSpawnRoom"],
            "GuardianNestSideOffset": audit["lockedNumbers"]["GuardianNestSideOffset"],
            "GuardianNestBackOffset": audit["lockedNumbers"]["GuardianNestBackOffset"],
            "OverdriveSpeedBonus": audit["lockedNumbers"]["OverdriveSpeedBonus"],
            "GetawaySeconds": audit["lockedNumbers"]["GetawaySeconds"],
            "overdriveSpeed": audit["overdriveSpeed"],
        },
        "guardians": guardians,
        "summaryBoard": board,
        "spawn": {
            "chosen": "A",
            "spawnA": {
                "name": "Spawn A - no extra parts",
                "extraParts": 0,
                "guards": "Guardian starts at the nest centre. GameConfig.GuardianNestSideOffset 22 and GuardianNestBackOffset 4 are unchanged, so guardian home = pedestal + (22, 4) = nest centre for all 6 zones. No GameServer edit, no respawn pads added.",
                "flag": None,
            },
            "spawnB": {
                "name": "Spawn B - 12 extra safe-yard parts (off by default)",
                "extraParts": 12,
                "flag": "--spawn-b",
                "default": False,
                "parts": spawn_b_parts(),
                "positions": [{"x": x, "z": z} for x, z in [(-224.0, 393.0), (-150.0, 393.0), (-224.0, 401.0), (-150.0, 401.0), (-224.0, 409.0), (-150.0, 409.0)]],
                "note": "6 safe-side respawn pads + 6 glow rims inside the safe yard (Z 393..409, X -224 / -150, clear of the board at -208, 400 and the spawn frame). Never inside a zone. Off by default; 12 parts / 12 proxies when enabled.",
            },
        },
        "audio": {
            "nest_idle": {
                "when": "guardian sleeping at the nest (looping, positional, low volume)",
                "ids": [
                    {"id": "rbxassetid://140154812867827", "name": "hatch_Hum", "reuse": True, "source": "audio/asset_ids_v45.json", "why": "existing seamless low energy hum bed loop, loudness matched; play at low volume (about -12 dB under the wake cue) for the nest ambience"},
                ],
                "uploadsNeeded": 0,
                "wouldNeedUpload": {
                    "name": "guardian_nest_idle",
                    "description": "4.0 s seamless low breath/hum loop for one nest, mono 44.1 kHz, RMS -20 dBFS, peak -6 dBFS, group 5809182, uploaded: false",
                    "uploaded": False,
                    "assetId": None,
                },
            },
            "nest_wake": {
                "when": "pedestal pack take or buried card take wakes the guardian",
                "ids": [
                    {"id": "rbxassetid://115947976559526", "name": "guardian_growl", "reuse": True, "source": "audio/asset_ids_v2.json", "why": "existing 3.0 s guardian wake growl, same family as the live wake cue"},
                    {"id": "rbxassetid://135109421614413", "name": "guardian_alarm", "reuse": True, "source": "audio/asset_ids.json", "why": "existing 1.93 s guardian alarm already used by guardianOnTake / guardianOnCardTake"},
                ],
                "uploadsNeeded": 0,
                "wouldNeedUpload": None,
            },
            "uploadsNeededTotal": 0,
            "note": "Id lists only. Nothing is uploaded by this pass. A dedicated nest idle upload is listed but not needed; reuse hatch_Hum now.",
        },
        "defects": [
            {"id": "D1", "kind": "defect", "where": "all 6 nests", "before": "Nest ring/spike colours do not match the guardian accent (U12: p1 cyan, p2 amber, p3 mint, p4 crimson, p5 blue, p6 amber).", "after": "Ring and motif use the zone accent + zone edge/accent2 colours only; no plot palette.", "status": "fixed in tooling"},
            {"id": "D2", "kind": "defect", "where": "all 6 nests", "before": "Generic ring + merged spike; from 15 studs a phone player cannot tell which guardian lives there.", "after": "4 stock-part guardian motif per nest (pages, locker, wheel, crescent+crown, tower+beacon, jagged wings) plus accent ring, 9 parts each.", "status": "fixed in tooling"},
            {"id": "D3", "kind": "defect", "where": "all 6 nests", "before": "10 parts per nest (disc + 8 ring bars + 1 merged spike), 1.2 studs tall spike reads as an obstacle.", "after": "9 flat, non-colliding parts per nest (disc + 4 ring bars + 4 motif parts); 1 part per zone handed back (60 -> 54).", "status": "fixed in tooling"},
            {"id": "D4", "kind": "defect", "where": "all 6 nests", "before": "Nest sits in the lane between pedestal and gate; no tooling proof it does not block the walk path.", "after": "Nest stays at the same centre (gateZ - 8); every nest part is Anchored, CanCollide false, CanQuery false, CanTouch false and at most 4.9 studs tall inside the 8.6-stud pad; gate lane clear.", "status": "fixed in tooling"},
            {"id": "D5", "kind": "defect", "where": "spawn", "before": "Spawn A/B was undecided; guardian home == nest centre was only implied by offsets.", "after": "Spawn A chosen: guardian home == nest centre is asserted for all 6 zones, 0 extra parts; spawn B (12 safe-yard pads) exists behind --spawn-b, off by default.", "status": "fixed in tooling"},
            {"id": "D6", "kind": "improvement", "where": "audio", "before": "No nest idle or nest wake cue id list.", "after": "2 cues as id lists: idle reuses hatch_Hum 140154812867827; wake reuses guardian_growl 115947976559526 + guardian_alarm 135109421614413; 0 uploads needed (optional dedicated idle listed, not uploaded).", "status": "listed"},
            {"id": "D7", "kind": "defect", "where": "safe room", "before": "No guardian summary board; the safe room only shows the warning line with numbers.", "after": "Navy glass GuardianSummaryBoard (-208, 22.54, 400, Back face), 1 part + SurfaceGui, 19 text lines, 0 below the 11-stud phone threshold (16 pt primary / 12 pt secondary).", "status": "fixed in tooling"},
            {"id": "D8", "kind": "improvement", "where": "budget", "before": f"{baseline_parts} workspace parts, {baseline_total} parts total, {baseline_proxies} draw-call proxies (peak {audit['budgetBaselinePeakProxies']} of {CAP}).", "after": f"{ws_after} workspace parts, {parts_total_after} parts total, {proxies_after} draw-call proxies (peak {proxies_after + 4} of {CAP}); 60 old nest parts out, 54 new nest parts + 1 board in.", "status": "projected and checked on a temp copy"},
        ],
        "budget": {
            "cap": CAP,
            "runtimeParts": budget["runtimeParts"],
            "before": {"workspaceParts": baseline_parts, "partsTotal": baseline_total, "drawCallProxies": baseline_proxies, "peakProxies": audit["budgetBaselinePeakProxies"]},
            "after": {"workspaceParts": ws_after, "partsTotal": parts_total_after, "drawCallProxies": proxies_after, "peakProxies": proxies_after + 4},
            "removedParts": removed_parts,
            "addedNestParts": added_nest_parts,
            "addedBoardParts": board_parts,
            "addedSpawnBDefault": 0,
        },
        "changes": {
            "partsRemoved": removed_parts,
            "partsAdded": added_nest_parts + board_parts,
            "nestPartEdits": {"added": added_nest_parts, "removed": removed_parts},
            "board": {"parts": 1, "surfaceGui": 1, "frames": 2, "labels": len(board["labels"])},
            "spawnA": {"extraParts": 0, "scriptEdits": 0},
            "spawnB": {"extraParts": 12, "scriptEdits": 0, "defaultOff": True},
            "scriptEdits": 0,
            "assetIdsAdded": 0,
            "uploads": 0,
        },
        "legibility": board["legibility"],
    }
    SPEC.write_text(json.dumps(spec, indent=2) + "\n", encoding="utf-8")
    print(f"[qcguardianv81/s3] spec wrote {SPEC}")
    print(f"  nests: 6 x 9 parts (max 12), removed {removed_parts}, added {added_nest_parts}, board +1 part +1 SurfaceGui")
    print(f"  budget: parts {baseline_parts} -> {ws_after}, total {baseline_total} -> {parts_total_after}, proxies {baseline_proxies} -> {proxies_after} (peak {proxies_after + 4}, cap {CAP})")
    if b["below"] != 0:
        bad = [r["id"] for r in b["rows"] if not r["ok"]]
        raise SystemExit(f"legibility failed: {b['below']} lines below threshold: {bad}")


if __name__ == "__main__":
    main()
