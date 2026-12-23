"""House-style reference sheet template: Pillow layout plus the Markdown twin.

The house rule, in order:
  1. Header: name, what it is, one-line purpose, version.
  2. One canvas, all views at the same scale on the same ground line (front, 3/4, side, back).
  3. Silhouette strip: the same views as solid black shapes at thumbnail size.
  4. Palette: 4 to 6 swatches with hex codes, each with a note on where it goes.
  5. Hard numbers: height in studs, shoulder width, head size, part count, joint count,
     clip list with lengths.
  6. Do and don't: three concrete lines each.
  7. Build checklist: what to verify after the model is built.

`SheetData` is the only input. `render_png()` draws the PNG, `render_markdown()`
writes the same text block for `<cardId>.md`. Any future character can reuse this
file unchanged: see refsheets/README.md for the one command.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
from typing import Sequence

from PIL import Image, ImageDraw, ImageFont

SHEET_VERSION = "1.0"
SHEET_DATE = "2026-12-23"
FONT_DIR = Path(__file__).resolve().parent / "fonts"

# ---------------------------------------------------------------- data model
@dataclass(frozen=True)
class Swatch:
    hex: str
    role: str
    note: str


@dataclass(frozen=True)
class ClipInfo:
    name: str
    seconds: float


@dataclass(frozen=True)
class ViewArt:
    key: str      # "front" | "three_quarter" | "side" | "back"
    label: str    # "FRONT" | "3/4" | "SIDE" | "BACK"
    angle: str    # "0" | "35" | "90" | "180" (camera azimuth in degrees)
    path: Path


@dataclass
class SheetData:
    card_id: str
    kind: str                      # "unit" | "guardian"
    name: str
    badge: str                     # e.g. "COMMON UNIT" or "GUARDIAN · ZONE 1"
    accent: str                    # hex used for the header bar, badge and highlights
    what_it_is: str
    purpose: str
    version: str = SHEET_VERSION
    date: str = SHEET_DATE
    model_ref: str = ""
    source: str = ""
    palette: list[Swatch] = field(default_factory=list)
    height_studs: float = 5.0
    height_measured: float = 5.0
    shoulder_width: float = 0.0
    head_size: tuple[float, float, float] = (0.0, 0.0, 0.0)
    parts: int = 16
    joints: int = 15
    triangles: int = 0
    clips: list[ClipInfo] = field(default_factory=list)
    dos: list[str] = field(default_factory=list)
    donts: list[str] = field(default_factory=list)
    checklist: list[str] = field(default_factory=list)
    mismatches: list[str] = field(default_factory=list)
    ground_y_px: float = 447.0
    top_y_px: float = 33.0
    pixels_per_stud: float = 72.4
    render_note: str = "rendered from the built .blend (rest pose)"


# ---------------------------------------------------------------- colours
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

_FONT_FILES = {
    "regular": "Poppins-Regular.ttf",
    "semibold": "Poppins-SemiBold.ttf",
    "bold": "Poppins-Bold.ttf",
    "xbold": "Poppins-ExtraBold.ttf",
}
_font_cache: dict[tuple[str, int], ImageFont.FreeTypeFont] = {}


def hex_rgb(value: str) -> tuple[int, int, int]:
    h = value.lstrip("#")
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def mix(a: str, b: str, t: float) -> str:
    ra, ga, ba = hex_rgb(a)
    rb, gb, bb = hex_rgb(b)
    return "#%02X%02X%02X" % (
        round(ra + (rb - ra) * t), round(ga + (gb - ga) * t), round(ba + (bb - ba) * t))


def luminance(value: str) -> float:
    r, g, b = (c / 255.0 for c in hex_rgb(value))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast_text(bg_hex: str) -> str:
    return BG if luminance(bg_hex) > 0.55 else "#FFFFFF"


def font(weight: str, size: int) -> ImageFont.FreeTypeFont:
    key = (weight, size)
    if key not in _font_cache:
        path = FONT_DIR / _FONT_FILES[weight]
        if path.exists():
            _font_cache[key] = ImageFont.truetype(str(path), size)
        else:
            _font_cache[key] = ImageFont.load_default(size=size)
    return _font_cache[key]


# ---------------------------------------------------------------- text helpers
def fit_font(draw: ImageDraw.ImageDraw, text: str, weight: str, max_width: int, start: int,
             minimum: int = 9) -> ImageFont.FreeTypeFont:
    size = start
    while size > minimum:
        fnt = font(weight, size)
        if draw.textlength(text, font=fnt) <= max_width:
            return fnt
        size -= 1
    return font(weight, minimum)


def wrap_lines(draw: ImageDraw.ImageDraw, text: str, fnt: ImageFont.FreeTypeFont,
               max_width: int) -> list[str]:
    words = text.split()
    lines: list[str] = []
    current = ""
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


# ---------------------------------------------------------------- drawing helpers
def panel(draw: ImageDraw.ImageDraw, box: tuple[int, int, int, int], fill: str = PANEL,
          outline: str = PANEL_EDGE, radius: int = 16) -> None:
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=1)


def vgradient(w: int, h: int, top: str, bottom: str) -> Image.Image:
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


_tile_cache: dict[tuple[int, int, int], Image.Image] = {}


def tile_background(w: int, h: int, radius: int) -> Image.Image:
    key = (w, h, radius)
    if key not in _tile_cache:
        tile = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
        tile.paste(vgradient(w, h, TILE_TOP, TILE_BOT), (0, 0), mask)
        _tile_cache[key] = tile
    return _tile_cache[key].copy()


def finished_tile(tile: Image.Image, radius: int) -> Image.Image:
    ImageDraw.Draw(tile).rounded_rectangle((0, 0, tile.width - 1, tile.height - 1), radius=radius,
                                           outline=(150, 172, 200, 255), width=1)
    return tile


def bullet(draw: ImageDraw.ImageDraw, x: int, y: int, color: str, size: int = 7,
           radius: int = 2) -> None:
    draw.rounded_rectangle((x, y, x + size, y + size), radius=radius, fill=color)


# ---------------------------------------------------------------- blocks
def draw_header(img: Image.Image, draw: ImageDraw.ImageDraw, data: SheetData, y: int) -> int:
    draw.rounded_rectangle((M, y + 8, M + 8, y + 150), radius=4, fill=data.accent)
    x0 = M + 26

    id_font = font("bold", 15)
    id_w = int(draw.textlength(data.card_id, font=id_font)) + 24
    draw.rounded_rectangle((x0, y + 8, x0 + id_w, y + 38), radius=10, fill=data.accent)
    draw.text((x0 + 12, y + 14), data.card_id, font=id_font, fill=contrast_text(data.accent))

    badge_font = font("bold", 11)
    badge_w = int(draw.textlength(data.badge, font=badge_font)) + 22
    bx = x0 + id_w + 10
    draw.rounded_rectangle((bx, y + 8, bx + badge_w, y + 38), radius=10, fill="#17273F",
                           outline=data.accent, width=2)
    draw.text((bx + 11, y + 16), data.badge, font=badge_font, fill=data.accent)

    name_font = fit_font(draw, data.name, "xbold", 1100, 36)
    draw.text((x0, y + 46), data.name, font=name_font, fill=TEXT)

    what = "What it is: " + data.what_it_is
    what_font = fit_font(draw, what, "semibold", 1290, 16, 11)
    draw.text((x0, y + 96), what, font=what_font, fill=SOFT)

    purpose = "Purpose: " + data.purpose
    purpose_font = fit_font(draw, purpose, "regular", 1430, 13, 10)
    draw.text((x0, y + 122), purpose, font=purpose_font, fill=MUTED)

    rx = W - M
    draw.text((rx, y + 10), f"REFSHEET v{data.version}", font=font("bold", 15), fill=data.accent,
              anchor="ra")
    draw.text((rx, y + 34), f"built {data.date}", font=font("regular", 12), fill=MUTED, anchor="ra")
    if data.model_ref:
        draw.text((rx, y + 52), f"model asset {data.model_ref}", font=font("regular", 12), fill=MUTED,
                  anchor="ra")
    if data.source:
        draw.text((rx, y + 70), f"spec {data.source}", font=font("regular", 11), fill=DIM, anchor="ra")
    return y + 162


def draw_views_panel(img: Image.Image, draw: ImageDraw.ImageDraw, data: SheetData,
                     views: Sequence[ViewArt], y: int) -> int:
    x0, x1 = M, W - M
    h = 508
    panel(draw, (x0, y, x1, y + h))
    draw.text((x0 + 16, y + 13), "ONE CANVAS - ALL VIEWS AT THE SAME SCALE ON THE SAME GROUND LINE",
              font=font("bold", 13), fill=CYAN)
    ortho = TILE_H / data.pixels_per_stud
    info = f"ortho {ortho:.1f} studs tall - {data.pixels_per_stud:.1f} px per stud - {data.render_note}"
    draw.text((x1 - 16, y + 15), info, font=font("regular", 11), fill=DIM, anchor="ra")

    n = len(views)
    tiles_w = n * TILE_W + (n - 1) * VIEW_GAP
    group_w = RULER_W + 12 + tiles_w
    start_x = x0 + (x1 - x0 - group_w) // 2
    tiles_x = start_x + RULER_W + 12
    ty = y + 40

    for i, view in enumerate(views):
        tx = tiles_x + i * (TILE_W + VIEW_GAP)
        tile = tile_background(TILE_W, TILE_H, 12)
        if view.path.exists():
            art = Image.open(view.path).convert("RGBA")
            if art.size != (TILE_W, TILE_H):
                art = art.resize((TILE_W, TILE_H), Image.LANCZOS)
            tile.alpha_composite(art)
        img.paste(finished_tile(tile, 12), (tx, ty), tile)
        label = f"{view.label} - {view.angle} deg"
        draw.text((tx + TILE_W // 2, ty + TILE_H + 9), label, font=font("semibold", 12),
                  fill=SOFT, anchor="ma")

    # Ground line across every tile at the exact feet row (dashed).
    y_ground = ty + data.ground_y_px
    left, right = tiles_x, tiles_x + tiles_w
    x = left
    while x < right:
        draw.line((x, y_ground, min(x + 9, right), y_ground), fill="#3E6CA8", width=2)
        x += 15

    # Stud ruler at the left of the views.
    rx = start_x + 28
    pps = data.pixels_per_stud
    tick_max = int(round(data.height_studs + 0.15))
    y_top = y_ground - tick_max * pps
    draw.line((rx, y_ground, rx, y_top), fill="#5F7BA3", width=2)
    for stud in range(tick_max + 1):
        yy = y_ground - stud * pps
        draw.line((rx - 8, yy, rx + 4, yy), fill="#8FA9CC", width=2)
        draw.text((rx - 11, yy), str(stud), font=font("semibold", 11), fill=MUTED, anchor="rm")
    draw.text((rx, y_top - 10), "studs", font=font("regular", 10), fill=DIM, anchor="mb")
    return y + h


def draw_silhouette_panel(img: Image.Image, draw: ImageDraw.ImageDraw, data: SheetData,
                          views: Sequence[ViewArt], y: int) -> int:
    x0, x1 = M, M + 776
    h = 226
    panel(draw, (x0, y, x1, y + h))
    draw.text((x0 + 16, y + 13), "SILHOUETTE STRIP - SAME VIEWS AS SOLID BLACK SHAPES AT THUMBNAIL SIZE",
              font=font("bold", 12), fill=CYAN)

    tw, th, gap = 136, 158, 12
    n = len(views)
    row_w = n * tw + (n - 1) * gap
    sx = x0 + (x1 - x0 - row_w) // 2
    ty = y + 42
    char_px = max(1.0, data.ground_y_px - data.top_y_px)
    scale = 98.0 / char_px
    for i, view in enumerate(views):
        tx = sx + i * (tw + gap)
        tile = tile_background(tw, th, 12)
        if view.path.exists():
            art = Image.open(view.path).convert("RGBA")
            alpha = art.getchannel("A").point(lambda a: 255 if a >= 96 else 0)
            sw, sh = max(1, round(art.width * scale)), max(1, round(art.height * scale))
            small = alpha.resize((sw, sh), Image.LANCZOS).point(lambda a: 255 if a >= 110 else 0)
            shape = Image.new("RGBA", (sw, sh), (6, 10, 18, 255))
            shape.putalpha(small)
            tile.alpha_composite(shape, ((tw - sw) // 2, 6))
        img.paste(finished_tile(tile, 12), (tx, ty), tile)
        short = {"FRONT": "F", "3/4": "3/4", "SIDE": "S", "BACK": "B"}.get(view.label, view.label)
        draw.text((tx + tw // 2, ty + 136), short, font=font("semibold", 11), fill=DIM, anchor="ma")
    return y + h


def draw_palette_panel(draw: ImageDraw.ImageDraw, data: SheetData, y: int) -> int:
    x0, x1 = M + 790, W - M
    h = 226
    panel(draw, (x0, y, x1, y + h))
    count = len(data.palette)
    draw.text((x0 + 16, y + 13), f"PALETTE - {count} SWATCHES - HEX + WHERE EACH ONE GOES",
              font=font("bold", 12), fill=CYAN)

    swatches = data.palette[:6]
    col_w, gap = 258, 10
    grid_w = 3 * col_w + 2 * gap
    gx = x0 + (x1 - x0 - grid_w) // 2
    for i, sw in enumerate(swatches):
        col, row = i % 3, i // 3
        cx = gx + col * (col_w + gap)
        cy = y + 38 + row * 86
        draw.rounded_rectangle((cx, cy, cx + 46, cy + 46), radius=9, fill=sw.hex,
                               outline="#FFFFFF", width=2)
        draw.text((cx + 56, cy - 1), sw.hex, font=font("bold", 14), fill=TEXT)
        role_font = font("semibold", 10)
        draw.text((cx + 56, cy + 19), sw.role.upper(), font=role_font, fill=mix(data.accent, TEXT, 0.35))
        note_font = font("regular", 10)
        lines = wrap_lines(draw, sw.note, note_font, col_w - 6)[:3]
        for li, line in enumerate(lines):
            draw.text((cx, cy + 50 + li * 12), line, font=note_font, fill=MUTED)
    return y + h


def draw_numbers_panel(draw: ImageDraw.ImageDraw, data: SheetData, y: int) -> int:
    x0, x1 = M, M + 776
    h = 232
    panel(draw, (x0, y, x1, y + h))
    draw.text((x0 + 16, y + 13), "HARD NUMBERS", font=font("bold", 12), fill=CYAN)
    clip_text = " - ".join(f"{c.name} {c.seconds:g} s" for c in data.clips) or "none"
    hw, hh, hd = data.head_size
    measured = f"bbox {data.height_measured:.2f} studs" if abs(data.height_measured - data.height_studs) < 0.005 \
        else f"bbox {data.height_measured:.2f} studs with accessories (R15 body {data.height_studs:.2f})"
    cells = [
        ("HEIGHT", f"{data.height_studs:.2f} studs", f"{data.height_studs * 0.28:.2f} m at 0.28 m/stud - {measured}"),
        ("SHOULDER WIDTH", f"{data.shoulder_width:.2f} studs", "outer edge to outer edge of the upper arms at rest"),
        ("HEAD SIZE", f"{hw:.2f} x {hh:.2f} x {hd:.2f}", "studs W x H x D, measured with hair and extras"),
        ("PARTS", f"{data.parts}", "15 R15 body parts + HumanoidRootPart"),
        ("JOINTS", f"{data.joints}", f"bones in UnitRig - rigid 1.0 weights - {data.triangles:,} tris"),
        ("CLIPS", clip_text, "30 fps - looping - names idle, walk, run"),
    ]
    col_w = 248
    for i, (label, value, note) in enumerate(cells):
        col, row = i % 3, i // 3
        cx = x0 + 16 + col * col_w
        cy = y + 40 + row * 94
        draw.text((cx, cy), label, font=font("semibold", 10), fill=DIM)
        value_font = fit_font(draw, value, "bold", col_w - 10, 17, 11)
        draw.text((cx, cy + 16), value, font=value_font, fill=TEXT)
        note_font = font("regular", 10)
        for li, line in enumerate(wrap_lines(draw, note, note_font, col_w - 12)[:3]):
            draw.text((cx, cy + 42 + li * 12), line, font=note_font, fill=MUTED)
    return y + h


def draw_do_dont_panel(draw: ImageDraw.ImageDraw, data: SheetData, y: int) -> int:
    x0, x1 = M + 790, W - M
    h = 232
    panel(draw, (x0, y, x1, y + h))
    draw.text((x0 + 16, y + 13), "DO AND DON'T", font=font("bold", 12), fill=CYAN)
    col_w = 384
    text_font = font("regular", 11)
    line_h = 14
    for ci, (title, items, color) in enumerate((("DO", data.dos, GREEN), ("DON'T", data.donts, RED))):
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


def draw_mismatch_panel(draw: ImageDraw.ImageDraw, data: SheetData, y: int) -> int:
    x0, x1 = M, W - M
    text_font = font("regular", 12)
    wrapped = [wrap_lines(draw, m, text_font, x1 - x0 - 76) for m in data.mismatches]
    body_h = sum(len(lines) * 16 + 6 for lines in wrapped)
    h = 44 + body_h + 6
    panel(draw, (x0, y, x1, y + h), fill="#221A12", outline="#8A5A1F")
    draw.rounded_rectangle((x0, y + 10, x0 + 6, y + h - 10), radius=3, fill=AMBER)
    title = (f"SPEC vs MODEL - {len(data.mismatches)} DISAGREEMENT(S) - RESOLVE BEFORE ANY MODEL WORK"
             if len(data.mismatches) != 1 else
             "SPEC vs MODEL - 1 DISAGREEMENT - RESOLVE BEFORE ANY MODEL WORK")
    draw.text((x0 + 20, y + 12), title, font=font("bold", 12), fill=AMBER)
    cy = y + 36
    for lines in wrapped:
        bullet(draw, x0 + 22, cy + 4, AMBER, 7, 2)
        for line in lines:
            draw.text((x0 + 38, cy), line, font=text_font, fill="#FFE2B8")
            cy += 16
        cy += 6
    return y + h


def draw_checklist_panel(draw: ImageDraw.ImageDraw, data: SheetData, y: int) -> int:
    x0, x1 = M, W - M
    text_font = font("regular", 11)
    line_h = 14
    col_w = (x1 - x0 - 32 - 24) // 2
    items = data.checklist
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
            draw.rounded_rectangle((cx, cy + 2, cx + 13, cy + 15), radius=3, outline=data.accent, width=2)
            for li, line in enumerate(wrapped[idx]):
                draw.text((cx + 22, cy + li * line_h), line, font=text_font, fill=SOFT)
        cy += row_heights[r]
    return y + h


def draw_footer(draw: ImageDraw.ImageDraw, data: SheetData, y: int) -> int:
    cmd = f"python3 refsheets/make_refsheet.py {data.card_id}"
    draw.text((M, y), f"Regenerate: {cmd}   -   source: {data.source or 'n/a'}   -   "
                      f"template: refsheets/refsheet_template.py v{data.version}",
              font=font("regular", 10), fill=DIM)
    draw.text((W - M, y), f"refsheets v{data.version} - {data.date}", font=font("regular", 10),
              fill=DIM, anchor="ra")
    return y + 22


# ---------------------------------------------------------------- PNG
def render_png(data: SheetData, views: Sequence[ViewArt], out_path: Path) -> Path:
    canvas = Image.new("RGB", (W, 2400), BG)
    draw = ImageDraw.Draw(canvas)
    y = draw_header(canvas, draw, data, 18)
    y = draw_views_panel(canvas, draw, data, views, y + 10)
    row_y = y + 12
    draw_silhouette_panel(canvas, draw, data, views, row_y)
    draw_palette_panel(draw, data, row_y)
    row_y += 226 + 12
    draw_numbers_panel(draw, data, row_y)
    draw_do_dont_panel(draw, data, row_y)
    row_y += 232 + 12
    if data.mismatches:
        row_y = draw_mismatch_panel(draw, data, row_y) + 12
    row_y = draw_checklist_panel(draw, data, row_y) + 8
    y = draw_footer(draw, data, row_y)
    canvas = canvas.crop((0, 0, W, y + 6))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, "PNG", optimize=True)
    return out_path


# ---------------------------------------------------------------- Markdown twin
def render_markdown(data: SheetData) -> str:
    hw, hh, hd = data.head_size
    clip_text = ", ".join(f"`{c.name}` {c.seconds:g} s" for c in data.clips) or "none"
    lines: list[str] = []
    lines.append(f"# {data.card_id} - {data.name}")
    lines.append("")
    lines.append(f"![{data.card_id} reference sheet]({data.card_id}_refsheet.png)")
    lines.append("")
    lines.append(f"- **What it is:** {data.what_it_is}")
    lines.append(f"- **Purpose:** {data.purpose}")
    lines.append(f"- **Version:** refsheet v{data.version}, built {data.date}"
                 + (f", model asset `{data.model_ref}`" if data.model_ref else "")
                 + (f", spec `{data.source}`" if data.source else ""))
    lines.append("")
    lines.append("## 1. Views")
    lines.append(f"One canvas: front, 3/4, side and back, all at the same scale "
                 f"({data.pixels_per_stud:.1f} px per stud) on the same ground line. "
                 f"{data.render_note.capitalize()}.")
    lines.append("")
    lines.append("## 2. Silhouette strip")
    lines.append("The same four views as solid black shapes at thumbnail size (about 98 px tall), "
                 "so the design reads when small.")
    lines.append("")
    lines.append("## 3. Palette")
    lines.append("")
    lines.append("| Role | Hex | Where it goes |")
    lines.append("| --- | --- | --- |")
    for sw in data.palette[:6]:
        lines.append(f"| {sw.role} | `{sw.hex}` | {sw.note} |")
    lines.append("")
    lines.append("## 4. Hard numbers")
    lines.append("")
    lines.append(f"- **Height:** {data.height_studs:.2f} studs R15 body ({data.height_studs * 0.28:.2f} m); "
                 f"measured bounding box {data.height_measured:.2f} studs with accessories")
    lines.append(f"- **Shoulder width:** {data.shoulder_width:.2f} studs (outer edge to outer edge of the upper arms at rest)")
    lines.append(f"- **Head size:** {hw:.2f} x {hh:.2f} x {hd:.2f} studs (W x H x D, with hair and extras)")
    lines.append(f"- **Parts:** {data.parts} (15 R15 body parts + HumanoidRootPart)")
    lines.append(f"- **Joints:** {data.joints} bones in `UnitRig`, rigid weights; {data.triangles:,} triangles")
    lines.append(f"- **Clips:** {clip_text} (30 fps, looping)")
    lines.append("")
    lines.append("## 5. Do and don't")
    lines.append("")
    lines.append("**Do**")
    for item in data.dos[:3]:
        lines.append(f"- {item}")
    lines.append("")
    lines.append("**Don't**")
    for item in data.donts[:3]:
        lines.append(f"- {item}")
    lines.append("")
    lines.append("## 6. Spec vs model")
    lines.append("")
    if data.mismatches:
        for item in data.mismatches:
            lines.append(f"- **MISMATCH:** {item}")
    else:
        lines.append("- No disagreement found between the spec and the built model.")
    lines.append("")
    lines.append("## 7. Build checklist")
    lines.append("")
    for item in data.checklist:
        lines.append(f"- [ ] {item}")
    lines.append("")
    return "\n".join(lines)
