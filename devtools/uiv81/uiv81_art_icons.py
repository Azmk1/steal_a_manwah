#!/usr/bin/env python3
"""uiv81_art_icons.py - the 24-icon set for UI panel art V81 (24 px grid, 2 px stroke, white PNG).

Part of the V81 panel art pass. Icons are saved as white PNGs so Roblox can tint them with
ImageColor3 (cyanSoft for normal, disabled slate for locked).
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from uiv81_art_core import SS, save_asset  # noqa: E402

# ---------------------------------------------------------------- icon builders (24 grid, 2 px stroke, white)
ICON_NAMES = [
    "pack",
    "units",
    "shop",
    "rebirth",
    "settings",
    "daily",
    "ranks",
    "close",
    "chevron",
    "lock",
    "check",
    "plus",
    "eye",
    "coin",
    "speed",
    "info",
    "star",
    "bag",
    "cardlist",
    "trails",
    "summon",
    "music",
    "effects",
    "ambience",
]


def _pt(x: float, y: float) -> tuple[int, int]:
    return int(round(x * SS)), int(round(y * SS))


def _line(d: ImageDraw.ImageDraw, pts, w: int = 4, fill=(255, 255, 255, 255)) -> None:
    p = [_pt(x, y) for x, y in pts]
    d.line(p, fill=fill, width=w, joint="curve")
    r = w // 2
    for x, y in p:
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill)


def _arc(d: ImageDraw.ImageDraw, box, start, end, w: int = 4, fill=(255, 255, 255, 255)) -> None:
    x0, y0, x1, y1 = [int(round(v * SS)) for v in box]
    d.arc([x0, y0, x1, y1], start=start, end=end, fill=fill, width=w)


def _circle(d: ImageDraw.ImageDraw, cx, cy, r, w=4, fill=(255, 255, 255, 255), outline=True) -> None:
    box = [int(round((cx - r) * SS)), int(round((cy - r) * SS)), int(round((cx + r) * SS)), int(round((cy + r) * SS))]
    if outline:
        d.ellipse(box, outline=fill, width=w)
    else:
        d.ellipse(box, fill=fill)


def _rect(d: ImageDraw.ImageDraw, x0, y0, x1, y1, r=2, w=4, fill=(255, 255, 255, 255)) -> None:
    d.rounded_rectangle([x0 * SS, y0 * SS, x1 * SS, y1 * SS], radius=r * SS, outline=fill, width=w)


def build_icon(name: str) -> Image.Image:
    img = Image.new("RGBA", (24 * SS, 24 * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    Wt = 4
    if name == "pack":
        _rect(d, 5, 7, 19, 20, 2)
        _line(d, [(5, 11), (19, 11)])
        _line(d, [(9, 7), (9, 4.5), (15, 4.5), (15, 7)])
        _line(d, [(12, 11), (12, 15)])
    elif name == "units":
        _rect(d, 4, 7, 14, 20, 2)
        _line(d, [(14, 5), (19, 5.5), (20, 10), (20, 17)])
        _line(d, [(8, 12), (10, 12)])
        _line(d, [(8, 16), (10, 16)])
    elif name == "shop":
        _line(d, [(4, 9), (20, 9)])
        _line(d, [(5, 9), (6.5, 4.5), (17.5, 4.5), (19, 9)])
        _rect(d, 6, 9, 18, 20, 2)
        _line(d, [(9, 13), (9, 16)])
        _line(d, [(15, 13), (15, 16)])
    elif name == "rebirth":
        _arc(d, (4.5, 4.5, 19.5, 19.5), 200, 340, Wt)
        _line(d, [(17.5, 3.5), (19.5, 7.5), (15.2, 8.6)])
        _arc(d, (4.5, 4.5, 19.5, 19.5), 20, 160, Wt)
        _line(d, [(6.5, 20.5), (4.5, 16.5), (8.8, 15.4)])
    elif name == "settings":
        for y, kx in ((6, 15), (12, 8), (18, 13)):
            _line(d, [(4, y), (20, y)], w=3)
            _circle(d, kx, y, 2.2, w=0, outline=False)
            _circle(d, kx, y, 2.2, w=4)
    elif name == "daily":
        _circle(d, 12, 12, 8, w=Wt)
        _circle(d, 12, 12, 3.2, w=Wt)
        _circle(d, 12, 12, 1.0, w=0, outline=False)
    elif name == "ranks":
        _line(d, [(7, 4.5), (17, 4.5)])
        _arc(d, (8, 4.5, 16, 14), 0, 180, Wt)
        _line(d, [(8, 6), (8, 9.5)] + [(8, 6)])
        _line(d, [(16, 6), (16, 9.5)])
        _arc(d, (5, 6, 10, 11), 90, 270, 3)
        _arc(d, (14, 6, 19, 11), 270, 90, 3)
        _line(d, [(12, 11.5), (12, 16)])
        _line(d, [(8, 19.5), (16, 19.5)])
        _line(d, [(10, 16), (14, 16)])
    elif name == "close":
        _line(d, [(6, 6), (18, 18)])
        _line(d, [(18, 6), (6, 18)])
    elif name == "chevron":
        _line(d, [(9.5, 5.5), (16, 12), (9.5, 18.5)])
    elif name == "lock":
        _rect(d, 5, 10.5, 19, 20, 2.5)
        _arc(d, (8, 3.5, 16, 13), 180, 360, Wt)
        _line(d, [(8, 9), (8, 11)])
        _line(d, [(16, 9), (16, 11)])
        _circle(d, 12, 15, 1.6, w=0, outline=False)
    elif name == "check":
        _line(d, [(5, 12.5), (10, 17.5), (19, 7)])
    elif name == "plus":
        _line(d, [(12, 5), (12, 19)])
        _line(d, [(5, 12), (19, 12)])
    elif name == "eye":
        _line(d, [(3, 12), (7, 8), (12, 6.8), (17, 8), (21, 12)])
        _line(d, [(3, 12), (7, 16), (12, 17.2), (17, 16), (21, 12)])
        _circle(d, 12, 12, 2.6, w=Wt)
    elif name == "coin":
        _circle(d, 12, 12, 8, w=Wt)
        _line(d, [(12, 7.5), (12, 16.5)], w=3)
        _arc(d, (9, 9, 15, 12.2), 200, 360, 3)
        _arc(d, (9, 12, 15, 15.2), 20, 180, 3)
    elif name == "speed":
        _line(d, [(13.5, 3.5), (6, 13.5), (11.5, 13.5), (10.5, 20.5), (18, 10.5), (12.5, 10.5), (13.5, 3.5)])
    elif name == "info":
        _circle(d, 12, 12, 8.5, w=Wt)
        _line(d, [(12, 11), (12, 16.5)])
        _circle(d, 12, 8.3, 1.1, w=0, outline=False)
    elif name == "star":
        pts = []
        for i in range(10):
            ang = math.radians(-90 + i * 36)
            rr = 8.5 if i % 2 == 0 else 3.8
            pts.append((12 + rr * math.cos(ang), 12 + rr * math.sin(ang)))
        _line(d, pts + [pts[0]], w=3)
    elif name == "bag":
        _rect(d, 5, 8, 19, 20, 3)
        _arc(d, (8, 3.5, 16, 12), 180, 360, Wt)
        _line(d, [(8, 8), (8, 10.5)])
        _line(d, [(16, 8), (16, 10.5)])
    elif name == "cardlist":
        _rect(d, 4, 4.5, 20, 19.5, 2.5)
        _line(d, [(8, 9), (16, 9)], w=3)
        _line(d, [(8, 12.5), (16, 12.5)], w=3)
        _line(d, [(8, 16), (13, 16)], w=3)
    elif name == "trails":
        _line(d, [(4, 8), (13, 8), (16, 6)], w=3)
        _line(d, [(7, 12), (17, 12)], w=3)
        _line(d, [(4, 16), (11, 16), (14, 18)], w=3)
    elif name == "summon":
        _line(d, [(12, 3.5), (13.6, 9.4), (19.5, 11), (13.6, 12.6), (12, 18.5), (10.4, 12.6), (4.5, 11), (10.4, 9.4), (12, 3.5)], w=3)
        _line(d, [(18.5, 16), (19.2, 18.5), (21.5, 19.2), (19.2, 20), (18.5, 22.4)], w=2)
    elif name == "music":
        _line(d, [(9, 17), (9, 6), (18, 4), (18, 15)])
        _line(d, [(9, 6), (18, 4)])
        _circle(d, 6.8, 17.4, 2.4, w=0, outline=False)
        _circle(d, 15.8, 15.4, 2.4, w=0, outline=False)
    elif name == "effects":
        _line(d, [(4, 9.5), (8, 9.5), (13, 5.5), (13, 18.5), (8, 14.5), (4, 14.5), (4, 9.5)])
        _arc(d, (12, 7.5, 18.5, 16.5), 300, 60, 3)
        _arc(d, (13, 4.5, 22.5, 19.5), 300, 60, 3)
    elif name == "ambience":
        _line(d, [(3.5, 9), (7, 9), (9, 5.5), (9.5, 4.5)], w=3)
        _line(d, [(9.5, 4.5), (11.5, 12), (13.5, 19.5), (15.5, 14), (17, 10.5), (20.5, 10.5)], w=3)
        _line(d, [(4.5, 15), (7.5, 15)], w=3)
    else:
        raise ValueError("unknown icon " + name)
    return img


def build_icons() -> None:
    for name in ICON_NAMES:
        save_asset(build_icon(name), name, (24, 24, 0))


