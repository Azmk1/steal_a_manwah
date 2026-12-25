#!/usr/bin/env python3
"""render_uitxt_v80.py - render the UI text V80 mockup set for Steal a Manhwa Pack.

DESIGN AND MOCKUP ONLY. This script does not read or write Place1.rbxl and does not publish.
It draws 11 screens on a 390x844 design canvas with Montserrat Medium / SemiBold (two weights
of the Roblox built-in Montserrat family), saves each screen at 390x844 and at 360x780
(UIScale 360/390 = 0.9231, so the 13 px minimum design label draws at 12.0 real px), builds
two contact sheets, and writes fit_report.txt + text_inventory.txt.

Run from repo root:  python3 promo/uitxt_v80/render_uitxt_v80.py
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from PIL import Image, ImageDraw, ImageFont  # noqa: E402

import core_v80 as core  # noqa: E402
from core_v80 import C, ROLES, W, H, SS, S, rgba, fmt_num, fmt_money, fmt_rate, fmt_mult, fmt_pct, fmt_clock  # noqa: E402
from screens_v80 import SCREEN_FUNCS  # noqa: E402

OUT = HERE
MIN_TAP = 44
MIN_DESIGN = 13  # 13 * 360/390 = 12.0 real px
SCALE_360 = 360.0 / 390.0


def contact_sheet(images, names, path: Path, cell_w: int, cell_h: int, cols: int = 4, pad: int = 14, caption_h: int = 26):
    rows = (len(images) + cols - 1) // cols
    sheet_w = cols * cell_w + (cols + 1) * pad
    sheet_h = rows * (cell_h + caption_h) + (rows + 1) * pad
    sheet = Image.new("RGB", (sheet_w, sheet_h), core.hexrgb("#040e1e"))
    d = ImageDraw.Draw(sheet)
    f = ImageFont.truetype(str(HERE / "fonts" / "Montserrat-SemiBold.ttf"), 13)
    for i, (img, name) in enumerate(zip(images, names)):
        col, row = i % cols, i // cols
        x = pad + col * (cell_w + pad)
        y = pad + row * (cell_h + caption_h + pad)
        thumb = img.resize((cell_w, cell_h), Image.LANCZOS)
        sheet.paste(thumb, (x, y))
        d.rectangle([x - 1, y - 1, x + cell_w, y + cell_h], outline=core.rgba(C["cyan"], 0.35), width=1)
        d.text((x + 2, y + cell_h + 5), name.replace("_", " "), font=f, fill=core.rgba(C["text"], 1))
    sheet.save(path)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    all_texts = []
    all_taps = []
    images_390 = []
    names = []
    lines = []
    fails = 0
    for fn in SCREEN_FUNCS:
        sc = fn()
        full = sc.save(OUT, save_360=True)
        images_390.append(full)
        names.append(sc.name)
        bad = [t for t in sc.texts if not t["fit"]]
        small_tap = [t for t in sc.taps if t["w"] < MIN_TAP or t["h"] < MIN_TAP]
        min_size = min((t["size"] for t in sc.texts), default=0)
        lines.append(f"[{sc.name}] texts={len(sc.texts)} fit_fail={len(bad)} taps={len(sc.taps)} tap_fail={len(small_tap)} min_role_px={min_size}")
        for t in bad:
            fails += 1
            lines.append(f"  FIT FAIL role={t['role']} size={t['size']} lines={t['lines']} need_h={t['need_h']:.1f} box={t['box']} widest={t['widest']:.1f}: {t['text']!r}")
        for t in small_tap:
            fails += 1
            lines.append(f"  TAP FAIL {t['name']} {t['w']}x{t['h']}")
        if min_size < MIN_DESIGN:
            fails += 1
            lines.append(f"  SIZE FAIL min role {min_size} < {MIN_DESIGN}")
        all_texts.extend(sc.texts)
        all_taps.extend(sc.taps)

    contact_sheet(images_390, names, OUT / "contact_sheet_390x844.png", 195, 422)
    imgs_360 = [Image.open(OUT / f"{n}_360x780.png").convert("RGB") for n in names]
    contact_sheet(imgs_360, names, OUT / "contact_sheet_360x780.png", 180, 390)

    # text inventory: every drawn string with role, size, design box, fit
    inv = ["screen\trole\tpx_390\tpx_360_at_scale\tbox_x\tbox_y\tbox_w\tbox_h\tlines\tfit\ttext"]
    for t in all_texts:
        shown = (t["text"].upper() if t["upper"] else t["text"]).replace("\n", "\\n")
        inv.append(f"{t['screen']}\t{t['role']}\t{t['size']}\t{t['size'] * SCALE_360:.2f}\t{t['box'][0]:.0f}\t{t['box'][1]:.0f}\t{t['box'][2]:.0f}\t{t['box'][3]:.0f}\t{t['lines']}\t{'ok' if t['fit'] else 'FAIL'}\t{shown}")
    (OUT / "text_inventory.txt").write_text("\n".join(inv) + "\n")

    roles_used = sorted({t["role"] for t in all_texts})
    header = [
        "UI TEXT V80 fit report (Montserrat Medium/SemiBold, 390x844 design canvas)",
        f"screens={len(names)} drawn_texts={len(all_texts)} taps={len(all_taps)} fit_failures={fails}",
        f"roles={roles_used} min design px={MIN_DESIGN} -> {MIN_DESIGN * SCALE_360:.2f} real px at 360x780",
        f"min tap target={MIN_TAP}px; 360 copies are a 0.9231 resample of the 390 canvas",
        "",
    ]
    (OUT / "fit_report.txt").write_text("\n".join(header + lines) + "\n")
    print("\n".join(header + lines))
    return 1 if fails else 0


if __name__ == "__main__":
    raise SystemExit(main())
