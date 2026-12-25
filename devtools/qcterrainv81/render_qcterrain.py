#!/usr/bin/env python3
"""render_qcterrain.py: software renders for the Ground and Terrain QC pass V81.

Reuses the terrain_v78 software renderer (terrain_v78/render_terrain.py) for geometry,
textures and lighting. No Roblox Studio is used: every image here is a software raster
render from the exported part dump and the terrain_v78/textures PNGs.

Outputs (promo/qcterrain_v81/):
  top_down_before.png, top_down_after.png
  zone_pN_before_20.png, zone_pN_after_20.png   (390 x 844, 20 studs from the lane seam)
  zone_pN_before_60.png, zone_pN_after_60.png   (390 x 844, 60 studs from the lane seam)
  contact_sheet_before_390x844.png, contact_sheet_after_390x844.png

Run from the repo root:
  python3 devtools/qcterrainv81/render_qcterrain.py --before /tmp/qct_before.json --after /tmp/qct_after.json
"""
import argparse
import importlib.util
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
BASE_PATH = REPO / "terrain_v78" / "render_terrain.py"
OUT_DIR = REPO / "promo" / "qcterrain_v81"
TEX_DIR = REPO / "terrain_v78" / "textures"

spec_loader = importlib.util.spec_from_file_location("render_terrain", BASE_PATH)
base = importlib.util.module_from_spec(spec_loader)
spec_loader.loader.exec_module(base)

SPEC = json.loads((REPO / "terrain_v78" / "terrain_spec.json").read_text(encoding="utf-8"))
ZONES = SPEC["zones"]
FONT = base.font
BG = (8, 12, 26)
CYAN = (60, 210, 235)
WHITE = (236, 240, 250)
SLATE = (150, 164, 190)
WARN = (255, 208, 80)


def overlay_label(im: Image.Image, lines: list[str], top: bool = True, warn: bool = True) -> Image.Image:
    """Draw a dark label bar at the top or bottom with the given lines."""
    im = im.convert("RGB")
    W, H = im.size
    d = ImageDraw.Draw(im, "RGBA")
    lh = 16
    h = 8 + lh * len(lines)
    y0 = 0 if top else H - h
    d.rectangle([0, y0, W, y0 + h], fill=(6, 10, 22, 214))
    d.rectangle([0, y0 if top else y0, W, y0 + (2 if top else 2)], fill=WARN if warn else CYAN)
    y = y0 + 5
    for i, line in enumerate(lines):
        f = FONT("Rajdhani-Medium.ttf", 13 if i > 0 else 14)
        col = WARN if (i == 0 and warn) else (WHITE if i == 0 else SLATE)
        d.text((8, y), line, font=f, fill=col)
        y += lh
    return im


def render_phone(parts, z, dist: int = 20, ss: int = 1) -> Image.Image:
    """390 x 844 shot from `dist` studs before the lane seam (z = gate - 190), looking along +z."""
    gz = z["gate_z"]
    seam = gz - 190.0
    # render_shot places the camera at gate_z' - 86 looking at gate_z' - 20; pick gate_z' so
    # the camera sits `dist` studs before the seam.
    fake = dict(z)
    fake["gate_z"] = seam + 86.0 - dist
    return base.render_shot(parts, fake, SPEC, W=390, H=844, ss=ss, fov=70.0)


def phone_label(im: Image.Image, z: dict, mode: str, dist: int) -> Image.Image:
    im = overlay_label(im, ["SOFTWARE RENDER - not Roblox Studio", f"{mode.upper()} | {z['id']} {z['name']} | {dist} studs from lane seam"], top=True)
    im = overlay_label(im, ["390 x 844 | FOV 70 | 30.1 px per stud at 20, 10.0 at 60 | Ground QC V81"], top=False, warn=False)
    return im


def make_contact_sheet(shots: dict, z: dict, mode: str) -> Image.Image:
    W, H = 390, 844
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, W, 46], fill=(14, 22, 46))
    d.text((8, 4), f"GROUND QC V81 - {mode.upper()} - PHONE 390 x 844", font=FONT("Rajdhani-Bold.ttf", 15), fill=WHITE)
    d.text((8, 24), "SOFTWARE RENDER - not Roblox Studio - 6 zones, 20 and 60 studs from seam", font=FONT("Rajdhani-Medium.ttf", 11), fill=WARN)
    # 2 columns (20 studs, 60 studs) x 6 rows (p1..p6); cell 187 x 124
    cw, ch = 187, 124
    gap = 6
    y = 54
    for z in ZONES:
        for ci, dist in enumerate((20, 60)):
            x = gap + ci * (cw + gap)
            thumb = shots[(z["id"], dist)].resize((cw, ch), Image.LANCZOS)
            im.paste(thumb, (x, y))
            d.rectangle([x, y, x + cw - 1, y + ch - 1], outline=base.hexc(z["accent"]), width=1)
            d.rectangle([x, y + ch - 16, x + cw, y + ch], fill=(6, 10, 22))
            d.text((x + 4, y + ch - 15), f"{z['id']} {z['name']} - {dist} studs", font=FONT("Rajdhani-Medium.ttf", 11), fill=WHITE)
        y += ch + gap
    d.text((gap, H - 16), "Ground and Terrain QC pass V81 - stage 1 before / after", font=FONT("Rajdhani-Medium.ttf", 10), fill=SLATE)
    return im


def top_label(im: Image.Image, mode: str) -> Image.Image:
    return overlay_label(im, ["SOFTWARE RENDER - not Roblox Studio", f"{mode.upper()} | top-down map | Ground and Terrain QC pass V81 stage 1"], top=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--before", required=True)
    ap.add_argument("--after", required=True)
    ap.add_argument("--only", default="all", choices=["all", "topdown", "shots", "sheets"])
    ap.add_argument("--ss", type=int, default=1)
    args = ap.parse_args()

    base.TEXLIB = base.TexLib(SPEC)
    base.OUT_DIR = OUT_DIR
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    need_shots = args.only in ("all", "shots", "sheets")
    dumps = {}
    if args.only in ("all", "topdown", "shots") or args.only == "sheets":
        dumps["before"] = [base.Part(d) for d in json.loads(Path(args.before).read_text(encoding="utf-8"))]
        dumps["after"] = [base.Part(d) for d in json.loads(Path(args.after).read_text(encoding="utf-8"))]
        print("parts before/after:", len(dumps["before"]), len(dumps["after"]))

    if args.only in ("all", "topdown"):
        for mode in ("before", "after"):
            top = base.render_topdown(dumps[mode], base.TEXLIB, SPEC)
            top = top_label(top, mode)
            top.save(OUT_DIR / f"top_down_{mode}.png", optimize=True)
            print(f"top_down_{mode}.png {top.size}")

    shots = {m: {} for m in ("before", "after")}
    if need_shots and args.only != "sheets":
        for mode in ("before", "after"):
            for z in ZONES:
                for dist in (20, 60):
                    im = render_phone(dumps[mode], z, dist=dist, ss=args.ss)
                    im = phone_label(im, z, mode, dist)
                    name = f"zone_{z['id']}_{mode}_{dist}.png"
                    im.save(OUT_DIR / name, optimize=True)
                    shots[mode][(z["id"], dist)] = im
                    print(name, im.size)

    if args.only in ("all", "sheets"):
        for mode in ("before", "after"):
            if not shots[mode]:
                for z in ZONES:
                    for dist in (20, 60):
                        shots[mode][(z["id"], dist)] = Image.open(OUT_DIR / f"zone_{z['id']}_{mode}_{dist}.png").convert("RGB")
            sheet = make_contact_sheet(shots[mode], None, mode)
            sheet.save(OUT_DIR / f"contact_sheet_{mode}_390x844.png", optimize=True)
            print(f"contact_sheet_{mode}_390x844.png {sheet.size}")

    stray = OUT_DIR / "top_down_full_layout.png"
    if stray.exists():
        stray.unlink()


if __name__ == "__main__":
    main()
