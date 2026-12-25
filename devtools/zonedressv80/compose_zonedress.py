#!/usr/bin/env python3
"""compose_zonedress.py - final promo boards for the Zone Sections Dressing Pass (V80), 0.82.0.

Run from the repo root after render_zonedress.py:
  python3 devtools/zonedressv80/compose_zonedress.py

Inputs (raw Blender Cycles prototypes, 16 samples, written by render_zonedress.py):
  promo/zonedress_v80/_raw/phone_p{1..6}.png           390x844 after
  promo/zonedress_v80/_raw/overview_before_p{1..6}.png 760x420 before
  promo/zonedress_v80/_raw/overview_after_p{1..6}.png  760x420 after

Outputs:
  promo/zonedress_v80/p{1..6}.png                 390x844 phone boards, one per zone
  promo/zonedress_v80/overview_before_after.png   2 rows (BEFORE 0.81.0 / AFTER 0.82.0) x 6 zones
  promo/zonedress_v80/contact_sheet.png           6 phone boards on one page
  promo/zonedress_v80/render_metrics.json         cameras, sizes, sha256, counts
  refsheets/zonedress_v80_reference.png           one-page zone dressing reference sheet

Every render shows an R15 dummy (5.4572 studs) in the lane for scale. These are prototype
renders from render_dump.json, not Roblox Studio screenshots.
"""

from __future__ import annotations

import hashlib
import json
import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SPEC_PATH = HERE / "zonedress_v80.json"
RAW = ROOT / "promo" / "zonedress_v80" / "_raw"
OUT = ROOT / "promo" / "zonedress_v80"
TEX_DIR = ROOT / "terrain_v78" / "textures"
ASSET_PATH = TEX_DIR / "asset_ids.json"
REF_OUT = ROOT / "refsheets" / "zonedress_v80_reference.png"
FONT_DIR = ROOT / "refsheets" / "fonts"

SPEC = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
ASSETS = json.loads(ASSET_PATH.read_text(encoding="utf-8"))["textures"]
ZONES = SPEC["zones"]
R15 = float(SPEC["r15"]["height"])
DATE = "2026-12-25"

# House colours (same as refsheets/refsheet_template.py).
BG = "#0A1120"
PANEL = "#111C30"
PANEL_EDGE = "#263C5E"
TEXT = "#F2F6FC"
SOFT = "#D5E2F4"
MUTED = "#9DB1CC"
DIM = "#7189A9"
CYAN = "#35D6FF"
GREEN = "#5AD98C"
RED = "#FF6474"
AMBER = "#FFB648"

_FONTS = {"regular": "Poppins-Regular.ttf", "semibold": "Poppins-SemiBold.ttf",
          "bold": "Poppins-Bold.ttf", "xbold": "Poppins-ExtraBold.ttf"}
_cache: dict[tuple[str, int], ImageFont.FreeTypeFont] = {}


def font(weight: str, size: int) -> ImageFont.FreeTypeFont:
    key = (weight, size)
    if key not in _cache:
        _cache[key] = ImageFont.truetype(str(FONT_DIR / _FONTS[weight]), size)
    return _cache[key]


def rgb(value: str) -> tuple[int, int, int]:
    h = value.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgba(value: str, alpha: int = 255) -> tuple[int, int, int, int]:
    return (*rgb(value), alpha)


def luminance(value: str) -> float:
    r, g, b = rgb(value)
    return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0


def on(hexcolour: str) -> str:
    return "#08101E" if luminance(hexcolour) > 0.55 else TEXT


def wrap(draw: ImageDraw.ImageDraw, text: str, fnt: ImageFont.FreeTypeFont, width: float) -> list[str]:
    lines: list[str] = []
    cur = ""
    for word in text.split():
        t = (cur + " " + word).strip()
        if draw.textlength(t, font=fnt) <= width or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = word
    if cur:
        lines.append(cur)
    return lines


def paragraph(draw: ImageDraw.ImageDraw, x: float, y: float, text: str, fnt: ImageFont.FreeTypeFont,
              fill: str, width: float, leading: float, max_lines: int | None = None) -> float:
    lines = wrap(draw, text, fnt, width)
    if max_lines is not None and len(lines) > max_lines:
        lines = lines[:max_lines]
        last = lines[-1]
        while draw.textlength(last + "...", font=fnt) > width and len(last) > 4:
            last = last[:-1]
        lines[-1] = last.rstrip() + "..."
    for line in lines:
        draw.text((x, y), line, font=fnt, fill=fill)
        y += leading
    return y


def chip(draw: ImageDraw.ImageDraw, x: float, y: float, colour: str, label: str, fnt: ImageFont.FreeTypeFont,
         pad_x: int = 8, h: int = 20, dark_text: bool = False, outline: bool = False) -> float:
    w = draw.textlength(label, font=fnt) + pad_x * 2
    draw.rounded_rectangle((x, y, x + w, y + h), radius=5, fill=rgb(colour),
                           outline=rgb(PANEL_EDGE) if outline else None, width=1)
    draw.text((x + pad_x, y + (h - fnt.size) / 2 - 2), label, font=fnt, fill=rgb("#08101E") if dark_text else rgb(on(colour)))
    return x + w


def swatch(draw: ImageDraw.ImageDraw, x: float, y: float, colour: str, w: int = 16, h: int = 16) -> None:
    draw.rounded_rectangle((x, y, x + w, y + h), radius=3, fill=rgb(colour), outline=rgb(PANEL_EDGE), width=1)


def section(draw: ImageDraw.ImageDraw, y: float, num: str, title: str, width: int) -> float:
    draw.rectangle((30, y + 4, 36, y + 24), fill=rgb(CYAN))
    draw.text((46, y), f"{num}  {title}", font=font("bold", 17), fill=rgb(TEXT))
    tw = draw.textlength(f"{num}  {title}", font=font("bold", 17))
    draw.line((46 + tw + 14, y + 13, width - 30, y + 13), fill=rgb(PANEL_EDGE), width=1)
    return y + 34


def panel(draw: ImageDraw.ImageDraw, x: float, y: float, w: float, h: float, edge: str = PANEL_EDGE,
          fill: str = PANEL, radius: int = 10, width_px: int = 1) -> None:
    draw.rounded_rectangle((x, y, x + w, y + h), radius=radius, fill=rgb(fill), outline=rgb(edge), width=width_px)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    h.update(path.read_bytes())
    return h.hexdigest()


# ======================================================================= phone boards
def make_phone(zone: dict) -> Path:
    """390x844 board: the raw phone render plus a top label panel and a bottom caption."""
    zid = zone["id"]
    base = Image.open(RAW / f"phone_{zid}.png").convert("RGBA")
    if base.size != (390, 844):
        base = base.resize((390, 844), Image.LANCZOS)
    overlay = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    accent = zone["accent"]["hex"]

    # top panel
    d.rounded_rectangle((10, 10, 380, 122), radius=12, fill=(8, 16, 30, 196), outline=(38, 60, 94, 230), width=1)
    d.rounded_rectangle((10, 118, 380, 122), radius=2, fill=rgba(accent, 255))
    # zone badge
    d.rounded_rectangle((20, 20, 62, 50), radius=7, fill=rgba(accent, 255))
    d.text((41, 35), zid, font=font("xbold", 16), fill=rgb(on(accent)), anchor="mm")
    d.text((72, 18), zone["title"].upper(), font=font("bold", 20), fill=rgb(TEXT))
    d.text((72, 47), zone["manhwa"], font=font("semibold", 13), fill=rgb(SOFT))
    # accent + scale line
    swatch(d, 22, 68, accent, 14, 14)
    d.text((42, 66), f"{zone['accent']['name']} {accent.upper()}", font=font("bold", 12), fill=rgb(accent))
    d.text((368, 67), "R15 dummy 5.46 st", font=font("semibold", 11), fill=rgb(MUTED), anchor="ra")
    # second line: second + hue chips + counts
    swatch(d, 22, 92, zone["second"], 12, 12)
    d.text((38, 90), f"2nd {zone['second'].upper()}", font=font("regular", 10), fill=rgb(DIM))
    swatch(d, 150, 92, zone["zoneHue"], 12, 12)
    d.text((166, 90), f"hue {zone['zoneHue'].upper()}", font=font("regular", 10), fill=rgb(DIM))
    d.text((368, 90), "12 props · 6 new parts", font=font("regular", 10), fill=rgb(DIM), anchor="ra")

    # bottom caption
    d.rounded_rectangle((10, 806, 380, 834), radius=9, fill=(8, 16, 30, 170))
    d.text((22, 820), "AFTER 0.82.0 · ZoneDressV80", font=font("semibold", 10), fill=rgb(SOFT), anchor="lm")
    d.text((368, 820), "prototype render · not Studio", font=font("regular", 10), fill=rgb(DIM), anchor="rm")

    out = Image.alpha_composite(base, overlay).convert("RGB")
    path = OUT / f"{zid}.png"
    out.save(path, "PNG", optimize=True)
    return path


# ======================================================================= overview board
def make_overview() -> Path:
    cell_w, cell_h, gap, pad = 380, 210, 10, 24
    top = 96
    label_h, cap_h, row_gap = 28, 26, 18
    width = pad * 2 + 6 * cell_w + 5 * gap
    height = top + 2 * (label_h + cell_h + cap_h) + row_gap + 44
    canvas = Image.new("RGB", (width, height), rgb(BG))
    d = ImageDraw.Draw(canvas)
    d.text((pad, 16), "ZONE SECTIONS DRESSING PASS (V80) — BEFORE / AFTER", font=font("xbold", 28), fill=rgb(TEXT))
    d.text((pad, 58), "0.81.0 -> 0.82.0 · six zones · 12 props each (6 new parts + 4 glow reskins + 2 wall banners) · "
                      "one accent per zone from the plot palette · R15 dummy (5.4572 studs) in every cell",
           font=font("regular", 13), fill=rgb(MUTED))

    rows = [("BEFORE", "0.81.0", "overview_before", MUTED), ("AFTER", "0.82.0", "overview_after", CYAN)]
    y = top
    for tag, ver, stem, tag_col in rows:
        # row label bar
        d.rounded_rectangle((pad, y + 2, pad + 96, y + label_h - 4), radius=6, fill=rgb(tag_col))
        d.text((pad + 48, y + 2 + (label_h - 6) / 2), tag, font=font("bold", 13), fill=rgb("#08101E"), anchor="mm")
        d.text((pad + 108, y + 2 + (label_h - 6) / 2), f"build {ver} · " + ("undressed zone" if tag == "BEFORE" else "ZoneDressV80 applied"),
               font=font("semibold", 13), fill=rgb(SOFT), anchor="lm")
        d.text((width - pad, y + 2 + (label_h - 6) / 2), "same camera, same R15 dummy" if tag == "AFTER" else "overview camera: 31 studs up, FOV 60",
               font=font("regular", 11), fill=rgb(DIM), anchor="rm")
        cy = y + label_h
        for i, z in enumerate(ZONES):
            cx = pad + i * (cell_w + gap)
            raw = Image.open(RAW / f"{stem}_{z['id']}.png").convert("RGB").resize((cell_w, cell_h), Image.LANCZOS)
            canvas.paste(raw, (cx, cy))
            d.rectangle((cx, cy, cx + cell_w - 1, cy + cell_h - 1), outline=rgb(PANEL_EDGE), width=1)
            # corner tag
            tag_txt = z["id"] + " " + z["title"]
            d.rounded_rectangle((cx + 6, cy + 6, cx + 6 + d.textlength(tag_txt, font=font("bold", 11)) + 12, cy + 26),
                                radius=5, fill=(8, 16, 30))
            swatch(d, cx + 10, cy + 10, z["accent"]["hex"], 12, 12)
            d.text((cx + 26, cy + 16), tag_txt, font=font("bold", 11), fill=rgb(TEXT), anchor="lm")
            # caption
            d.text((cx + 2, cy + cell_h + 6), z["manhwa"], font=font("semibold", 13), fill=rgb(SOFT))
            d.text((cx + cell_w - 2, cy + cell_h + 7), f"{z['accent']['name']} {z['accent']['hex'].upper()}",
                   font=font("regular", 11), fill=rgb(DIM), anchor="ra")
        y += label_h + cell_h + cap_h + row_gap

    d.text((pad, height - 26), "Blender 4.5 Cycles prototype renders built from devtools/zonedressv80/render_dump.json "
                               "(applied place copy + specs) — not Roblox Studio screenshots.",
           font=font("regular", 11), fill=rgb(DIM))
    path = OUT / "overview_before_after.png"
    canvas.save(path, "PNG", optimize=True)
    return path


# ======================================================================= contact sheet
def make_contact_sheet(phones: list[Path]) -> Path:
    tw, th, gap, pad = 390, 844, 16, 24
    cols = 3
    top = 92
    cap_h = 42
    rows = 2
    width = pad * 2 + cols * tw + (cols - 1) * gap
    height = top + rows * (th + cap_h) + (rows - 1) * gap + pad
    canvas = Image.new("RGB", (width, height), rgb(BG))
    d = ImageDraw.Draw(canvas)
    d.text((pad, 16), "ZONE SECTIONS DRESSING PASS (V80) — SIX ZONE PHONE BOARDS", font=font("xbold", 24), fill=rgb(TEXT))
    d.text((pad, 52), "390 x 844 each · AFTER 0.82.0 · R15 dummy (5.4572 studs) in every shot · "
                      "gold bookends p1 + p6, CYAN p2, MINT p3, PURPLE p4, BLUE p5",
           font=font("regular", 12), fill=rgb(MUTED))
    for i, (zone, phone) in enumerate(zip(ZONES, phones)):
        col, row = i % cols, i // cols
        x = pad + col * (tw + gap)
        y = top + row * (th + cap_h + gap)
        canvas.paste(Image.open(phone).convert("RGB"), (x, y))
        d.rectangle((x, y, x + tw - 1, y + th - 1), outline=rgb(PANEL_EDGE), width=1)
        swatch(d, x + 2, y + th + 12, zone["accent"]["hex"], 14, 14)
        d.text((x + 24, y + th + 8), f"{zone['id']} · {zone['title']}", font=font("bold", 14), fill=rgb(TEXT))
        d.text((x + tw - 2, y + th + 9), zone["manhwa"], font=font("semibold", 13), fill=rgb(zone["accent"]["hex"]), anchor="ra")
        d.text((x + 24, y + th + 26), "12 props · 6 new parts · 2 lanterns · 2 lane glyphs · 2 wall banners",
               font=font("regular", 10), fill=rgb(DIM))
    path = OUT / "contact_sheet.png"
    canvas.save(path, "PNG", optimize=True)
    return path


# ======================================================================= reference sheet
def draw_r15(d: ImageDraw.ImageDraw, cx: float, base: float, s: float, fill: str = "#B9C6DA") -> None:
    """Blocky standard R15 silhouette, 15 parts, 5.4572 studs tall, feet at base."""
    burst = rgb(fill)
    leg_h, torso_h, arm_top = 2.30, 1.95, 4.35
    for side in (-1, 1):
        lx = cx + side * 0.45 * s
        d.rectangle((lx - 0.4 * s, base - leg_h * s, lx + 0.4 * s, base), fill=burst)
        ax = cx + side * 1.4 * s
        d.rectangle((ax - 0.4 * s, base - arm_top * s, ax + 0.4 * s, base - leg_h * s), fill=burst)
    d.rectangle((cx - 1.0 * s, base - (leg_h + torso_h) * s, cx + 1.0 * s, base - leg_h * s), fill=burst)
    head_w = 0.56 * s
    d.rectangle((cx - head_w, base - R15 * s, cx + head_w, base - (R15 - 1.10) * s), fill=burst)


def make_reference_sheet() -> Path:
    W, PAD = 2400, 30
    INNER = W - 2 * PAD
    # vertical budget is computed by drawing onto a tall canvas then cropping
    canvas = Image.new("RGB", (W, 2600), rgb(BG))
    d = ImageDraw.Draw(canvas)
    y = 0

    # ---------- header
    d.rectangle((0, 0, W, 8), fill=rgb(CYAN))
    d.text((PAD, 24), "STEAL A MANHWA PACK — ZONE SECTIONS DRESSING REFERENCE (V80)", font=font("xbold", 34), fill=rgb(TEXT))
    d.text((PAD, 72), "One reference sheet for the six speed-zone sections: themes, one plot accent each, prop language, "
                      "silhouette rules. Design + models only — the live place (0.81.0) is not edited by this pass.",
           font=font("regular", 15), fill=rgb(MUTED))
    d.text((W - PAD, 30), "0.82.0", font=font("xbold", 26), fill=rgb(CYAN), anchor="ra")
    d.text((W - PAD, 66), "72 props · 12 per zone · R15 = 5.4572 studs · " + DATE, font=font("regular", 13), fill=rgb(DIM), anchor="ra")
    y = 112

    # ---------- 1. six zone themes
    y = section(d, y, "1", "SIX ZONE THEMES — ONE COHERENT SET, SIX MANHWA WORLDS", W)
    cols, gap = 3, 18
    cw = (INNER - gap * (cols - 1)) / cols
    ch = 246
    for i, z in enumerate(ZONES):
        cx = PAD + (i % cols) * (cw + gap)
        cy = y + (i // cols) * (ch + 16)
        accent = z["accent"]["hex"]
        panel(d, cx, cy, cw, ch)
        d.rounded_rectangle((cx, cy, cx + cw, cy + 6), radius=3, fill=rgb(accent))
        d.rounded_rectangle((cx + 16, cy + 20, cx + 54, cy + 48), radius=7, fill=rgb(accent))
        d.text((cx + 35, cy + 34), z["id"], font=font("xbold", 15), fill=rgb(on(accent)), anchor="mm")
        d.text((cx + 64, cy + 16), z["title"].upper(), font=font("bold", 22), fill=rgb(TEXT))
        chip(d, cx + cw - 16 - (d.textlength(f"{z['accent']['name']} {accent.upper()}", font=font("bold", 12)) + 16), cy + 22,
             accent, f"{z['accent']['name']} {accent.upper()}", font("bold", 12), dark_text=luminance(accent) > 0.55)
        d.text((cx + 16, cy + 56), z["manhwa"], font=font("semibold", 16), fill=rgb(accent))
        ty = paragraph(d, cx + 16, cy + 84, z["theme"], font("regular", 12), rgb(SOFT), cw - 32, 18, max_lines=3)
        ly = paragraph(d, cx + 16, ty + 2, "Prop language: " + z["propLanguage"], font("regular", 11), rgb(MUTED), cw - 32, 16, max_lines=2)
        names = [p["name"] for p in z["props"] if p["kind"] == "part"]
        paragraph(d, cx + 16, ly + 2, "New parts: " + " · ".join(names), font("regular", 10), rgb(DIM), cw - 32, 14, max_lines=2)
        # accent / second / hue chips on the bottom line
        by = cy + ch - 26
        x = chip(d, cx + 16, by, accent, f"accent {accent.upper()}", font("bold", 10), h=18, dark_text=luminance(accent) > 0.55)
        x = chip(d, x + 6, by, z["second"], f"2nd {z['second'].upper()}", font("semibold", 10), h=18, dark_text=luminance(z["second"]) > 0.55)
        chip(d, x + 6, by, z["zoneHue"], f"hue {z['zoneHue'].upper()}", font("semibold", 10), h=18, dark_text=luminance(z["zoneHue"]) > 0.55)
    y += 2 * ch + 16 + 18

    # ---------- 2. palette + accents
    y = section(d, y, "2", "PLOT PALETTE — ONE ACCENT COLOUR PER ZONE (GOLD BOOKENDS p1 + p6)", W)
    pal = SPEC["palette"]["plot"]
    roles = SPEC["palette"]["roles"]
    left_w = 560
    rowh = 34
    for i, (name, hexv) in enumerate(pal.items()):
        ry = y + 8 + i * rowh
        d.rounded_rectangle((PAD, ry, PAD + 64, ry + 24), radius=5, fill=rgb(hexv))
        d.text((PAD + 32, ry + 12), name, font=font("bold", 11), fill=rgb(on(hexv)), anchor="mm")
        d.text((PAD + 76, ry + 2), f"{hexv.upper()}  —  {roles[name]}", font=font("regular", 12), fill=rgb(SOFT))
    palette_rows_end = y + 8 + 5 * rowh
    rx = PAD + left_w + 30
    rw = W - PAD - rx
    ry = paragraph(d, rx, y + 2, SPEC["palette"]["accentRule"].capitalize() + ". Accent goes on trims, lantern glow, lane glyph tint "
                   "and wall banners only — bodies stay zone-neutral (navy / book-cloth / teal / violet / obsidian).",
                   font("regular", 12), rgb(SOFT), rw, 18, max_lines=2)
    zgap = 12
    zw = (rw - zgap * 5) / 6
    for i, z in enumerate(ZONES):
        zx = rx + i * (zw + zgap)
        panel(d, zx, ry + 4, zw, 108, radius=8)
        d.text((zx + 10, ry + 12), f"{z['id']} {z['title']}", font=font("bold", 12), fill=rgb(TEXT))
        d.rounded_rectangle((zx + 10, ry + 34, zx + zw - 10, ry + 56), radius=5, fill=rgb(z["accent"]["hex"]))
        d.text((zx + zw / 2, ry + 45), f"{z['accent']['name']} {z['accent']['hex'].upper()}", font=font("bold", 11),
               fill=rgb(on(z["accent"]["hex"])), anchor="mm")
        swatch(d, zx + 10, ry + 68, z["second"], 14, 14)
        d.text((zx + 30, ry + 66), f"2nd {z['second'].upper()}", font=font("regular", 10), fill=rgb(MUTED))
        swatch(d, zx + 10, ry + 88, z["zoneHue"], 14, 14)
        d.text((zx + 30, ry + 86), f"hue {z['zoneHue'].upper()}", font=font("regular", 10), fill=rgb(MUTED))
    y = max(ry + 112, palette_rows_end) + 20

    # ---------- 3. silhouette rules + chart
    y = section(d, y, "3", "SILHOUETTE RULES — EVERY PROP SIZED AGAINST THE STANDARD R15 BODY", W)
    rules = [
        ("Scale unit", "standard R15 rig, 15 parts, 5.4572 studs tall, feet at y = 0. Every render and this sheet show an R15 dummy."),
        ("Height classes", "low <= 1.6 · waist 1.6-2.6 · chest 2.6-3.4 · shoulder 3.4-4.6 · full 5.0-5.6 · hero 5.6-6.82 (1.25 x R15)."),
        ("Per-zone rule", "each zone has at least one low prop (<= 1.6 studs) and one tall prop (>= 4.0 studs); tallest >= 4.4 studs (0.8 x R15)."),
        ("Placement", "new parts stand on the road top (y = 16.25) in the two kerb bands: left x -200.4..-197.55, right x -169.45..-166.6."),
        ("Keep clear", "centre path (x -186.5..-180.5), pack pedestal at gate-12, buried card at gate-21. No overlaps between props."),
        ("Low poly", "Parts only: Block and Cylinder (rolls, barrels, columns, crystals lie on their side), SmoothPlastic + Neon, 0 new lights, 0 GUIs, 0 scripts."),
        ("Decorative", "all 36 new parts are Anchored with CanCollide / CanTouch / CanQuery / CastShadow off — no new collisions, no shadow casters."),
    ]
    ry = y
    for head, body in rules:
        d.text((PAD, ry), head, font=font("bold", 12), fill=rgb(CYAN))
        ry = paragraph(d, PAD, ry + 17, body, font("regular", 11), rgb(SOFT), 700, 16)
        ry += 6
    # chart
    cx0 = PAD + 740 + 38
    cwid = W - PAD - cx0
    s = 20.0
    chart_base = y + 6 + int((6.82 + 0.35) * s)
    gw = cwid / 6
    # grid
    for studs in (0, 2, 4, 6):
        gy = chart_base - studs * s
        d.line((cx0 - 34, gy, W - PAD, gy), fill=rgb(PANEL_EDGE), width=1)
        d.text((cx0 - 32, gy - 5), f"{studs} st", font=font("regular", 9), fill=rgb(DIM), anchor="lm")
    gy = chart_base - R15 * s
    d.line((cx0 - 34, gy, W - PAD, gy), fill=rgb("#3C5A86"), width=1)
    d.text((cx0 - 32, gy - 5), "R15", font=font("bold", 9), fill=rgb(CYAN), anchor="lm")
    d.text((cx0 - 32, gy + 7), "5.46", font=font("regular", 8), fill=rgb(CYAN), anchor="lm")
    for i, z in enumerate(ZONES):
        gx = cx0 + i * gw + 8
        accent = z["accent"]["hex"]
        d.text((gx, y - 6), f"{z['id']} · {z['title']}", font=font("bold", 11), fill=rgb(accent))
        parts = [p for p in z["props"] if p["kind"] == "part"]
        # bars in spec order (left kerb then right kerb), accent outline on left-kerb props
        bar_w, bar_gap = 17, 5
        bx = gx
        lows, talls, tallest = 0, 0, 0.0
        for p in parts:
            h = float(p["stand"])
            lows += 1 if h <= 1.6 else 0
            talls += 1 if h >= 4.0 else 0
            tallest = max(tallest, h)
            left = p["pos"][0] < -183.5
            col = p["colour"]
            top = chart_base - h * s
            d.rectangle((bx, top, bx + bar_w, chart_base), fill=rgb(col), outline=rgb(accent if left else "#DDD6C8"), width=1)
            d.text((bx + bar_w / 2, top - 9), f"{h:.1f}", font=font("semibold", 8), fill=rgb(SOFT), anchor="mm")
            bx += bar_w + bar_gap
        # gap then R15 dummy
        draw_r15(d, gx + 6 * (bar_w + bar_gap) + 30, chart_base, s)
        d.text((gx + 6 * (bar_w + bar_gap) + 30, chart_base + 4), "R15", font=font("semibold", 9), fill=rgb(CYAN), anchor="ma")
        d.text((gx, chart_base + 19), f"parts 6 · low {lows} · tall {talls} · tallest {tallest:.1f} st ({tallest / R15:.2f} x R15)",
               font=font("regular", 9), fill=rgb(MUTED))
        d.text((gx, chart_base + 32), "lanterns 2.0 st (2) · glyphs 0.12 st (2) · banners 16 st up (2)",
               font=font("regular", 9), fill=rgb(DIM))
    y = max(ry, chart_base + 50) + 14

    # ---------- 4. sizes table (36 new parts)
    y = section(d, y, "4", "PROP LANGUAGE — 36 NEW PARTS (6 PER ZONE): SIZE, R15 RATIO, COLOUR, TILED TEXTURE", W)
    col_gap = 18
    tw = (INNER - col_gap * 2) / 3
    row_h = 21
    parts = [p for p in SPEC["newParts"]]
    columns = [parts[0:12], parts[12:24], parts[24:36]]
    for ci, chunk in enumerate(columns):
        tx = PAD + ci * (tw + col_gap)
        panel(d, tx, y, tw, 26 + 12 * row_h + 8, radius=8)
        heads = [("zone", 8), ("prop", 34), ("W x H x D", 198), ("H / R15", 300), ("class", 368), ("colour", 420), ("texture (face)", 508), ("shape", 700)]
        for label, ox in heads:
            d.text((tx + ox, y + 8), label.upper(), font=font("bold", 9), fill=rgb(CYAN))
        for ri, p in enumerate(chunk):
            ry0 = y + 28 + ri * row_h
            if ri % 2 == 1:
                d.rectangle((tx + 4, ry0 - 2, tx + tw - 4, ry0 + row_h - 3), fill=rgb("#0D1728"))
            d.text((tx + 8, ry0), p["zone"], font=font("bold", 10), fill=rgb(MUTED))
            d.text((tx + 34, ry0), p["name"], font=font("semibold", 10), fill=rgb(TEXT))
            size = p["size"]
            d.text((tx + 198, ry0), f"{size[0]:.1f} x {size[1]:.1f} x {size[2]:.1f}", font=font("regular", 10), fill=rgb(SOFT))
            d.text((tx + 300, ry0), f"{p['stand']:.2f} / {p['silhouette']['r15Ratio']:.2f}", font=font("regular", 10), fill=rgb(SOFT))
            d.text((tx + 368, ry0), p["silhouette"]["class"], font=font("regular", 10), fill=rgb(MUTED))
            swatch(d, tx + 420, ry0 + 2, p["colour"], 13, 13)
            d.text((tx + 438, ry0), p["colour"].upper(), font=font("regular", 10), fill=rgb(SOFT))
            tex = p.get("texture")
            if tex:
                d.text((tx + 508, ry0), f"{tex['key']} ({tex['face'][0]})", font=font("regular", 10), fill=rgb(SOFT))
            else:
                d.text((tx + 508, ry0), "flat colour", font=font("regular", 10), fill=rgb(DIM))
            d.text((tx + 700, ry0), p["shape"], font=font("regular", 9), fill=rgb(DIM))
    y += 26 + 12 * row_h + 8 + 16

    # ---------- 5. do / don't / checklist
    y = section(d, y, "5", "DO, DON'T AND PUBLISHER CHECKLIST", W)
    dos = [
        "One accent per zone: GOLD p1 + p6, CYAN p2, MINT p3, PURPLE p4, BLUE p5. Accent on trims, glow, glyphs and banners only.",
        "Plain text manhwa titles only (The Sound of Your Heart, Lookism, Wind Breaker, Noblesse, Tower of God, Solo Leveling).",
        "Size from the R15 body (5.4572 st) and keep one low and one tall prop in each zone.",
        "Use only the 17 terrain_v78 textures (13 used) with Texture tiling; never upload again; tint only tinted keys.",
        "Keep new parts non-colliding, non-query, non-touch, no shadow; keep the 24 ZoneAtmos host names, CFrames and PointLights.",
    ]
    donts = [
        "No character likeness, poses, outfits, faces, logos, cover art or official art in props or banners.",
        "No PvP objects, arenas, weapons or combat dressing: this is a speed-run zone dressing pass.",
        "No new PointLights, GUIs, scripts, collisions or uploads; no moving ZoneAtmos hosts or ZoneDeco counts.",
        "Do not pass the 3,000 part or draw-call proxy cap (after apply: 2,979 parts / 2,992 proxies; margin 21 / 8).",
        "Do not place props on the centre path, the pack pedestal or the buried card; no prop overlaps.",
    ]
    checks = [
        "Apply on a copy first: lune run devtools/zonedressv80/apply_zonedressv80.luau --apply --place /tmp/Place_v80_test.rbxl.",
        "Run the tests on the copy, then apply to Place1.rbxl and run lune run extract_scripts.luau.",
        "Update pins: terrain_v78_tests 2050 -> 2086; perfv44_tests 2944 -> 2980, 2933 -> 2993, Budget 2950 -> 3000; PerfLogic.luau 2950 -> 3000.",
        "Bump GameConfig.Version to 0.82.0 in the publish step, run ./verify.sh, publish as Roblox v77.",
        "Never re-run atmosv78/apply_atmosv78.luau after this pass: it rebuilds hosts and loses the 24 glow reskins.",
    ]
    colw = (INNER - col_gap * 2) / 3
    for ci, (title, colour, items) in enumerate((("DO", GREEN, dos), ("DON'T", RED, donts), ("CHECKLIST (publisher)", AMBER, checks))):
        px = PAD + ci * (colw + col_gap)
        panel(d, px, y, colw, 176, radius=8)
        d.rounded_rectangle((px + 12, y + 10, px + 12 + d.textlength(title, font=font("bold", 12)) + 16, y + 32), radius=5, fill=rgb(colour))
        d.text((px + 20, y + 12), title, font=font("bold", 12), fill=rgb("#08101E"))
        ty = y + 42
        for item in items:
            d.text((px + 14, ty), "•", font=font("bold", 11), fill=rgb(colour))
            ty = paragraph(d, px + 26, ty, item, font("regular", 10), rgb(SOFT), colw - 40, 14) + 4
    y += 176 + 16

    # ---------- 6. texture set
    y = section(d, y, "6", "TEXTURE SET — 13 OF 17 FROM terrain_v78/textures/asset_ids.json (0 NEW UPLOADS)", W)
    used: dict[str, int] = {}
    for p in list(SPEC["newParts"]) + list(SPEC["reskins"]) + list(SPEC["banners"]):
        tex = p.get("texture")
        if tex:
            used[tex["key"]] = used.get(tex["key"], 0) + 1
    keys = [k for k in ASSETS if k in used]
    n = len(keys)
    tgap = 10
    twid = (INNER - tgap * (n - 1)) / n
    for i, key in enumerate(keys):
        tx = PAD + i * (twid + tgap)
        panel(d, tx, y, twid, 112, radius=8)
        tp = TEX_DIR / f"{key}.png"
        if tp.exists():
            try:
                im = Image.open(tp).convert("RGB").resize((84, 84), Image.LANCZOS)
                canvas.paste(im, (int(tx + 8), int(y + 8)))
                d.rectangle((tx + 8, y + 8, tx + 92, y + 92), outline=rgb(PANEL_EDGE), width=1)
            except Exception:
                pass
        info = ASSETS[key]
        tiles = info.get("tileStuds") or info.get("tile_studs") or [0, 0]
        aid = str(info.get("rbxassetid", "")).replace("rbxassetid://", "")
        d.text((tx + 98, y + 10), key, font=font("bold", 10), fill=rgb(TEXT))
        d.text((tx + 98, y + 27), f"...{aid[-9:]}", font=font("regular", 9), fill=rgb(DIM))
        d.text((tx + 98, y + 42), f"tile {tiles[0]}x{tiles[1]} st", font=font("regular", 9), fill=rgb(MUTED))
        d.text((tx + 98, y + 57), "tinted" if info.get("tinted") else "untinted", font=font("regular", 9), fill=rgb(AMBER if info.get("tinted") else rgb(DIM) if False else DIM))
        d.text((tx + 98, y + 72), f"used x{used[key]}", font=font("semibold", 9), fill=rgb(CYAN))
    y += 112 + 22

    # ---------- footer
    d.line((PAD, y, W - PAD, y), fill=rgb(PANEL_EDGE), width=1)
    d.text((PAD, y + 10), "Reference sheet: devtools/zonedressv80/compose_zonedress.py -> refsheets/zonedress_v80_reference.png · "
                          "source of truth: devtools/zonedressv80/zonedress_v80.json · docs/ZONEDRESS_V80.md · pass 0.82.0 (V80)",
           font=font("regular", 11), fill=rgb(DIM))
    y += 44
    canvas = canvas.crop((0, 0, W, int(y)))
    REF_OUT.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(REF_OUT, "PNG", optimize=True)
    return REF_OUT


# ======================================================================= metrics
def make_metrics(phones: list[Path], overview: Path, contact: Path, refsheet: Path) -> Path:
    def entry(path: Path, note: str) -> dict:
        with Image.open(path) as im:
            size = list(im.size)
        return {"file": path.relative_to(ROOT).as_posix(), "size": size, "bytes": path.stat().st_size,
                "sha256": sha256(path), "what": note}

    metrics = {
        "pass": SPEC["pass"],
        "label": SPEC["label"],
        "version": SPEC["version"],
        "date": DATE,
        "renderer": "Blender 4.5.18 LTS, Cycles CPU, 16 samples, factory startup",
        "note": "Prototype renders built from devtools/zonedressv80/render_dump.json (read-only dump of the 0.81.0 place) plus the V80 spec (after state), atmosv78 zone profiles and the 13 terrain textures. Not Roblox Studio screenshots; the repo Place1.rbxl is not edited by this pass.",
        "scale_dummy": {"rig": "standard R15", "height_studs": R15, "parts": SPEC["r15"]["parts"],
                        "phone_pose": {"x": -186.0, "z_from_gate": -42.0, "yaw_deg": 165.0},
                        "overview_pose": {"x": -189.8, "z_from_gate": -40.0, "yaw_deg": 195.0}},
        "cameras": {
            "phone": {"size": [390, 844], "fov_deg": 82.0, "pos": [-187.5, 20.8, "gateZ - 18"], "target": [-180.0, 6.5, "gateZ - 114"]},
            "overview": {"size": [760, 420], "fov_deg": 60.0, "pos": [-183.5, 31.0, "gateZ - 14"], "target": [-183.5, 15.5, "gateZ - 88"]},
        },
        "budget": SPEC["budget"],
        "zones": [{"id": z["id"], "title": z["title"], "manhwa": z["manhwa"], "accent": z["accent"], "second": z["second"],
                   "zoneHue": z["zoneHue"], "props": z["propCount"], "newParts": sum(1 for p in z["props"] if p["kind"] == "part"),
                   "reskins": sum(1 for p in z["props"] if p["kind"] == "reskin"),
                   "banners": sum(1 for p in z["props"] if p["kind"] == "banner")} for z in ZONES],
        "files": {
            "phone": [entry(p, f"{z['id']} {z['title']} — {z['manhwa']} (AFTER 0.82.0, phone 390x844)") for z, p in zip(ZONES, phones)],
            "overview_before_after": entry(overview, "2 rows (BEFORE 0.81.0 / AFTER 0.82.0) x 6 zones, 380x210 cells, R15 dummy in every cell"),
            "contact_sheet": entry(contact, "6 phone boards on one page"),
            "reference_sheet": entry(refsheet, "one-page zone dressing reference sheet (six themes, accents, prop language, silhouette rules)"),
        },
    }
    path = OUT / "render_metrics.json"
    path.write_text(json.dumps(metrics, indent=2) + "\n", encoding="utf-8")
    return path


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    missing = [p for z in ZONES for p in (RAW / f"phone_{z['id']}.png", RAW / f"overview_before_{z['id']}.png",
                                          RAW / f"overview_after_{z['id']}.png") if not p.exists()]
    if missing:
        print("missing raw renders (run render_zonedress.py first):", *[m.name for m in missing])
        return 1
    phones = [make_phone(z) for z in ZONES]
    overview = make_overview()
    contact = make_contact_sheet(phones)
    refsheet = make_reference_sheet()
    metrics = make_metrics(phones, overview, contact, refsheet)
    for p in [*phones, overview, contact, refsheet, metrics]:
        print("WROTE", p.relative_to(ROOT).as_posix(), p.stat().st_size, "bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
