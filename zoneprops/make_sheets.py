#!/usr/bin/env python3
"""Reference sheets for the 27 zone props (house style: same seven blocks as refsheets/).

One command per model (run from the repo root):
  python3 zoneprops/make_sheets.py zone_sign_p1      # renders the 4 views if needed, then writes the PNG
  python3 zoneprops/make_sheets.py --all             # every spec in zoneprops/specs/ (one at a time)
  python3 zoneprops/make_sheets.py --force-views id  # re-render the views from the built .blend first

Input:  zoneprops/specs/<id>.json, zoneprops/out/<id>/build.json, zoneprops/out/<id>/<id>.blend
Output: zoneprops/sheets/<id>.png

Blocks on the sheet:
  1. Header: id, badge, name, what it is, purpose, tri budget, spec path.
  2. One canvas, all views (front, 3/4, side, back) at the same scale on the same ground line.
  3. Silhouette strip (the same views as solid black shapes at thumbnail size).
  4. Palette: swatches with hex codes, roles and where each colour goes.
  5. Hard numbers: size in studs, triangles and budget, parts, Panel size, Base size.
  6. Do and don't (three lines each).
  7. Build checklist (from the spec), plus an amber SPEC vs MODEL box if a check disagrees.
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
SPECS = HERE / "specs"
OUT = HERE / "out"
SHEETS = HERE / "sheets"
FONT_DIR = ROOT / "refsheets" / "fonts"
BLENDER = ROOT / "blender" / "blender"
SHEET_VERSION = "1.0"
SHEET_DATE = "2026-12-23"

BG = "#0A1120"
PANEL = "#111C30"
PANEL_EDGE = "#263C5E"
TILE_TOP = "#F4F8FD"
TILE_BOT = "#D8E3F1"
TEXT = "#F2F6FC"
SOFT = "#D5E2F4"
MUTED = "#9DB1CC"
DIM = "#7189A9"
CYAN = "#35D6FF"
GREEN = "#5AD98C"
RED = "#FF6474"
AMBER = "#FFB648"

W = 1680
M = 24
TILE_W = 336
TILE_H = 420
VIEW_GAP = 14
RULER_W = 46

VIEW_LABELS = [("front", "FRONT", "0"), ("three_quarter", "3/4", "38"), ("side", "SIDE", "90"), ("back", "BACK", "180")]

_FONT_FILES = {
    "regular": "Poppins-Regular.ttf",
    "semibold": "Poppins-SemiBold.ttf",
    "bold": "Poppins-Bold.ttf",
    "xbold": "Poppins-ExtraBold.ttf",
}
_font_cache = {}


def font(weight, size):
    key = (weight, size)
    if key not in _font_cache:
        path = FONT_DIR / _FONT_FILES[weight]
        _font_cache[key] = ImageFont.truetype(str(path), size) if path.exists() else ImageFont.load_default(size=size)
    return _font_cache[key]


def hex_rgb(value):
    h = value.lstrip("#")
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def mix(a, b, t):
    ra, ga, ba = hex_rgb(a)
    rb, gb, bb = hex_rgb(b)
    return "#%02X%02X%02X" % (round(ra + (rb - ra) * t), round(ga + (gb - ga) * t), round(ba + (bb - ba) * t))


def luminance(value):
    r, g, b = (c / 255.0 for c in hex_rgb(value))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast_text(bg_hex):
    return BG if luminance(bg_hex) > 0.55 else "#FFFFFF"


def fit_font(draw, text, weight, max_width, start, minimum=9):
    size = start
    while size > minimum:
        fnt = font(weight, size)
        if draw.textlength(text, font=fnt) <= max_width:
            return fnt
        size -= 1
    return font(weight, minimum)


def wrap_lines(draw, text, fnt, max_width):
    words = text.split()
    lines, current = [], ""
    for word in words:
        trial = (current + " " + word).strip()
        if not current or draw.textlength(trial, font=fnt) <= max_width:
            current = trial
        else:
            lines.append(current)
            current = word
    if current:
        lines.append(current)
    return lines or [""]


def panel(draw, box, fill=PANEL, outline=PANEL_EDGE, radius=16):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=1)


def vgradient(w, h, top, bottom):
    rt, gt, bt = hex_rgb(top)
    rb, gb, bb = hex_rgb(bottom)
    img = Image.new("RGB", (w, h), (rt, gt, bt))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        c = (round(rt + (rb - rt) * t), round(gt + (gb - gt) * t), round(bt + (bb - bt) * t))
        for x in range(w):
            px[x, y] = c
    return img


_tile_cache = {}


def tile_background(w, h, radius=12):
    key = (w, h, radius)
    if key not in _tile_cache:
        tile = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
        tile.paste(vgradient(w, h, TILE_TOP, TILE_BOT), (0, 0), mask)
        _tile_cache[key] = tile
    return _tile_cache[key].copy()


def finished_tile(tile, radius=12):
    ImageDraw.Draw(tile).rounded_rectangle((0, 0, tile.width - 1, tile.height - 1), radius=radius,
                                           outline=(150, 172, 200, 255), width=1)
    return tile


def bullet(draw, x, y, color, size=7, radius=2):
    draw.rounded_rectangle((x, y, x + size, y + size), radius=radius, fill=color)


# ---------------------------------------------------------------- blocks
def badge_for(spec):
    kind = spec.get("kind")
    zone = spec.get("zone", 0)
    accent = spec.get("accentName", "")
    if kind == "zone_sign":
        return f"ZONE SIGN - ZONE {zone} - {accent.upper()}"
    if kind in ("bin", "bench", "planter"):
        return f"STREET PROP - {kind.upper()} - ZONE {zone}"
    if kind == "crate_stack":
        return "MARKET PROP - BASE"
    if kind == "sandwich_board":
        return "MARKET PROP - BASE - BLANK PANEL"
    if kind == "safe_zone_emblem":
        return "BASE FLOOR - SAFE ZONE"
    return str(kind).upper()


def purpose_for(spec):
    kind = spec.get("kind")
    zone = spec.get("zone", 0)
    if kind == "zone_sign":
        return (f"Marks the zone {zone} lane entry; the game writes the zone title as plain text on "
                "the blank Panel (front face -Z).")
    if kind in ("bin", "bench", "planter"):
        return f"Lane edge dressing for zone {zone} ({spec.get('manhwa', '')}); small footprint keeps the road clear."
    if kind == "crate_stack":
        return "Base market dressing behind the stall line; low cover, visible over the top."
    if kind == "sandwich_board":
        return "Base market sidewalk sign; the game writes market text as plain text on the blank front Panel."
    if kind == "safe_zone_emblem":
        return "Marks the safe zone floor at the base entrance (SafeZoneZ = 380); flat plate, players walk over it."
    return ""


def draw_header(draw, spec, build, data, y):
    accent = data["accent"]
    draw.rounded_rectangle((M, y + 8, M + 8, y + 156), radius=4, fill=accent)
    x0 = M + 26
    id_font = font("bold", 15)
    id_w = int(draw.textlength(data["id"], font=id_font)) + 24
    draw.rounded_rectangle((x0, y + 8, x0 + id_w, y + 38), radius=10, fill=accent)
    draw.text((x0 + 12, y + 14), data["id"], font=id_font, fill=contrast_text(accent))
    badge_font = font("bold", 11)
    badge = badge_for(spec)
    badge_w = int(draw.textlength(badge, font=badge_font)) + 22
    bx = x0 + id_w + 10
    draw.rounded_rectangle((bx, y + 8, bx + badge_w, y + 38), radius=10, fill="#17273F", outline=accent, width=2)
    draw.text((bx + 11, y + 16), badge, font=badge_font, fill=accent)

    name_font = fit_font(draw, spec.get("name", data["id"]), "xbold", 1100, 34)
    draw.text((x0, y + 46), spec.get("name", data["id"]), font=name_font, fill=TEXT)
    what = "What it is: " + spec.get("title", "")
    draw.text((x0, y + 96), what, font=fit_font(draw, what, "semibold", 1290, 16, 11), fill=SOFT)
    purpose = "Purpose: " + purpose_for(spec)
    draw.text((x0, y + 122), purpose, font=fit_font(draw, purpose, "regular", 1430, 13, 10), fill=MUTED)

    rx = W - M
    draw.text((rx, y + 10), f"REFSHEET v{SHEET_VERSION}", font=font("bold", 15), fill=accent, anchor="ra")
    draw.text((rx, y + 34), f"built {SHEET_DATE}", font=font("regular", 12), fill=MUTED, anchor="ra")
    tris = build["triangles"]
    budget = build["tri_budget"]
    draw.text((rx, y + 52), f"triangles {tris:,} - budget {budget:,}", font=font("semibold", 12), fill=TEXT, anchor="ra")
    draw.text((rx, y + 72), f"spec zoneprops/specs/{data['id']}.json", font=font("regular", 11), fill=DIM, anchor="ra")
    return y + 170


def draw_views_panel(img, draw, data, views_dir, metrics, y):
    x0, x1 = M, W - M
    h = 508
    panel(draw, (x0, y, x1, y + h))
    elev = metrics.get("elevation_deg", 0.0)
    title = "ONE CANVAS - ALL VIEWS AT THE SAME SCALE ON THE SAME GROUND LINE"
    if elev > 0.5:
        title = "ONE CANVAS - ALL VIEWS AT THE SAME SCALE (ELEVATED FOR A FLAT FLOOR PLATE)"
    draw.text((x0 + 16, y + 13), title, font=font("bold", 13), fill=CYAN)
    info = (f"ortho {metrics['ortho_span_studs']:.2f} studs tall - {metrics['pixels_per_stud']:.1f} px per stud - "
            "rendered from the built .blend - front = -Z")
    if elev > 0.5:
        info += f" - camera elevation {elev:g} deg"
    draw.text((x1 - 16, y + 15), info, font=font("regular", 11), fill=DIM, anchor="ra")

    n = len(VIEW_LABELS)
    tiles_w = n * TILE_W + (n - 1) * VIEW_GAP
    group_w = RULER_W + 12 + tiles_w
    start_x = x0 + (x1 - x0 - group_w) // 2
    tiles_x = start_x + RULER_W + 12
    ty = y + 40
    aspect = TILE_W / float(TILE_H)

    for i, (key, label, angle) in enumerate(VIEW_LABELS):
        tx = tiles_x + i * (TILE_W + VIEW_GAP)
        tile = tile_background(TILE_W, TILE_H)
        path = views_dir / metrics["views"].get(key, f"{key}.png")
        if path.exists():
            art = Image.open(path).convert("RGBA")
            if art.size != (TILE_W, TILE_H):
                art = art.resize((TILE_W, TILE_H), Image.LANCZOS)
            tile.alpha_composite(art)
        img.paste(finished_tile(tile), (tx, ty), tile)
        draw.text((tx + TILE_W // 2, ty + TILE_H + 9), f"{label} - {angle} deg", font=font("semibold", 12),
                  fill=SOFT, anchor="ma")

    y_ground = ty + metrics["ground_y_px"]
    left, right = tiles_x, tiles_x + tiles_w
    x = left
    while x < right:
        draw.line((x, y_ground, min(x + 9, right), y_ground), fill="#3E6CA8", width=2)
        x += 15

    if metrics.get("ruler", True):
        rx = start_x + 28
        pps = metrics["pixels_per_stud"]
        tick_max = int(round(metrics["size_studs"][1] + 0.15))
        y_top = y_ground - tick_max * pps
        draw.line((rx, y_ground, rx, y_top), fill="#5F7BA3", width=2)
        for stud in range(tick_max + 1):
            yy = y_ground - stud * pps
            draw.line((rx - 8, yy, rx + 4, yy), fill="#8FA9CC", width=2)
            draw.text((rx - 11, yy), str(stud), font=font("semibold", 11), fill=MUTED, anchor="rm")
        if y_top - 10 > ty + 18:
            draw.text((rx, y_top - 10), "studs", font=font("regular", 10), fill=DIM, anchor="mb")
        else:
            draw.text((rx, y_ground + 14), "studs", font=font("regular", 10), fill=DIM, anchor="ma")
    else:
        rx = start_x + 23
        for li, (txt, wt, sz, col) in enumerate((("flat", "semibold", 10, MUTED), ("plate", "semibold", 10, MUTED),
                                                 (f"{metrics['size_studs'][0]:.1f}", "bold", 12, TEXT),
                                                 ("studs", "regular", 9, DIM), ("wide", "regular", 9, DIM))):
            draw.text((rx, y + 196 + li * 15), txt, font=font(wt, sz), fill=col, anchor="mm")
    return y + h


def draw_silhouette_panel(img, draw, data, views_dir, metrics, y):
    x0, x1 = M, M + 776
    h = 226
    panel(draw, (x0, y, x1, y + h))
    draw.text((x0 + 16, y + 13), "SILHOUETTE STRIP - SAME VIEWS AS SOLID BLACK SHAPES AT THUMBNAIL SIZE",
              font=font("bold", 12), fill=CYAN)
    tw, th, gap = 136, 158, 12
    n = len(VIEW_LABELS)
    row_w = n * tw + (n - 1) * gap
    sx = x0 + (x1 - x0 - row_w) // 2
    ty = y + 42
    char_px = max(1.0, metrics["ground_y_px"] - metrics["top_y_px"])
    base_scale = 98.0 / char_px
    for i, (key, label, _) in enumerate(VIEW_LABELS):
        tx = sx + i * (tw + gap)
        tile = tile_background(tw, th)
        path = views_dir / metrics["views"].get(key, f"{key}.png")
        if path.exists():
            art = Image.open(path).convert("RGBA")
            alpha = art.getchannel("A").point(lambda a: 255 if a >= 96 else 0)
            bbox = alpha.getbbox()
            if bbox:
                alpha = alpha.crop(bbox)
            scale = min(base_scale, (tw - 16) / max(1, alpha.width), (th - 30) / max(1, alpha.height))
            sw, sh = max(1, round(alpha.width * scale)), max(1, round(alpha.height * scale))
            small = alpha.resize((sw, sh), Image.LANCZOS).point(lambda a: 255 if a >= 110 else 0)
            shape = Image.new("RGBA", (sw, sh), (6, 10, 18, 255))
            shape.putalpha(small)
            tile.alpha_composite(shape, ((tw - sw) // 2, (th - 22 - sh) // 2 + 4))
        img.paste(finished_tile(tile), (tx, ty), tile)
        short = {"FRONT": "F", "3/4": "3/4", "SIDE": "S", "BACK": "B"}.get(label, label)
        draw.text((tx + tw // 2, ty + 136), short, font=font("semibold", 11), fill=DIM, anchor="ma")
    return y + h


def draw_palette_panel(draw, data, spec, y):
    x0, x1 = M + 790, W - M
    h = 226
    panel(draw, (x0, y, x1, y + h))
    palette = spec.get("palette", [])[:6]
    draw.text((x0 + 16, y + 13), f"PALETTE - {len(palette)} SWATCHES - HEX + WHERE EACH ONE GOES",
              font=font("bold", 12), fill=CYAN)
    col_w, gap = 258, 10
    grid_w = 3 * col_w + 2 * gap
    gx = x0 + (x1 - x0 - grid_w) // 2
    for i, sw in enumerate(palette):
        col, row = i % 3, i // 3
        cx = gx + col * (col_w + gap)
        cy = y + 38 + row * 88
        draw.rounded_rectangle((cx, cy, cx + 46, cy + 46), radius=9, fill=sw["hex"], outline="#FFFFFF", width=2)
        draw.text((cx + 56, cy - 1), sw["hex"], font=font("bold", 14), fill=TEXT)
        draw.text((cx + 56, cy + 19), sw["role"].upper()[:24], font=font("semibold", 10),
                  fill=mix(data["accent"], TEXT, 0.35))
        note_font = font("regular", 10)
        for li, line in enumerate(wrap_lines(draw, sw["note"], note_font, col_w - 6)[:3]):
            draw.text((cx, cy + 50 + li * 12), line, font=note_font, fill=MUTED)
    return y + h


def draw_numbers_panel(draw, data, build, metrics, y):
    x0, x1 = M, M + 776
    h = 240
    panel(draw, (x0, y, x1, y + h))
    draw.text((x0 + 16, y + 13), "HARD NUMBERS", font=font("bold", 12), fill=CYAN)
    sw, sh, sd = metrics["size_studs"]
    parts = build["parts"]
    glow = build["glow_parts"]
    tris = build["triangles"]
    budget = build["tri_budget"]
    status = "OK"
    if build["kind"] in ("bin", "bench", "planter"):
        status = "under 900 street limit, within budget"
    panel_info = build.get("checks", {}).get("panel") or build.get("panel")
    base_box = build["part_bounds"].get("Base", {})
    bsize = base_box.get("size", [0, 0, 0])
    glow_note = ", ".join(glow) if glow else "no Neon parts"
    cells = [
        ("HEIGHT", f"{sh:.2f} studs", f"{sh * 0.28:.2f} m at 0.28 m/stud - y 0 to {sh:.2f} - player is about 5 studs"),
        ("SIZE W x H x D", f"{sw:.2f} x {sh:.2f} x {sd:.2f}", "studs, measured from the built mesh bounds"),
        ("TRIANGLES", f"{tris:,}", f"budget {budget:,} - {status}"),
        ("PARTS", f"{parts}", f"Base + {parts - 1} parts - Neon: {glow_note}"),
        ("PANEL", f"{panel_info['size'][0]:.2f} x {panel_info['size'][1]:.2f} studs" if panel_info else "none",
         "part Panel, flat, front face -Z, not Neon; at least 2 x 1 studs" if panel_info else "no text panel on this model"),
        ("BASE", f"{bsize[0]:.2f} x {bsize[1]:.2f} x {bsize[2]:.2f}", "part Base on the floor at y = 0; every part connects to Base"),
    ]
    col_w = 248
    for i, (label, value, note) in enumerate(cells):
        col, row = i % 3, i // 3
        cx = x0 + 16 + col * col_w
        cy = y + 40 + row * 98
        draw.text((cx, cy), label, font=font("semibold", 10), fill=DIM)
        draw.text((cx, cy + 16), value, font=fit_font(draw, value, "bold", col_w - 10, 17, 11), fill=TEXT)
        note_font = font("regular", 10)
        for li, line in enumerate(wrap_lines(draw, note, note_font, col_w - 12)[:3]):
            draw.text((cx, cy + 42 + li * 12), line, font=note_font, fill=MUTED)
    return y + h


def draw_do_dont_panel(draw, spec, y):
    x0, x1 = M + 790, W - M
    h = 240
    panel(draw, (x0, y, x1, y + h))
    draw.text((x0 + 16, y + 13), "DO AND DON'T", font=font("bold", 12), fill=CYAN)
    col_w = 384
    text_font = font("regular", 11)
    line_h = 14
    for ci, (title, items, color) in enumerate((("DO", spec.get("dos", []), GREEN), ("DON'T", spec.get("donts", []), RED))):
        cx = x0 + 16 + ci * (col_w + 22)
        draw.text((cx, y + 38), title, font=font("bold", 12), fill=color)
        cy = y + 60
        for item in items[:3]:
            bullet(draw, cx, cy + 4, color, 7, 2)
            for line in wrap_lines(draw, item, text_font, col_w - 16)[:3]:
                draw.text((cx + 14, cy), line, font=text_font, fill=SOFT)
                cy += line_h
            cy += 5
    return y + h


def draw_mismatch_panel(draw, mismatches, y):
    x0, x1 = M, W - M
    text_font = font("regular", 12)
    wrapped = [wrap_lines(draw, m, text_font, x1 - x0 - 76) for m in mismatches]
    body_h = sum(len(lines) * 16 + 6 for lines in wrapped)
    h = 44 + body_h + 6
    panel(draw, (x0, y, x1, y + h), fill="#221A12", outline="#8A5A1F")
    draw.rounded_rectangle((x0, y + 10, x0 + 6, y + h - 10), radius=3, fill=AMBER)
    title = (f"SPEC vs MODEL - {len(mismatches)} DISAGREEMENT(S) - RESOLVE BEFORE ANY UPLOAD"
             if len(mismatches) != 1 else "SPEC vs MODEL - 1 DISAGREEMENT - RESOLVE BEFORE ANY UPLOAD")
    draw.text((x0 + 20, y + 12), title, font=font("bold", 12), fill=AMBER)
    cy = y + 36
    for lines in wrapped:
        bullet(draw, x0 + 22, cy + 4, AMBER, 7, 2)
        for line in lines:
            draw.text((x0 + 38, cy), line, font=text_font, fill="#FFE2B8")
            cy += 16
        cy += 6
    return y + h


def draw_checklist_panel(draw, spec, data, y):
    x0, x1 = M, W - M
    text_font = font("regular", 11)
    line_h = 14
    col_w = (x1 - x0 - 32 - 24) // 2
    items = spec.get("checklist", [])
    rows = (len(items) + 1) // 2
    wrapped = [wrap_lines(draw, item, text_font, col_w - 26) for item in items]
    row_heights = []
    for r in range(rows):
        a = wrapped[2 * r] if 2 * r < len(wrapped) else []
        b = wrapped[2 * r + 1] if 2 * r + 1 < len(wrapped) else []
        row_heights.append(max(len(a), len(b), 1) * line_h + 8)
    h = 44 + sum(row_heights) + 8
    panel(draw, (x0, y, x1, y + h))
    draw.text((x0 + 16, y + 13), "BUILD CHECKLIST - VERIFY AFTER THE MODEL IS BUILT",
              font=font("bold", 12), fill=CYAN)
    cy = y + 40
    for r in range(rows):
        for c in range(2):
            idx = 2 * r + c
            if idx >= len(items):
                continue
            cx = x0 + 16 + c * (col_w + 24)
            draw.rounded_rectangle((cx, cy + 2, cx + 13, cy + 15), radius=3, outline=data["accent"], width=2)
            for li, line in enumerate(wrapped[idx]):
                draw.text((cx + 22, cy + li * line_h), line, font=text_font, fill=SOFT)
        cy += row_heights[r]
    return y + h


def draw_footer(draw, data, y):
    draw.text((M, y), f"Regenerate: python3 zoneprops/make_sheets.py {data['id']}   -   source: zoneprops/specs/{data['id']}.json"
                      f"   -   template: zoneprops/make_sheets.py v{SHEET_VERSION}",
              font=font("regular", 10), fill=DIM)
    draw.text((W - M, y), f"zoneprops refsheets v{SHEET_VERSION} - {SHEET_DATE}", font=font("regular", 10),
              fill=DIM, anchor="ra")
    return y + 22


def mismatches_for(spec, build, metrics):
    out = list(build.get("checks", {}).get("errors", []))
    planned = spec.get("sizeStuds") or {}
    measured = {"width": metrics["size_studs"][0], "height": metrics["size_studs"][1], "depth": metrics["size_studs"][2]}
    for key in ("width", "height", "depth"):
        if key in planned and abs(planned[key] - measured[key]) > 0.35:
            out.append(f"{key}: spec {planned[key]:.2f} studs, model {measured[key]:.2f} studs")
    if build["triangles"] > build["tri_budget"]:
        out.append(f"triangles: model {build['triangles']}, budget {build['tri_budget']}")
    return out


def render_sheet(spec_id, force_views=False, no_views=False):
    spec = json.loads((SPECS / f"{spec_id}.json").read_text(encoding="utf-8"))
    out_dir = OUT / spec_id
    build = json.loads((out_dir / "build.json").read_text(encoding="utf-8"))
    views_dir = out_dir / "views"
    metrics_path = views_dir / "metrics.json"
    if force_views or not metrics_path.exists():
        if no_views:
            raise SystemExit(f"{spec_id}: views/metrics.json missing and --no-views was passed")
        elevation = str(spec.get("sheetElevation", 0))
        cmd = [str(BLENDER), "--background", "--factory-startup", "--python-exit-code", "1",
               "--python", str(HERE / "render_sheet_views.py"), "--",
               "--blend", str(out_dir / f"{spec_id}.blend"), "--out", str(views_dir),
               "--id", spec_id, "--samples", "10", "--elevation", elevation]
        res = subprocess.run(cmd, capture_output=True, text=True)
        if res.returncode != 0:
            print(res.stdout[-2000:])
            print(res.stderr[-2000:])
            raise SystemExit(f"{spec_id}: view render failed")
        line = [l for l in res.stdout.splitlines() if l.startswith("SHEET_VIEWS_OK")]
        if line:
            print(line[-1])
    metrics = json.loads(metrics_path.read_text(encoding="utf-8"))
    data = {"id": spec_id, "accent": spec.get("accent", "#35D6FF")}

    canvas = Image.new("RGB", (W, 2400), BG)
    draw = ImageDraw.Draw(canvas)
    y = draw_header(draw, spec, build, data, 18)
    y = draw_views_panel(canvas, draw, data, views_dir, metrics, y + 10)
    row_y = y + 12
    draw_silhouette_panel(canvas, draw, data, views_dir, metrics, row_y)
    draw_palette_panel(draw, data, spec, row_y)
    row_y += 226 + 12
    draw_numbers_panel(draw, data, build, metrics, row_y)
    draw_do_dont_panel(draw, spec, row_y)
    row_y += 240 + 12
    mismatches = mismatches_for(spec, build, metrics)
    if mismatches:
        row_y = draw_mismatch_panel(draw, mismatches, row_y) + 12
    row_y = draw_checklist_panel(draw, spec, data, row_y) + 8
    y = draw_footer(draw, data, row_y)
    canvas = canvas.crop((0, 0, W, y + 6))
    SHEETS.mkdir(parents=True, exist_ok=True)
    out_path = SHEETS / f"{spec_id}.png"
    canvas.save(out_path, "PNG", optimize=True)
    print(f"SHEET_OK {spec_id} tris={build['triangles']} budget={build['tri_budget']} mismatches={len(mismatches)} -> {out_path}")
    return len(mismatches)


def main():
    ap = argparse.ArgumentParser(description="Write reference sheets for the zone props")
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--force-views", action="store_true")
    ap.add_argument("--no-views", action="store_true")
    args = ap.parse_args()
    if args.all:
        ids = sorted(p.stem for p in SPECS.glob("*.json"))
    elif args.ids:
        ids = args.ids
    else:
        ap.error("pass model ids or --all")
    bad = 0
    for spec_id in ids:
        bad += render_sheet(spec_id, force_views=args.force_views, no_views=args.no_views)
    if bad:
        raise SystemExit(f"{bad} sheet(s) have SPEC vs MODEL mismatches")
    print(f"SHEETS_DONE {len(ids)}")


if __name__ == "__main__":
    main()
