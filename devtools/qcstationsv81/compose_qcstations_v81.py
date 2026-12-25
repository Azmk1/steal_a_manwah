#!/usr/bin/env python3
"""compose_qcstations_v81.py - reference sheet, metrics and README for QC Stations & Signs V81.

Run from the repo root after render_qcstations_v81.py:
  python3 devtools/qcstationsv81/compose_qcstations_v81.py

Reads  : devtools/qcstationsv81/scene_before.json, scene_after.json (export_station_scene.luau)
         devtools/qcstationsv81/qcstations_v81.json (spec: budget, palette, stage 3)
Writes : promo/qcstations_v81/reference_sheet.png   house-style reference sheet (7 blocks)
         promo/qcstations_v81/reference_sheet.md    Markdown twin with the same text
         promo/qcstations_v81/README.md             what the promo files are
         devtools/qcstationsv81/render_metrics.json render counts and sha256
"""
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "promo" / "qcstations_v81"
SPEC = json.loads((HERE / "qcstations_v81.json").read_text(encoding="utf-8"))
BEFORE = json.loads((HERE / "scene_before.json").read_text(encoding="utf-8"))["parts"]
AFTER = json.loads((HERE / "scene_after.json").read_text(encoding="utf-8"))["parts"]
FONT_DIR = ROOT / "refsheets" / "fonts"
DATE = "2026-12-25"
R15 = 5.4572

WIDTH, M = 1600, 48
BG, PANEL, EDGE = "#0A1120", "#111C30", "#263C5E"
TEXT, SOFT, MUTED, DIM = "#F2F6FC", "#D5E2F4", "#9DB1CC", "#7189A9"
CYAN, GREEN, RED, AMBER = "#35D6FF", "#5AD98C", "#FF6474", "#FFB648"
_F = {"regular": "Poppins-Regular.ttf", "semibold": "Poppins-SemiBold.ttf", "bold": "Poppins-Bold.ttf", "xbold": "Poppins-ExtraBold.ttf"}
_cache = {}


def font(w, s):
    k = (w, s)
    if k not in _cache:
        _cache[k] = ImageFont.truetype(str(FONT_DIR / _F[w]), s)
    return _cache[k]


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgba(h, a=255):
    return rgb(h) + (a,)


def rgbhex(r, g, b):
    return "#%02X%02X%02X" % (r, g, b)


def on(h):
    r, g, b = rgb(h)
    return "#08101E" if (0.2126 * r + 0.7152 * g + 0.0722 * b) > 140 else "#FFFFFF"


def wrap(d, text, fnt, width):
    words, lines, cur = text.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if d.textlength(t, font=fnt) <= width or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def para(d, x, y, text, fnt, width, fill=SOFT, lh=None):
    lh = lh or fnt.size * 1.42
    for line in wrap(d, text, fnt, width):
        d.text((x, y), line, font=fnt, fill=rgb(fill))
        y += lh
    return y


def panel(d, x, y, w, h, edge=EDGE, fill=PANEL):
    d.rounded_rectangle((x, y, x + w, y + h), radius=12, fill=rgba(fill, 240), outline=rgba(edge, 255), width=1)


def section(d, y, num, title):
    d.rounded_rectangle((M, y, M + 28, y + 26), radius=6, fill=rgba(CYAN, 255))
    d.text((M + 14, y + 13), num, font=font("xbold", 13), fill=rgb("#08101E"), anchor="mm")
    d.text((M + 40, y + 12), title, font=font("bold", 19), fill=rgb(TEXT), anchor="lm")
    d.line((M, y + 34, WIDTH - M, y + 34), fill=rgba(EDGE, 255), width=1)
    return y + 46


# ---------------------------------------------------------------- station groups
def group_key(p):
    n, r = p["name"], p["region"]
    if n.startswith(("Pave", "Yard", "Ground", "Road", "Garden", "Pad_", "Plinth")):
        return None
    if r == "helper_stand":
        return "helper_stand"
    if r == "rebirth_altar":
        return "rebirth_altar"
    if r == "upgrade_board":
        return "upgrade_board"
    if n.startswith(("SpawnFrame_", "V78Span")):
        return "spawn_sign"
    if "ZoneLabel" in n or n.startswith("QcS2_ZoneSign"):
        return "zone_sign"
    if r == "gate":
        if n.startswith("QcS2_Gate") or n in ("PostL", "PostR", "GateOrb_L", "GateOrb_R", "TopBeam", "Banner", "GateXBeamGlow", "Caps_L", "Caps_R"):
            return "zone_gate"
        return None
    if r == "plot":
        if n.startswith(("HatchPad", "QcS2_Hatch")):
            return "hatch_pad"
        if n.startswith(("Fence", "Divider", "PlotDoormat")):
            return "plot_fence"
        if n.startswith(("Board", "QcS2_Board")):
            return "plot_board"
        if p["z"] < 684.5:
            return "treadmill_ring"
        return None
    return None


GROUPS = [
    ("helper_stand", "Helper stand", "Counter 8.0 × 2.4, BackPanel 3.2 × 2.4, Board 7.4 × 4.2"),
    ("treadmill_ring", "Treadmill + Speed rings", "Deck on YardFloor 16.10, two 3.7-dia rings, strips 8.4 long"),
    ("rebirth_altar", "Rebirth altar + sign", "Dais 10.0 dia, Bowl 3.2 dia, Orb 1.5, sign 8.8 × 5.0 (check)"),
    ("upgrade_board", "Upgrade board", "Screen 6.2 × 4.2, post 1.2 × 7.0, finial 1.4"),
    ("hatch_pad", "Hatch pad", "Core 9.6 dia, 16 ring segments on a 4.7 radius"),
    ("plot_fence", "Plot fence + dividers", "Fence rails 0.16 wide, posts 1.2, dividers 0.30 wide"),
    ("zone_gate", "Zone gate (Zone 1)", "Posts 3.0 × 26, beam 162 × 1.8, banner 155.6 × 11.0"),
    ("zone_sign", "Zone sign (Zone 1)", "Billboard 27.4 × 10.4 on a 2.0 × 1.2 post"),
]


def half_extent(p, axis):
    """AABB half extent on x/y/z from the part basis (Block); disc radius for vertical cylinders."""
    sx, sy, sz = p["sx"], p["sy"], p["sz"]
    if p["shape"] in ("Cylinder", "Ball"):
        if p["shape"] == "Ball":
            return max(sx, sy, sz) / 2.0
        r = max(sy, sz) / 2.0
        ax = p.get("right", (1, 0, 0))
        if abs(ax[1]) > 0.7:  # axis vertical -> disc in x/z
            return (r, sx / 2.0, r)[axis]
        return (r if axis == 0 else r, r if axis == 1 else r, sx / 2.0)[axis]
    e = 0.0
    for vec, size in ((p.get("right", (1, 0, 0)), sx), (p.get("up", (0, 1, 0)), sy), (p.get("look", (0, 0, -1)), sz)):
        e += abs(vec[axis]) * size / 2.0
    return e


def elevation(parts, key, w, h, px_per_stud):
    img = Image.new("RGB", (w, h), rgb("#0C1A30"))
    d = ImageDraw.Draw(img)
    sel = [p for p in parts if group_key(p) == key]
    if not sel:
        return img, None
    xs = [(p["x"] - half_extent(p, 0), p["x"] + half_extent(p, 0)) for p in sel]
    ys = [(p["y"] - half_extent(p, 1), p["y"] + half_extent(p, 1)) for p in sel]
    zs = [p["z"] for p in sel]
    minx, maxx = min(a for a, _ in xs), max(b for _, b in xs)
    miny, maxy = min(a for a, _ in ys), max(b for _, b in ys)
    gw, gh = maxx - minx, maxy - miny
    s = min((w - 70) / max(gw, 1e-3), (h - 46) / max(gh, 1e-3), px_per_stud)
    ox = (w - 44 - gw * s) / 2.0 - minx * s
    base = h - 34
    d.rectangle((0, base, w, h), fill=rgb("#0A1228"))
    d.line((0, base, w, base), fill=rgba(CYAN, 120), width=1)
    order = sorted(range(len(sel)), key=lambda i: -sel[i]["z"])
    for i in order:
        p = sel[i]
        c = rgbhex(p["r"], p["g"], p["b"])
        x0, x1 = ox + (p["x"] - half_extent(p, 0)) * s, ox + (p["x"] + half_extent(p, 0)) * s
        y0, y1 = base - (p["y"] + half_extent(p, 1) - miny) * s - 0.0, base - (p["y"] - half_extent(p, 1) - miny) * s
        y0 += (base - gh * s) - miny * 0
        # align bottom of geometry to `base`: geometry spans [miny, maxy]
        y0 = base - (p["y"] + half_extent(p, 1) - (miny - 0.02)) * s
        y1 = base - (p["y"] - half_extent(p, 1) - (miny - 0.02)) * s
        fill = c if p.get("transparency", 0) < 0.6 else "#1E90FF"
        if p["shape"] == "Cylinder":
            d.ellipse((x0, y0, x1, y1), fill=fill, outline="#08101E")
        elif p["shape"] == "Ball":
            d.ellipse((x0, y0, x1, y1), fill=fill, outline="#08101E")
        else:
            d.rectangle((x0, y0, x1, y1), fill=fill, outline="#0A1424")
    # R15 scale bar
    rx = w - 30
    rh = R15 * s
    d.rectangle((rx - 9, base - rh, rx + 9, base), fill=rgb("#1E90FF"), outline=rgb("#FFFFFF"))
    d.rectangle((rx - 5, base - rh - 11, rx + 5, base - rh), fill=rgb("#EBCDAA"))
    d.text((rx, base - rh - 24), "R15", font=font("bold", 9), fill=rgb(TEXT), anchor="mm")
    d.text((rx, base + 14), f"{R15:.2f} st", font=font("regular", 8), fill=rgb(MUTED), anchor="mm")
    return img, {"w": gw, "h": gh, "parts": len(sel), "miny": miny, "maxy": maxy, "s": s}


def make_reference_sheet():
    img = Image.new("RGB", (WIDTH, 3600), rgb(BG))
    d = ImageDraw.Draw(img)
    y = 40
    d.text((M, y), "QC STATIONS & SIGNS V81 — REFERENCE SHEET", font=font("xbold", 40), fill=rgb(TEXT))
    y += 52
    d.text((M, y), "Steal a Manhwa Pack · pass 0.103.0 for live 0.102.0 (place 135232626548054, Roblox v97) · " + DATE +
           " · design and tooling only (Place1.rbxl not edited, nothing published)", font=font("regular", 15), fill=rgb(MUTED))
    y += 32
    d.line((M, y, WIDTH - M, y), fill=rgba(CYAN, 255), width=2)
    y += 22

    # 1 - elevations
    y = section(d, y, "1", "One canvas, all stations — front elevations at one scale per cell, R15 bar 5.4572 studs in every cell (AFTER state)")
    cw, ch, gap = 362, 286, 14
    ppm_guess = 16
    metrics = {}
    for i, (key, label, sub) in enumerate(GROUPS):
        row, col = divmod(i, 4)
        x = M + col * (cw + gap)
        cy = y + row * (ch + 44)
        panel(d, x, cy, cw, ch)
        elev, info = elevation(AFTER, key, cw - 20, ch - 52, ppm_guess)
        img.paste(elev, (x + 10, cy + 8))
        if info:
            metrics[key] = info
            d.text((x + 12, cy + ch - 42), label, font=font("bold", 13), fill=rgb(TEXT))
            d.text((x + 12, cy + ch - 25), f"{info['w']:.1f} × {info['h']:.1f} st · {info['h'] / R15:.2f}× R15 · {info['parts']} parts", font=font("regular", 10), fill=rgb(CYAN))
            d.text((x + 12, cy + ch - 12), sub, font=font("regular", 8), fill=rgb(DIM))
        else:
            d.text((x + 12, cy + 30), label + " (no parts in scene dump)", font=font("bold", 13), fill=rgb(RED))
    y += 2 * (ch + 44) + 6
    d.text((M, y), "YardFloor 16.10 · PavePlaza / PaveBoardPad / PaveSpawnPlaza 16.16 · plot pad top 16.60 · gate road 16.22. Ground is drawn at the bottom of each cell.",
           font=font("regular", 11), fill=rgb(DIM))
    y += 34

    # 2 - sign plates
    y = section(d, y, "2", "Sign plate proportions — drawn to one scale (10 px per stud), 0.12 stud cyan frame inset")
    plates = [
        ("Helper Board", 7.40, 4.20, "stand 690.9"),
        ("Altar sign", 8.80, 5.00, "altar sign anchor"),
        ("Board screen", 6.20, 4.20, "upgrade board"),
        ("Plot board", 9.50, 4.20, "plot 1..5"),
        ("Zone sign", 27.40, 10.40, "billboard 27 x 10 + 0.2 frame"),
        ("Gate banner", 155.60, 11.00, "zone gate (drawn 1:8)"),
        ("Spawn header", 14.00, 1.80, "spawn frame"),
        ("Speed plate", 15.00, 2.40, "zone gate"),
    ]
    px = M
    py = y + 8
    row_h = 0
    for i, (name, w, h, note) in enumerate(plates):
        s = 10.0 if i != 5 else 1.25
        bw, bh = max(w * s, 40), max(h * s, 16)
        cap1 = f"{name}  {w:.1f} × {h:.1f} ({w / h:.2f}:1)"
        tw = max(bw, d.textlength(cap1, font=font("bold", 10)), d.textlength(note, font=font("regular", 9)))
        if px + tw > WIDTH - M and px > M:
            px = M
            py += row_h + 56
            row_h = 0
        d.rectangle((px, py, px + bw, py + bh), fill=rgb("#0A1932"), outline=rgb(CYAN), width=2)
        d.rectangle((px + 4, py + 4, px + bw - 4, py + bh - 4), outline=rgba("#1E90FF", 160), width=1)
        d.text((px, py + bh + 6), cap1, font=font("bold", 10), fill=rgb(TEXT))
        d.text((px, py + bh + 21), note, font=font("regular", 9), fill=rgb(DIM))
        px += tw + 30
        row_h = max(row_h, bh + 36)
    y = py + row_h + 8
    d.text((M, y), "All plates navy1 #051428 body, #00d4ff frame, text cyan #00d4ff or white #F2F6FC; aspect ratios kept from the place.",
           font=font("regular", 11), fill=rgb(DIM))
    y += 32

    # 3 - trim widths
    y = section(d, y, "3", "Trim widths — actual size in studs (26 px per stud); use 0.10–0.20 for edge trim, 0.30–0.40 for frames")
    trims = [("strip", 0.08, "#00D4FF"), ("glow line", 0.10, "#00D4FF"), ("edge trim", 0.12, "#1E90FF"),
             ("sign frame", 0.16, "#00D4FF"), ("outer trim", 0.20, "#1E90FF"), ("plate edge", 0.30, "#0A1932"),
             ("post trim", 0.40, "#051428")]
    tx = M
    for i, (name, sz, colr) in enumerate(trims):
        pw = max(int(sz * 26), 4)
        d.rectangle((tx, y, tx + pw, y + 34), fill=rgb(colr), outline=rgb("#FFFFFF"))
        oy = 40 if i % 2 == 0 else 62
        d.text((tx, y + oy), name, font=font("semibold", 10), fill=rgb(TEXT))
        d.text((tx, y + oy + 14), f"{sz:.2f} st", font=font("regular", 10), fill=rgb(CYAN))
        tx += pw + 78
    y += 112

    # 4 - palette
    y = section(d, y, "4", "Palette — locked navy glass (GUI glass #051428–#0a1932) plus cyan, blue and the single warm accent")
    chips = [
        ("#051428", "navy1 · board / banner body, sign plate body"),
        ("#0A1932", "navy2 · outer panels, helper counter"),
        ("#142C56", "navy3 · counter top, fence rails, gate posts, dividers"),
        ("#00D4FF", "cyan · frames, glow lines, screen, ring, arrows"),
        ("#1E90FF", "blue · secondary trim, plot board top, hatch core"),
        ("#F2B93B", "gold · altar flame + board finial only (warm accent)"),
    ]
    cx = M
    for hexv, note in chips:
        panel(d, cx, y, 236, 86)
        d.rectangle((cx + 12, y + 12, cx + 46, y + 46), fill=rgba(hexv, 255), outline=rgba("#FFFFFF", 60))
        if hexv == "#F2B93B":
            d.rectangle((cx + 12, y + 12, cx + 46, y + 46), outline=rgba(RED, 255), width=2)
        d.text((cx + 56, y + 14), hexv, font=font("bold", 14), fill=rgb(TEXT))
        para(d, cx + 12, y + 52, note, font("regular", 9), 212, SOFT, 12)
        cx += 246
    y += 102

    # 5 - hard numbers
    y = section(d, y, "5", "Hard numbers — scale, budget, gameplay (frozen) and the PropServer rule")
    rows = [
        ("R15 scale", "5.4572 studs tall, 192-triangle standard R15 body, 15 body parts; counter top 18.8 st = 1.10 m above 16.16 ground"),
        ("Parts budget", f"workspace {SPEC['budget']['before']['workspaceParts']:,} → {SPEC['budget']['after']['workspaceParts']:,} of {SPEC['budget']['cap']:,} · "
                         f"total {SPEC['budget']['before']['partsTotal']:,} → {SPEC['budget']['after']['partsTotal']:,} · proxies {SPEC['budget']['before']['drawCallProxies']:,} → {SPEC['budget']['after']['drawCallProxies']:,} of 3,000"),
        ("Stage 1", f"{SPEC['budget']['stage1']['partEdits']} part edits, 0 adds, 0 removes, 0 script edits, 0 textures, 0 uploads"),
        ("Stage 2", f"{SPEC['budget']['stage2']['partEdits']} property edits + {SPEC['budget']['stage2']['adds']} added parts, 0 textures, 0 uploads, 0 scripts, +{SPEC['budget']['stage2']['newTriangles']} triangles"),
        ("Stage 3", "planned only: text / icon polish and part merges that lower the count (docs/QC_STATIONS_V81.md part E)"),
        ("Frozen gameplay", "hatch 30 s · pull 2.5 s at 7 studs · guardian wake 1.5 s, chase 12, catch 2.5 s · treadmill 120 + 50 x (L+1)^2, max 35 · rebirth 1,000 Speed + 25% · gates 0/100/200/300/400/500 Speed"),
        ("PropServer rule", "the 4 station models (HelperStand, Plot Treadmill, RebirthAltar, UpgradeBoardModel) are replaced unless PropReplaced = true; all 8 models carry PropReplaced = true and StationsV80, never remove them"),
    ]
    for k, v in rows:
        d.text((M, y), k, font=font("bold", 12), fill=rgb(CYAN))
        y2 = para(d, M + 170, y, v, font("regular", 12), WIDTH - 2 * M - 180, SOFT, 17)
        y = y2 + 12
    y += 2

    # 6 - do and don't
    y = section(d, y, "6", "Do and don't")
    dos = [
        "Snap every base to the real ground top under it: 16.16 plaza / board pad, 16.10 yard floor, 16.60 plot pad, 16.22 gate road.",
        "Keep one navy glass family with a single cyan frame line per plate; trim widths 0.10 to 0.20 studs (reference block 3).",
        "Keep CanCollide off for added trim, frames and plates; station bodies keep their existing collide flags.",
    ]
    donts = [
        "Do not add textures, uploads or MeshParts in stages 1 and 2; every added part is a stock Part with no asset id.",
        "Do not change gameplay numbers, scripts, units, helpers, guardians, terrain, audio, HUD, movement or saves.",
        "Do not touch SpeedLines / TreadmillClient runtime streaks and rings; they scroll on purpose.",
    ]
    half = (WIDTH - 2 * M) // 2
    yy, yy2 = y, y
    for t in dos:
        yy = para(d, M, yy, "DO.  " + t, font("regular", 12), half - 10, SOFT, 18) + 4
    for t in donts:
        yy2 = para(d, M + half + 20, yy2, "DON'T.  " + t, font("regular", 12), half - 10, SOFT, 18) + 4
    y = max(yy, yy2) + 10

    # 7 - checklist
    y = section(d, y, "7", "Build checklist — what check_qcstationsv81.luau verifies")
    checks = [
        "pending state: 20 passed, 0 failed — the 23 stage-1 defects and 13 stage-2 defects are present before the fix",
        "applied state: 27 passed, 0 failed — every stage-1 and stage-2 defect fixed, 308/308 contacts hold, both markers set",
        "second --apply is a no-op; --rollback restores workspace 1,926 parts and clears QcStationsV81 and QcStationsV81S2",
        "workspace parts 1,992 of 3,000, proxies 2,896 of 3,000, 0 texture children added, 0 asset ids added, 0 scripts changed",
        "PropReplaced = true and StationsV80 kept on all 8 station models (PropServer must not swap the stations back)",
    ]
    for c in checks:
        d.ellipse((M + 3, y + 6, M + 11, y + 14), fill=rgba(GREEN, 255))
        y = para(d, M + 22, y, c, font("regular", 12), WIDTH - 2 * M - 30, SOFT, 18) + 2
    y += 12
    d.line((M, y, WIDTH - M, y), fill=rgba(EDGE, 255), width=1)
    y += 12
    d.text((M, y), "QC Stations & Signs V81 · software reference sheet (not a Roblox Studio screenshot) · geometry from export_station_scene.luau on the repo place and an applied copy",
           font=font("regular", 10), fill=rgb(DIM))
    y += 34
    final = img.crop((0, 0, WIDTH, int(y)))
    OUT.mkdir(parents=True, exist_ok=True)
    final.save(OUT / "reference_sheet.png", "PNG", optimize=True)
    return final, metrics, plates, chips, rows, dos, donts, checks


def make_markdown(metrics, plates, chips, rows, dos, donts, checks):
    L = []
    L.append("# QC Stations & Signs V81 — reference sheet (Markdown twin)")
    L.append("")
    L.append("![QC Stations & Signs V81 reference sheet](reference_sheet.png)")
    L.append("")
    L.append("Steal a Manhwa Pack · pass 0.103.0 for live 0.102.0 (place 135232626548054, Roblox v97) · " + DATE +
             " · design and tooling only (Place1.rbxl not edited, nothing published)")
    L.append("")
    L.append("## 1. Station elevations (AFTER state, one scale per cell, R15 5.4572 studs bar)")
    L.append("")
    L.append("| Station | Width × height (st) | Height / R15 | Parts in view |")
    L.append("| --- | --- | --- | --- |")
    for key, label, _ in GROUPS:
        m = metrics.get(key)
        if m:
            L.append(f"| {label} | {m['w']:.1f} × {m['h']:.1f} | {m['h'] / R15:.2f}× | {m['parts']} |")
    L.append("")
    L.append("## 2. Sign plate proportions")
    L.append("")
    L.append("| Plate | Size (st) | Aspect | Note |")
    L.append("| --- | --- | --- | --- |")
    for name, w, h, note in plates:
        L.append(f"| {name} | {w:.1f} × {h:.1f} | {w / h:.2f}:1 | {note} |")
    L.append("")
    L.append("## 3. Trim widths")
    L.append("")
    L.append("strip 0.08 · glow line 0.10 · edge trim 0.12 · sign frame 0.16 · outer trim 0.20 · plate edge 0.30 · post trim 0.40 studs.")
    L.append("")
    L.append("## 4. Palette")
    L.append("")
    L.append("| Hex | Where it goes |")
    L.append("| --- | --- |")
    for hexv, note in chips:
        L.append(f"| `{hexv}` | {note} |")
    L.append("")
    L.append("## 5. Hard numbers")
    L.append("")
    for k, v in rows:
        L.append(f"- **{k}:** {v}")
    L.append("")
    L.append("## 6. Do and don't")
    L.append("")
    L.append("**Do**")
    for t in dos:
        L.append(f"- {t}")
    L.append("")
    L.append("**Don't**")
    for t in donts:
        L.append(f"- {t}")
    L.append("")
    L.append("## 7. Build checklist")
    L.append("")
    for t in checks:
        L.append(f"- [ ] {t}")
    L.append("")
    return "\n".join(L)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    final, metrics, plates, chips, rows, dos, donts, checks = make_reference_sheet()
    (OUT / "reference_sheet.md").write_text(make_markdown(metrics, plates, chips, rows, dos, donts, checks), encoding="utf-8")
    renders = sorted(p for p in OUT.glob("*.png"))
    m = {
        "pass": "QC Stations V81", "date": DATE, "renderer": "Pillow software box-proxy (render_qcstations_v81.py), 520x420, not Roblox Studio",
        "referenceSheet": {"file": "promo/qcstations_v81/reference_sheet.png", "size": list(final.size), "sha256": sha(OUT / "reference_sheet.png")},
        "counts": {"beforeParts": len(BEFORE), "afterParts": len(AFTER), "views": 8, "frames": 16},
        "budget": SPEC["budget"],
        "referenceMetrics": metrics,
        "renders": [{"file": p.name, "size": list(Image.open(p).size), "sha256": sha(p)} for p in renders],
    }
    (HERE / "render_metrics.json").write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")
    (OUT / "README.md").write_text(
        "# QC Stations & Signs V81 — promo renders\n\n"
        "Software box-proxy renders (Pillow, not Roblox Studio screenshots) for the stations and signs\n"
        "QC pass. Every BEFORE / AFTER pair uses the same camera and the real place geometry from\n"
        "`devtools/qcstationsv81/export_station_scene.luau`; BEFORE is `Place1.rbxl`, AFTER is a copy\n"
        "with `apply_qcstationsv81.luau --apply` run on it. An R15 proxy (5.4572 studs) stands in\n"
        "every frame for scale.\n\n"
        "| File | What it is |\n"
        "| --- | --- |\n"
        "| `reference_sheet.png` / `.md` | House-style reference sheet: station elevations, sign plate proportions, trim widths, colour chips, hard numbers, do/don't, checklist |\n"
        "| `contact_sheet.png` | All 8 views, BEFORE left / AFTER right |\n"
        "| `helper_stand_*`, `rebirth_altar_*`, `upgrade_board_*`, `plot_front_*`, `plot_hatch_*`, `zone_gate_*`, `zone_sign_*`, `spawn_sign_*` | One 520x420 frame per view and state |\n\n"
        "Regenerate (from the repo root, after `devtools/qcstationsv81/scene_before.json` and\n"
        "`scene_after.json` exist):\n\n"
        "```bash\n"
        "python3 devtools/qcstationsv81/render_qcstations_v81.py\n"
        "python3 devtools/qcstationsv81/compose_qcstations_v81.py\n"
        "```\n",
        encoding="utf-8")
    print("reference_sheet", final.size, "groups", sorted(metrics))


if __name__ == "__main__":
    main()
