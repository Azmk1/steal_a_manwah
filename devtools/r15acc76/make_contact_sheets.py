#!/usr/bin/env python3
"""make_contact_sheets.py -- 0.76.0 R15 Base Plus Accessories before/after contact sheet.

Reads the before tiles (promo/r15acc_v76/before/<id>.png, rendered from units/models)
and the after tiles (promo/r15acc_v76/after/<id>.png, rendered from blender/units_v76) and
writes promo/r15acc_v76/contact_sheet.png in the same dark navy / cyan look as promo/look_v72
(fonts from promo/trailer/fonts, navy (5, 14, 30) background, cyan accents).

Run from the repo root or devtools:
    python3 devtools/r15acc76/make_contact_sheets.py
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
DEVTOOLS = HERE.parent
REPO = DEVTOOLS.parent
OUT = REPO / "promo" / "r15acc_v76"
FONTS = REPO / "promo" / "trailer" / "fonts"
NAVY = (5, 14, 30)
PANEL = (9, 24, 46)
PANEL_EDGE = (30, 56, 88)
WHITE = (240, 248, 255)
MUTED = (150, 170, 196)
CYAN = (80, 220, 255)
GREEN = (120, 230, 140)
AMBER = (255, 196, 90)
IDS = ["p1-01", "p1-02", "p1-03", "p1-04", "p1-05", "p1-06", "p1-07", "p1-08", "p1-09"]


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONTS / name), size)


def main() -> None:
    specs = {}
    for cid in IDS:
        specs[cid] = json.loads((REPO / "blender" / "specs" / f"{cid}.json").read_text(encoding="utf-8"))
    registry = json.loads((REPO / "blender" / "r15_accessories_v76.json").read_text(encoding="utf-8"))
    designs = {c["id"]: c for c in json.loads((REPO / "units" / "designs.json").read_text(encoding="utf-8"))["cards"]}

    tile = 320
    cols = 2
    gap = 16
    pad = 28
    row_h = tile + 84
    head_h = 144
    foot_h = 78
    sheet_w = pad * 2 + cols * tile + gap
    sheet_h = head_h + len(IDS) * row_h + foot_h
    sheet = Image.new("RGB", (sheet_w, sheet_h), NAVY)
    dr = ImageDraw.Draw(sheet)

    def fit_font(text, max_w, name, start, floor):
        for size in range(start, floor - 1, -1):
            f = font(name, size)
            if dr.textlength(text, font=f) <= max_w:
                return f
        return font(name, floor)

    avail = sheet_w - pad * 2
    title = "STEAL A MANHWA PACK  -  0.76.0 R15 BASE + ACCESSORIES"
    f_title = fit_font(title, avail, "Michroma-Regular.ttf", 24, 13)
    f_sub = font("Rajdhani-Medium.ttf", 19)
    f_id = font("Rajdhani-Bold.ttf", 26)
    f_name = font("Rajdhani-SemiBold.ttf", 21)
    f_meta = font("Rajdhani-Medium.ttf", 17)
    f_tag = font("Rajdhani-Bold.ttf", 17)
    f_info = font("Rajdhani-Bold.ttf", 16)
    f_foot = font("Rajdhani-Medium.ttf", 17)

    dr.text((pad, 16), title, font=f_title, fill=WHITE)
    dr.text((pad, 56), "p1 Newsstand Pack (9 units)  |  before 0.75.0 vs after 0.76.0", font=f_sub, fill=MUTED)
    dr.text((pad, 80), "Plain plot background  |  accessories welded to standard R15 parts", font=f_sub, fill=CYAN)
    dr.text((pad, 104), "Body = standard R15 rig (16 parts / 15 joints)  |  budget 3,000 acc tris  |  body 192 tris", font=f_sub, fill=GREEN)

    for i, cid in enumerate(IDS):
        y = head_h + i * row_h
        spec = specs[cid]
        design = designs[cid]
        rec = registry["units"][cid]
        # row panel
        dr.rounded_rectangle((pad - 8, y, sheet_w - pad + 8, y + row_h - 12), radius=12, fill=PANEL, outline=PANEL_EDGE, width=2)
        dr.text((pad + 8, y + 8), cid, font=f_id, fill=CYAN)
        dr.text((pad + 92, y + 12), spec["name"], font=f_name, fill=WHITE)
        meta = f"{str(design.get('tier', spec.get('rarity', ''))).upper()}  |  Z{design.get('zone', '?')}  |  {design['body']} / {design['head']} / {design['prop']}"
        dr.text((pad + 92, y + 38), meta, font=f_meta, fill=MUTED)

        for c, (sub, label, color) in enumerate((("before", "BEFORE 0.75.0", AMBER), ("after", "AFTER 0.76.0", GREEN))):
            img_path = OUT / sub / f"{cid}.png"
            if not img_path.exists():
                raise SystemExit(f"missing tile {img_path}")
            im = Image.open(img_path).convert("RGB").resize((tile, tile), Image.LANCZOS)
            x = pad + c * (tile + gap)
            iy = y + 64
            sheet.paste(im, (x, iy))
            dr.rectangle((x, iy, x + tile - 1, iy + tile - 1), outline=PANEL_EDGE, width=1)
            tw = dr.textlength(label, font=f_tag)
            dr.rounded_rectangle((x + 8, iy + 8, x + 22 + tw, iy + 34), radius=6, fill=NAVY)
            dr.text((x + 15, iy + 12), label, font=f_tag, fill=color)
            if c == 1:
                info = f"{rec['accessoryCount']} welded accessories  |  {rec['accessoryTriangles']:,} acc tris"
                dr.rounded_rectangle((x + 8, iy + tile - 34, x + tile - 8, iy + tile - 8), radius=6, fill=NAVY)
                dr.text((x + 14, iy + tile - 30), info, font=f_info, fill=GREEN)

    fy = sheet_h - foot_h + 6
    dr.line((pad, fy, sheet_w - pad, fy), fill=PANEL_EDGE, width=1)
    dr.text((pad, fy + 10), "Same colours, silhouette, height 5.4572 studs and plot size.", font=f_foot, fill=MUTED)
    dr.text((pad, fy + 32), "Same ids, names, prices, income, odds and save fields. See docs/R15_ACCESSORIES_V76.md", font=f_foot, fill=MUTED)

    OUT.mkdir(parents=True, exist_ok=True)
    out_path = OUT / "contact_sheet.png"
    sheet.save(out_path)
    print(f"wrote {out_path.relative_to(REPO)} {sheet.size}")

    # Phone-friendly width copy (keeps aspect ratio) for quick viewing.
    phone_w = 720
    phone = sheet.resize((phone_w, round(sheet.height * phone_w / sheet.width)), Image.LANCZOS)
    phone_path = OUT / "contact_sheet_720w.png"
    phone.save(phone_path)
    print(f"wrote {phone_path.relative_to(REPO)} {phone.size}")


if __name__ == "__main__":
    main()
