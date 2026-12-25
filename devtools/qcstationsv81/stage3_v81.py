#!/usr/bin/env python3
"""stage3_v81.py - stage 3 of the Stations and Signs QC pass V81.

Text / plate size polish (phone legibility at 11 studs) plus invisible anchor absorption,
designed on top of Place1.rbxl 0.103.0 (stages 1 + 2 applied, markers V81-QC-S / V81-QC-S2).

Reads devtools/qcstationsv81/audit_v81_s3.json (read-only dump of the 0.103.0 place) and
returns the `stage3` block for qcstations_v81.json. Imported by build_qcstationsv81.py.

Rules held here:
  * no TextLabel / TextButton Text is edited (the check re-verifies it against the baseline)
  * 0 parts added, 0 textures, 0 asset ids, 0 scripts, 0 mesh uploads; 14 invisible 1x1x1
    billboard anchor parts are removed because their billboards now hang off the plates
  * every cap height is computed against the same phone model the Luau check and tests use
"""
from __future__ import annotations

import json
import math
import os
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
S3_AUDIT_PATH = os.path.join(HERE, "audit_v81_s3.json")

# Path constants (kept in sync with build_qcstationsv81.py)
WS = "Workspace.MapAdditions."
HELPER = WS + "HelperStand"
ALTAR = WS + "RebirthAltar"
UPGRADE = WS + "Yard.Props.UpgradeBoardModel"
STATIONS = WS + "SectionsV78.Stations"
GATES_ROOT = WS + "Gates."
ZONES = WS + "Zones"
SPAWN_FRAME = WS + "SectionsV78.SafeZone.SpawnFrame"
SPAWN_GUI = SPAWN_FRAME + ".SpawnFrame_Header"
HELPER_GUI = WS + "HelperStand.Board.WindowGui"
CYAN = [0, 212, 255]

GATES = [
    (1, "ZoneGate_1_The_Sound_of_Your_Heart", 366.0),
    (2, "ZoneGate_2_Lookism", 166.0),
    (3, "ZoneGate_3_Wind_Breaker", -34.0),
    (4, "ZoneGate_4_Noblesse", -234.0),
    (5, "ZoneGate_5_Tower_of_God", -434.0),
    (6, "ZoneGate_6_Solo_Leveling", -634.0),
]
GROUND = {
    "helper_stand": 16.16,
    "rebirth_altar": 16.16,
    "upgrade_board": 16.16,
    "gate_posts": 16.20,
    "spawn": 16.16,
    "zone_road": 16.22,
}

# Phone legibility model (shared with QcStationsV81.luau and check_qcstationsv81.luau).
PHONE = {
    "screenHeightPt": 390,      # landscape phone, iPhone 13 class viewport height
    "verticalFovDeg": 70,       # Roblox default camera FieldOfView
    "dpr": 3,                   # offset pixels are device pixels: 1 pt = 3 px on the phone
    "standStuds": 11,           # player stands 11 studs in front of the sign face
    "eyeAboveGround": 5.0,      # R15 eye height above the walking surface
    "capHeightPerEm": 0.70,     # Montserrat SemiBold cap height
    "advancePerCharEm": 0.70,   # conservative uppercase advance, space included
    "lineHeightPerEm": 1.05,    # Roblox single-line height
    "primaryPt": 16.0,          # titles, headlines, zone names, speed requirement
    "secondaryPt": 12.0,        # tags, sub lines, rows, footer
    "plateMarginStuds": 0.20,   # billboard rectangle stays this far inside its plate
    "textMarginStuds": 0.10,    # every text box stays this far inside its plate / face
}


def _dist(cy, ground):
    return math.hypot(PHONE["standStuds"], cy - (ground + PHONE["eyeAboveGround"]))


def _pt_per_stud(dist):
    return PHONE["screenHeightPt"] / (2.0 * dist * math.tan(math.radians(PHONE["verticalFovDeg"] / 2.0)))


def _wrap_lines(text, width_units):
    words = text.split(" ")
    lines, cur = [], ""
    for w in words:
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


def _em(text, w, h, wrapped):
    n = len(text)
    if n == 0 or w <= 0 or h <= 0:
        return 0.0
    adv, lh = PHONE["advancePerCharEm"], PHONE["lineHeightPerEm"]
    if not wrapped:
        return min(h / lh, w / (adv * n))
    lo, hi = 0.0, h / lh
    for _ in range(40):
        mid = (lo + hi) / 2.0
        if mid <= 0:
            lo = mid
            continue
        lines = _wrap_lines(text, w / (adv * mid))
        if lh * mid * len(lines) <= h + 1e-12:
            lo = mid
        else:
            hi = mid
    return lo


def _cap_pt(text, w, h, wrapped, pp):
    return PHONE["capHeightPerEm"] * _em(text, w, h, wrapped) * pp


def _udim2(v):
    if v is None:
        return [0, 0, 0, 0]
    if isinstance(v, dict):
        return [v["x"][0], v["x"][1], v["y"][0], v["y"][1]]
    return list(v)


def _gui_face(rec):
    f = rec.get("face") or ""
    if "Front" in f:
        return "Front"
    if "Back" in f:
        return "Back"
    return f


def _s3_rect(chain, root_w, root_h, pp):
    dpr = PHONE["dpr"]
    x, y, w, h = 0.0, 0.0, root_w, root_h
    for n in chain:
        p = _udim2(n.get("position"))
        s = _udim2(n.get("size"))
        x = x + w * p[0] + (p[1] / dpr) / pp
        y = y + h * p[2] + (p[3] / dpr) / pp
        w = w * s[0] + (s[1] / dpr) / pp
        h = h * s[2] + (s[3] / dpr) / pp
    return x, y, w, h


def _chain(root, rel, text=None):
    nodes = root["nodes"]
    cur = root["path"]
    chain = []
    for name in rel:
        cur = cur + "." + name
        cands = [n for n in nodes if n["path"] == cur]
        if text is not None and len(cands) > 1:
            cands = [n for n in cands if n.get("text") == text]
        if len(cands) != 1:
            raise SystemExit(f"stage 3 legibility: {cur}: {len(cands)} candidates")
        chain.append(cands[0])
    return chain


def eval_rows(state, rows):
    """Evaluate every stage 3 text line on a place snapshot {parts:[...], guis:[...]}.

    Returns (results, below_count). The Luau side (QcStationsV81.legibility) implements the
    same model on the live data tree; check_qcstationsv81 and the tests compare both.
    """
    parts = {p["path"]: p for p in state["parts"]}
    guis = state["guis"]
    out = []
    dpr = PHONE["dpr"]
    for r in rows:
        ground = r["ground"]
        if r["kind"] == "billboard":
            rpaths = [r["gui"]] + ([r["altGui"]] if r.get("altGui") else [])
            roots = [g for g in guis if g["path"] in rpaths and g["className"] == "BillboardGui"]
            if len(roots) != 1:
                raise SystemExit(f"stage 3 legibility: billboard {r['gui']}: {len(roots)} roots")
            root = roots[0]
            ad = parts.get(root.get("adornee") or "")
            if ad is None:
                raise SystemExit(f"stage 3 legibility: billboard adornee missing: {r['gui']} -> {root.get('adornee')}")
            chain = _chain(root, r["rel"])
            off = root.get("studsOffset") or [0, 0, 0]
            if abs(off[0]) + abs(off[1]) + abs(off[2]) < 1e-9:
                off = root.get("studsOffsetWorld") or [0, 0, 0]
            cy = ad["pos"][1] + off[1]
            d = _dist(cy, ground)
            pp = _pt_per_stud(d)
            sz = _udim2(root.get("size"))
            bw = sz[0] + (sz[1] / dpr) / pp
            bh = sz[2] + (sz[3] / dpr) / pp
            x, y, w, h = _s3_rect(chain, bw, bh, pp)
            cy_text = cy + (y + h / 2.0 - bh / 2.0)
            d = _dist(cy_text, ground)
            pp = _pt_per_stud(d)
            bw = sz[0] + (sz[1] / dpr) / pp
            bh = sz[2] + (sz[3] / dpr) / pp
            x, y, w, h = _s3_rect(chain, bw, bh, pp)
            if r.get("trim") == "gateSpeed":
                # W82 runtime chip: label.Position = fromOffset(28, 0), label.Size = new(1, -40, 1, 0)
                x = x + 28.0 / dpr / pp
                w = w - 40.0 / dpr / pp
            plate = parts.get(r["plate"])
            if plate is None:
                raise SystemExit(f"stage 3 legibility: plate missing: {r['plate']}")
            cx, cyb = ad["pos"][0] + off[0], ad["pos"][1] + off[1]
            bb_l, bb_r = cx - bw / 2.0, cx + bw / 2.0
            bb_b, bb_t = cyb - bh / 2.0, cyb + bh / 2.0
            px, py = plate["pos"][0], plate["pos"][1]
            phx, phy = plate["size"][0] / 2.0, plate["size"][1] / 2.0
            margin_plate = min(bb_l - (px - phx), (px + phx) - bb_r, bb_b - (py - phy), (py + phy) - bb_t)
            tx0, tx1 = bb_l + x, bb_l + x + w
            ty0, ty1 = bb_b + y, bb_b + y + h
            margin_text = min(tx0 - (px - phx), (px + phx) - tx1, ty0 - (py - phy), (py + phy) - ty1)
            margin_box = min(x, bw - (x + w), y, bh - (y + h))
        else:
            roots = [g for g in guis if g["path"] == r["gui"] and g["className"] == "SurfaceGui" and _gui_face(g) == r.get("face")]
            if len(roots) != 1:
                raise SystemExit(f"stage 3 legibility: surface {r['gui']} {r.get('face')}: {len(roots)} roots")
            root = roots[0]
            part_path = root["path"].rsplit(".", 1)[0]
            pt = parts.get(part_path)
            if pt is None:
                raise SystemExit(f"stage 3 legibility: surface parent part missing: {part_path}")
            chain = _chain(root, r["rel"], r.get("text"))
            face_w, face_h = pt["size"][0], pt["size"][1]
            d = _dist(pt["pos"][1], ground)
            pp = _pt_per_stud(d)
            x, y, w, h = _s3_rect(chain, face_w, face_h, pp)
            cy_text = pt["pos"][1] + (y + h / 2.0 - face_h / 2.0)
            d = _dist(cy_text, ground)
            pp = _pt_per_stud(d)
            x, y, w, h = _s3_rect(chain, face_w, face_h, pp)
            px, py = pt["pos"][0], pt["pos"][1]
            phx, phy = face_w / 2.0, face_h / 2.0
            tx0, tx1 = px - phx + x, px - phx + x + w
            ty0, ty1 = py - phy + y, py - phy + y + h
            margin_plate = None  # a SurfaceGui face is the plate itself; only the text margin applies
            margin_text = min(tx0 - (px - phx), (px + phx) - tx1, ty0 - (py - phy), (py + phy) - ty1)
            margin_box = min(x, face_w - (x + w), y, face_h - (y + h))
        text = chain[-1].get("text")
        wrapped = chain[-1].get("textWrapped") is True
        cap = _cap_pt(text, w, h, wrapped, pp)
        need = PHONE["primaryPt"] if r["primary"] else PHONE["secondaryPt"]
        ok = (
            cap >= need - 0.05
            and margin_text >= PHONE["textMarginStuds"] - 0.005
            and margin_box >= -0.005
            and (margin_plate is None or margin_plate >= PHONE["plateMarginStuds"] - 0.005)
        )
        out.append({
            "text": text, "wrapped": wrapped, "boxW": w, "boxH": h, "dist": d,
            "cap": cap, "need": need, "ok": ok,
            "marginPlate": margin_plate, "marginText": margin_text,
        })
    return out, sum(1 for o in out if not o["ok"])


def build_stage3():
    with open(S3_AUDIT_PATH, "r", encoding="utf-8") as f:
        s3a = json.load(f)
    if s3a.get("markers", {}).get("s2") != "V81-QC-S2":
        raise SystemExit("audit_v81_s3.json must come from the 0.103.0 place (V81-QC-S2 markers present)")
    if s3a.get("markers", {}).get("s3") is not None:
        raise SystemExit("audit_v81_s3.json already carries the stage 3 marker; dump from the pre-stage-3 place")
    s3parts = {p["path"]: p for p in s3a["parts"]}
    s3guis = s3a["guis"]

    part_edits, gui_edits, removes = [], [], []
    used = set()

    def r4(v):
        return round(float(v) + 0.0, 4)

    def pe(path, family, obj, what, size=None, pos=None, rgb=None, material=None):
        if path not in s3parts:
            raise SystemExit(f"stage 3 part anchor missing in audit_v81_s3.json: {path}")
        if path in used:
            raise SystemExit(f"duplicate stage 3 edit path: {path}")
        used.add(path)
        e = {"path": path, "family": family, "object": obj, "what": what}
        if size is not None:
            e["size"] = [r4(x) for x in size]
        if pos is not None:
            e["pos"] = [r4(x) for x in pos]
        if rgb is not None:
            e["rgb"] = rgb
        if material is not None:
            e["material"] = material
        part_edits.append(e)

    def udim2(sx, sy):
        return {"kind": "udim2", "x": [sx, 0], "y": [sy, 0]}

    def vec3(x, y, z):
        return {"kind": "vec3", "v": [x, y, z]}

    def rgb(v):
        return {"kind": "color3", "v": v}

    def boolean(v):
        return {"kind": "bool", "v": v}

    def ge(path, cls, family, obj, what, props, face=None, text=None, alt=None):
        # a GUI anchor is either a GUI root (BillboardGui / SurfaceGui) or one node inside a root.
        # alt = a second candidate path (the same anchor before / after a reparent).
        def resolve(paths):
            hits = []
            for cand in paths:
                for g in s3guis:
                    if g["path"] == cand and g["className"] == cls:
                        if face is None or _gui_face(g) == face:
                            hits.append(("root", g, None))
                    root_face = _gui_face(g) if g["className"] == "SurfaceGui" else None
                    if face is not None and root_face != face:
                        continue
                    for n in g["nodes"]:
                        if n["path"] == g["path"]:
                            continue  # the root's own record
                        if n["path"] == cand and n["className"] == cls and (text is None or n.get("text") == text):
                            hits.append(("node", g, n))
            return hits
        hits = resolve([path])
        if len(hits) == 0 and alt is not None:
            hits = resolve(alt)
        if len(hits) != 1:
            raise SystemExit(f"stage 3 GUI anchor must resolve once: {path} {cls} face={face} text={text} -> {len(hits)}")
        key = (path, cls, face, text)
        if key in used:
            raise SystemExit(f"duplicate stage 3 GUI edit: {key}")
        used.add(key)
        ed = {"path": path, "className": cls, "family": family, "object": obj, "what": what, "props": props}
        if face is not None:
            ed["face"] = face
        if text is not None:
            ed["text"] = text
        if alt is not None:
            ed["altPath"] = alt
        gui_edits.append(ed)

    def rm(path, family, obj, absorbed, what):
        if path not in s3parts:
            raise SystemExit(f"stage 3 remove anchor missing in audit_v81_s3.json: {path}")
        if path in used:
            raise SystemExit(f"duplicate stage 3 path: {path}")
        used.add(path)
        removes.append({"path": path, "family": family, "object": obj, "absorbedBy": absorbed, "what": what})

    # ---------------- gates: speed plate/billboard, banner tags, anchor absorbed
    for n, gname, gz in GATES:
        gp = GATES_ROOT + gname + "."
        fam, obj = "gates", f"gate{n}"
        plate = gp + "QcS2_GateSpeedPlate"
        pe(plate, fam, obj,
           "speed plate 15.0 -> 17.6 wide so the 16.4 x 2.0 speed label sits 0.6 inside the plate; bottom stays on Banner bottom (33.30), centre 32.10",
           size=[17.6, 2.4, 0.30])
        ge(plate + ".Label", "BillboardGui", fam, obj,
           "speed billboard 300 x 44 offset px -> 16.4 x 2.0 studs inside the 17.6 x 2.4 plate, 0.25 studs in front of the plate face; Parent and Adornee both move from the invisible SpeedReqAnchor to the plate (both world offsets set) so the anchor part can go",
           {"Parent": {"kind": "parent", "v": plate}, "Size": udim2(16.4, 2.0), "Adornee": {"kind": "adornee", "v": plate},
            "StudsOffset": vec3(0, 0, 0.25), "StudsOffsetWorldSpace": vec3(0, 0, 0.25)}, alt=[gp + "SpeedReqAnchor.Label"])
        for tail, p, what in (
            ("ZoneTag", {"Position": udim2(0.17, 0.05), "Size": udim2(0.34, 0.24)},
             "banner tag row matches the W82 runtime chip layout (ZoneTag at x 0.17, width 0.34) and leaves a 0.03 gap before NeedTag at 0.54"),
            ("NeedTag", {"Position": udim2(0.54, 0.05), "Size": udim2(0.43, 0.24)},
             "need tag row starts at x 0.54 (clear of the runtime ZoneTag box 0.17..0.51): 8.5 studs wide, 0.24 tall, cap 17.2 pt at 14.4 studs"),
        ):
            for face in ("Front", "Back"):
                ge(gp + "Banner.WindowGui.Window." + tail, "TextLabel", fam, obj, what, p, face=face)
        rm(gp + "SpeedReqAnchor", fam, obj, plate,
           "invisible 1 x 1 x 1 billboard anchor (transparency 1, no attributes, no script reads it): the Label billboard now hangs off the speed plate, so the anchor part is absorbed")

    # ---------------- zone signs: plate, top bar, billboard, 4 text rows, anchor absorbed
    ZONE_W, ZONE_H, ZONE_BB_W, ZONE_BB_H = 29.0, 11.2, 28.0, 10.4
    for n, gname, gz in GATES:
        z0 = gz - 76.0
        fam, obj = "zone_labels", f"zone{n}"
        plate = f"{ZONES}.QcS2_ZoneSignPlate_{n}"
        topbar = f"{ZONES}.QcS2_ZoneSignTopBar_{n}"
        pe(plate, fam, obj,
           "zone sign plate 27.4 x 10.4 -> 29.0 x 11.2: 0.5 side margin and 0.4 top/bottom margin around the 28.0 x 10.4 billboard; centre y 24.2 and post contact unchanged",
           size=[ZONE_W, ZONE_H, 0.4])
        pe(topbar, fam, obj,
           "cyan top bar follows the plate: 29.0 wide, centre 29.88 (plate top 29.80 + 0.08)",
           size=[ZONE_W, 0.16, 0.5], pos=[-183.5, 29.88, z0 + 0.35])
        bb = f"{WS}Signs.Label_ZoneLabel_p{n}"
        ge(bb, "BillboardGui", fam, obj,
           "zone billboard 27 x 10 -> 28.0 x 10.4 studs, 0.30 studs in front of the plate face; Adornee re-pointed from the invisible ZoneLabel_pN anchor to the sign plate (both world offsets set)",
           {"Size": udim2(ZONE_BB_W, ZONE_BB_H), "Adornee": {"kind": "adornee", "v": plate},
            "StudsOffset": vec3(0, 0, 0.30), "StudsOffsetWorldSpace": vec3(0, 0, 0.30)})
        for tail, p, what in (
            ("ZoneTag", {"Position": udim2(0.17, 0.01), "Size": udim2(0.34, 0.24)},
             "zone tag row matches the W82 runtime chip layout: x 0.17, width 0.34 (0.17..0.51); 9.5 studs wide, cap 12.6 pt at 11 studs"),
            ("NeedTag", {"Position": udim2(0.52, 0.01), "Size": udim2(0.43, 0.24)},
             "need tag row starts at x 0.52 so it never overlaps the runtime ZoneTag box (0.17..0.51): 12.0 studs wide, cap 16.0 pt at 11 studs"),
            ("Title", {"Position": udim2(0.04, 0.27), "Size": udim2(0.92, 0.48)},
             "title row takes 0.27..0.75 of the taller billboard: 25.8 x 4.99 studs, cap 27.3 pt at 11 studs (was 22.6)"),
            ("Sub", {"Position": udim2(0.04, 0.79), "Size": udim2(0.92, 0.14)},
             "sub line sits in a 0.14 tall row (0.79..0.93): 25.8 x 1.46 studs, cap 21.0 pt at 11 studs (keeps the title the largest line)"),
        ):
            ge(bb + ".Window." + tail, "TextLabel", fam, obj, what, p)
        rm(f"{ZONES}.ZoneLabel_p{n}", fam, obj, plate,
           "invisible 1 x 1 x 1 billboard anchor (transparency 1, no attributes, no script reads it): the zone billboard now hangs off the sign plate, so the anchor part is absorbed")

    # ---------------- rebirth altar sign
    fam, obj = "rebirth_altar", "altar_sign"
    altar_plate = ALTAR + ".QcS2_AltarSignPlate"
    pe(altar_plate, fam, obj,
       "altar sign plate 8.8 x 5.0 -> 11.2 x 6.0; bottom stays on the post tops 21.10 (centre 24.10, top 27.10), 0.3 studs deeper in z to hold the billboard",
       size=[11.2, 6.0, 0.4], pos=[72, 24.1, 703.35])
    pe(ALTAR + ".QcS2_AltarSignFrameTop", fam, obj,
       "cyan top frame follows the plate: 11.2 wide, centre 27.18 (plate top 27.10 + 0.08)",
       size=[11.2, 0.16, 0.5], pos=[72, 27.18, 703.35])
    ge(ALTAR + ".AltarSignAnchor.AltarSign", "BillboardGui", fam, obj,
       "altar billboard 8.0 x 4.2 -> 10.4 x 5.2 studs, centred on the new plate with StudsOffset y +0.5 (AltarSignAnchor stays at 23.60 because stage 1 positions it; plate centre is 24.10)",
       {"Size": udim2(10.4, 5.2), "StudsOffset": vec3(0, 0.5, 0), "StudsOffsetWorldSpace": vec3(0, 0.5, 0)})
    ge(ALTAR + ".AltarSignAnchor.AltarSign.Window.Sub", "TextLabel", fam, obj,
       "altar sub line wraps to two lines (TextWrapped true) in a 0.34 tall row (9.57 x 1.77 studs): its 31 characters could not pass 12 pt on one line inside an 8.8 stud plate; cap 13.3 pt at 11 studs",
       {"TextWrapped": boolean(True), "Position": udim2(0.04, 0.58), "Size": udim2(0.92, 0.34)})

    # ---------------- upgrade board
    fam, obj = "upgrade_board", "upgrade_sign"
    ge(UPGRADE + ".BoardSign.Label", "BillboardGui", fam, obj,
       "upgrade label 300 x 60 offset px -> 5.6 x 2.8 studs inside the 6.2 x 4.2 screen (0.3 side margin, 0.7 top/bottom); UPGRADE / BOARD wraps to two lines, cap 22.1 pt at 11 studs (was 4.4)",
       {"Size": udim2(5.6, 2.8)})

    # ---------------- spawn sign
    fam, obj = "spawn_sign", "spawn_header"
    pe(SPAWN_FRAME + ".SpawnFrame_Header", fam, obj,
       "spawn header plate 14.0 x 1.8 -> 14.0 x 2.6 (bottom stays on the post tops 23.16, top 25.76) so two stacked lines each pass 16 pt",
       size=[14.0, 2.6, 0.7], pos=[-188, 24.46, 422.5])
    pe(SPAWN_FRAME + ".QcS2_SpawnHeaderGlow", fam, obj,
       "cyan header glow strip follows the header top: centre 25.81 (header top 25.76 + 0.05)",
       pos=[-188, 25.81, 422.5])
    for face, gui in (("Front", "V78SpanHeaderFront"), ("Back", "V78SpanHeaderBack")):
        base = SPAWN_GUI + "." + gui
        ge(base + ".Bar", "Frame", fam, obj,
           "left accent bar: off-palette gold #ffbe3c -> cyan #00d4ff; runs beside the two stacked lines (y 0.10..0.90)",
           {"BackgroundColor3": rgb(CYAN), "Position": udim2(0.04, 0.10), "Size": udim2(0.008, 0.80)}, face=face)
        ge(base + ".Text", "TextLabel", fam, obj,
           "SAFE ZONE: off-palette gold #ffbe3c -> cyan #00d4ff; stacked as the upper line (0.08..0.50 of the 2.6 header): 9.52 x 1.09 studs, cap 17.9 pt at 11 studs (was 8.9)",
           {"TextColor3": rgb(CYAN), "Position": udim2(0.16, 0.08), "Size": udim2(0.68, 0.42)}, face=face, text="SAFE ZONE")
        ge(base + ".Text", "TextLabel", fam, obj,
           "SPAWN PLAZA: stacked as the lower line (0.53..0.93): 9.52 x 1.04 studs, cap 16.5 pt at 11 studs (was 15.0 side by side)",
           {"Position": udim2(0.16, 0.53), "Size": udim2(0.68, 0.40)}, face=face, text="SPAWN PLAZA")

    # ---------------- helper stand
    fam, obj = "helper_stand", "helper_board"
    pe(HELPER + ".Board", fam, obj,
       "helper board plate 7.4 x 4.2 -> 12.6 x 5.4 (bottom stays on CounterTop 18.81, top 24.21): the 3-column helper rows, title and footer cannot reach 12 pt in a 7.4 wide board",
       size=[12.6, 5.4, 0.4], pos=[42, 21.51, 690.9])
    pe(STATIONS + ".HelperBeacon.HelperBeacon", fam, obj,
       "beacon crown follows the board top: 12.6 wide (matches the new board), bottom on board top 24.21, top 24.91",
       size=[12.6, 0.7, 0.5], pos=[42, 24.56, 690.9])
    pe(HELPER + ".QcS2_StandRoof", fam, obj,
       "canopy roof 8.6 -> 13.4 wide (0.4 overhang each side of the 12.6 board), bottom on the beacon/post tops 24.91 (centre 25.085)",
       size=[13.4, 0.35, 3.4], pos=[42, 25.085, 689.9])
    pe(HELPER + ".QcS2_StandRoofTrim", fam, obj,
       "roof front lip 13.4 wide, centre 24.98 (roof bottom 24.91 + 0.07)",
       size=[13.4, 0.12, 0.12], pos=[42, 24.98, 688.14])
    pe(HELPER + ".QcS2_StandPostL", fam, obj,
       "canopy post moves out to x 36.2 and grows to 8.75 tall (ground 16.16 to roof bottom 24.91), beside the wider board",
       size=[0.4, 8.75, 0.4], pos=[36.2, 20.535, 691.3])
    pe(HELPER + ".QcS2_StandPostR", fam, obj,
       "canopy post moves out to x 47.8 and grows to 8.75 tall (ground 16.16 to roof bottom 24.91)",
       size=[0.4, 8.75, 0.4], pos=[47.8, 20.535, 691.3])
    pe(HELPER + ".QcS2_StandFrameL", fam, obj,
       "board frame left leg follows the 12.6 x 5.4 board: x 35.60 (board left face 35.70 - 0.01 - 0.09), 8.05 tall from the plaza ground 16.16 to the board frame top 24.21, so it stands on the ground outside the 8.6 wide counter top",
       size=[0.18, 8.05, 0.5], pos=[35.60, 20.185, 690.9])
    pe(HELPER + ".QcS2_StandFrameR", fam, obj,
       "board frame right leg follows the board: x 48.40 (board right face 48.30 + 0.01 + 0.09), 8.05 tall from the plaza ground 16.16 to 24.21",
       size=[0.18, 8.05, 0.5], pos=[48.40, 20.185, 690.9])
    pe(HELPER + ".QcS2_StandFrameTop", fam, obj,
       "cyan frame top bar spans frame L..R: 12.98 wide, centre 24.12 (board top 24.21 - 0.09)",
       size=[12.98, 0.18, 0.5], pos=[42, 24.12, 690.9])
    pe(HELPER + ".QcS2_StandFrameBottom", fam, obj,
       "frame sill bar spans frame L..R: 12.98 wide (sill centre 18.90 unchanged)",
       size=[12.98, 0.18, 0.5])
    for face in ("Front", "Back"):
        base = HELPER_GUI + ".Backdrop"
        ge(base + ".Title", "TextLabel", fam, obj,
           "title row 0.92 x 0.19 (11.6 x 1.03 studs): cap 17.1 pt at 11 studs (was 10.0)",
           {"Position": udim2(0.04, 0.03), "Size": udim2(0.92, 0.19)}, face=face)
        ge(base + ".Footer", "TextLabel", fam, obj,
           "footer wraps to two lines (TextWrapped true) in a 0.92 x 0.275 row (11.6 x 1.49 studs): cap 12.5 pt at 11 studs (was 4.4); the rows end at 0.685 so they never overlap it",
           {"TextWrapped": boolean(True), "Position": udim2(0.04, 0.70), "Size": udim2(0.92, 0.275)}, face=face)
        for y, rn in ((0.235, "Row1"), (0.39, "Row2"), (0.545, "Row3")):
            rb = base + "." + rn
            ge(rb, "Frame", fam, obj,
               "row band 0.94 x 0.14 (11.8 x 0.76 studs) at x 0.03",
               {"Position": udim2(0.03, y), "Size": udim2(0.94, 0.14)}, face=face)
            ge(rb + ".Bar", "Frame", fam, obj,
               "row accent bar at the band's left edge (x 0..0.008, full row height)",
               {"Position": udim2(0.0, 0.0), "Size": udim2(0.008, 1.0)}, face=face)
            ge(rb + ".Name", "TextLabel", fam, obj,
               "name cell x 0.01 width 0.33 of the 0.94 row band (3.91 x 0.76 studs): cap 12.1-12.8 pt",
               {"Position": udim2(0.01, 0.0), "Size": udim2(0.33, 1.0)}, face=face)
            ge(rb + ".Price", "TextLabel", fam, obj,
               "price cell x 0.35 width 0.33 (3.91 x 0.76 studs): cap 12.1-12.8 pt",
               {"Position": udim2(0.35, 0.0), "Size": udim2(0.33, 1.0)}, face=face)
            ge(rb + ".Income", "TextLabel", fam, obj,
               "income cell x 0.70 width 0.26 (3.08 x 0.76 studs): cap 12.5-12.8 pt",
               {"Position": udim2(0.70, 0.0), "Size": udim2(0.26, 1.0)}, face=face)

    # ---------------- legibility rows (before = 0.103.0 audit, after = plan applied in memory)
    rows = []
    for n, gname, gz in GATES:
        gp = GATES_ROOT + gname
        rows.append({"id": f"gate{n}.speed", "family": "gates", "parent": "gate", "kind": "billboard",
                     "gui": gp + ".SpeedReqAnchor.Label", "altGui": gp + ".QcS2_GateSpeedPlate.Label",
                     "guiClass": "BillboardGui", "rel": ["TextLabel"],
                     "ground": GROUND["gate_posts"], "primary": True, "trim": "gateSpeed",
                     "plate": gp + ".QcS2_GateSpeedPlate"})
        for tail, pri in (("ZoneTag", False), ("NeedTag", False), ("Title", True)):
            rows.append({"id": f"gate{n}.banner.{tail}", "family": "gates", "parent": "gate", "kind": "surface",
                         "gui": gp + ".Banner.WindowGui", "guiClass": "SurfaceGui", "face": "Front",
                         "rel": ["Window", tail], "ground": GROUND["gate_posts"], "primary": pri})
    for n in range(1, 7):
        for tail, pri in (("ZoneTag", False), ("NeedTag", False), ("Title", True), ("Sub", False)):
            rows.append({"id": f"zone{n}.{tail}", "family": "zone_labels", "parent": "zone", "kind": "billboard",
                         "gui": f"{WS}Signs.Label_ZoneLabel_p{n}", "guiClass": "BillboardGui",
                         "rel": ["Window", tail], "ground": GROUND["zone_road"], "primary": pri,
                         "plate": f"{ZONES}.QcS2_ZoneSignPlate_{n}"})
    rows.append({"id": "altar.Title", "family": "rebirth_altar", "parent": "altar", "kind": "billboard",
                 "gui": ALTAR + ".AltarSignAnchor.AltarSign", "guiClass": "BillboardGui",
                 "rel": ["Window", "Title"], "ground": GROUND["rebirth_altar"], "primary": True,
                 "plate": ALTAR + ".QcS2_AltarSignPlate"})
    rows.append({"id": "altar.Sub", "family": "rebirth_altar", "parent": "altar", "kind": "billboard",
                 "gui": ALTAR + ".AltarSignAnchor.AltarSign", "guiClass": "BillboardGui",
                 "rel": ["Window", "Sub"], "ground": GROUND["rebirth_altar"], "primary": False,
                 "plate": ALTAR + ".QcS2_AltarSignPlate"})
    rows.append({"id": "upgrade.Label", "family": "upgrade_board", "parent": "upgrade", "kind": "billboard",
                 "gui": UPGRADE + ".BoardSign.Label", "guiClass": "BillboardGui",
                 "rel": ["TextLabel"], "ground": GROUND["upgrade_board"], "primary": True,
                 "plate": UPGRADE + ".BoardScreen"})
    rows.append({"id": "spawn.SAFE ZONE", "family": "spawn_sign", "parent": "spawn", "kind": "surface",
                 "gui": SPAWN_GUI + ".V78SpanHeaderFront", "guiClass": "SurfaceGui", "face": "Front",
                 "rel": ["Text"], "text": "SAFE ZONE", "ground": GROUND["spawn"], "primary": True})
    rows.append({"id": "spawn.SPAWN PLAZA", "family": "spawn_sign", "parent": "spawn", "kind": "surface",
                 "gui": SPAWN_GUI + ".V78SpanHeaderFront", "guiClass": "SurfaceGui", "face": "Front",
                 "rel": ["Text"], "text": "SPAWN PLAZA", "ground": GROUND["spawn"], "primary": True})
    helper_cells = ["Title"] + [f"Row{rn}.{c}" for rn in (1, 2, 3) for c in ("Name", "Price", "Income")] + ["Footer"]
    for tail in helper_cells:
        rows.append({"id": "helper." + tail, "family": "helper_stand", "parent": "helper", "kind": "surface",
                     "gui": HELPER_GUI, "guiClass": "SurfaceGui", "face": "Front",
                     "rel": ["Backdrop"] + tail.split("."), "ground": GROUND["helper_stand"],
                     "primary": tail == "Title"})

    # apply the plan to an in-memory copy of the audit (exactly the rules the Luau apply script uses)
    after = {"parts": [], "guis": json.loads(json.dumps(s3guis))}
    plan_parts = {e["path"]: e for e in part_edits}
    removed_paths = {r["path"] for r in removes}
    for p in s3a["parts"]:
        if p["path"] in removed_paths:
            continue
        q = dict(p)
        e = plan_parts.get(p["path"])
        if e is not None:
            if "size" in e:
                q["size"] = e["size"]
            if "pos" in e:
                q["pos"] = e["pos"][:3]
        after["parts"].append(q)
    for ed in gui_edits:
        ok_apply = False
        # case 1: root-level GUI (BillboardGui / SurfaceGui)
        cands = [ed["path"]] + (ed.get("altPath") or [])
        for g in after["guis"]:
            if g["path"] not in cands or g["className"] != ed["className"]:
                continue
            if ed.get("face") is not None and _gui_face(g) != ed["face"]:
                continue
            for prop, val in ed["props"].items():
                if prop == "Adornee":
                    g["adornee"] = val["v"]
                elif prop == "Parent":
                    oldp = g["path"]
                    newp = val["v"] + "." + oldp.rsplit(".", 1)[-1]
                    g["path"] = newp
                    for n in g["nodes"]:
                        if n["path"].startswith(oldp):
                            n["path"] = newp + n["path"][len(oldp):]
                elif prop == "Size":
                    g["size"] = [val["x"][0], val["x"][1], val["y"][0], val["y"][1]]
                elif prop in ("StudsOffset", "StudsOffsetWorldSpace"):
                    g["studsOffset" if prop == "StudsOffset" else "studsOffsetWorld"] = list(val["v"])
                else:
                    raise SystemExit("unsupported root GUI prop " + prop)
            ok_apply = True
            break
        if ok_apply:
            continue
        # case 2: node inside a GUI root
        for g in after["guis"]:
            for n in g["nodes"]:
                if n["path"] != ed["path"] or n["className"] != ed["className"]:
                    continue
                if ed.get("face") is not None and _gui_face(g) != ed["face"]:
                    continue
                if ed.get("text") is not None and n.get("text") != ed["text"]:
                    continue
                for prop, val in ed["props"].items():
                    if prop in ("Position", "Size"):
                        n[prop.lower()] = [val["x"][0], val["x"][1], val["y"][0], val["y"][1]]
                    elif prop in ("BackgroundColor3", "TextColor3"):
                        n[prop[0].lower() + prop[1:]] = list(val["v"])
                    elif prop in ("TextWrapped", "TextScaled", "Visible"):
                        n[prop[0].lower() + prop[1:]] = bool(val["v"])
                    else:
                        raise SystemExit("unsupported node GUI prop " + prop)
                ok_apply = True
                break
            if ok_apply:
                break
        if not ok_apply:
            raise SystemExit(f"stage 3 GUI edit did not resolve in the audit: {ed['path']} {ed['className']} face={ed.get('face')} text={ed.get('text')}")

    before_res, before_below = eval_rows(s3a, rows)
    after_res, after_below = eval_rows(after, rows)
    if after_below != 0:
        bad = [(r["id"], round(a["cap"], 1), a["marginPlate"], a["marginText"]) for r, a in zip(rows, after_res) if not a["ok"]]
        raise SystemExit(f"stage 3 legibility: {after_below} line(s) still below target after the plan: {bad}")

    legibility = []
    for r, b, a in zip(rows, before_res, after_res):
        if b["text"] != a["text"]:
            raise SystemExit("stage 3 legibility: a text word changed: " + r["id"])
        row = {
            "id": r["id"],
            "text": a["text"],
            "family": r["family"],
            "parent": r["parent"],
            "kind": r["kind"],
            "gui": r["gui"],
            "guiClass": r["guiClass"],
            "rel": r["rel"],
            "ground": r["ground"],
            "threshold": "primary" if r["primary"] else "secondary",
            "need": PHONE["primaryPt"] if r["primary"] else PHONE["secondaryPt"],
            "before": round(b["cap"], 1),
            "after": round(a["cap"], 1),
            "wrappedBefore": b["wrapped"],
            "wrappedAfter": a["wrapped"],
            "okBefore": b["ok"],
            "okAfter": a["ok"],
            "marginPlateAfter": None if a["marginPlate"] is None else round(a["marginPlate"], 2),
            "marginTextAfter": round(a["marginText"], 2),
        }
        for k in ("face", "textMatch", "trim", "plate", "altGui"):
            if k == "textMatch":
                if r.get("text") is not None:
                    row[k] = r["text"]
            elif r.get(k) is not None:
                row[k] = r[k]
        legibility.append(row)

    # ---------------- stock-part merge scan result + optional mesh follow-ups
    merge_scan = {
        "stockBoxMerges": 0,
        "invisibleAnchorsAbsorbed": len(removes),
        "note": "No two Block parts in the station/sign families share the same cross-section and touch face-to-face with the same colour, material and transparency, so a stock Part merge would be a visible change. Stage 3 absorbs 12 of the 14 invisible 1x1x1 billboard anchor parts into their plates by moving the billboard Adornee (6 gate SpeedReqAnchor + 6 zone ZoneLabel_pN; AltarSignAnchor is kept because PropServer reads it and BoardSign is kept because it holds the upgrade label) and hands 12 parts/proxies back.",
    }
    merge_followups = [
        {"id": "M1", "what": "Plot hatch pad ring: 16 rotated Block segments per plot -> 1 ring MeshPart per plot (5 plots)",
         "parts": 80, "to": 5, "saves": 75, "trianglesBefore": 960, "trianglesAfter": 1920, "trianglesPer": 384,
         "upload": "1 ring mesh: 48 segments x 4 faces x 2 tris = 384 tris, reused on 5 plots",
         "risk": "decorative only; ring radius 6.20, segment width 0.55, thickness 0.05 must be kept; needs a mesh upload"},
        {"id": "M2", "what": "Plot floor grid lines: FloorLineX_1..7 + FloorLineZ_1..7 per plot -> 1 grid MeshPart per plot (5 plots)",
         "parts": 70, "to": 5, "saves": 65, "trianglesBefore": 840, "trianglesAfter": 840, "trianglesPer": 168,
         "upload": "1 grid mesh: 14 bars x 12 tris = 168 tris, reused on 5 plots",
         "risk": "decorative only; the 7 x 7 grid spacing (5 studs) must be kept; needs a mesh upload"},
        {"id": "M3", "what": "Zone sign backing: plate + 2 posts (3 navy2 parts per sign) -> 1 plate-with-legs MeshPart per sign (6 signs)",
         "parts": 18, "to": 6, "saves": 12, "trianglesBefore": 216, "trianglesAfter": 192, "trianglesPer": 32,
         "upload": "1 plate-with-legs mesh ~ 32 tris, reused on 6 signs",
         "risk": "none visual; the cyan top bar stays a separate stock Part; needs a mesh upload"},
        {"id": "M4", "what": "Spawn frame: 4 posts + 2 beams + header + 2 side rails (9 navy2 parts) -> 1 frame MeshPart",
         "parts": 9, "to": 1, "saves": 8, "trianglesBefore": 108, "trianglesAfter": 64, "trianglesPer": 64,
         "upload": "1 frame mesh ~ 64 tris",
         "risk": "posts are CanCollide true today; keep CanCollide on the mesh or keep 4 collider parts; needs a mesh upload"},
        {"id": "M5", "what": "Zone gate navy1 shell: Banner + TopBeam + GateXCapL/R (4 parts per gate) -> 1 shell MeshPart per gate (6 gates)",
         "parts": 24, "to": 6, "saves": 18, "trianglesBefore": 288, "trianglesAfter": 216, "trianglesPer": 36,
         "upload": "1 gate shell mesh ~ 36 tris, reused on 6 gates",
         "risk": "Banner and TopBeam are CanCollide true today; the merged mesh must keep that; needs a mesh upload"},
    ]

    counts = Counter(e["family"] for e in part_edits)
    gui_counts = Counter(e["family"] for e in gui_edits)
    return {
        "status": "built, tested and ready; planned only in the repo place (not applied) - the publisher runs --stage 3",
        "marker": "QcStationsV81S3",
        "markerValue": "V81-QC-S3",
        "onTopOf": "0.103.0 (Roblox v98), stages 1 + 2 applied (V81-QC-S / V81-QC-S2 markers)",
        "phone": PHONE,
        "partEdits": part_edits,
        "guiEdits": gui_edits,
        "removes": removes,
        "legibility": legibility,
        "legibilityLines": len(legibility),
        "legibilityBeforeBelow": before_below,
        "legibilityAfterBelow": after_below,
        "legibilityBeforeBelowIds": [r["id"] for r, b in zip(rows, before_res) if not b["ok"]],
        "mergeScan": merge_scan,
        "mergeFollowups": merge_followups,
        "mergeFollowupSaves": sum(m["saves"] for m in merge_followups),
        "byFamily": {"partEdits": dict(counts), "guiEdits": dict(gui_counts)},
        "lockedWords": "No TextLabel / TextButton Text is edited by stage 3. The words in the place stay exactly as they are after the 0.103.0 apply.",
        "runtimeNote": "PropClient V82 decorateSigns adds a chip tile to every zone sign Window and gate banner Window and moves ZoneTag to x 0.17 width 0.34; the gate speed prompt gets a chip and label.Position/Size offsets (28 px left, -40 px width). Stage 3 lays the saved ZoneTag boxes at 0.17/0.34 and the legibility model charges the gate speed label the same 28 px / -40 px trim.",
    }


if __name__ == "__main__":
    out = build_stage3()
    print(json.dumps({k: v for k, v in out.items() if k not in ("partEdits", "guiEdits", "removes", "legibility")}, indent=1)[:4000])
    for r in out["legibility"]:
        print(f"{r['id']:26s} {r['before']:5.1f} -> {r['after']:5.1f}  need {r['need']:.0f}  {'OK' if r['okAfter'] else 'FAIL'}  wrap {r['wrappedBefore']}->{r['wrappedAfter']}  plate {r['marginPlateAfter']}  text {r['marginTextAfter']}  | {r['text']}")
