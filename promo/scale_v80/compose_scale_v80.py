"""compose_scale_v80.py - captions and contact sheet for the 0.82.0 model scale renders.

Run from the repo root (needs Pillow):
    python3 promo/scale_v80/compose_scale_v80.py

Input : promo/scale_v80/raw/*.png (render_scale_v80.py)
Output: promo/scale_v80/<family>_before_after.png (5 files), kept_lineup_strip.png,
        contact_sheet.png
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
RAW = HERE / "raw"
FONTS = HERE.parent / "trailer" / "fonts"

W, H = 844, 390
PAD = 0
TITLE_H = 56
CAP_H = 52
STRIP_H = TITLE_H + H + CAP_H

BG = (9, 13, 24)
PANEL = (15, 21, 38)
LINE = (38, 52, 82)
TEXT = (232, 238, 248)
MUTED = (148, 162, 190)
BEFORE = (250, 178, 100)
AFTER = (96, 214, 242)


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


F_TITLE = font("Michroma-Regular.ttf", 19)
F_TAG = font("Rajdhani-SemiBold.ttf", 19)
F_CHIP = font("Rajdhani-Bold.ttf", 18)
F_CAP = font("Rajdhani-SemiBold.ttf", 20)
F_BIG = font("Michroma-Regular.ttf", 32)
F_SUB = font("Rajdhani-Medium.ttf", 21)
F_LIST = font("Rajdhani-SemiBold.ttf", 21)
F_SMALL = font("Rajdhani-Medium.ttf", 17)

FAMILIES = [
    {
        "key": "helper_stand",
        "title": "HELPER STAND  ·  stall + 3 helpers",
        "before": "stall 4.86 × 4.64 × 3.13  ·  helpers 4.60 / 5.00 / 5.15 tall, shoulders 2.25–2.90  ·  feet y −0.03",
        "after": "stall 7.78 × 7.42 × 5.01 (×1.6)  ·  helpers 5.46 tall, shoulders 2.67–3.09  ·  feet y 0",
    },
    {
        "key": "treadmill",
        "title": "TREADMILL  ·  card pack station",
        "before": "2.54 × 2.45 × 3.98  ·  console top 2.55 (R15 eyes ≈ 4.87)  ·  belt 1.74 wide",
        "after": "4.06 × 3.92 × 6.37 (×1.6)  ·  console top 4.08  ·  belt 2.78 wide  ·  feet y 0",
    },
    {
        "key": "rebirth_altar",
        "title": "REBIRTH ALTAR",
        "before": "6.00 × 5.37 × 6.00  ·  bowl rim 2.28  ·  core gem 3.60  ·  halo top 5.37",
        "after": "9.60 × 8.59 × 9.60 (×1.6)  ·  bowl rim 3.65  ·  core gem 5.76  ·  halo top 8.59",
    },
    {
        "key": "manhwa_stall",
        "title": "MANHWA STALL  ·  helper stand stall",
        "before": "4.86 × 4.64 × 3.13  ·  roof ridge 4.46, below R15 head 5.46  ·  counter top 1.29",
        "after": "7.78 × 7.42 × 5.01 (×1.6)  ·  roof ridge 7.14, 1.68 above R15 head  ·  counter top 2.06",
    },
    {
        "key": "bench",
        "title": "BENCH  ·  zone art, box proxy",
        "before": "3.60 × 1.97 × 1.30  ·  seat top 1.30  ·  backrest top 1.97  ·  (box proxy)",
        "after": "4.57 × 2.50 × 1.65 (×1.269)  ·  seat top 1.65  ·  backrest top 2.50  ·  12 placements",
    },
    {
        "key": "safe_zone",
        "title": "SAFE ZONE BENCH + BIN  ·  static parts (SectionsV78)",
        "before": "Bench2 3.40 × 1.50 × 1.15  ·  seat top 0.83 above floor  ·  Bin1 1.35 × 1.53 × 1.35",
        "after": "Bench2 5.67 × 2.50 × 1.92 (×1.667)  ·  seat top 1.38  ·  Bin1 2.16 × 2.44 × 2.16 (×1.6)",
    },
]

KEPT_LINES = [
    ("Upgrade board", "4.06 × 4.14 × 0.95", "sign board target 3–5  ·  keep"),
    ("Lamp post", "3.32 × 6.04 × 1.15", "lamp target 6–8  ·  keep"),
    ("Zone sign", "4.40 × 5.73 × 1.36", "above the 3–5 board range  ·  keep"),
    ("Crate stack", "2.46 × 2.78 × 2.43", "crate target 2–3  ·  keep"),
    ("R15 player", "3.95 × 5.46 × 1.16", "reference, beside every prop"),
]


def chip(draw, x, y, text, color):
    f = F_CHIP
    tw = draw.textlength(text, font=f)
    draw.rounded_rectangle((x, y, x + tw + 26, y + 30), radius=7, fill=(8, 12, 22))
    draw.rectangle((x, y + 6, x + 4, y + 24), fill=color)
    draw.text((x + 14, y + 3), text, font=f, fill=color)


def make_strip(fam):
    img = Image.new("RGB", (W * 2, STRIP_H), BG)
    d = ImageDraw.Draw(img)
    # title bar
    d.rectangle((0, 0, W * 2, TITLE_H), fill=PANEL)
    d.text((22, 16), fam["title"], font=F_TITLE, fill=TEXT)
    tag = "FIXED CAMERA  ·  R15 DUMMY 5.46 STUDS"
    d.text((W * 2 - 22 - d.textlength(tag, font=F_TAG), 17), tag, font=F_TAG, fill=MUTED)
    d.line((0, TITLE_H - 1, W * 2, TITLE_H - 1), fill=LINE)
    # frames
    before = Image.open(RAW / (fam["key"] + "_before.png")).convert("RGB")
    after = Image.open(RAW / (fam["key"] + "_after.png")).convert("RGB")
    img.paste(before, (0, TITLE_H))
    img.paste(after, (W, TITLE_H))
    chip(d, 16, TITLE_H + 14, "BEFORE · 0.81.0", BEFORE)
    chip(d, W + 16, TITLE_H + 14, "AFTER · 0.82.0", AFTER)
    d.line((W, TITLE_H, W, TITLE_H + H), fill=LINE, width=2)
    # caption bar
    y0 = TITLE_H + H
    d.rectangle((0, y0, W * 2, STRIP_H), fill=PANEL)
    d.line((0, y0, W * 2, y0), fill=LINE)
    d.rectangle((0, y0 + 1, W, y0 + 4), fill=(70, 50, 30))
    d.rectangle((W, y0 + 1, W * 2, y0 + 4), fill=(28, 70, 92))
    d.text((22, y0 + 16), fam["before"], font=F_CAP, fill=TEXT)
    d.text((W + 22, y0 + 16), fam["after"], font=F_CAP, fill=TEXT)
    d.line((W, y0, W, STRIP_H), fill=LINE, width=2)
    d.rectangle((0, 0, W * 2 - 1, STRIP_H - 1), outline=LINE)
    return img


def make_kept_strip():
    img = Image.new("RGB", (W * 2, STRIP_H), BG)
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, W * 2, TITLE_H), fill=PANEL)
    d.text((22, 16), "KEPT AS-IS  ·  inside target ranges (box proxy line-up)", font=F_TITLE, fill=TEXT)
    d.line((0, TITLE_H - 1, W * 2, TITLE_H - 1), fill=LINE)
    shot = Image.open(RAW / "kept_lineup.png").convert("RGB")
    img.paste(shot, (0, TITLE_H))
    chip(d, 16, TITLE_H + 14, "NO CHANGE · 0.81.0 = 0.82.0", AFTER)
    d.line((W, TITLE_H, W, TITLE_H + H), fill=LINE, width=2)
    d.rectangle((W + 1, TITLE_H + 1, W * 2 - 1, TITLE_H + H - 1), fill=PANEL)
    d.text((W + 26, TITLE_H + 20), "KEPT PROPS  ·  keep decision", font=F_TAG, fill=AFTER)
    y = TITLE_H + 58
    for name, size, why in KEPT_LINES:
        d.text((W + 26, y), name, font=F_LIST, fill=TEXT)
        d.text((W + 236, y), size, font=F_LIST, fill=AFTER)
        d.text((W + 468, y), why, font=F_SMALL, fill=MUTED)
        y += 34
    d.text((W + 26, y + 10), "Not rendered: buried card packs (3.06 tall, feet −1.61),", font=F_SMALL, fill=MUTED)
    d.text((W + 26, y + 32), "trees 12.07–22.32, landmarks 13.05–25.94, units 55, guardians 6.", font=F_SMALL, fill=MUTED)
    y0 = TITLE_H + H
    d.rectangle((0, y0, W * 2, STRIP_H), fill=PANEL)
    d.line((0, y0, W * 2, y0), fill=LINE)
    d.text((22, y0 + 16), "upgrade board 4.14 tall  ·  lamp 6.04  ·  zone sign 5.73  ·  crate 2.78  ·  R15 5.46", font=F_CAP, fill=TEXT)
    d.rectangle((0, 0, W * 2 - 1, STRIP_H - 1), outline=LINE)
    return img


def main():
    strips = []
    for fam in FAMILIES:
        strip = make_strip(fam)
        strip.save(HERE / (fam["key"] + "_before_after.png"))
        strips.append(strip)
        print("wrote %s_before_after.png" % fam["key"])
    kept = make_kept_strip()
    kept.save(HERE / "kept_lineup_strip.png")
    strips.append(kept)
    print("wrote kept_lineup_strip.png")

    head_h, foot_h = 104, 46
    sheet = Image.new("RGB", (W * 2, head_h + STRIP_H * len(strips) + foot_h), BG)
    d = ImageDraw.Draw(sheet)
    d.text((28, 24), "MODEL SCALE PASS  ·  0.82.0", font=F_BIG, fill=TEXT)
    sub = "Box-proxy renders from the part tables and static parts in Place1.rbxl (0.81.0)  ·  fixed orthographic camera per pair  ·  standard R15 dummy (5.4572 studs) beside every prop"
    d.text((28, 68), sub, font=F_SUB, fill=MUTED)
    d.line((0, head_h - 1, W * 2, head_h - 1), fill=LINE)
    y = head_h
    for strip in strips:
        sheet.paste(strip, (0, y))
        y += STRIP_H
    foot = "Before = 0.81.0 sizes (scan_scale_v80.luau). After = ScaleV80.luau targets. Zone-art bench, zone sign and crate stack are box proxies; all other shapes are the model part tables or the saved parts. Not a Studio screenshot."
    d.rectangle((0, y, W * 2, y + foot_h), fill=PANEL)
    d.line((0, y, W * 2, y), fill=LINE)
    d.text((28, y + 12), foot, font=F_SMALL, fill=MUTED)
    sheet.save(HERE / "contact_sheet.png")
    print("wrote contact_sheet.png (%dx%d)" % sheet.size)


if __name__ == "__main__":
    main()
