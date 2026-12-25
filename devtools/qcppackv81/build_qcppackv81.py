#!/usr/bin/env python3
"""build_qcppackv81.py — turns audit_v81.json into the QC Pack V81 spec.

Reads  devtools/qcppackv81/audit_v81.json (from audit_qcppackv81.luau, read-only)
       devtools/extracted/ServerScriptService.GameServer.luau (anchors for the 4 script edits)
       devtools/extracted/ReplicatedStorage.CardData.luau (pack names, card counts, zones)
Writes devtools/qcppackv81/qcppack_v81.json: stage 1 / 2 / 3 plans, defect table, phone
legibility rows (before / after) and the budget projection. No place write, no upload.

Run from the repo root or devtools/:
  python3 devtools/qcppackv81/build_qcppackv81.py
"""

import json
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
AUDIT = HERE / "audit_v81.json"
SPEC = HERE / "qcppack_v81.json"
GAMESERVER = ROOT / "devtools" / "extracted" / "ServerScriptService.GameServer.luau"
CARDDATA = ROOT / "devtools" / "extracted" / "ReplicatedStorage.CardData.luau"

NAVY1 = [5, 20, 40]
NAVY2 = [10, 25, 50]
NAVY3 = [20, 44, 86]
CYAN = [0, 212, 255]
BLUE = [30, 144, 255]
GOLD = [255, 190, 60]  # #ffbe3c, the locked gold used by ZONEDRESS_V80
MINT = [140, 255, 210]
PURPLE = [168, 85, 247]
ICE = [242, 248, 255]
# Locked ZONEDRESS_V80 zone accents, one per zone (p1 and p6 share the gold bookend).
ZONE_ACCENT = {1: GOLD, 2: CYAN, 3: MINT, 4: PURPLE, 5: BLUE, 6: GOLD}

CAP = 3000
RUNTIME = 893
WS = "Workspace.MapAdditions."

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


# ===== phone legibility model (same numbers as QcPackV81.luau and the stations pass) =====
def wrapped_lines(text, width_units):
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


def em_of(text, w, h, wrapped):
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
            continue
        lines = wrapped_lines(text, w / (PHONE["advancePerCharEm"] * mid))
        if PHONE["lineHeightPerEm"] * mid * len(lines) <= h + 1e-12:
            lo = mid
        else:
            hi = mid
    return lo


def pt_per_stud(dist):
    return PHONE["screenHeightPt"] / (2 * dist * math.tan(math.radians(PHONE["verticalFovDeg"] / 2)))


def dist_to_text(cy, ground):
    return math.sqrt(PHONE["standStuds"] ** 2 + (cy - (ground + PHONE["eyeAboveGround"])) ** 2)


def measure_row(row):
    """row: {id, text, wrapped, boxW, boxH, cx, cy, cz, ground, plateW, plateH, threshold}
    The text box is centred on (cx, cy, cz); the plate / panel is centred on the same point.
    Returns cap (pt), distance, margins, ok."""
    ground = row["ground"]
    dist = dist_to_text(row["cy"], ground)
    pp = pt_per_stud(dist)
    w = row["boxW"]
    h = row["boxH"]
    cap = PHONE["capHeightPerEm"] * em_of(row["text"], w, h, row["wrapped"]) * pp
    margin_text = min((row["plateW"] - w) / 2, (row["plateH"] - h) / 2)
    need = PHONE["primaryPt"] if row["threshold"] == "primary" else PHONE["secondaryPt"]
    ok = cap >= need - 0.05 and margin_text >= PHONE["textMarginStuds"] - 0.005
    return {"cap": round(cap, 2), "dist": round(dist, 2), "pp": round(pp, 3), "marginText": round(margin_text, 3), "need": need, "ok": ok}


def make_rows(rows):
    out = []
    for r in rows:
        m = measure_row(r)
        rr = dict(r)
        rr.update(m)
        out.append(rr)
    return out


# ===== parse extracted sources =====
def load_packs():
    src = CARDDATA.read_text(encoding="utf-8")
    packs = []
    for m in re.finditer(r'id = "(p\d+)",\s*\n\s*name = "([^"]+)",\s*\n\s*zone = (\d+),\s*\n\s*cardCount = (\d+),', src):
        packs.append({"id": m.group(1), "name": m.group(2), "zone": int(m.group(3)), "cardCount": int(m.group(4))})
    packs.sort(key=lambda p: p["id"])
    if len(packs) != 6:
        raise SystemExit(f"expected 6 packs in CardData.packs, found {len(packs)}")
    return {p["id"]: p for p in packs}


def slice_between(src, start, end):
    a = src.find(start)
    if a < 0:
        return ""
    b = src.find(end, a + len(start))
    if b < 0:
        return ""
    return src[a:b + len(end)]


def brace_block(src, start):
    a = src.find(start)
    if a < 0:
        return ""
    depth, i = 0, a
    while i < len(src):
        if src[i] == "{":
            depth += 1
        elif src[i] == "}":
            depth -= 1
            if depth == 0:
                return src[a:i + 1]
        i += 1
    return ""


# ===== stage 3 script edits (anchored, idempotent, reversible) =====
ACCENTS_OLD = (
    "local PEDESTAL_ACCENTS = {\n"
    "\tColor3.fromRGB(0, 212, 255),\n"
    "\tColor3.fromRGB(0, 212, 255),\n"
    "\tColor3.fromRGB(0, 212, 255),\n"
    "\tColor3.fromRGB(178, 102, 255),\n"
    "\tColor3.fromRGB(178, 102, 255),\n"
    "\tColor3.fromRGB(255, 204, 64),\n"
    "}"
)
ACCENTS_NEW = (
    "-- QC Pack V81 stage 2: locked ZONEDRESS_V80 zone accents (p1 gold, p2 cyan, p3 mint, p4 purple, p5 blue, p6 gold).\n"
    "local PEDESTAL_ACCENTS = {\n"
    "\tColor3.fromRGB(255, 190, 60),\n"
    "\tColor3.fromRGB(0, 212, 255),\n"
    "\tColor3.fromRGB(140, 255, 210),\n"
    "\tColor3.fromRGB(168, 85, 247),\n"
    "\tColor3.fromRGB(30, 144, 255),\n"
    "\tColor3.fromRGB(255, 190, 60),\n"
    "}"
)
LABEL_OLD = (
    '\t\t\t\tfor _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do\n'
    '\t\t\t\t\tlocal sg = Instance.new("SurfaceGui")\n'
    "\t\t\t\t\tsg.Face = face\n"
    "\t\t\t\t\tsg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud\n"
    "\t\t\t\t\tsg.PixelsPerStud = 56\n"
    "\t\t\t\t\tsg.Parent = visual\n"
    '\t\t\t\t\tlocal t = Instance.new("TextLabel")\n'
    "\t\t\t\t\tt.BackgroundColor3 = Color3.fromRGB(238, 238, 242)\n"
    "\t\t\t\t\tt.BorderSizePixel = 0\n"
    "\t\t\t\t\tt.Size = UDim2.new(1, 0, 1, 0)\n"
    '\t\t\t\t\tt.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)\n'
    "\t\t\t\t\tt.TextColor3 = Color3.fromRGB(35, 30, 40)\n"
    '\t\t\t\t\tt.Text = string.upper(pack.name) .. "\\n" .. pack.cardCount .. " CARDS"\n'
    "\t\t\t\t\tt.TextScaled = true\n"
    "\t\t\t\t\tt.Parent = sg\n"
    '\t\t\t\t\tlocal stroke = Instance.new("UIStroke")\n'
    "\t\t\t\t\tstroke.Thickness = 6\n"
    "\t\t\t\t\tstroke.Color = zoneColor\n"
    "\t\t\t\t\tstroke.Parent = t\n"
    "\t\t\t\tend\n"
)
LABEL_NEW = (
    "\t\t\t\t-- QC Pack V81 stage 3: the pack name and card count moved from the 3.4-stud box face\n"
    "\t\t\t\t-- to the read-able overhead PackSign billboard built below the prompt (same words).\n"
)
PROMPT_OLD = (
    '\t\t\t\tlocal prompt = Instance.new("ProximityPrompt")\n'
    '\t\t\t\tprompt.ActionText = "Take Pack"\n'
    "\t\t\t\tprompt.ObjectText = pack.name\n"
    "\t\t\t\tprompt.HoldDuration = 0\n"
    "\t\t\t\tprompt.MaxActivationDistance = 12\n"
    "\t\t\t\tprompt.RequiresLineOfSight = false\n"
    "\t\t\t\tprompt.Parent = ped\n"
)
PROMPT_NEW = (
    "\t\t\t\t-- QC Pack V81 stage 3: readable pack sign (same words: pack name, card count, Take Pack).\n"
    "\t\t\t\t-- Size 11.0 x 4.6 studs at 5.2 studs above the pedestal; phone model rows P*.T / P*.C / P*.A.\n"
    '\t\t\t\tlocal sign = Instance.new("BillboardGui")\n'
    '\t\t\t\tsign.Name = "PackSign"\n'
    "\t\t\t\tsign.Size = UDim2.fromScale(11.0, 4.6)\n"
    "\t\t\t\tsign.StudsOffsetWorldSpace = Vector3.new(0, 5.2, 0)\n"
    "\t\t\t\tsign.MaxDistance = 60\n"
    "\t\t\t\tsign.LightInfluence = 0\n"
    "\t\t\t\tsign.Adornee = ped\n"
    "\t\t\t\tsign.Parent = ped\n"
    '\t\t\t\tlocal plate = Instance.new("Frame")\n'
    '\t\t\t\tplate.Name = "Plate"\n'
    "\t\t\t\tplate.Size = UDim2.fromScale(1, 1)\n"
    "\t\t\t\tplate.BackgroundColor3 = Color3.fromRGB(10, 25, 50)\n"
    "\t\t\t\tplate.BackgroundTransparency = 0.08\n"
    "\t\t\t\tplate.BorderSizePixel = 0\n"
    "\t\t\t\tplate.Parent = sign\n"
    '\t\t\t\tlocal corner = Instance.new("UICorner")\n'
    "\t\t\t\tcorner.CornerRadius = UDim.new(0, 18)\n"
    "\t\t\t\tcorner.Parent = plate\n"
    '\t\t\t\tlocal edge = Instance.new("UIStroke")\n'
    "\t\t\t\tedge.Color = zoneColor\n"
    "\t\t\t\tedge.Thickness = 3\n"
    "\t\t\t\tedge.Parent = plate\n"
    "\t\t\t\tlocal function signText(name, text, yScale, yPos, color)\n"
    '\t\t\t\t\tlocal lbl = Instance.new("TextLabel")\n'
    "\t\t\t\t\tlbl.Name = name\n"
    "\t\t\t\t\tlbl.BackgroundTransparency = 1\n"
    "\t\t\t\t\tlbl.AnchorPoint = Vector2.new(0.5, 0)\n"
    "\t\t\t\t\tlbl.Position = UDim2.fromScale(0.5, yPos)\n"
    "\t\t\t\t\tlbl.Size = UDim2.fromScale(0.927, yScale)\n"
    '\t\t\t\t\tlbl.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)\n'
    "\t\t\t\t\tlbl.TextColor3 = color\n"
    "\t\t\t\t\tlbl.Text = text\n"
    "\t\t\t\t\tlbl.TextScaled = true\n"
    "\t\t\t\t\tlbl.TextWrapped = true\n"
    "\t\t\t\t\tlbl.Parent = plate\n"
    "\t\t\t\t\treturn lbl\n"
    "\t\t\t\tend\n"
    '\t\t\t\tsignText("Title", string.upper(pack.name), 0.435, 0.04, Color3.fromRGB(242, 248, 255))\n'
    '\t\t\t\tsignText("Cards", pack.cardCount .. " CARDS", 0.163, 0.50, zoneColor)\n'
    '\t\t\t\tsignText("Action", "Take Pack", 0.217, 0.70, Color3.fromRGB(0, 212, 255))\n'
    '\t\t\t\tlocal prompt = Instance.new("ProximityPrompt")\n'
    '\t\t\t\tprompt.ActionText = "Take Pack"\n'
    "\t\t\t\tprompt.ObjectText = pack.name\n"
    "\t\t\t\tprompt.HoldDuration = 0\n"
    "\t\t\t\tprompt.MaxActivationDistance = 12\n"
    "\t\t\t\tprompt.RequiresLineOfSight = false\n"
    "\t\t\t\tprompt.Parent = ped\n"
)
TAKEN_OLD = (
    '\tlocal prompt = ped:FindFirstChildOfClass("ProximityPrompt")\n'
    "\tif prompt then\n"
    "\t\tprompt.Enabled = not taken\n"
    "\tend\n"
)
TAKEN_NEW = (
    '\tlocal prompt = ped:FindFirstChildOfClass("ProximityPrompt")\n'
    "\tif prompt then\n"
    "\t\tprompt.Enabled = not taken\n"
    "\tend\n"
    '\t-- QC Pack V81 stage 3: hide the world pack sign while the stand is empty.\n'
    '\tlocal packSign = ped:FindFirstChild("PackSign")\n'
    "\tif packSign and packSign:IsA(\"BillboardGui\") then\n"
    "\t\tpackSign.Enabled = not taken\n"
    "\tend\n"
)


def main():
    audit = json.loads(AUDIT.read_text(encoding="utf-8"))
    gs = GAMESERVER.read_text(encoding="utf-8")
    packs = load_packs()

    # anchors must exist exactly once in the extracted GameServer source and match the audit
    for name, old, audit_key in (
        ("accents", ACCENTS_OLD, audit["script"]["packBox"]["accentsBlock"]),
        ("label", LABEL_OLD, audit["script"]["packBox"]["labelBlock"]),
        ("prompt", PROMPT_OLD, audit["script"]["packBox"]["promptParentBlock"]),
        ("taken", TAKEN_OLD, audit["script"]["packBox"]["takenBlock"]),
    ):
        n = gs.count(old)
        if n != 1:
            raise SystemExit(f"GameServer anchor {name}: expected 1 occurrence, found {n}")
        if old != audit_key:
            raise SystemExit(f"GameServer anchor {name}: extracted source differs from the place audit")
        if old in ("", None):
            raise SystemExit(f"GameServer anchor {name}: empty")
    # new blocks must not already be present (so pending state is unambiguous)
    for name, new in (("accents new", ACCENTS_NEW), ("label new", LABEL_NEW), ("prompt new", PROMPT_NEW), ("taken new", TAKEN_NEW)):
        if new in gs:
            raise SystemExit(f"GameServer already contains stage 3 block: {name}")

    if audit["gameConfigVersion"] != "0.104.0":
        raise SystemExit(f"expected live 0.104.0 place, got {audit['gameConfigVersion']}")

    # ===== stage 1 =====
    s1_edits = []
    s1_removes = []
    pedestals = sorted(audit["pedestals"], key=lambda p: p["zone"])
    for ped in pedestals:
        z = ped["zone"]
        px, py, pz = ped["pos"]
        dais_top = round(ped["dais"]["top"], 3)
        # stage 1: footprint matches the runtime 7x7, standing ON the dais top (not through it)
        s1_edits.append({
            "path": WS + "PackPedestals.Pedestal_p" + str(z),
            "pos": [round(px, 3), round(dais_top + 0.5, 3), round(pz, 3)],
            "size": [7.0, 1.0, 7.0],
            "why": "runtime GameServer resizes the pedestal to 7x1x7; place it on the dais top 16.32 (bottom 16.32, top 17.32)",
        })
        for ring in ped["rings"]:
            s1_edits.append({
                "path": ring["path"],
                "pos": [round(ring["pos"][0], 3), round(dais_top + 0.03, 3), round(ring["pos"][2], 3)],
                "size": [4.10, round(ring["size"][1], 3), round(ring["size"][2], 3)],
                "why": "ring segment seated on the dais top (was 0.02 above) and shortened 4.55 -> 4.10 so 8 segments no longer overlap (8 x 44.6 deg = 357 deg)",
            })
    for plot in sorted(audit["plots"], key=lambda p: p["plot"]):
        i = plot["plot"]
        core = plot["core"]
        pad_top = round(plot["pad"]["top"], 3)
        s1_edits.append({
            "path": WS + "PlotYard.Plot" + str(i) + ".HatchPadCore",
            "pos": [round(core["pos"][0], 3), round(pad_top + 0.05, 3), round(core["pos"][2], 3)],
            "size": [0.10, round(core["size"][1], 3), round(core["size"][2], 3)],
            "why": "hatch pad disc gets a 0.10 body (bottom 16.60 on the Pad top, top 16.70); it was a 0.04 film",
        })
        for mark in plot["marks"]:
            s1_removes.append({
                "path": mark["path"],
                "why": "stale PerfV81 corner tile 8.55 studs from the hatch pad centre; no script reads it; remove the 17.1-stud square (20 parts)",
            })

    # ===== stage 2 =====
    s2_edits = []
    s2_adds = []
    for ped in pedestals:
        z = ped["zone"]
        px, py, pz = ped["pos"]
        accent = ZONE_ACCENT[z]
        s2_edits.append({
            "path": WS + "PackPedestals.Pedestal_p" + str(z),
            "rgb": NAVY2,
            "material": "SmoothPlastic",
            "why": "plinth body in locked navy2 #0A1932 (was ad-hoc purple/teal/navy Marble)",
        })
        s2_edits.append({
            "path": ped["dais"]["path"],
            "rgb": NAVY1,
            "material": "Marble",
            "why": "dais in locked navy1 #051428 Marble",
        })
        for ring in ped["rings"]:
            s2_edits.append({
                "path": ring["path"],
                "rgb": accent,
                "material": "Neon",
                "why": "glow ring uses the locked ZONEDRESS_V80 zone accent for zone " + str(z),
            })
        # 2 new trim/beacon parts per zone
        s2_adds.append({
            "parent": WS + "PackPedestals",
            "name": "QcP2_PedestalTrim_p" + str(z),
            "shape": "Block",
            "pos": [round(px, 3), round(round(ped["dais"]["top"], 3) + 0.05, 3), round(pz, 3)],
            "size": [8.4, 0.10, 8.4],
            "rgb": NAVY3,
            "material": "SmoothPlastic",
            "transparency": 0.0,
            "collide": False,
            "query": False,
            "touch": False,
            "why": "navy3 plinth skirt on the dais top (bottom 16.32, top 16.42, 0.7 rim around the 7x7 pedestal)",
        })
        s2_adds.append({
            "parent": WS + "PackPedestals",
            "name": "QcP2_PedestalBeacon_p" + str(z),
            "shape": "Block",
            "pos": [round(px, 3), 17.05, round(pz + 3.54, 3)],
            "size": [5.6, 0.14, 0.08],
            "rgb": accent,
            "material": "Neon",
            "transparency": 0.0,
            "collide": False,
            "query": False,
            "touch": False,
            "why": "zone-accent beacon strip on the pedestal front face (+z, gate side); sits clear of the runtime rubble and crystals on top",
        })
    s2_script = {
        "path": "ServerScriptService.GameServer",
        "name": "decor-accents",
        "old": ACCENTS_OLD,
        "new": ACCENTS_NEW,
        "why": "runtime pedestal decor accents switch from ad-hoc cyan/purple/#ffcc40 to the locked zone accents",
    }

    # ===== stage 3 =====
    s3_scripts = [
        {
            "path": "ServerScriptService.GameServer",
            "name": "pack-box-label",
            "old": LABEL_OLD,
            "new": LABEL_NEW,
            "why": "remove the unreadable 3.4-stud SurfaceGui label from the pack box (3.2 pt title at 11 studs); replaced by PackSign",
        },
        {
            "path": "ServerScriptService.GameServer",
            "name": "pack-sign",
            "old": PROMPT_OLD,
            "new": PROMPT_NEW,
            "why": "build the 11.0 x 4.6 stud PackSign billboard (pack name, card count, Take Pack) above the pedestal; prompt wording and numbers unchanged",
        },
        {
            "path": "ServerScriptService.GameServer",
            "name": "pack-sign-toggle",
            "old": TAKEN_OLD,
            "new": TAKEN_NEW,
            "why": "hide the PackSign while the pedestal is taken (same toggle as the prompt)",
        },
    ]

    # ===== phone legibility: before (pack box SurfaceGui) and after (PackSign billboard) =====
    ground_podium = round(audit["groundProbe"]["podium1Road"], 3)  # 16.22 corridor road
    before_rows = []
    after_rows = []
    for ped in pedestals:
        z = ped["zone"]
        px, _, pz = ped["pos"]
        dais_top = round(ped["dais"]["top"], 3)
        pack = packs["p" + str(z)]
        title = pack["name"].upper()
        cards = f"{pack['cardCount']} CARDS"
        visual_cy = round(dais_top + 0.5 + 1.0, 3)  # pedestal centre (on dais) + 1.0 runtime visual offset
        # BEFORE: one TextScaled label on the 3.4 x 4.0 stud box face, two lines (title, cards)
        for kind, text, thresh in (("Title", title, "primary"), ("Cards", cards, "secondary")):
            before_rows.append({
                "id": f"P{z}.{kind}.before",
                "family": "pack_box_surface",
                "text": text,
                "key": kind,
                "threshold": thresh,
                "wrapped": False,
                "lines": 2,
                "boxW": 3.4,
                "boxH": 2.0,  # split of the 4.0 face between 2 lines
                "plateW": 3.4,
                "plateH": 4.0,
                "cx": round(px, 3),
                "cy": visual_cy,
                "cz": round(pz, 3),
                "ground": ground_podium,
            })
        # AFTER: PackSign 11.0 x 4.6 studs, centre 5.2 studs above the pedestal centre
        sign_cy = round(dais_top + 0.5 + 5.2, 3)
        for kind, text, ypos, hscale, thresh in (
            ("Title", title, 0.04, 0.435, "primary"),
            ("Cards", cards, 0.50, 0.163, "secondary"),
            ("Action", "Take Pack", 0.70, 0.217, "primary"),
        ):
            after_rows.append({
                "id": f"P{z}.{kind}.after",
                "family": "pack_sign",
                "text": text,
                "key": kind,
                "threshold": thresh,
                "wrapped": True,
                "lines": 2 if kind == "Title" else 1,
                "boxW": round(11.0 * 0.927, 3),
                "boxH": round(4.6 * hscale, 3),
                "plateW": 11.0,
                "plateH": 4.6,
                "cx": round(px, 3),
                "cy": round(sign_cy, 3),
                "cz": round(pz, 3),
                "ground": ground_podium,
            })
    before_rows = make_rows(before_rows)
    after_rows = make_rows(after_rows)
    before_below = sum(1 for r in before_rows if not r["ok"])
    after_below = sum(1 for r in after_rows if not r["ok"])

    # ===== defects =====
    defects = [
        {"id": "D1", "stage": 1, "title": "Pedestal_p1..p6 are saved 5x1x5 in the place while GameServer resizes them to 7x1x7 at join (footprint understated by 2 studs each side)."},
        {"id": "D2", "stage": 1, "title": "Pedestals sit flush with the dais bottom (y 16.70, bottom 16.20) and pass 0.12 stud through the dais top 16.32 instead of standing on it."},
        {"id": "D3", "stage": 1, "title": "48 PedestalDaisRing glow segments float 0.02 stud above the dais top (bottom 16.34 vs 16.32)."},
        {"id": "D4", "stage": 1, "title": "48 PedestalDaisRing segments overlap their neighbours: 8 x 4.55-stud chords at r 5.40 cover 399 deg of a 360 deg ring."},
        {"id": "D5", "stage": 1, "title": "5 HatchPadCore discs are 0.04-stud films (top 16.64) that read as decals from the phone camera, not a pad."},
        {"id": "D6", "stage": 1, "title": "20 PerfV81_HatchPadMark corner tiles form a 17.1-stud square 8.55 studs from the hatch pad centre; no script reads them (0 references) and they add 20 draw-call proxies."},
        {"id": "D7", "stage": 2, "title": "Pedestal_p2/p3/p4/p5/p6 bodies and daises use ad-hoc purple (#180C38), teal (#062A26), extra purples (#201440) and dark navy (#120E24) instead of locked navy1/navy2."},
        {"id": "D8", "stage": 2, "title": "PedestalDaisRing glow colours (p1 cyan, p2 #ffc43c, p3 mint, p4 red #ff5c60, p5 pink #ff8cba, p6 #ffba2c) do not match the locked ZONEDRESS_V80 zone accents (p1 gold, p2 cyan, p3 mint, p4 purple, p5 blue, p6 gold)."},
        {"id": "D9", "stage": 2, "title": "Runtime PEDESTAL_ACCENTS uses ad-hoc colours (#00d4ff x3, #b266ff x2, #ffcc40) that do not match the zone accent table (p1 gold, p4 purple #a855f7, p5 blue #1e90ff, p6 gold #ffbe3c)."},
        {"id": "D10", "stage": 2, "title": "Podiums have no navy3 plinth skirt or front beacon strip: the dais ring is the only marker and it floats loose around a bare pedestal."},
        {"id": "D11", "stage": 3, "title": "The pack box label is one TextScaled label on a 3.4-stud face: the pack name reads at 3.3 pt at 11 studs (need 16 pt) and the card count at 3.3 pt (need 12 pt) - unreadable on a phone."},
        {"id": "D12", "stage": 3, "title": "The pickup words 'Take Pack' and the pack name exist only in the engine ProximityPrompt (max 12 studs, hidden at 15); no readable world cue shows from the phone at 11 studs."},
        {"id": "D13", "stage": 0, "title": "Grab has no audio or VFX feedback: takePack() calls neither audioCue nor vfxCue; AudioLogic has no pack-take cue and VfxV81Catalog has no take_pack entry. (needs an audio id and a VFX clip: follow-up, not applied)"},
        {"id": "D14", "stage": 0, "title": "Carrying state has no carried-pack model: CarryingPackId is written 5 times in GameServer and read 0 times by HatchClient/HudClient; no CarriedPackModel/PackCarryModel exists in any script. (needs a client/gameplay change: follow-up, not applied)"},
        {"id": "D15", "stage": 0, "title": "The plot hatch pad is decor only: 0 script references to HatchPadCore/HatchPadRing_/HatchPadMark_; the hatch lands where the player taps (clampToPlot +/-16) and pack opening uses the whole plot Pad click detector. (gameplay/UX decision: open)"},
    ]

    # ===== budget =====
    ws_before = audit["workspaceParts"]
    proxies_before = audit["drawCallProxies"]
    ws_s1 = ws_before - len(s1_removes)
    ws_s2 = ws_s1 + len(s2_adds)
    props_s1 = 0  # no GUI change in the place
    proxies_after = proxies_before - len(s1_removes) + len(s2_adds)
    budget = {
        "cap": CAP,
        "runtimeParts": RUNTIME,
        "before": {"workspaceParts": ws_before, "totalParts": ws_before + RUNTIME, "drawCallProxies": proxies_before},
        "stage1": {"workspaceParts": ws_s1, "totalParts": ws_s1 + RUNTIME, "drawCallProxies": proxies_before - len(s1_removes)},
        "after": {"workspaceParts": ws_s2, "totalParts": ws_s2 + RUNTIME, "drawCallProxies": proxies_after},
        "stage3": {"workspaceParts": ws_s2, "totalParts": ws_s2 + RUNTIME, "drawCallProxies": proxies_after},
        "surfaceGui": audit["surfaceGui"],
        "billboardGui": audit["billboardGui"],
        "images": audit["images"],
        "runtimePackSignBillboards": len(pedestals),
        "texturesAdded": 0,
        "assetIdsAdded": 0,
        "uploads": 0,
        "newParts": len(s2_adds),
        "removedParts": len(s1_removes),
    }

    spec = {
        "pass": "QC Pack V81",
        "id": "qc_pack_v81",
        "liveVersion": "0.104.0",
        "passVersion": "0.105.0",
        "markers": {"stage1": "QcPackV81", "stage1Value": "V81-QC-P", "stage2": "QcPackV81S2", "stage2Value": "V81-QC-P2", "stage3": "QcPackV81S3", "stage3Value": "V81-QC-P3"},
        "phone": PHONE,
        "rules": {
            "standardR15Height": 5.4572,
            "workspaceCap": CAP,
            "gameplayNumbersFrozen": {
                "hatchSeconds": 30,
                "pullSeconds": 2.5,
                "pullStuds": 7,
                "guardianWakeSeconds": 1.5,
                "guardianChaseSeconds": 12,
                "guardianCatchSeconds": 2.5,
                "restockSeconds": audit["script"]["packBox"]["restockSeconds"],
                "reachDistance": audit["script"]["packBox"]["reachDistance"],
                "promptHoldDuration": audit["script"]["prompt"]["holdDuration"],
                "promptMaxActivationDistance": audit["script"]["prompt"]["maxActivationDistance"],
                "carrySlowPercent": 20,
            },
            "lockedWords": ["Take Pack", " CARDS", "pack.name"],
            "zoneAccents": {str(k): v for k, v in ZONE_ACCENT.items()},
            "palette": {"navy1": NAVY1, "navy2": NAVY2, "navy3": NAVY3, "cyan": CYAN, "blue": BLUE, "gold": GOLD, "mint": MINT, "purple": PURPLE},
        },
        "packs": packs,
        "pedestals": [
            {"zone": p["zone"], "path": p["path"], "pos": p["pos"], "packId": "p" + str(p["zone"])}
            for p in pedestals
        ],
        "plots": [{"plot": p["plot"], "core": p["core"]["path"], "hatchColour": p["core"]["rgb"]} for p in sorted(audit["plots"], key=lambda x: x["plot"])],
        "stage1": {"partEdits": s1_edits, "removes": s1_removes},
        "stage2": {"partEdits": s2_edits, "adds": s2_adds, "scripts": [s2_script]},
        "stage3": {"scripts": s3_scripts, "legibility": {"before": before_rows, "after": after_rows, "beforeBelow": before_below, "afterBelow": after_below, "totalBefore": len(before_rows), "totalAfter": len(after_rows)}},
        "defects": defects,
        "budget": budget,
        "audit": {
            "workspaceParts": audit["workspaceParts"],
            "drawCallProxies": audit["drawCallProxies"],
            "groundProbe": audit["groundProbe"],
            "prompt": audit["script"]["prompt"],
            "carry": audit["script"]["carry"],
            "feedback": audit["script"]["feedback"],
            "hatchPadRefs": audit["script"]["hatchPadRefs"],
        },
    }
    SPEC.write_text(json.dumps(spec, indent=1) + "\n", encoding="utf-8")

    print(f"[qc_pack_v81] spec: stage 1 {len(s1_edits)} part edits + {len(s1_removes)} removes; stage 2 {len(s2_edits)} property edits + {len(s2_adds)} adds + 1 script edit; stage 3 {len(s3_scripts)} script edits")
    print(f"[qc_pack_v81] budget: ws {ws_before} -> {ws_s1} -> {ws_s2}; proxies {proxies_before} -> {proxies_after}; total {ws_before + RUNTIME} -> {ws_s2 + RUNTIME} of {CAP}")
    print(f"[qc_pack_v81] phone legibility: before {before_below} of {len(before_rows)} below; after {after_below} of {len(after_rows)} below")
    for r in before_rows:
        print(f"  BEFORE {r['id']:<16} {r['cap']:5.1f} pt (need {r['need']:.0f})  {r['text']!r}")
    for r in after_rows:
        print(f"  AFTER  {r['id']:<16} {r['cap']:5.1f} pt (need {r['need']:.0f}) margin {r['marginText']:.2f}  {r['text']!r}")
    if after_below != 0:
        raise SystemExit("stage 3 legibility still below threshold")
    return 0


if __name__ == "__main__":
    sys.exit(main())
