#!/usr/bin/env python3
"""make_contact_sheets.py -- 0.77.0 R15 Accessories Packs 2 to 6 before/after sheets.

Reads before tiles (promo/r15acc_v77/before/<id>.png, rendered from blender/units_v77_before)
and after tiles (promo/r15acc_v77/after/<id>.png, rendered from blender/units_v77) and writes
one set of contact sheets per pack, grouped by pack, in the same dark navy / cyan look and
the same three sheet sizes as promo/look_v72:

  contact_sheet_p<2..5>.png            1600x1148  (same size as look_v72/contact_sheet_640x360.png)
  contact_sheet_p<2..5>_844x390.png    1600x996   (same size as look_v72/contact_sheet_844x390.png)
  contact_sheet_p<2..5>_1080x1920.png  1600x2996  (same size as look_v72/contact_sheet_1080x1920.png)
  contact_sheet_p6*.png                same three sizes for the 10-unit Finale Pack
  contact_sheet_p<2..6>_720w.png       720 px wide phone copy of the 1600x1148 sheet

Run from the repo root or devtools:
    python3 devtools/r15acc77/make_contact_sheets.py
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
DEVTOOLS = HERE.parent
REPO = DEVTOOLS.parent
OUT = REPO / "promo" / "r15acc_v77"
FONTS = REPO / "promo" / "trailer" / "fonts"
NAVY = (5, 14, 30)
PANEL = (9, 24, 46)
PANEL_EDGE = (30, 56, 88)
WHITE = (240, 248, 255)
MUTED = (150, 170, 196)
CYAN = (80, 220, 255)
GREEN = (120, 230, 140)
AMBER = (255, 196, 90)

PACKS = {
    2: ("Bookstore Pack", "p2-01", "p2-09"),
    3: ("Print Run Pack", "p3-01", "p3-09"),
    4: ("Studio Pack", "p4-01", "p4-09"),
    5: ("Archive Pack", "p5-01", "p5-09"),
    6: ("Finale Pack", "p6-01", "p6-10"),
}


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONTS / name), size)


def pack_cards(pack: int) -> list[str]:
    _, first, last = PACKS[pack]
    a = int(first.rsplit("-", 1)[1])
    b = int(last.rsplit("-", 1)[1])
    return [f"p{pack}-{i:02d}" for i in range(a, b + 1)]


def fit_font(dr: ImageDraw.ImageDraw, text: str, max_w: float, name: str, start: int, floor: int) -> ImageFont.FreeTypeFont:
    for size in range(start, floor - 1, -1):
        f = font(name, size)
        if dr.textlength(text, font=f) <= max_w:
            return f
    return font(name, floor)


def draw_sheet(
    pack: int,
    cards: list[str],
    specs: dict,
    registry: dict,
    size: tuple[int, int],
    layout: str,
    out_path: Path,
) -> None:
    W, H = size
    img = Image.new("RGB", size, NAVY)
    dr = ImageDraw.Draw(img)

    if layout == "landscape":
        pad, gap = 28, 14
        cols = 3 if len(cards) <= 9 else 4
        header_h = 132
        footer_h = 58
        tile = 235 if cols == 3 else 172
        panel_pad = 12
        label_h = 46
        panel_w = (W - 2 * pad - (cols - 1) * gap) // cols
        tile = (panel_w - 2 * panel_pad - 10) // 2
        panel_h = label_h + tile + 20
        title_size = 25
        sub_size = 18
        id_size = 24
        name_size = 18
        meta_size = 14
        info_size = 14
        tag_size = 14
        rows = (len(cards) + cols - 1) // cols
    elif layout == "wide":
        pad, gap = 24, 10
        cols = 3 if len(cards) <= 9 else 4
        header_h = 110
        footer_h = 44
        panel_pad = 10
        label_h = 42
        panel_w = (W - 2 * pad - (cols - 1) * gap) // cols
        tile = 195 if cols == 3 else 158
        tile = min(tile, (panel_w - 2 * panel_pad - 8) // 2)
        panel_h = label_h + tile + 16
        title_size = 22
        sub_size = 16
        id_size = 20
        name_size = 16
        meta_size = 12
        info_size = 12
        tag_size = 12
        rows = (len(cards) + cols - 1) // cols
    else:  # phone portrait
        pad, gap = 28, 14
        cols = 2
        header_h = 172
        footer_h = 64
        panel_pad = 12
        label_h = 50
        panel_w = (W - 2 * pad - gap) // cols
        tile = (panel_w - 2 * panel_pad - 12) // 2
        panel_h = label_h + tile + 22
        title_size = 25
        sub_size = 18
        id_size = 26
        name_size = 20
        meta_size = 15
        info_size = 15
        tag_size = 15
        rows = (len(cards) + cols - 1) // cols

    pack_name = PACKS[pack][0]
    n = len(cards)
    f_title = fit_font(dr, f"STEAL A MANHWA PACK  -  0.77.0 R15 ACCESSORIES PACKS 2 TO 6", W - 2 * pad, "Michroma-Regular.ttf", title_size, 14)
    f_sub = font("Rajdhani-Medium.ttf", sub_size)
    f_id = font("Rajdhani-Bold.ttf", id_size)
    f_name = font("Rajdhani-SemiBold.ttf", name_size)
    f_meta = font("Rajdhani-Medium.ttf", meta_size)
    f_info = font("Rajdhani-Bold.ttf", info_size)
    f_tag = font("Rajdhani-Bold.ttf", tag_size)
    f_big = font("Rajdhani-Bold.ttf", 30 if layout == "phone" else 26)

    if layout == "phone":
        dr.text((pad, 18), f"P{pack}  {pack_name.upper()}  -  {n} UNITS", font=f_big, fill=CYAN)
        dr.text((pad, 56), "STEAL A MANHWA PACK  -  0.77.0 R15 ACCESSORIES", font=f_title, fill=WHITE)
        dr.text((pad, 92), "Before 0.76.0 full-detail R15  vs  After 0.77.0 standard R15 body + welded accessories", font=f_sub, fill=MUTED)
        dr.text((pad, 118), "Plain plot background  |  budget 3,000 accessory tris  |  body 192 tris  |  height 5.4572 studs", font=f_sub, fill=GREEN)
        dr.text((pad, 142), "Ids, names, prices, income, odds, save fields and official clips unchanged.", font=f_sub, fill=CYAN)
    else:
        dr.text((pad, 12), f"P{pack} {pack_name}  -  0.77.0 R15 ACCESSORIES", font=f_title, fill=WHITE)
        dr.text((pad, 44), f"{n} units  |  before 0.76.0 full-detail vs after 0.77.0 R15 body + welded accessories", font=f_sub, fill=MUTED)
        dr.text((pad, 68), "Plain plot bg  |  budget 3,000 acc tris  |  body 192 tris  |  height 5.4572", font=f_sub, fill=GREEN)
        dr.text((pad, 92), "Same ids, names, prices, income, odds, save fields and official clips.", font=f_sub, fill=CYAN)

    body_y = header_h
    # Center rows vertically in the space between header and footer.
    space_h = H - header_h - footer_h
    grid_h = rows * panel_h + (rows - 1) * gap
    y0 = body_y + max(0, (space_h - grid_h) // 2)

    for idx, cid in enumerate(cards):
        r, c = divmod(idx, cols)
        x = pad + c * (panel_w + gap)
        y = y0 + r * (panel_h + gap)
        spec = specs[cid]
        rec = registry["units"][cid]

        dr.rounded_rectangle((x, y, x + panel_w, y + panel_h), radius=10, fill=PANEL, outline=PANEL_EDGE, width=2)
        dr.text((x + panel_pad, y + 4), cid, font=f_id, fill=CYAN)
        name_x = x + panel_pad + (76 if layout != "wide" else 64)
        dr.text((name_x, y + 6), spec["name"][:58], font=f_name, fill=WHITE)
        meta = f"{str(spec.get('rarity', '')).upper()}  |  {rec['accessoryCount']} welded acc  |  {rec['accessoryTriangles']:,} acc tris  |  body 192"
        dr.text((x + panel_pad, y + label_h - 24), meta, font=f_meta, fill=MUTED)

        tile_y = y + label_h
        for t, (sub, label, color) in enumerate((("before", "BEFORE 0.76.0", AMBER), ("after", "AFTER 0.77.0", GREEN))):
            img_path = OUT / sub / f"{cid}.png"
            if not img_path.exists():
                raise SystemExit(f"missing tile {img_path}")
            im = Image.open(img_path).convert("RGB").resize((tile, tile), Image.LANCZOS)
            tx = x + panel_pad + t * (tile + 10 if layout != "wide" else tile + 8)
            img.paste(im, (tx, tile_y))
            dr.rectangle((tx, tile_y, tx + tile - 1, tile_y + tile - 1), outline=PANEL_EDGE, width=1)
            tw = dr.textlength(label, font=f_tag)
            dr.rounded_rectangle((tx + 4, tile_y + 4, tx + 14 + tw, tile_y + 26), radius=5, fill=NAVY)
            dr.text((tx + 9, tile_y + 7), label, font=f_tag, fill=color)

    foot_y = H - footer_h + 8
    dr.line((pad, foot_y, W - pad, foot_y), fill=PANEL_EDGE, width=1)
    dr.text((pad, foot_y + 10), f"p{pack} {pack_name}: {n} converted units  |  accessories welded to standard R15 parts  |  follow idle, walk, run, celebrate, carry and struggle joints", font=f_sub, fill=MUTED)
    if layout == "phone":
        dr.text((pad, foot_y + 32), "See docs/R15_ACCESSORIES_V77.md  |  full set: promo/r15acc_v77/", font=f_sub, fill=MUTED)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)
    print(f"wrote {out_path.relative_to(REPO)} {img.size}")


def main() -> None:
    registry = json.loads((REPO / "blender" / "r15_accessories_v77.json").read_text(encoding="utf-8"))
    specs = {}
    for pack in PACKS:
        for cid in pack_cards(pack):
            specs[cid] = json.loads((REPO / "blender" / "specs" / f"{cid}.json").read_text(encoding="utf-8"))

    for pack in PACKS:
        cards = pack_cards(pack)
        draw_sheet(pack, cards, specs, registry, (1600, 1148), "landscape", OUT / f"contact_sheet_p{pack}.png")
        draw_sheet(pack, cards, specs, registry, (1600, 996), "wide", OUT / f"contact_sheet_p{pack}_844x390.png")
        draw_sheet(pack, cards, specs, registry, (1600, 2996), "phone", OUT / f"contact_sheet_p{pack}_1080x1920.png")
        # 720 px wide phone copy of the landscape sheet (same pattern as v76).
        src = Image.open(OUT / f"contact_sheet_p{pack}.png").convert("RGB")
        phone = src.resize((720, round(src.height * 720 / src.width)), Image.LANCZOS)
        phone.save(OUT / f"contact_sheet_p{pack}_720w.png")
        print(f"wrote promo/r15acc_v77/contact_sheet_p{pack}_720w.png {phone.size}")


if __name__ == "__main__":
    main()
