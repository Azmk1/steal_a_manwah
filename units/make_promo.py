#!/usr/bin/env python3
"""Build the promo/units_v3 review images from real 390x390 unit renders.

  python3 units/make_promo.py

Outputs:
  promo/units_v3/contact_sheet_390.png    all 55 units, each tile 390x390 px, zone order
  promo/units_v3/units_panel_mock.png     phone UNITS panel mock (780x1688 = 390x844 at 2x)
  promo/units_v3/<id>_390.png             the 55 individual tiles
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DES = ROOT / "units" / "designs.json"
TILES = ROOT / "units" / "tiles"
OUT = ROOT / "promo" / "units_v3"
FONTS = ROOT / "promo" / "trailer" / "fonts"

NAVY_DEEP = (5, 20, 40)
NAVY = (10, 25, 50)
NAVY_MID = (16, 38, 72)
CYAN = (0, 212, 255)
BLUE = (30, 144, 255)
PURPLE = (168, 85, 247)
RED = (255, 70, 90)
WHITE = (236, 244, 255)
MUTED = (150, 176, 205)
TIER_COLOR = {"Common": (142, 152, 166), "Rare": (74, 139, 224), "Epic": (164, 92, 255),
              "Legendary": (242, 185, 59), "Mythic": (255, 70, 90)}


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def panel(draw, box, fill, outline=None, width=2, r=10):
    draw.rounded_rectangle(box, radius=r, fill=fill, outline=outline, width=width)


def contact_sheet(cards):
    tile = 390
    cols = 5
    rows = (len(cards) + cols - 1) // cols
    cap = 56
    w, h = cols * tile, rows * (tile + cap)
    sheet = Image.new("RGB", (w, h), NAVY_DEEP)
    d = ImageDraw.Draw(sheet)
    f_id = font("Rajdhani-Bold.ttf", 28)
    f_name = font("Rajdhani-SemiBold.ttf", 22)
    f_meta = font("Rajdhani-Medium.ttf", 20)
    for i, c in enumerate(cards):
        img = Image.open(TILES / f"{c['id']}.png").convert("RGBA")
        if img.size != (tile, tile):
            img = img.resize((tile, tile), Image.LANCZOS)
        x, y = (i % cols) * tile, (i // cols) * (tile + cap)
        # subtle tier tint behind the tile so the accent reads like the game panel
        tint = Image.new("RGB", (tile, tile), tuple(int(v * 0.22) for v in TIER_COLOR[c["tier"]]))
        sheet.paste(tint, (x, y))
        sheet.paste(img, (x, y), img)
        d.rectangle([x, y, x + tile - 1, y + tile - 1], outline=(24, 54, 92), width=1)
        cy = y + tile
        d.rectangle([x, cy, x + tile - 1, y + tile + cap - 1], fill=(8, 22, 44))
        d.rectangle([x, cy, x + 5, y + tile + cap - 1], fill=TIER_COLOR[c["tier"]])
        d.text((x + 16, cy + 2), c["id"], font=f_id, fill=TIER_COLOR[c["tier"]])
        d.text((x + 92, cy + 6), c["name"][:30], font=f_name, fill=WHITE)
        d.text((x + 16, cy + 30), f"{c['tier']}  |  Z{c['zone']}  |  {c['body']} / {c['head']} / {c['prop']}", font=f_meta, fill=MUTED)
    OUT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT / "contact_sheet_390.png")
    print("wrote", (OUT / "contact_sheet_390.png").relative_to(ROOT), sheet.size)
    for c in cards:
        img = Image.open(TILES / f"{c['id']}.png").convert("RGBA")
        bg = Image.new("RGBA", (tile, tile), tuple(int(v * 0.22) for v in TIER_COLOR[c["tier"]]) + (255,))
        bg.alpha_composite(img)
        bg.convert("RGB").save(OUT / f"{c['id']}_390.png")


def units_panel(cards):
    d = {c["id"]: c for c in cards}
    picks = [d["p6-09"], d["p2-09"], d["p6-07"], d["p6-04"]]
    W, H = 780, 1688  # 390x844 phone canvas at 2x
    img = Image.new("RGB", (W, H), (4, 12, 26))
    draw = ImageDraw.Draw(img)
    # faint scan lines inside the panel look
    for yy in range(0, H, 4):
        draw.line([(0, yy), (W, yy)], fill=(6, 17, 34))
    panel(draw, (14, 20, W - 14, H - 20), NAVY, outline=CYAN, width=4, r=28)
    # corner ticks
    for (cx, cy, sx, sy) in [(30, 36, 1, 1), (W - 30, 36, -1, 1), (30, H - 36, 1, -1), (W - 30, H - 36, -1, -1)]:
        draw.line([(cx, cy), (cx + 44 * sx, cy)], fill=CYAN, width=5)
        draw.line([(cx, cy), (cx, cy + 44 * sy)], fill=CYAN, width=5)
    f_title = font("Michroma-Regular.ttf", 92)
    f_hdr = font("Rajdhani-Bold.ttf", 34)
    f_small = font("Rajdhani-Medium.ttf", 22)
    f_name = font("Rajdhani-Bold.ttf", 34)
    f_tier = font("Rajdhani-SemiBold.ttf", 24)
    f_inc = font("Rajdhani-Bold.ttf", 28)
    f_btn = font("Rajdhani-Bold.ttf", 30)
    draw.text((58, 74), "UNITS", font=f_title, fill=WHITE)
    # close button
    draw.ellipse((W - 104, 70, W - 46, 128), fill=NAVY_MID, outline=CYAN, width=3)
    draw.line([(W - 90, 84), (W - 60, 114)], fill=WHITE, width=5)
    draw.line([(W - 60, 84), (W - 90, 114)], fill=WHITE, width=5)
    y = 196
    draw.line([(58, y), (W - 58, y)], fill=(30, 70, 118), width=2)
    draw.text((58, y + 14), "TOTAL 14", font=f_hdr, fill=WHITE)
    draw.text((290, y + 14), "SHOWN 12", font=f_hdr, fill=CYAN)
    inc = "+$1.9K/s"
    tw = draw.textlength(inc, font=f_hdr)
    draw.text((W - 58 - tw, y + 14), inc, font=f_hdr, fill=(120, 230, 140))
    draw.line([(58, y + 62), (W - 58, y + 62)], fill=(30, 70, 118), width=2)
    draw.text((58, y + 74), "Hidden units keep earning. Selling a duplicate never removes your last copy.", font=f_small, fill=MUTED)

    grid_top = y + 122
    gap = 22
    cw = (W - 58 * 2 - gap) // 2
    ch = (H - grid_top - 58 - gap) // 2
    for i, c in enumerate(picks):
        cx = 58 + (i % 2) * (cw + gap)
        cy = grid_top + (i // 2) * (ch + gap)
        col = TIER_COLOR[c["tier"]]
        panel(draw, (cx, cy, cx + cw, cy + ch), (9, 23, 46), outline=col, width=4, r=16)
        # preview area
        prev_h = int(ch * 0.57)
        panel(draw, (cx + 10, cy + 10, cx + cw - 10, cy + 10 + prev_h), (5, 15, 32), outline=(28, 60, 100), width=2, r=12)
        tile = Image.open(TILES / f"{c['id']}.png").convert("RGBA")
        size = prev_h - 8
        tile = tile.resize((size, size), Image.LANCZOS)
        img.paste(tile, (cx + (cw - size) // 2, cy + 14), tile)
        ty = cy + 10 + prev_h + 12
        draw.text((cx + 20, ty), c["name"], font=f_name, fill=WHITE)
        draw.text((cx + 20, ty + 42), c["tier"].upper(), font=f_tier, fill=col)
        # rank stars (3 filled, 2 dim, like a rank 3 unit)
        for s in range(5):
            sx = cx + 22 + s * 34
            sy = ty + 80
            draw.polygon([(sx + 13, sy), (sx + 17, sy + 10), (sx + 28, sy + 10), (sx + 19, sy + 17),
                          (sx + 22, sy + 28), (sx + 13, sy + 21), (sx + 4, sy + 28), (sx + 7, sy + 17),
                          (sx - 2, sy + 10), (sx + 9, sy + 10)],
                         fill=(242, 185, 59) if s < 3 else (60, 78, 104))
        draw.text((cx + cw - 20 - draw.textlength(f"+${c['income']:g}/s", font=f_inc), ty + 84),
                  f"+${c['income']:g}/s", font=f_inc, fill=(120, 230, 140))
        # HIDE button
        by = cy + ch - 78
        panel(draw, (cx + 18, by, cx + cw - 18, by + 56), NAVY_MID, outline=CYAN, width=3, r=12)
        label = "HIDE"
        draw.text((cx + (cw - draw.textlength(label, font=f_btn)) / 2, by + 10), label, font=f_btn, fill=WHITE)
        # SELL button (duplicate only, like the live panel)
        by2 = by - 66
        panel(draw, (cx + 18, by2, cx + cw - 18, by2 + 50), (52, 32, 70), outline=PURPLE, width=3, r=12)
        label = f"SELL  ${int(c['income'] * 40 * 0.25)}"
        draw.text((cx + (cw - draw.textlength(label, font=f_btn)) / 2, by2 + 8), label, font=f_btn, fill=WHITE)
    img.save(OUT / "units_panel_mock.png")
    print("wrote", (OUT / "units_panel_mock.png").relative_to(ROOT), img.size)


def main():
    cards = json.loads(DES.read_text(encoding="utf-8"))["cards"]
    OUT.mkdir(parents=True, exist_ok=True)
    contact_sheet(cards)
    units_panel(cards)


if __name__ == "__main__":
    main()
