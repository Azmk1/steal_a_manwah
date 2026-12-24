#!/usr/bin/env python3
"""Compose the guardian review sheets into promo/guardians_v2/.

  python3 guardians/make_promo.py

Reads  guardians/designs.json, guardians/tiles/gN.png (390x390 contact tiles),
       guardians/tiles_scale/gN.png + guardians/tiles_scale/p1-09.png (fixed-camera scale tiles)
Writes promo/guardians_v2/gN_390.png            per-guardian 390x390 tile
       promo/guardians_v2/contact_sheet_390.png all six at 390x390 with labels
       promo/guardians_v2/scale_vs_unit.png     all six beside one unit (p1-09) at true scale
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
TILES = ROOT / "guardians" / "tiles"
SCALE_TILES = ROOT / "guardians" / "tiles_scale"
OUT = ROOT / "promo" / "guardians_v2"

NAVY = (6, 18, 38)
PANEL = (10, 26, 52)
BORDER = (28, 70, 118)
WHITE = (244, 248, 255)
MUTED = (150, 176, 208)


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def font(size, bold=False):
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf" if bold else
        "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    ]
    for c in candidates:
        if Path(c).exists():
            return ImageFont.truetype(c, size)
    return ImageFont.load_default()


def paste_tile(img, tile_path, x, y, size=390):
    tile = Image.open(tile_path).convert("RGBA").resize((size, size), Image.LANCZOS)
    img.paste(tile, (x, y), tile)


def contact_sheet(glist):
    OUT.mkdir(parents=True, exist_ok=True)
    cell, pad, head, foot = 390, 24, 74, 96
    cols, rows = 3, 2
    W = pad + cols * (cell + pad)
    H = head + rows * (cell + foot + pad) + pad
    img = Image.new("RGB", (W, H), NAVY)
    d = ImageDraw.Draw(img)
    d.text((pad, 20), "GUARDIAN SILHOUETTE PACK 0.41.0 - all six at 390x390", font=font(26, True), fill=WHITE)
    d.text((pad, head - 26), "Zone accent glow, huge shape, 1.9x to 2.4x unit height, 6000 triangle budget",
           font=font(15), fill=MUTED)
    f_name, f_small, f_tag = font(20, True), font(13), font(14, True)
    for i, g in enumerate(glist):
        cx = pad + (i % cols) * (cell + pad)
        cy = head + (i // cols) * (cell + foot + pad)
        accent = hex_rgb(g["accent"])
        d.rectangle((cx - 2, cy - 2, cx + cell + 2, cy + cell + foot + 2), fill=PANEL, outline=BORDER, width=2)
        paste_tile(img, TILES / f"{g['id']}.png", cx, cy, cell)
        d.rectangle((cx, cy, cx + 42, cy + 42), fill=accent)
        d.text((cx + 12, cy + 8), g["id"].upper(), font=f_tag, fill=NAVY)
        y = cy + cell + 8
        d.text((cx + 8, y), f"{g['name']}", font=f_name, fill=WHITE)
        d.text((cx + 8, y + 26), f"{g['pack']} - {g['manhwa']} - {g['heightStuds']:.2f} studs ({g['heightRatio']:.1f}x unit)",
               font=f_small, fill=MUTED)
        d.text((cx + 8, y + 46), f"{g['shapeLabel']}"[:74], font=f_small, fill=accent)
        d.text((cx + 8, y + 64), f"{g['animIds']['roar']} roar x{g['anims']['roarSpeed']} | chase x{g['anims']['chaseSpeed']}",
               font=f_small, fill=MUTED)
    img.save(OUT / "contact_sheet_390.png")
    print("wrote", (OUT / "contact_sheet_390.png").relative_to(ROOT), img.size)


def scale_sheet(glist):
    cell, pad, head, foot = 390, 20, 84, 92
    items = [{"id": "p1-09", "label": "UNIT p1-09", "sub": "5.46 studs - heavy frame", "color": "#F2B93B",
              "path": SCALE_TILES / "p1-09.png"}]
    for g in glist:
        items.append({"id": g["id"], "label": f"{g['id'].upper()} {g['name']}", "sub": f"{g['heightStuds']:.2f} studs ({g['heightRatio']:.1f}x unit)",
                      "color": g["accent"], "path": SCALE_TILES / f"{g['id']}.png"})
    W = pad + len(items) * (cell + pad)
    H = head + cell + foot + pad
    img = Image.new("RGB", (W, H), NAVY)
    d = ImageDraw.Draw(img)
    d.text((pad, 18), "GUARDIANS VS UNIT - true scale, one fixed camera, all at 390x390", font=font(26, True), fill=WHITE)
    d.text((pad, head - 28), "Same orthographic camera (18 stud span) for every tile; ground line at y = 0",
           font=font(15), fill=MUTED)
    f_name, f_small = font(18, True), font(13)
    for i, it in enumerate(items):
        cx = pad + i * (cell + pad)
        cy = head
        accent = hex_rgb(it["color"])
        d.rectangle((cx - 2, cy - 2, cx + cell + 2, cy + cell + foot + 2), fill=PANEL, outline=BORDER, width=2)
        paste_tile(img, it["path"], cx, cy, cell)
        # ground line inside the tile (camera span 18, target z 8.2 -> y=0 sits at the tile bottom edge)
        d.line([(cx, cy + cell - 1), (cx + cell, cy + cell - 1)], fill=(255, 255, 255), width=2)
        d.rectangle((cx, cy, cx + 40, cy + 40), fill=accent)
        d.text((cx + 10, cy + 9), it["id"].upper(), font=font(13, True), fill=NAVY)
        d.text((cx + 6, cy + cell + 8), it["label"], font=f_name, fill=WHITE)
        d.text((cx + 6, cy + cell + 34), it["sub"], font=f_small, fill=accent)
        d.text((cx + 6, cy + cell + 54), f"scale x{next((g['scale'] for g in glist if g['id'] == it['id']), 1)}", font=f_small, fill=MUTED)
    img.save(OUT / "scale_vs_unit.png")
    print("wrote", (OUT / "scale_vs_unit.png").relative_to(ROOT), img.size)


def main():
    glist = json.loads((ROOT / "guardians" / "designs.json").read_text(encoding="utf-8"))["guardians"]
    OUT.mkdir(parents=True, exist_ok=True)
    for g in glist:
        img = Image.open(TILES / f"{g['id']}.png").convert("RGBA")
        bg = Image.new("RGBA", img.size, PANEL + (255,))
        bg.alpha_composite(img)
        bg.convert("RGB").save(OUT / f"{g['id']}_390.png")
    contact_sheet(glist)
    scale_sheet(glist)


if __name__ == "__main__":
    main()
