#!/usr/bin/env python3
"""Build the 0.78.0 Guardian Accessories group shot and before/after contact sheets.

Reads before/after tiles in promo/guardsacc_v78/<before|after>/gN.png and
blender/r15_accessories_v78.json, then writes:
  promo/guardsacc_v78/group_shot.png (1800x1280, all six after models)
  promo/guardsacc_v78/contact_sheet.png (1600x1148)
  promo/guardsacc_v78/contact_sheet_844x390.png
  promo/guardsacc_v78/contact_sheet_1080x1920.png
  promo/guardsacc_v78/contact_sheet_720w.png
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
DEVTOOLS = HERE.parent
REPO = DEVTOOLS.parent
OUT = REPO / "promo" / "guardsacc_v78"
FONTS = REPO / "promo" / "trailer" / "fonts"
NAVY = (5, 14, 30)
PANEL = (9, 24, 46)
PANEL_EDGE = (30, 56, 88)
WHITE = (240, 248, 255)
MUTED = (150, 170, 196)
CYAN = (80, 220, 255)
GREEN = (120, 230, 140)
AMBER = (255, 196, 90)
IDS = ["g1", "g2", "g3", "g4", "g5", "g6"]


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONTS / name), size)


def fit_font(dr, text, max_w, name, start, floor):
    for size in range(start, floor - 1, -1):
        f = font(name, size)
        if dr.textlength(text, font=f) <= max_w:
            return f
    return font(name, floor)


def load_guardians():
    reg = json.loads((REPO / "blender" / "r15_accessories_v78.json").read_text(encoding="utf-8"))
    return reg["guardians"]


def draw_group_shot(guards) -> None:
    W, H = 1800, 1280
    img = Image.new("RGB", (W, H), NAVY)
    dr = ImageDraw.Draw(img)
    pad, gap = 44, 22
    f_title = fit_font(dr, "STEAL A MANHWA PACK  -  0.78.0 GUARDIAN ACCESSORIES PASS", W - 2 * pad, "Michroma-Regular.ttf", 32, 18)
    dr.text((pad, 22), "STEAL A MANHWA PACK  -  0.78.0 GUARDIAN ACCESSORIES PASS", font=f_title, fill=WHITE)
    dr.text((pad, 70), "All six zone guardians  |  standard R15 body (192 tris) + welded accessories only", font=font("Rajdhani-Medium.ttf", 22), fill=MUTED)
    dr.text((pad, 102), "Highest accessory count 2,996 / 3,000 (g3)  |  ids, names, colours, clips, speeds and saves unchanged", font=font("Rajdhani-Medium.ttf", 22), fill=GREEN)
    cols, rows = 3, 2
    panel_w = (W - 2 * pad - (cols - 1) * gap) // cols
    panel_h = (H - 150 - pad - (rows - 1) * gap) // rows
    for idx, gid in enumerate(IDS):
        r, c = divmod(idx, cols)
        x = pad + c * (panel_w + gap)
        y = 150 + r * (panel_h + gap)
        g = guards[gid]
        dr.rounded_rectangle((x, y, x + panel_w, y + panel_h), radius=12, fill=PANEL, outline=PANEL_EDGE, width=2)
        dr.text((x + 14, y + 8), f"{gid.upper()}  {g['name']}", font=font("Rajdhani-Bold.ttf", 26), fill=CYAN)
        tile = panel_h - 100
        im = Image.open(OUT / "after" / f"{gid}.png").convert("RGB").resize((tile, tile), Image.LANCZOS)
        tx = x + (panel_w - tile) // 2
        ty = y + 40
        img.paste(im, (tx, ty))
        dr.rectangle((tx, ty, tx + tile - 1, ty + tile - 1), outline=PANEL_EDGE, width=1)
        meta = f"{g['shapeLabel']}  |  {g['accessoryCount']} welded acc  |  {g['accessoryTriangles']:,} acc tris"
        f_meta = fit_font(dr, meta, panel_w - 24, "Rajdhani-Medium.ttf", 18, 12)
        dr.text((x + 14, y + panel_h - 36), meta, font=f_meta, fill=MUTED)
    img.save(OUT / "group_shot.png")
    print(f"wrote promo/guardsacc_v78/group_shot.png {img.size}")


def draw_sheet(guards, size, layout, out_path) -> None:
    W, H = size
    img = Image.new("RGB", size, NAVY)
    dr = ImageDraw.Draw(img)
    if layout == "landscape":
        pad, gap = 28, 14
        cols, rows = 3, 2
        header_h, footer_h = 132, 58
        panel_pad, label_h = 12, 48
        panel_w = (W - 2 * pad - (cols - 1) * gap) // cols
        tile = (panel_w - 2 * panel_pad - 10) // 2
        panel_h = label_h + tile + 22
        sizes = (25, 18, 24, 18, 14, 15)
    elif layout == "wide":
        pad, gap = 24, 10
        cols, rows = 3, 2
        header_h, footer_h = 110, 44
        panel_pad, label_h = 10, 42
        panel_w = (W - 2 * pad - (cols - 1) * gap) // cols
        tile = min(195, (panel_w - 2 * panel_pad - 8) // 2)
        panel_h = label_h + tile + 16
        sizes = (22, 16, 20, 16, 12, 13)
    else:
        pad, gap = 28, 14
        cols, rows = 2, 3
        header_h, footer_h = 172, 64
        panel_pad, label_h = 12, 52
        panel_w = (W - 2 * pad - (cols - 1) * gap) // cols
        tile = (panel_w - 2 * panel_pad - 12) // 2
        panel_h = label_h + tile + 22
        sizes = (25, 18, 26, 20, 15, 15)
    title_size, sub_size, id_size, name_size, meta_size, tag_size = sizes
    f_title = fit_font(dr, "STEAL A MANHWA PACK  -  0.78.0 GUARDIAN ACCESSORIES PASS", W - 2 * pad, "Michroma-Regular.ttf", title_size, 14)
    f_sub = font("Rajdhani-Medium.ttf", sub_size)
    f_id = font("Rajdhani-Bold.ttf", id_size)
    f_name = font("Rajdhani-SemiBold.ttf", name_size)
    f_meta = font("Rajdhani-Medium.ttf", meta_size)
    f_tag = font("Rajdhani-Bold.ttf", tag_size)
    f_big = font("Rajdhani-Bold.ttf", 30 if layout == "phone" else 26)
    if layout == "phone":
        dr.text((pad, 18), "GUARDIANS  -  6 ZONE GUARDIANS", font=f_big, fill=CYAN)
        dr.text((pad, 56), "STEAL A MANHWA PACK  -  0.78.0 GUARDIAN ACCESSORIES", font=f_title, fill=WHITE)
        dr.text((pad, 92), "Before 0.77.0 sculpted R15  vs  After 0.78.0 standard R15 body + welded accessories", font=f_sub, fill=MUTED)
        dr.text((pad, 118), "Plain plot background  |  budget 3,000 accessory tris  |  body 192 tris  |  scale 1.9x..2.1x", font=f_sub, fill=GREEN)
        dr.text((pad, 142), "Ids, names, colours, clips, chase speed 14, wake 1 s, catch 3.5 and saves unchanged.", font=f_sub, fill=CYAN)
    else:
        dr.text((pad, 12), "GUARDIANS  -  0.78.0 GUARDIAN ACCESSORIES PASS", font=f_title, fill=WHITE)
        dr.text((pad, 44), "6 guardians  |  before 0.77.0 sculpted R15 vs after 0.78.0 R15 body + welded accessories", font=f_sub, fill=MUTED)
        dr.text((pad, 68), "Plain plot bg  |  budget 3,000 acc tris  |  body 192 tris  |  scale 1.9x..2.1x", font=f_sub, fill=GREEN)
        dr.text((pad, 92), "Same ids, names, colours, clips, chase speed 14 studs/s, wake 1 s, catch 3.5 and saves.", font=f_sub, fill=CYAN)
    space_h = H - header_h - footer_h
    grid_h = rows * panel_h + (rows - 1) * gap
    y0 = header_h + max(0, (space_h - grid_h) // 2)
    for idx, gid in enumerate(IDS):
        r, c = divmod(idx, cols)
        x = pad + c * (panel_w + gap)
        y = y0 + r * (panel_h + gap)
        g = guards[gid]
        dr.rounded_rectangle((x, y, x + panel_w, y + panel_h), radius=10, fill=PANEL, outline=PANEL_EDGE, width=2)
        dr.text((x + panel_pad, y + 4), gid.upper(), font=f_id, fill=CYAN)
        name_x = x + panel_pad + (58 if layout != "wide" else 48)
        dr.text((name_x, y + 6), g["name"][:40], font=f_name, fill=WHITE)
        meta = f"{g['accessoryCount']} welded acc  |  {g['accessoryTriangles']:,} acc tris  |  body 192  |  total {g['totalTriangles']:,}"
        dr.text((x + panel_pad, y + label_h - 24), meta, font=f_meta, fill=MUTED)
        tile_y = y + label_h
        for t, (sub, label, color) in enumerate((("before", "BEFORE 0.77.0", AMBER), ("after", "AFTER 0.78.0", GREEN))):
            p = OUT / sub / f"{gid}.png"
            if not p.exists():
                raise SystemExit(f"missing tile {p}")
            im = Image.open(p).convert("RGB").resize((tile, tile), Image.LANCZOS)
            tx = x + panel_pad + t * (tile + 10 if layout != "wide" else tile + 8)
            img.paste(im, (tx, tile_y))
            dr.rectangle((tx, tile_y, tx + tile - 1, tile_y + tile - 1), outline=PANEL_EDGE, width=1)
            tw = dr.textlength(label, font=f_tag)
            dr.rounded_rectangle((tx + 4, tile_y + 4, tx + 14 + tw, tile_y + 26), radius=5, fill=NAVY)
            dr.text((tx + 9, tile_y + 7), label, font=f_tag, fill=color)
    foot_y = H - footer_h + 8
    dr.line((pad, foot_y, W - pad, foot_y), fill=PANEL_EDGE, width=1)
    dr.text((pad, foot_y + 10), "Guardians g1..g6: accessories welded to standard R15 parts, follow idle, walk, run, guardian_roar, guardian_carry and run_fast joints", font=f_sub, fill=MUTED)
    if layout == "phone":
        dr.text((pad, foot_y + 32), "See docs/R15_ACCESSORIES_V78.md  |  full set: promo/guardsacc_v78/", font=f_sub, fill=MUTED)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)
    print(f"wrote {out_path.relative_to(REPO)} {img.size}")


def main() -> None:
    guards = load_guardians()
    draw_group_shot(guards)
    draw_sheet(guards, (1600, 1148), "landscape", OUT / "contact_sheet.png")
    draw_sheet(guards, (1600, 996), "wide", OUT / "contact_sheet_844x390.png")
    draw_sheet(guards, (1600, 2996), "phone", OUT / "contact_sheet_1080x1920.png")
    src = Image.open(OUT / "contact_sheet.png").convert("RGB")
    phone = src.resize((720, round(src.height * 720 / src.width)), Image.LANCZOS)
    phone.save(OUT / "contact_sheet_720w.png")
    print(f"wrote promo/guardsacc_v78/contact_sheet_720w.png {phone.size}")


if __name__ == "__main__":
    main()
