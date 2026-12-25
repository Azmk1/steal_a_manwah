#!/usr/bin/env python3
"""Compose the 0.78.0 section promo boards with Pillow (navy glass style, same fonts as promo/look_v72).

Reads  : promo/sections_v78/*.png (Blender renders), promo/look_v72/*.png (current HUD look, read-only)
Writes : promo/sections_v78/contact_sheet_640x360.png, contact_sheet_844x390.png, contact_sheet_1080x1920.png,
         before_after_overview.png, before_after_spawn.png, before_after_gate_plot1.png, before_after_vs_look_v72.png
Run    : python3 sections_v78/compose_sections_v78.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
OUT = REPO / "promo" / "sections_v78"
LOOK = REPO / "promo" / "look_v72"
FONTS = REPO / "promo" / "trailer" / "fonts"

NAVY = (5, 20, 40)
NAVY2 = (10, 25, 50)
NAVY3 = (16, 36, 70)
CYAN = (0, 212, 255)
GOLD = (255, 190, 60)
WHITE = (244, 248, 255)
MUTED = (140, 166, 204)
MINT = (140, 255, 210)


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


F_TITLE = lambda s: font("Michroma-Regular.ttf", s)
F_BOLD = lambda s: font("Rajdhani-Bold.ttf", s)
F_SEMI = lambda s: font("Rajdhani-SemiBold.ttf", s)
F_MED = lambda s: font("Rajdhani-Medium.ttf", s)


def fit(img, w, h):
    return ImageOps.fit(img.convert("RGB"), (w, h), Image.Resampling.LANCZOS)


def glass(d, box, radius, accent, fill=NAVY2, width=2):
    x0, y0, x1, y1 = box
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=accent, width=width)


def text(d, xy, s, f, fill, anchor="la"):
    d.text(xy, s, font=f, fill=fill, anchor=anchor)


# ---------------------------------------------------------------------------- tile list
TILES = [
    ("overview_after.png", "Overview: safe zone + plot row", "after 0.78.0 design"),
    ("gate_plot1.png", "Plot 1 gate", "CYAN accent"),
    ("gate_plot2.png", "Plot 2 gate", "BLUE accent"),
    ("gate_plot3.png", "Plot 3 gate", "MINT accent"),
    ("gate_plot4.png", "Plot 4 gate", "GOLD accent"),
    ("gate_plot5.png", "Plot 5 gate", "PURPLE accent"),
    ("station_rebirth_altar.png", "Rebirth altar", "1,000 Speed, +25% additive"),
    ("station_helper_stand.png", "Helper stand", "Intern, Editor, Producer"),
    ("station_treadmill_deck.png", "Treadmill deck", "Speed upgrade, 170 coins level 1"),
    ("station_helper_station.png", "Helper station rings", "same prompts, blue ring"),
    ("station_upgrade_board.png", "Upgrade board", "gold glow, same reach"),
    ("station_trails_stop.png", "Trails stop", "HUD panel, 5 live trail names"),
    ("station_summon_pads.png", "Summon pads", "HUD panel, 3 live summon names"),
    ("station_market_mart.png", "Manhwa Mart stall", "plain text sign"),
    ("station_market_books.png", "Book stall", "plain text sign"),
    ("station_sell_stall.png", "Sell stall", "gold counter top"),
    ("spawn_from_avenue_after.png", "From avenue to spawn", "speed gates + SAFE ZONE frame"),
    ("spawn_view_toward_plots.png", "Spawn view: plots", "guardian warning gantry"),
    ("spawn_view_toward_zones.png", "Spawn view: zones", "beacon, walkway, gateway"),
]


def draw_tile(canvas, d, tile, x, y, w, h, label_h):
    img = Image.open(OUT / tile[0])
    th = h - label_h
    canvas.paste(fit(img, w, th), (x, y))
    d.rectangle((x, y, x + w - 1, y + th - 1), outline=CYAN, width=1)
    text(d, (x + 2, y + th + 5), tile[1], F_BOLD(15), WHITE)
    text(d, (x + 2, y + th + 23), tile[2], F_MED(12), MUTED)


def draw_sheet(path, W, H, cols, tile_w, tile_h, header, sub, label_h=40, title_px=26):
    canvas = Image.new("RGB", (W, H), NAVY)
    d = ImageDraw.Draw(canvas)
    text(d, (18, 12), header, F_TITLE(title_px), WHITE)
    text(d, (20, 12 + title_px + 10), sub, F_MED(15), CYAN)
    top = 12 + title_px + 10 + 26
    rows = (len(TILES) + cols - 1) // cols
    gap_x = (W - cols * tile_w) / (cols + 1)
    gap_y = (H - top - 10 - rows * (tile_h + label_h)) / (rows + 0.0)
    gap_y = max(6, min(gap_y, 16))
    for i, tile in enumerate(TILES):
        r, c = divmod(i, cols)
        x = int(gap_x + c * (tile_w + gap_x))
        y = int(top + r * (tile_h + label_h + gap_y))
        draw_tile(canvas, d, tile, x, y, tile_w, tile_h, label_h)
    canvas.save(path)
    print("wrote", path.name, canvas.size)


# ---------------------------------------------------------------------------- phone contact sheets (same sizes as promo/look_v72)
sub_tail = "19 tiles - proxy renders from the placed coordinates and sign data (not in-engine screenshots)"
draw_sheet(OUT / "contact_sheet_640x360.png", 1600, 1370, 4, 376, 212,
           "STEAL A MANHWA PACK - 0.78.0 SECTIONS PASS", "640x360 contact sheet - " + sub_tail)
draw_sheet(OUT / "contact_sheet_844x390.png", 1720, 1450, 4, 408, 230,
           "STEAL A MANHWA PACK - 0.78.0 SECTIONS PASS", "844x390 contact sheet - " + sub_tail)
draw_sheet(OUT / "contact_sheet_1080x1920.png", 1080, 1920, 3, 336, 189,
           "STEAL A MANHWA PACK - 0.78.0 SECTIONS", "1080x1920 contact sheet - 19 tiles, proxy renders", label_h=36)


# ---------------------------------------------------------------------------- before / after boards
def before_after(a_name, b_name, title, sub, out_name, tile_w, tile_h, a_label, b_label):
    W = tile_w * 2 + 24 * 3
    H = 96 + tile_h + 58 + 24
    canvas = Image.new("RGB", (W, H), NAVY)
    d = ImageDraw.Draw(canvas)
    text(d, (24, 14), title, F_TITLE(24), WHITE)
    text(d, (26, 50), sub, F_MED(16), CYAN)
    for i, (name, label, accent) in enumerate(((a_name, a_label, MUTED), (b_name, b_label, GOLD))):
        x = 24 + i * (tile_w + 24)
        y = 92
        img = fit(Image.open(OUT / name), tile_w, tile_h)
        canvas.paste(img, (x, y))
        d.rectangle((x, y, x + tile_w - 1, y + tile_h - 1), outline=accent, width=2)
        text(d, (x + 2, y + tile_h + 8), label, F_BOLD(18), accent)
    canvas.save(OUT / out_name)
    print("wrote", out_name, canvas.size)


before_after("overview_before.png", "overview_after.png",
             "BEFORE / AFTER - SAFE ZONE AND PLOT ROW (same camera, same light)",
             "0.76.0 place vs 0.78.0 design: 74 new parts (888 tris), 58 decorative rings removed, 17 navy glass signs, 0 new asset ids",
             "before_after_overview.png", 1272, 716,
             "BEFORE - 0.76.0: plain fences, cyan-only accents, no gantry signs", "AFTER - 0.78.0 design: numbered arches, plot accents, paths, framed spawn, walkway, signs")
before_after("spawn_from_avenue_before.png", "spawn_from_avenue_after.png",
             "BEFORE / AFTER - WALKING FROM THE AVENUE TO SPAWN",
             "same camera: guardian warning gantry (Front = warning, Back = speed gates), spawn frame, leaderboard header, gold beacon",
             "before_after_spawn.png", 1024, 576,
             "BEFORE - 0.76.0: bare avenue, no overhead signs", "AFTER - 0.78.0 design: speed-gate gantry, SAFE ZONE frame, leaderboard, beacon")
before_after("gate_plot1_before.png", "gate_plot1.png",
             "BEFORE / AFTER - PLOT 1 GATE",
             "same camera: tall gate posts (clear width 16.10 -> 17.30 studs), numbered arch with SPEED + HELPERS chips, approach path, accent restyle",
             "before_after_gate_plot1.png", 1024, 576,
             "BEFORE - 0.76.0: low fence posts, no plot number, cyan only", "AFTER - 0.78.0 design: tall posts, PLOT 1 arch (CYAN), path, accent marks")


# ---------------------------------------------------------------------------- look_v72 comparison board
def vs_look_v72():
    W = 1660
    cols = 5
    tw, th = (W - 24 * (cols + 1)) // cols, 0
    th = int(tw * 9 / 16)
    H = 108 + 34 + th + 44 + 34 + th + 44 + 34 + 2 * th + 44 + 30
    canvas = Image.new("RGB", (W, H), NAVY)
    d = ImageDraw.Draw(canvas)
    text(d, (24, 14), "LOOK v72 vs SECTIONS v78 - ONE NAVY GLASS SYSTEM", F_TITLE(23), WHITE)
    text(d, (26, 50), "Top: promo/look_v72 HUD (0.72.0 look set, unchanged). Middle: new 0.78.0 world dressing. Bottom: section before/after.",
         F_MED(15), CYAN)
    y = 98

    def row(label, items, accent, y0):
        text(d, (24, y0), label, F_BOLD(17), accent)
        yy = y0 + 26
        for i, (p, cap) in enumerate(items):
            x = 24 + i * (tw + 24)
            canvas.paste(fit(Image.open(p), tw, th), (x, yy))
            d.rectangle((x, yy, x + tw - 1, yy + th - 1), outline=accent, width=2)
            text(d, (x + 2, yy + th + 5), cap, F_SEMI(14), WHITE)
        return yy + th + 40

    y = row("promo/look_v72 (current HUD look, untouched by this pass)", [
        (LOOK / "trails_panel_rich_640x360_s0.png", "TRAILS panel: navy glass, cyan stroke, Michroma title"),
        (LOOK / "summons_panel_rich_640x360_s0.png", "SUMMON panel: tier rows as plain text"),
        (LOOK / "leaderboard_panel_640x360_s0.png", "LEADERBOARD panel: gold + cyan headings"),
        (LOOK / "speed_panel_lv2_640x360_s0.png", "SPEED panel: glass tabs, cyan chips"),
        (LOOK / "ring_lv2_640x360.png", "Speed ring billboard: plain text, cyan"),
    ], MUTED, y)
    y = row("promo/sections_v78 (new world dressing, same palette + fonts)", [
        (OUT / "station_trails_stop.png", "Trails stop: TRAILS + 5 live trail names, navy glass"),
        (OUT / "station_summon_pads.png", "Summon pads: 3 live names, tier colours"),
        (OUT / "spawn_from_avenue_after.png", "Speed gates gantry: cyan chips, navy glass"),
        (OUT / "station_treadmill_deck.png", "Treadmill deck: PLOT 2 arch (BLUE) + SPEED chip"),
        (OUT / "station_upgrade_board.png", "Upgrade board: gold glow + finial, cyan frame"),
    ], CYAN, y)
    text(d, (24, y), "before / after at the same camera (0.76.0 place vs 0.78.0 design)", F_BOLD(17), GOLD)
    yy = y + 26
    bw = (W - 24 * 3) // 2
    bh = int(bw * 9 / 16)
    for i, (p, cap, accent) in enumerate((
        (OUT / "overview_before.png", "BEFORE - 0.76.0: flat accents, no plot numbers, no overhead signs", MUTED),
        (OUT / "overview_after.png", "AFTER - 0.78.0 design: arches 1-5, accents, paths, gantry signs, spawn frame, beacon", GOLD),
    )):
        x = 24 + i * (bw + 24)
        canvas.paste(fit(Image.open(p), bw, bh), (x, yy))
        d.rectangle((x, yy, x + bw - 1, yy + bh - 1), outline=accent, width=2)
        text(d, (x + 2, yy + bh + 6), cap, F_SEMI(15), accent)
    canvas = canvas.crop((0, 0, W, yy + bh + 34))
    canvas.save(OUT / "before_after_vs_look_v72.png")
    print("wrote before_after_vs_look_v72.png", canvas.size)


vs_look_v72()
print("compose done")
