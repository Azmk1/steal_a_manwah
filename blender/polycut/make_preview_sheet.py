#!/usr/bin/env python3
"""Compose one before/after preview card in the house reference-sheet style.

  python3 blender/polycut/make_preview_sheet.py \
      --id p4-09 --name "True Beauty" --kind unit \
      --before-dir <views_before> --after-dir <views_after> \
      --before-tris 17084 --after-tris 2950 \
      --out blender/polycut/previews/<id>_before_after.png

Layout: plain dark house background (#0A1120), header with id, name and kind badge,
then two rows (BEFORE / AFTER) and three columns (FRONT, 3/4, SIDE) rendered from the
built .blend by refsheets/refsheet_views.py (same orthographic scale and ground line).
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
FONT_DIR = REPO / "refsheets" / "fonts"

BG = "#0A1120"
PANEL = "#111C30"
PANEL_EDGE = "#263C5E"
TEXT = "#F2F6FC"
SOFT = "#D5E2F4"
MUTED = "#9DB1CC"
CYAN = "#35D6FF"
GREEN = "#5AD98C"
RED = "#FF6474"

TILE_W, TILE_H = 336, 420
VIEWS = [("front", "FRONT"), ("three_quarter", "3/4"), ("side", "SIDE")]


def font(weight: str, size: int) -> ImageFont.FreeTypeFont:
    names = {
        "regular": "Poppins-Regular.ttf",
        "semi": "Poppins-SemiBold.ttf",
        "bold": "Poppins-Bold.ttf",
        "xbold": "Poppins-ExtraBold.ttf",
    }
    path = FONT_DIR / names.get(weight, "Poppins-Regular.ttf")
    try:
        return ImageFont.truetype(str(path), size)
    except Exception:
        return ImageFont.load_default()


def paste_view(canvas: Image.Image, path: Path, x: int, y: int) -> None:
    if not path.exists():
        raise FileNotFoundError(f"missing view {path}")
    with Image.open(path) as im:
        rgba = im.convert("RGBA")
        bg = Image.new("RGBA", rgba.size, BG)
        bg.alpha_composite(rgba)
        canvas.paste(bg.convert("RGB").resize((TILE_W, TILE_H), Image.LANCZOS), (x, y))


def compose(char_id: str, name: str, kind: str, before_dir: Path, after_dir: Path,
            before_tris: int, after_tris: int, out_path: Path) -> Path:
    pad = 24
    gap = 12
    header_h = 92
    row_label_h = 30
    width = pad * 2 + TILE_W * 3 + gap * 2
    height = header_h + pad + (row_label_h + TILE_H + gap) * 2 + pad
    canvas = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(canvas)
    accent = CYAN if kind == "unit" else GREEN
    badge = "R15 UNIT" if kind == "unit" else "R15 GUARDIAN"
    # header band
    d.rectangle((0, 0, width, 4), fill=accent)
    d.text((pad, 18), char_id, font=font("xbold", 28), fill=TEXT)
    id_w = d.textlength(char_id, font=font("xbold", 28))
    d.text((pad + id_w + 14, 26), name, font=font("semi", 18), fill=SOFT)
    bw = d.textlength(badge, font=font("bold", 11)) + 20
    d.rounded_rectangle((width - pad - bw, 20, width - pad, 44), radius=6, fill=PANEL,
                        outline=PANEL_EDGE, width=1)
    d.text((width - pad - bw / 2, 32), badge, font=font("bold", 11), fill=accent, anchor="mm")
    saved = before_tris - after_tris
    pct = 100.0 * saved / max(before_tris, 1)
    pct_col = GREEN if after_tris <= 3000 else RED
    d.text((pad, 58),
           f"Triangles  {before_tris:,}  ->  {after_tris:,}   (saved {saved:,}, -{pct:.1f}%)"
           f"   budget 3,000: {'PASS' if after_tris <= 3000 else 'OVER'}",
           font=font("semi", 13), fill=pct_col)

    settings = [("before", "BEFORE", before_dir, before_tris, MUTED),
                ("after", "AFTER", after_dir, after_tris, accent)]
    for r, (row, label, vdir, tris, col) in enumerate(settings):
        y0 = header_h + pad + r * (row_label_h + TILE_H + gap)
        d.text((pad, y0 + 2), f"{label}   {tris:,} triangles", font=font("bold", 13), fill=col)
        for c, (key, vlabel) in enumerate(VIEWS):
            x = pad + c * (TILE_W + gap)
            y = y0 + row_label_h
            paste_view(canvas, vdir / f"{char_id}_{key}.png", x, y)
            d.rectangle((x, y, x + TILE_W - 1, y + TILE_H - 1), outline=PANEL_EDGE, width=1)
            d.text((x + 8, y + 8), vlabel, font=font("bold", 11), fill=SOFT)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, "PNG", optimize=True)
    return out_path


def main() -> None:
    ap = argparse.ArgumentParser(description="Compose a before/after polycut preview card")
    ap.add_argument("--id", required=True)
    ap.add_argument("--name", required=True)
    ap.add_argument("--kind", choices=["unit", "guardian"], required=True)
    ap.add_argument("--before-dir", required=True)
    ap.add_argument("--after-dir", required=True)
    ap.add_argument("--before-tris", type=int, required=True)
    ap.add_argument("--after-tris", type=int, required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    p = compose(args.id, args.name, args.kind, Path(args.before_dir), Path(args.after_dir),
                args.before_tris, args.after_tris, Path(args.out))
    print(f"PREVIEW_OK {p}")


if __name__ == "__main__":
    main()
