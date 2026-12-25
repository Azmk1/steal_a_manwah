#!/usr/bin/env python3
"""Compose the 0.80.0 Economy Stations reference sheet (house style, Poppins, navy glass).

Reads  : promo/stations_v80/0*.png (phone renders), devtools/stationsv80/stations_v80.json,
         devtools/stationsv80/scene_v80.json
Writes : promo/stations_v80/reference_sheet.png (1680 px wide)
Run    : python3 devtools/stationsv80/compose_stations_v80.py

Blocks follow refsheets/README.md: header, views, silhouette strip, palette, hard numbers,
do and don't, build checklist.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
PROMO = REPO / "promo" / "stations_v80"
FONTS = REPO / "refsheets" / "fonts"

W = 1680
BG = (5, 20, 40)
PANEL = (10, 25, 50)
PANEL2 = (16, 36, 70)
CYAN = (0, 212, 255)
BLUE = (30, 144, 255)
WHITE = (244, 248, 255)
MUTED = (140, 166, 204)
MINT = (140, 255, 210)
GOLD = (242, 185, 59)
AMBER = (255, 190, 60)


def F(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def bold(s):
    return F("Poppins-Bold.ttf", s)


def semi(s):
    return F("Poppins-SemiBold.ttf", s)


def reg(s):
    return F("Poppins-Regular.ttf", s)


def xbold(s):
    return F("Poppins-ExtraBold.ttf", s)


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


DATA = json.loads((HERE / "stations_v80.json").read_text())
SCENE = json.loads((HERE / "scene_v80.json").read_text())
PARTS = SCENE["parts"]
B = DATA["budget"]

# family -> (render file, rep key)
FAMILIES = [
    ("Rebirth Altar", "rebirth_altar", "01_rebirth_altar.png"),
    ("Helper Stand", "helper_stand", "02_helper_stand.png"),
    ("Treadmill Deck", "treadmill_deck_1", "03_treadmill_deck.png"),
    ("Helper Station", "helper_station_1", "04_helper_station.png"),
    ("Upgrade Board", "upgrade_board", "05_upgrade_board.png"),
    ("Trails Stop", "trails_stop", "06_trails_stop.png"),
    ("Summon Pads", "summon_pads", "07_summon_pads.png"),
    ("Market Mart", "market_mart", "08_market_mart.png"),
    ("Book Stall", "market_books", "09_market_books.png"),
]
BY_KEY = {s["key"]: s for s in DATA["stations"]}
AXIS_Z = {"upgrade_board", "trails_stop", "summon_pads", "market_books"}

canvas = Image.new("RGB", (W, 2400), BG)
d = ImageDraw.Draw(canvas)


def section(y, title, sub=None):
    d.rectangle((24, y, W - 24, y + 3), fill=CYAN)
    d.text((28, y + 12), title, font=bold(24), fill=WHITE)
    if sub:
        d.text((30, y + 46), sub, font=reg(15), fill=MUTED)
        return y + 78
    return y + 54


# ---------------------------------------------------------------------------- 1. header
y = 26
d.text((28, y), "ECONOMY STATIONS - REFERENCE SHEET", font=xbold(40), fill=WHITE)
d.text((30, y + 58), "Steal a Manhwa Pack  ·  0.80.0 (STATIONS_V80)  ·  9 families  ·  17 placements  ·  models and design only",
       font=semi(19), fill=CYAN)
d.text((30, y + 88), "Roblox v78 base (0.83.0)  ·  phone target 390 x 844  ·  standard R15 rigs  ·  real manhwa titles as plain text only",
       font=reg(15), fill=MUTED)
d.rounded_rectangle((W - 300, y + 6, W - 28, y + 52), radius=10, fill=PANEL, outline=CYAN, width=2)
d.text((W - 286, y + 14), "STATIONS_V80  ·  v0.80.0", font=bold(19), fill=CYAN)
y += 126

# ---------------------------------------------------------------------------- 2. views
y = section(y, "1 · VIEWS - phone 390 x 844, R15 dummy beside every station",
            "Proxy renders from the placed coordinates and sign data (Cycles, 16 samples). Not in-engine screenshots.")
tw, th, gap = 168, 364, 14
x0 = (W - (9 * tw + 8 * gap)) // 2
for i, (fam, key, fn) in enumerate(FAMILIES):
    im = Image.open(PROMO / fn).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
    x = x0 + i * (tw + gap)
    canvas.paste(im, (x, y))
    d.rectangle((x - 1, y - 1, x + tw, y + th), outline=CYAN, width=2)
    d.text((x + 2, y + th + 8), "%02d %s" % (i + 1, fam), font=semi(14), fill=WHITE)
    c = BY_KEY[key]["counts"]
    d.text((x + 2, y + th + 28), "+%d new · %d parts" % (c["new"], c["after"]), font=reg(12), fill=MUTED)
y += th + 56

# ---------------------------------------------------------------------------- 3. silhouette strip (front elevation from geometry)
y = section(y, "2 · SILHOUETTE STRIP - front elevation, solid black, same scale",
            "Projected from the applied part boxes (stations_v80.json + scene_v80.json); the black bar beside each is the R15 body (5.4572 studs).")
cell_w, cell_h = 168, 118
PPS = 6.6
x0 = (W - (9 * cell_w + 8 * gap)) // 2
for i, (fam, key, fn) in enumerate(FAMILIES):
    st = BY_KEY[key]
    x = x0 + i * (cell_w + gap)
    d.rectangle((x, y, x + cell_w, y + cell_h), fill=(238, 243, 250))
    prefixes = ["Workspace/" + st["home"] + "/"]
    for comp in st["companions"]:
        prefixes.append("Workspace/" + comp + "/")
        prefixes.append("Workspace/" + comp)
    hidden = set(st["hiddenFromBounds"])
    boxes = []
    for p in PARTS:
        path = p["path"]
        if not any(path.startswith(pr) for pr in prefixes):
            continue
        if p["transparency"] >= 0.85:
            continue
        if path.startswith("Workspace/" + st["home"] + "/") and p["name"] in hidden:
            continue
        # world AABB from the part basis
        r, u, l = p["right"], p["up"], p["look"]
        sx, sy, sz = p["sx"] / 2.0, p["sy"] / 2.0, p["sz"] / 2.0
        if p["shape"] == "Cylinder":
            dd = min(p["sy"], p["sz"]) / 2.0
            sx, sy, sz = p["sx"] / 2.0, dd, dd
        elif p["shape"] == "Ball":
            dd = min(p["sx"], p["sy"], p["sz"]) / 2.0
            sx = sy = sz = dd
        ex = abs(r[0]) * sx + abs(u[0]) * sy + abs(l[0]) * sz
        ey = abs(r[1]) * sx + abs(u[1]) * sy + abs(l[1]) * sz
        ez = abs(r[2]) * sx + abs(u[2]) * sy + abs(l[2]) * sz
        if key in AXIS_Z:
            h0, h1 = p["z"] - ez, p["z"] + ez
        else:
            h0, h1 = p["x"] - ex, p["x"] + ex
        boxes.append((h0, h1, p["y"] - ey, p["y"] + ey))
    hmin = min(b[0] for b in boxes)
    hmax = max(b[1] for b in boxes)
    g = st["ground"]
    # dummy 2.0 wide, 0.8 studs to the right of the station
    dm = (hmax + 0.8, hmax + 2.8)
    total = (dm[1] - hmin) * PPS
    ox = x + (cell_w - total) / 2.0
    ground_y = y + cell_h - 18

    def rx(h):
        return ox + (h - hmin) * PPS

    def ry(yy):
        return ground_y - (yy - g) * PPS

    # ground line
    d.line((x + 4, ground_y + 1, x + cell_w - 4, ground_y + 1), fill=(160, 172, 190), width=1)
    for (h0, h1, y0, y1) in boxes:
        d.rectangle((rx(h0), ry(y1), rx(h1), ry(y0)), fill=(6, 12, 22))
    # R15 dummy silhouette
    dm_c = (dm[0] + dm[1]) / 2.0
    d.rectangle((rx(dm_c - 0.95), ry(g + 2.95), rx(dm_c + 0.95), ry(g)), fill=(6, 12, 22))       # legs
    d.rectangle((rx(dm_c - 1.0), ry(g + 4.45), rx(dm_c + 1.0), ry(g + 2.95)), fill=(6, 12, 22))  # torso + arms
    d.rectangle((rx(dm_c - 0.58), ry(g + 5.46), rx(dm_c + 0.58), ry(g + 4.52)), fill=(6, 12, 22))  # head
    d.text((x + 4, y + cell_h - 16), fam, font=semi(11), fill=(60, 76, 100))
y += cell_h + 18

# ---------------------------------------------------------------------------- 4. palette
y = section(y, "3 · PALETTE - navy glass set + tier colours",
            "Navy glass #051428 to #0a1932 for bodies and screens; cyan #00d4ff for edge glow; blue #1e90ff for secondary trim. 0 new asset ids.")
PAL = [
    ("#051428", "navy 1", "screens, insets, roof slabs"),
    ("#0a1932", "navy 2", "posts, pillars, stall bodies"),
    ("#142c56", "navy 3", "counters, steps, rails, shelves"),
    ("#00d4ff", "cyan", "edge glow, frame lines, screen light"),
    ("#1e90ff", "blue", "roof trim, belt slats, window line"),
    ("#8E98A6", "Common", "pad 1 ring, neutral shelf bars"),
    ("#4A8BE0", "Rare", "tier orb 2, pad post 1, pack box A"),
    ("#9B5CF0", "Epic", "tier orb 3, pad post 2"),
    ("#F2B93B", "Legendary", "gold seats, pad post 3, book stack B"),
    ("#E0362F", "Mythic", "tokens only - no new 0.80 part"),
]
sw, sgap = 153, 10
sx0 = (W - (10 * sw + 9 * sgap)) // 2
for i, (hx, name, note) in enumerate(PAL):
    x = sx0 + i * (sw + sgap)
    rgb = hex_rgb(hx)
    d.rounded_rectangle((x, y, x + sw, y + 56), radius=8, fill=rgb, outline=(70, 96, 140), width=1)
    tc = (10, 20, 36) if sum(rgb) > 420 else WHITE
    d.text((x + 10, y + 6), hx.upper(), font=bold(16), fill=tc)
    d.text((x + 10, y + 30), name, font=semi(13), fill=tc)
    # wrap note in two lines at ~26 chars
    words, line, lines = note.split(), "", []
    for w in words:
        if len(line) + len(w) + 1 > 24:
            lines.append(line)
            line = w
        else:
            line = (line + " " + w).strip()
    lines.append(line)
    for j, ln in enumerate(lines[:2]):
        d.text((x + 2, y + 64 + j * 16), ln, font=reg(11), fill=MUTED)
y += 112

# ---------------------------------------------------------------------------- 5. hard numbers
y = section(y, "4 · HARD NUMBERS")
col1 = [
    ("R15 body", "5.4572 studs tall · eye line ~5.0 · hand ~3.0"),
    ("Max new height", "ground + 11.71 (Upgrade frame top 27.81) · 12 stud limit"),
    ("Kept 0.78 landmark", "BoardFinial top 29.00 = ground + 12.9 (unchanged)"),
    ("Hand / eye checks", "counter top +2.65 · board bottom +2.7 · console screen +4.35 · orb +5.24"),
    ("Walk-under", "awning, shrine lintel, trail roof, stall roof: 6.0+ studs clear"),
]
col2 = [
    ("Parts change", "+%d new · -%d removed · ~%d edited · net %+d" % (B["newParts"], B["removedParts"], B["editedParts"], B["netParts"])),
    ("World parts", "%d -> %d (visible %d -> %d)" % (B["wsPartsBefore"], B["wsPartsAfter"], B["wsVisibleBefore"], B["wsVisibleAfter"])),
    ("Total with runtime", "%d -> %d  (cap %d, headroom %d)" % (B["partsTotalBefore"], B["partsTotalAfter"], B["cap"], B["headroomParts"])),
    ("Draw-call proxies", "%d -> %d  (cap %d, headroom %d)" % (B["drawCallProxiesBefore"], B["drawCallProxiesAfter"], B["cap"], B["headroomProxies"])),
    ("New GUIs / assets", "SurfaceGui %d · BillboardGui %d · asset ids %d · max new parts per station %d" % (B["newSurfaceGuis"], B["newBillboardGuis"], B["newAssetIds"], max(len(st["add"]) for st in DATA["stations"]))),
]
colw = (W - 56 - 40) // 2
for col, items in ((0, col1), (1, col2)):
    cx = 28 + col * (colw + 40)
    yy = y
    for label, val in items:
        d.text((cx, yy), label, font=semi(15), fill=CYAN)
        d.text((cx + 178, yy), val, font=reg(15), fill=WHITE)
        yy += 27
    if col == 0:
        y2 = yy
y = max(y + 27 * len(col1), y + 27 * len(col2)) + 18

# ---------------------------------------------------------------------------- 6. do and don't
y = section(y, "5 · DO AND DON'T")
dos = [
    "Do keep every 0.78 locked anchor, prompt, SurfaceGui and attribute exactly where it is.",
    "Do keep new parts at or under ground + 12 studs and above the R15 knee line (0.9+ studs).",
    "Do use only the navy glass palette + tier colours; keep the plot accent on treadmill SideStripL/R.",
]
donts = [
    "Don't add SurfaceGui, BillboardGui, Prompt or asset id - the pass adds plain Parts only.",
    "Don't remove or re-create 0.78 restyled parts (V78Touched): edit them in place.",
    "Don't exceed 60 new parts per station, 3,000 world parts or the 3,000 draw-call proxy cap.",
]
half = (W - 56 - 36) // 2
y0 = y
for col, (title, items, acc) in enumerate((("DO", dos, MINT), ("DON'T", donts, AMBER))):
    cx = 28 + col * (half + 36)
    d.text((cx, y0), title, font=bold(18), fill=acc)
    yy = y0 + 28
    for it in items:
        words, line, lines = it.split(), "", []
        for w in words:
            if d.textlength((line + " " + w).strip(), font=reg(15)) > half - 30:
                lines.append(line)
                line = w
            else:
                line = (line + " " + w).strip()
        lines.append(line)
        d.text((cx, yy), "•", font=bold(15), fill=acc)
        for ln in lines:
            d.text((cx + 18, yy), ln, font=reg(15), fill=WHITE)
            yy += 22
        yy += 6
    y = max(y, yy)
y += 12

# ---------------------------------------------------------------------------- 7. build checklist
y = section(y, "6 · BUILD CHECKLIST")
ATTR_TOTAL = sum(len(st.get("attrs") or {}) for st in DATA["stations"]) + 17 + 1 + len(DATA["newContainers"])
CHANGES = B["newParts"] + B["removedParts"] + B["editedParts"] + ATTR_TOTAL + len(DATA["newContainers"])
checks = [
    "python3 devtools/stationsv80/build_stations_v80.py        -> rewrites stations_v80.json (spec, bounds, budget)",
    "cd devtools && lune run stationsv80/apply_stations_v80.luau  -> DRY RUN: %d changes planned, nothing written" % CHANGES,
    "cd devtools && lune run stationsv80/apply_stations_v80.luau --apply  -> writes ../Place1.rbxl, prints %d changes" % CHANGES,
    "cd devtools && lune run stationsv80/stationsv80_tests.luau            -> 16 passed (paths, sizes, heights, prompts, budget, fail-closed)",
    "cd devtools && lune run tests/sectionsv78_tests.luau                  -> 19 passed · plotmachinesv51_tests 9 passed on an applied copy",
    "cd devtools && node perfv67/check_budget.mjs                          -> 8/8 after the publisher applies the pass",
]
for it in checks:
    d.rounded_rectangle((30, y + 2, 46, y + 18), radius=3, outline=CYAN, width=2)
    d.text((58, y), it, font=reg(15), fill=WHITE)
    y += 27
y += 14

# ---------------------------------------------------------------------------- footer
d.rectangle((24, y, W - 24, y + 2), fill=PANEL2)
y += 12
d.text((28, y), "STATIONS_V80  ·  0.80.0  ·  builder + tests: devtools/stationsv80/  ·  design: docs/STATIONS_V80.md  ·  renders: promo/stations_v80/",
       font=reg(14), fill=MUTED)
y += 26
d.text((28, y), "Open question left for the publisher: in-engine look check (this sheet and the phone renders are proxy renders, not in-engine screenshots).",
       font=reg(14), fill=MUTED)
y += 34

canvas = canvas.crop((0, 0, W, y))
canvas.save(PROMO / "reference_sheet.png")
print("wrote", PROMO / "reference_sheet.png", canvas.size)
