#!/usr/bin/env python3
"""Add plain-text zone titles to the zone renders and build promo/zones_v2/contact_sheet.png.

  python3 devtools/zonedetail/make_zone_sheet.py

Reads promo/zones_v2/p1.png .. p6.png plus devtools/zonedetail/zone_p1.json .. zone_p6.json.
Writes promo/zones_v2/titled_p1.png .. titled_p6.png, contact_sheet.png and report.txt.
Titles are plain DejaVu Sans text only: no cover art, logos or real-title images.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent.parent
ZONEDIR = ROOT / "devtools" / "zonedetail"
OUT = ROOT / "promo" / "zones_v2"
NAVY = (6, 18, 38)
PANEL = (10, 26, 52)
BORDER = (28, 70, 118)
WHITE = (244, 248, 255)
MUTED = (150, 176, 208)


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def font(size, bold=False):
    cands = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    ]
    for c in cands:
        if Path(c).exists():
            return ImageFont.truetype(c, size)
    return ImageFont.load_default()


def main():
    zones = []
    for z in range(1, 7):
        data = json.loads((ZONEDIR / f"zone_p{z}.json").read_text(encoding="utf-8"))
        zones.append(data)
        src = OUT / f"p{z}.png"
        img = Image.open(src).convert("RGB")
        d = ImageDraw.Draw(img)
        accent = hex_rgb(data["accent"])
        # Plain-text title block on the top-left, no art or logos.
        d.rectangle((0, 0, 430, 86), fill=NAVY)
        d.rectangle((0, 0, 8, 86), fill=accent)
        d.text((22, 10), f"ZONE {z} - {data['zoneName'].upper()}", font=font(20, True), fill=WHITE)
        d.text((22, 38), data["manhwa"], font=font(22, True), fill=accent)
        d.text((22, 66), f"{data['identity']}  |  accent {data['accent']}", font=font(12), fill=MUTED)
        img.save(OUT / f"titled_p{z}.png")

    # 3 x 2 contact sheet, 640 x 360 tiles, plain text labels.
    cell_w, cell_h, pad, head, foot = 640, 360, 18, 70, 74
    cols, rows = 3, 2
    W = pad + cols * (cell_w + pad)
    H = head + rows * (cell_h + foot + pad) + pad
    sheet = Image.new("RGB", (W, H), NAVY)
    d = ImageDraw.Draw(sheet)
    d.text((pad, 14), "ZONE DETAIL PASS 0.43.0 - six lanes from the same play camera", font=font(24, True), fill=WHITE)
    d.text((pad, 44), "Fixed layout, six accents unchanged, 6 repeat props + treatment + light per lane, 280-part budget",
           font=font(13), fill=MUTED)
    for i, data in enumerate(zones):
        cx = pad + (i % cols) * (cell_w + pad)
        cy = head + (i // cols) * (cell_h + foot + pad)
        accent = hex_rgb(data["accent"])
        d.rectangle((cx - 2, cy - 2, cx + cell_w + 2, cy + cell_h + foot + 2), fill=PANEL, outline=BORDER, width=2)
        tile = Image.open(OUT / f"p{i + 1}.png").convert("RGB").resize((cell_w, cell_h), Image.LANCZOS)
        sheet.paste(tile, (cx, cy))
        d.rectangle((cx, cy, cx + 44, cy + 44), fill=accent)
        d.text((cx + 12, cy + 10), f"p{i + 1}", font=font(16, True), fill=NAVY)
        d.text((cx + 8, cy + cell_h + 6), f"{data['zoneName']} - {data['identity']}", font=font(16, True), fill=WHITE)
        d.text((cx + 8, cy + cell_h + 30), data["manhwa"], font=font(14, True), fill=accent)
        d.text((cx + 8, cy + cell_h + 50),
               f"accent {data['accent']}  |  budget 280 parts", font=font(11), fill=MUTED)
    sheet.save(OUT / "contact_sheet.png")
    report = []
    report.append("ZONE DETAIL RENDERS 0.43.0 - mock renders from the real prop lists and lane coordinates")
    for data in zones:
        report.append(f"p{data['zone']}: {data['zoneName']} | {data['manhwa']} | identity: {data['identity']} | accent: {data['accent']} | light: {data['lightColor']}")
    report.append("g5 before/after: g5_before_390.png / g5_after_390.png / g5_before_scale.png / g5_after_scale.png")
    report.append("Not an in-engine screenshot (no Roblox Studio in the cloud chat).")
    (OUT / "report.txt").write_text("\n".join(report) + "\n", encoding="utf-8")
    print("wrote promo/zones_v2/contact_sheet.png", sheet.size)


if __name__ == "__main__":
    main()
