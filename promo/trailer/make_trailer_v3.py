#!/usr/bin/env python3
"""Compose the v3 30 s, 1920x1080, 30 fps trailer for Steal a Manhwa Pack.

  python3 promo/trailer/make_trailer_v3.py --frames 45,165,375   # preview PNGs -> _preview_v3/
  python3 promo/trailer/make_trailer_v3.py --start 0 --end 225   # render frames to _frames_v3/
  python3 promo/trailer/make_trailer_v3.py --encode              # frames + audio -> out/manhwa_pack_trailer_1080p.mp4

Art sources: promo/trailer/stills/ (real Blender renders of the low-poly models),
promo/trailer/assets/game_icon_512.png, promo/set2/thumb_c_coin_army_1920x1080.png.
All words are drawn with promo/trailer/fonts/Michroma-Regular.ttf and Rajdhani-*.ttf.
promo/gui/*.png are not used: old AI mockups with garbled text and real cover-like art.
"""
import argparse
import math
import random
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
W, H, FPS, TOTAL = 1920, 1080, 30, 900
DUR = 30.0

NAVY = (5, 20, 40)
NAVY2 = (10, 25, 50)
CYAN = (0, 212, 255)
BLUE = (30, 144, 255)
GOLD = (255, 210, 74)
RED = (255, 59, 92)
WHITE = (255, 255, 255)

HEAD = "Michroma-Regular.ttf"
BOLD = "Rajdhani-Bold.ttf"
SEMI = "Rajdhani-SemiBold.ttf"
MED = "Rajdhani-Medium.ttf"

CUTS = [0.0, 4.0, 8.0, 11.0, 14.0, 17.5, 22.0, 27.0]
BURST_T = 14.6
LINK = "roblox.com/games/135232626548054"


def font(name, size):
    return ImageFont.truetype(str(HERE / "fonts" / name), size)


def clamp(x, lo=0.0, hi=1.0):
    return max(lo, min(hi, x))


def lerp(a, b, t):
    return a + (b - a) * t


def ease_out(t):
    t = clamp(t)
    return 1 - (1 - t) ** 3


def ease_in(t):
    t = clamp(t)
    return t ** 3


def ease_io(t):
    t = clamp(t)
    return 3 * t * t - 2 * t * t * t


def ease_back(t, s=1.7):
    t = clamp(t)
    return 1 + (s + 1) * (t - 1) ** 3 + s * (t - 1) ** 2


# ---------------------------------------------------------------- image helpers
def vgrad(stops, w=W, h=H):
    ys = np.linspace(0, 1, h)
    arr = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        arr[:, :, c] = np.interp(ys, [s[0] for s in stops], [s[1][c] for s in stops])[:, None]
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).convert("RGBA")


_glow_cache = {}


def radial_glow(color, radius, power=2.0):
    key = (color, radius, power)
    if key in _glow_cache:
        return _glow_cache[key]
    r = int(radius)
    y, x = np.mgrid[-r:r, -r:r].astype(np.float32)
    d = np.sqrt(x * x + y * y) / r
    a = np.clip(1 - d, 0, 1) ** power
    arr = np.zeros((2 * r, 2 * r, 4), dtype=np.uint8)
    arr[:, :, 0], arr[:, :, 1], arr[:, :, 2] = color
    arr[:, :, 3] = (a * 255).astype(np.uint8)
    im = Image.fromarray(arr, "RGBA")
    _glow_cache[key] = im
    return im


def paste_glow(dst, color, cx, cy, radius, alpha=1.0, power=2.0):
    if alpha <= 0.004:
        return
    g = radial_glow(color, radius, power)
    if alpha < 0.999:
        g = g.copy()
        g.putalpha(g.getchannel("A").point(lambda v: int(v * alpha)))
    dst.alpha_composite(g, (int(cx - radius), int(cy - radius)))


def composite_alpha(dst, src, x, y, alpha=1.0):
    if alpha <= 0.004:
        return
    if alpha < 0.999:
        src = src.copy()
        src.putalpha(src.getchannel("A").point(lambda v: int(v * alpha)))
    dst.alpha_composite(src, (int(x), int(y)))


_sprite_cache = {}


def make_text_sprite(text, font_file, size, fill, glow=None, glow_radius=16, glow_gain=1.0,
                     stroke=0, stroke_fill=(0, 0, 0), max_width=None, tracking=0):
    key = (text, font_file, size, fill, glow, glow_radius, glow_gain, stroke, stroke_fill, max_width, tracking)
    if key in _sprite_cache:
        return _sprite_cache[key]
    f = font(font_file, size)
    pad = int(glow_radius * 3 + stroke + 12)
    tmp = Image.new("L", (10, 10))
    td = ImageDraw.Draw(tmp)
    if tracking:
        widths = [td.textlength(ch, font=f) for ch in text]
        tw = int(sum(widths) + tracking * (len(text) - 1))
    else:
        widths = None
        tw = int(td.textlength(text, font=f))
    if max_width is not None and tw > max_width:
        new_size = max(8, int(size * max_width / tw))
        return make_text_sprite(text, font_file, new_size, fill, glow, glow_radius, glow_gain, stroke, stroke_fill, max_width, tracking)
    asc, desc = f.getmetrics()
    th = asc + desc
    w, h = tw + 2 * pad, th + 2 * pad

    def draw_text(d, x0, y0, sfill, sw=0):
        if tracking:
            x = x0
            for ch, cw in zip(text, widths):
                d.text((x, y0), ch, font=f, fill=sfill, stroke_width=sw, stroke_fill=sfill)
                x += cw + tracking
        else:
            d.text((x0, y0), text, font=f, fill=sfill, stroke_width=sw, stroke_fill=sfill)

    mask = Image.new("L", (w, h), 0)
    draw_text(ImageDraw.Draw(mask), pad, pad, 255, stroke)
    crs = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if glow is not None:
        gm = mask.filter(ImageFilter.GaussianBlur(glow_radius))
        if glow_gain != 1.0:
            gm = gm.point(lambda v: min(255, int(v * glow_gain)))
        gcol = Image.new("RGBA", (w, h), tuple(glow) + (0,))
        gcol.putalpha(gm)
        crs.alpha_composite(gcol)
        crs.alpha_composite(gcol)
    if stroke:
        sm = Image.new("L", (w, h), 0)
        draw_text(ImageDraw.Draw(sm), pad, pad, 255, stroke)
        scol = Image.new("RGBA", (w, h), tuple(stroke_fill) + (0,))
        scol.putalpha(sm)
        crs.alpha_composite(scol)
    fm = Image.new("L", (w, h), 0)
    draw_text(ImageDraw.Draw(fm), pad, pad, 255, 0)
    fcol = Image.new("RGBA", (w, h), tuple(fill) + (0,))
    fcol.putalpha(fm)
    crs.alpha_composite(fcol)
    _sprite_cache[key] = crs
    return crs


def paste_sprite(dst, sprite, cx, cy, scale=1.0, angle=0.0, alpha=1.0, anchor="center"):
    if alpha <= 0.004 or scale <= 0.01:
        return
    s = sprite
    if abs(scale - 1.0) > 0.002:
        nw, nh = max(1, int(s.width * scale)), max(1, int(s.height * scale))
        s = s.resize((nw, nh), Image.LANCZOS)
    if abs(angle) > 0.05:
        s = s.rotate(angle, resample=Image.BICUBIC, expand=True)
    if anchor == "center":
        x, y = cx - s.width / 2, cy - s.height / 2
    elif anchor == "bottom":
        x, y = cx - s.width / 2, cy - s.height
    elif anchor == "left":
        x, y = cx, cy - s.height / 2
    elif anchor == "right":
        x, y = cx - s.width, cy - s.height / 2
    else:
        x, y = cx, cy
    composite_alpha(dst, s, x, y, alpha)


def paste_scaled(dst, img, cx, cy, height, alpha=1.0, angle=0.0, anchor="bottom"):
    """Paste an RGBA cutout at a target pixel height. anchor: 'bottom' = bottom-centre at cy, 'center' = centre at cy."""
    if alpha <= 0.004 or height < 2:
        return
    sc = height / img.height
    s = img.resize((max(1, int(img.width * sc)), max(1, int(height))), Image.LANCZOS)
    if abs(angle) > 0.05:
        s = s.rotate(angle, resample=Image.BICUBIC, expand=True)
    if anchor == "bottom":
        x, y = cx - s.width / 2, cy - s.height
    else:
        x, y = cx - s.width / 2, cy - s.height / 2
    composite_alpha(dst, s, x, y, alpha)


_still_cache = {}


def load_still(name):
    if name not in _still_cache:
        p = HERE / "stills" / (name + ".png")
        im = Image.open(p).convert("RGBA")
        bbox = im.getbbox()
        if bbox:
            x0, y0, x1, y1 = bbox
            im = im.crop((max(0, x0 - 8), max(0, y0 - 8), min(im.width, x1 + 8), min(im.height, y1 + 8)))
        _still_cache[name] = im
    return _still_cache[name]


def tint_sprite(im, factor, alpha=1.0, tint=None):
    """Darken (and optionally colour-tint) a cutout, used for the guardian silhouette."""
    r, g, b, a = im.split()
    r = r.point(lambda v: int(v * factor))
    g = g.point(lambda v: int(v * factor))
    b = b.point(lambda v: int(v * factor))
    if tint is not None:
        r = Image.blend(r, Image.new("L", im.size, tint[0]), 0.35)
        g = Image.blend(g, Image.new("L", im.size, tint[1]), 0.35)
        b = Image.blend(b, Image.new("L", im.size, tint[2]), 0.35)
    if alpha < 0.999:
        a = a.point(lambda v: int(v * alpha))
    return Image.merge("RGBA", (r, g, b, a))


def rounded_mask(w, h, r):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], radius=r, fill=255)
    return m


def flash(img, a, color=(255, 255, 255)):
    if a <= 0.004:
        return
    ov = Image.new("RGBA", (W, H), tuple(color) + (int(255 * clamp(a)),))
    img.alpha_composite(ov)


def speed_lines(dst, seed, n, cx, cy, inner, color=(255, 255, 255), alpha=0.45, width=4, length=300):
    rnd = random.Random(seed)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for _ in range(n):
        ang = rnd.uniform(0, 2 * math.pi)
        r0 = rnd.uniform(inner, 1300)
        ln = rnd.uniform(length * 0.4, length)
        x0, y0 = cx + math.cos(ang) * r0, cy + math.sin(ang) * (r0 * 0.6)
        x1, y1 = cx + math.cos(ang) * (r0 + ln), cy + math.sin(ang) * ((r0 + ln) * 0.6)
        d.line([(x0, y0), (x1, y1)], fill=tuple(color) + (int(255 * alpha),), width=width)
    dst.alpha_composite(ov)


VIGNETTE = None


def make_vignette(strength=0.5):
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    dx = (x - W / 2) / (W / 2)
    dy = (y - H / 2) / (H / 2)
    v = np.clip((dx * dx + dy * dy) * 0.55, 0, 1) * strength
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    arr[:, :, 3] = (v * 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


CACHE = {}


def heading_style(size, glow=CYAN, glow_gain=1.05, stroke=5, stroke_fill=(2, 14, 30)):
    return dict(glow=glow, glow_radius=16, glow_gain=glow_gain, stroke=stroke, stroke_fill=stroke_fill)


# ---------------------------------------------------------------- shared backgrounds
def build_hook_bg():
    im = vgrad([(0.0, (2, 7, 18)), (0.5, (5, 15, 34)), (0.56, (17, 26, 46)), (1.0, (4, 10, 20))])
    d = ImageDraw.Draw(im)
    for i in range(-12, 13):
        d.line([(960 + i * 70, 605), (960 + i * 260, 1080)], fill=(30, 44, 70, 255), width=3)
    for j in range(10):
        y = 605 + int(475 * (j / 9.0) ** 1.7)
        d.line([(0, y), (W, y)], fill=(30, 44, 70, 255), width=3 if j < 6 else 4)
    rnd = random.Random(42)
    cracks = []
    cx, cy = 960, 760
    for b in range(12):
        ang = b * 2 * math.pi / 12 + rnd.uniform(-0.25, 0.25)
        x, y = cx + rnd.uniform(-20, 20), cy + rnd.uniform(-10, 10)
        pts = [(x, y)]
        for s in range(rnd.randint(6, 10)):
            ln = rnd.uniform(45, 110) * (1.0 - 0.05 * s)
            ang += rnd.uniform(-0.55, 0.55)
            x += math.cos(ang) * ln
            y += math.sin(ang) * ln * 0.55
            pts.append((x, y))
            if rnd.random() < 0.3:
                a2 = ang + rnd.choice([-1, 1]) * rnd.uniform(0.5, 1.0)
                bx, by = x, y
                bp = [(x, y)]
                for _ in range(rnd.randint(2, 4)):
                    bx += math.cos(a2) * ln * 0.6
                    by += math.sin(a2) * ln * 0.33
                    bp.append((bx, by))
                cracks.append(bp)
        cracks.append(pts)
    base = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(base)
    for pts in cracks:
        bd.line(pts, fill=(2, 4, 10, 255), width=7, joint="curve")
    return im, cracks, base


def build_red_lane_bg():
    im = vgrad([(0.0, (18, 5, 12)), (0.5, (54, 12, 28)), (0.56, (44, 10, 22)), (1.0, (14, 4, 10))])
    d = ImageDraw.Draw(im)
    vp = (960, 430)
    for i in range(-8, 9):
        d.line([(vp[0] + i * 36, vp[1]), (vp[0] + i * 330, 1080)], fill=(120, 34, 58, 255), width=4)
    for j in range(9):
        y = vp[1] + int(660 * (j / 8.0) ** 1.8)
        d.line([(0, y), (W, y)], fill=(110, 30, 52, 255), width=3)
    for side in (-1, 1):
        for k in range(5):
            x0 = 40 + k * 90 if side < 0 else W - 130 - k * 90
            d.rectangle([x0, 150 - k * 22, x0 + 74, 640], fill=(24, 7, 15, 255))
    return im


def build_purple_lane_bg():
    im = vgrad([(0.0, (8, 6, 26)), (0.38, (22, 14, 58)), (0.40, (60, 44, 120)), (1.0, (26, 18, 62))])
    d = ImageDraw.Draw(im)
    vp = (960, 392)
    d.polygon([(vp[0] - 130, vp[1]), (vp[0] + 130, vp[1]), (W + 500, H), (-500, H)], fill=(86, 62, 168, 255))
    d.polygon([(vp[0] - 16, vp[1]), (vp[0] + 16, vp[1]), (int(W * 0.56), H), (int(W * 0.44), H)], fill=(104, 80, 196, 255))
    cols = [(206, 178, 255), (128, 92, 224), (176, 48, 80), (48, 166, 132), (72, 142, 236), (255, 162, 70)]
    for side in (-1, 1):
        for k in range(6):
            y0 = 80 + k * 88
            x_in = vp[0] + side * (140 + k * 150)
            x_out = -10 if side < 0 else W + 10
            col = cols[(k + (0 if side < 0 else 3)) % 6]
            d.polygon([(x_in, y0), (x_out, y0 - 40 if side < 0 else y0 + 20), (x_out, y0 + 92), (x_in, y0 + 74)],
                      fill=tuple(int(c * 0.5) for c in col) + (255,))
            d.line([(x_in, y0), (x_out, y0 - 40 if side < 0 else y0 + 20)], fill=(0, 212, 255, 200), width=4)
    for side in (-1, 1):
        d.line([(vp[0] + side * 130, vp[1]), (vp[0] + side * 1460, H)], fill=(0, 212, 255, 230), width=10)
    return im


def _clouds(d):
    for cx, cy, s in ((300, 130, 1.0), (700, 80, 0.7), (1300, 120, 0.9), (1720, 70, 0.65)):
        for dx, dy, r in ((-70, 0, 60), (0, -24, 78), (80, 0, 62), (20, 16, 70), (-30, 16, 64)):
            d.ellipse([cx + (dx - r) * s, cy + (dy - r) * s * 0.7, cx + (dx + r) * s, cy + (dy + r) * s * 0.7], fill=(242, 250, 255, 235))


def build_safe_bg():
    im = vgrad([(0.0, (78, 172, 255)), (0.30, (166, 222, 255)), (0.31, (166, 222, 255))])
    d = ImageDraw.Draw(im)
    _clouds(d)
    d.rectangle([0, 300, W, 520], fill=(12, 28, 58, 255))
    d.rectangle([0, 500, W, 520], fill=(0, 212, 255, 255))
    for x in range(0, W, 320):
        d.rectangle([x + 110, 340, x + 230, 470], fill=(8, 20, 44, 255), outline=(34, 70, 122, 255), width=4)
    d.rectangle([0, 520, W, H], fill=(92, 192, 80, 255))
    d.rectangle([0, 520, W, 560], fill=(124, 216, 102, 255))
    d.polygon([(820, 560), (1100, 560), (1560, H), (360, H)], fill=(215, 222, 236, 255))
    for k in range(1, 7):
        y = 560 + int(520 * (k / 7.0) ** 1.25)
        d.line([(360 - k * 65, y), (1560 + k * 65, y)], fill=(176, 186, 206, 255), width=5)
    d.line([(960, 560), (960, H)], fill=(176, 186, 206, 255), width=5)
    for side in (-1, 1):
        d.line([(960 + side * 140, 560), (960 + side * 600, H)], fill=(176, 186, 206, 255), width=5)
    d.line([(820, 560), (360, H)], fill=(0, 212, 255, 255), width=8)
    d.line([(1100, 560), (1560, H)], fill=(0, 212, 255, 255), width=8)
    for x, s in ((140, 1.0), (1780, 0.9), (250, 0.6)):
        d.rectangle([x - 14 * s, 520 - 70 * s, x + 14 * s, 560], fill=(120, 78, 46, 255))
        d.ellipse([x - 70 * s, 520 - 190 * s, x + 70 * s, 520 - 50 * s], fill=(64, 172, 70, 255))
        d.ellipse([x - 48 * s, 520 - 180 * s, x + 28 * s, 520 - 108 * s], fill=(96, 208, 96, 255))
    return im


def build_plot_bg():
    im = vgrad([(0.0, (78, 172, 255)), (0.30, (182, 230, 255)), (0.31, (182, 230, 255))])
    d = ImageDraw.Draw(im)
    _clouds(d)
    d.rectangle([0, 338, W, 560], fill=(12, 28, 58, 255))
    d.rectangle([0, 540, W, 560], fill=(0, 212, 255, 255))
    d.rectangle([0, 334, W, 338], fill=(244, 248, 255, 255))
    for x in range(0, W, 360):
        d.rectangle([x + 130, 380, x + 250, 512], fill=(8, 20, 44, 255), outline=(34, 70, 122, 255), width=4)
    d.rectangle([0, 560, W, H], fill=(92, 192, 80, 255))
    d.rectangle([0, 560, W, 596], fill=(124, 216, 102, 255))
    d.ellipse([360, 640, 1560, 1080], fill=(214, 221, 236, 255))
    for rr, col in ((500, (176, 186, 206)), (360, (176, 180, 206)), (240, (190, 200, 218))):
        d.ellipse([960 - rr, 860 - rr * 0.36, 960 + rr, 860 + rr * 0.36], outline=col, width=5)
    for a in range(0, 360, 30):
        ar = math.radians(a)
        d.line([(960 + math.cos(ar) * 240, 860 + math.sin(ar) * 86), (960 + math.cos(ar) * 600, 860 + math.sin(ar) * 216)],
               fill=(176, 186, 206, 255), width=4)
    return im


def build_end_bg():
    im = vgrad([(0.0, (3, 12, 30)), (0.5, (8, 26, 54)), (1.0, (3, 10, 26))])
    d = ImageDraw.Draw(im)
    for y in range(40, H, 60):
        for x in range(40, W, 60):
            d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(30, 80, 130, 130))
    return im


def caption_pill(img, text, cx, cy, size=46, pad_x=38, pad_y=18, fill=(5, 20, 40, 210), line=(0, 212, 255, 220),
                 color=(232, 250, 255), glow=None, alpha=1.0):
    if alpha <= 0.004:
        return
    sp = make_text_sprite(text, SEMI, size, color, glow=glow, glow_radius=6, glow_gain=0.7, tracking=1)
    tw = int(sp.width - (16 * 3 + 12) * 2) if False else None
    f = font(SEMI, size)
    tmp = ImageDraw.Draw(Image.new("L", (10, 10)))
    tw = int(tmp.textlength(text, font=f) + (len(text) - 1))
    bw, bh = tw + pad_x * 2, size + pad_y * 2
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov, "RGBA")
    box = [cx - bw // 2, cy - bh // 2, cx + bw // 2, cy + bh // 2]
    od.rounded_rectangle(box, radius=bh // 2, fill=tuple(fill[:3]) + (int(fill[3] * alpha),),
                         outline=tuple(line[:3]) + (int(line[3] * alpha),), width=3)
    img.alpha_composite(ov)
    paste_sprite(img, sp, cx, cy, alpha=alpha)


# ---------------------------------------------------------------- shot 1: 0.0-4.0 STEAL A PACK
def draw_s1(t):
    if "s1" not in CACHE:
        bg, cracks, base = build_hook_bg()
        CACHE["s1"] = (bg, cracks, base)
        CACHE["g6_dark"] = tint_sprite(load_still("g6_run"), 0.42, 0.9, tint=(90, 10, 20))
    bg, cracks, base = CACHE["s1"]
    lt = t
    img = bg.copy()
    pulse = 0.55 + 0.35 * math.sin(2 * math.pi * 0.9 * lt)
    grow = clamp(lt / 1.6)

    # guardian wakes in the dark behind the pack and closes in
    wake = clamp((lt - 0.15) / 1.8)
    g_h = lerp(700, 880, ease_io(wake))
    g_y = lerp(720, 900, ease_io(wake))
    gx = 960 + math.sin(lt * 1.3) * 10
    paste_glow(img, (255, 40, 70), gx, g_y - g_h * 0.55, 460, 0.18 + 0.34 * wake, 2.0)
    paste_scaled(img, CACHE["g6_dark"], gx, g_y, g_h, alpha=0.25 + 0.65 * wake, angle=math.sin(lt * 1.3) * 1.2)
    # two red eyes
    ey = g_y - g_h * 0.70
    for sx in (-34, 34):
        paste_glow(img, (255, 50, 80), gx + sx, ey, 46, 0.55 + 0.4 * wake * (0.6 + 0.4 * math.sin(lt * 5)))
        ImageDraw.Draw(img, "RGBA").ellipse([gx + sx - 9, ey - 5, gx + sx + 9, ey + 5], fill=(255, 90, 110, int(230 * wake)))

    # glowing cracks revealed outward
    glow_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sharp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd, sd = ImageDraw.Draw(glow_layer), ImageDraw.Draw(sharp)
    for pts in cracks:
        n = max(1, int(len(pts) * clamp(grow * 1.3 - 0.1)))
        seg = pts[:n + 1]
        if len(seg) >= 2:
            gd.line(seg, fill=(0, 212, 255, int(190 * (0.55 + 0.45 * pulse))), width=5, joint="curve")
            sd.line(seg, fill=(160, 242, 255, int(215 * (0.6 + 0.4 * pulse))), width=2, joint="curve")
    img.alpha_composite(glow_layer.filter(ImageFilter.GaussianBlur(7)))
    img.alpha_composite(sharp)

    paste_glow(img, (0, 190, 255), 960, 770, 560, 0.46 + 0.28 * pulse, 2.2)
    paste_glow(img, (120, 235, 255), 960, 720, 250, 0.5 + 0.35 * pulse, 2.0)

    # rotating rays
    rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    rnd = random.Random(9)
    for i in range(14):
        ang = i * 2 * math.pi / 14 + lt * 0.35 + rnd.uniform(-0.1, 0.1)
        ln = 520 + 120 * math.sin(lt * 2.2 + i)
        w = 0.06
        p1 = (960 + math.cos(ang - w) * ln, 700 + math.sin(ang - w) * ln * 0.75)
        p2 = (960 + math.cos(ang + w) * ln, 700 + math.sin(ang + w) * ln * 0.75)
        rd.polygon([(960, 700), p1, p2], fill=(0, 212, 255, int(34 * (0.5 + 0.5 * pulse))))
    img.alpha_composite(rays.filter(ImageFilter.GaussianBlur(10)))

    pack = load_still("pack_p6")
    shake_amt = 0.6 + 3.0 * clamp((lt - 1.8) / 2.0)
    jx = math.sin(lt * 21.0) * shake_amt
    jy = math.cos(lt * 17.0) * shake_amt * 0.5
    rise = 10 * math.sin(2 * math.pi * 0.5 * lt) * clamp(lt / 1.5)
    ang = -8 + math.sin(lt * 3.1) * 1.8 + jx * 0.5
    paste_scaled(img, pack, 960 + jx, 720 + rise + jy, 350, angle=ang, anchor="center")
    # embers
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    rnd = random.Random(5)
    for i in range(34):
        bx = rnd.uniform(300, 1620)
        sp = rnd.uniform(40, 120)
        by = 820 - ((lt * sp + rnd.uniform(0, 900)) % 760)
        r = rnd.uniform(1.5, 4.0)
        a = int(190 * (0.4 + 0.6 * abs(math.sin(lt * 2 + i))))
        od.ellipse([bx - r, by - r, bx + r, by + r], fill=(140, 240, 255, a))
    img.alpha_composite(ov)

    sp = make_text_sprite("STEAL A PACK", HEAD, 152, WHITE, max_width=1640, **heading_style(152))
    ts = lt - 0.35
    if ts > 0:
        sc = lerp(1.55, 1.0, ease_out(ts / 0.3))
        paste_sprite(img, sp, 960, 210, scale=sc, alpha=clamp(ts / 0.1))
        bw = 820 * ease_out((ts - 0.12) / 0.5)
        if bw > 0:
            paste_glow(img, CYAN, 960, 322, 300, 0.5 * clamp(ts / 0.3), 2.0)
            ImageDraw.Draw(img, "RGBA").rounded_rectangle([960 - bw / 2, 314, 960 + bw / 2, 324], radius=5, fill=CYAN + (235,))
    ts2 = lt - 1.3
    if ts2 > 0:
        sub = make_text_sprite("SIX ZONES. ONE BURIED PACK EACH.", SEMI, 52, (226, 248, 255), glow=None, tracking=4)
        paste_sprite(img, sub, 960, 392 + (1 - ease_out(ts2 / 0.35)) * 18, alpha=clamp(ts2 / 0.3))
    return img


# ---------------------------------------------------------------- shot 2: 4.0-8.0 PULL + RUN
def draw_s2(t):
    if "s2" not in CACHE:
        CACHE["s2"] = build_red_lane_bg()
        CACHE["g6_r"] = tint_sprite(load_still("g6_run"), 0.85, 1.0, tint=(120, 20, 40))
    img = CACHE["s2"].copy()
    lt = t - 4.0
    alarm = 0.5 + 0.5 * math.sin(2 * math.pi * 1.5 * lt)
    paste_glow(img, (255, 30, 60), 960, 540, 1150, 0.24 + 0.26 * alarm, 1.6)
    gx, gy = 1340, 430
    for k in range(4):
        rt = (lt * 1.5 + k * 0.25) % 1.0
        r = 80 + rt * 420
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(ov).ellipse([gx - r, gy - r * 0.8, gx + r, gy + r * 0.8], outline=(255, 60, 90, int(150 * (1 - rt))), width=5)
        img.alpha_composite(ov)

    # alarm chevrons after RUN
    rs0 = lt - 2.5
    if rs0 > 0:
        chev = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        cd = ImageDraw.Draw(chev)
        for i in range(6):
            ph = ((rs0 * 1.6 + i / 6.0) % 1.0)
            x = 120 + ph * 360
            a = int(170 * (1 - ph) * clamp(rs0 / 0.2))
            cd.polygon([(x, 370), (x + 46, 370), (x + 96, 420), (x + 46, 470), (x, 470), (x + 50, 420)], fill=(255, 50, 80, a))
            cd.polygon([(W - x, 370), (W - x - 46, 370), (W - x - 96, 420), (W - x - 46, 470), (W - x, 470), (W - x - 50, 420)], fill=(255, 50, 80, a))
        img.alpha_composite(chev)

    # guardian wakes on the right
    wake = ease_out(lt / 1.3)
    gx2 = 1340 + (1 - wake) * 300
    g_base = 1015
    g_h = 800 * (0.92 + 0.08 * wake)
    paste_glow(img, (255, 40, 80), gx2, 610, 500, 0.32 + 0.34 * alarm, 2.0)
    paste_scaled(img, load_still("g6_run"), gx2 + math.sin(lt * 2.4) * 6, g_base, g_h, angle=math.sin(lt * 2.4) * 1.2)

    # hero pulls the pack
    hx, h_base = 560, 1015
    pull = ease_io((lt - 0.35) / 2.5)
    lean = -4 - 8 * pull + math.sin(lt * 16) * 0.8 * (1 - clamp((lt - 2.85) / 0.2))
    paste_glow(img, (0, 200, 255), hx + 190, 560, 300, 0.32 + 0.25 * pull, 2.0)
    paste_scaled(img, load_still("p6-09_run"), hx, h_base, 700, angle=lean)

    pack = load_still("pack_p6")
    cx = lerp(730, 800, pull)
    cy = lerp(780, 490, pull)
    sh = (1 - pull) * 2.0 + (0.5 if lt > 2.85 else 0.0)
    cy += math.sin(lt * 24) * sh * 3
    paste_scaled(img, pack, cx, cy, 330, angle=-16 + 10 * pull + math.sin(lt * 3) * 2, anchor="center")
    if lt > 0.35:
        rr = 168
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        bbox = [cx - rr, cy - rr, cx + rr, cy + rr]
        od.arc(bbox, -90, 270, fill=(0, 60, 90, 220), width=16)
        p = ease_io((lt - 0.35) / 2.5)
        od.arc(bbox, -90, -90 + 360 * p, fill=(0, 212, 255, 255), width=16)
        od.arc(bbox, -90, -90 + 360 * p, fill=(200, 250, 255, 255), width=6)
        img.alpha_composite(ov)

    # PULL prompt chip near the card before the pull finishes
    if lt < 2.65:
        caption_pill(img, "P U L L", cx, cy + 230, size=44, pad_x=30, pad_y=12, fill=(5, 20, 40, 220), line=(0, 212, 255, 235),
                     alpha=clamp((lt - 0.2) / 0.25))
    caption_pill(img, "Hold PULL for 2.5 seconds", 960, 1022, size=44, alpha=clamp((lt - 0.25) / 0.3))

    sp = make_text_sprite("RUN", HEAD, 330, WHITE, max_width=760, **heading_style(330, glow=(255, 20, 60), glow_gain=1.25, stroke=8, stroke_fill=(120, 4, 24)))
    if lt > 2.5:
        rs = lt - 2.5
        sc = lerp(1.7, 1.0, ease_out(rs / 0.22)) * (1.0 + 0.025 * math.sin(2 * math.pi * 3.0 * (t - 6.5)))
        k = clamp(1 - rs / 0.5)
        jx = math.sin(t * 47) * 8 * k
        jy = math.cos(t * 39) * 6 * k
        paste_sprite(img, sp, 640 + jx, 185 + jy, scale=sc, angle=-4, alpha=clamp(rs / 0.08))
    edges = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ed = ImageDraw.Draw(edges)
    a = int(90 * alarm)
    ed.rectangle([0, 0, 26, H], fill=(255, 40, 70, a))
    ed.rectangle([W - 26, 0, W, H], fill=(255, 40, 70, a))
    img.alpha_composite(edges)
    return img


# ---------------------------------------------------------------- shot 3: 8.0-11.0 CARRY IT HOME
def draw_s3(t):
    if "s3p" not in CACHE:
        CACHE["s3p"] = build_purple_lane_bg()
        CACHE["s3s"] = build_safe_bg()
    lt = t - 8.0
    if t < 10.5:
        img = CACHE["s3p"].copy()
        vp = (960, 392)
        paste_glow(img, (140, 190, 255), vp[0], vp[1], 420, 0.55, 2.0)
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for k in range(14):
            ph = (k / 14.0 + (lt * 2.2) % (1 / 14.0)) % 1.0
            y0 = vp[1] + (H - vp[1]) * (ph ** 2.0)
            y1 = vp[1] + (H - vp[1]) * ((ph + 0.035) ** 2.0)
            w0 = 2 + 22 * ph
            od.polygon([(vp[0] - w0, y0), (vp[0] + w0, y0), (vp[0] + 2 * w0, y1), (vp[0] - 2 * w0, y1)], fill=(220, 235, 255, int(210 * (0.3 + 0.7 * ph))))
            for side in (-1, 1):
                x_g = vp[0] + side * (130 + (ph ** 0.9) * 1330)
                x_g2 = vp[0] + side * (130 + ((ph + 0.035) ** 0.9) * 1330)
                y0g = vp[1] + (H - vp[1]) * (ph ** 1.9)
                y1g = vp[1] + (H - vp[1]) * ((ph + 0.035) ** 1.9)
                od.line([(x_g, y0g), (x_g2, y1g)], fill=(0, 212, 255, int(220 * (0.3 + 0.7 * ph))), width=max(2, int(16 * ph)))
        img.alpha_composite(ov)
        speed_lines(img, 100 + int(lt * 10) % 5, 24, vp[0], vp[1] + 140, 430, color=(190, 240, 255), alpha=0.36, width=4, length=300)
        # guardian behind, closing in
        bob = math.sin(lt * 2 * math.pi * 2.6)
        gx, gb = 1210, 950 + bob * 14
        paste_glow(img, (255, 40, 80), gx, gb - 330, 400, 0.42, 2.0)
        paste_scaled(img, load_still("g6_run"), gx, gb, 580, alpha=0.97, angle=-4 + bob * 1.5)
        # hero in the lead, slowed by the carried card
        hbob = math.sin(lt * 2 * math.pi * 2.3 + 1.0)
        hx, hb = 800, 1020 + hbob * 13
        paste_glow(img, (0, 212, 255), hx, hb - 300, 360, 0.42, 2.0)
        paste_scaled(img, load_still("p6-09_run"), hx, hb, 650, angle=-9 + hbob * 1.3)
        # carried card
        paste_glow(img, (255, 226, 140), hx + 150, 640 + hbob * 6, 190, 0.38, 2.0)
        paste_scaled(img, load_still("pack_p6"), hx + 165, 640 + hbob * 6, 220, angle=-16 + math.sin(lt * 9) * 3, anchor="center")
        # dust puffs
        rnd = random.Random(int(t * 30))
        dog = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        dd = ImageDraw.Draw(dog)
        for i in range(10):
            px = 520 + rnd.uniform(-20, 60) - (i * 22)
            py = 940 + rnd.uniform(-30, 60)
            r = rnd.uniform(10, 30)
            dd.ellipse([px - r, py - r, px + r, py + r], fill=(230, 235, 250, 46))
        img.alpha_composite(dog.filter(ImageFilter.GaussianBlur(6)))
        # carrying slows you down: speed chip
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov, "RGBA")
        od.rounded_rectangle([110, 900, 560, 1016], radius=26, fill=(5, 20, 40, 218), outline=(0, 212, 255, 230), width=3)
        od.rounded_rectangle([142, 958, 528, 978], radius=10, fill=(10, 34, 62, 255))
        od.rounded_rectangle([142, 958, 142 + int(386 * 0.34), 978], radius=10, fill=(255, 70, 90, 255))
        img.alpha_composite(ov)
        paste_sprite(img, make_text_sprite("SPEED", SEMI, 34, (200, 240, 255), tracking=3), 148, 928, anchor="left")
        paste_sprite(img, make_text_sprite("CARRYING: SLOWER", BOLD, 36, (255, 190, 90), glow=(255, 70, 90), glow_radius=5, glow_gain=0.6, tracking=2), 512, 928, anchor="right" if False else "center")
        sp = make_text_sprite("BRING IT HOME", HEAD, 148, WHITE, max_width=1660, **heading_style(148))
        ts = lt - 0.12
        if ts > 0:
            paste_sprite(img, sp, 960, 205, scale=lerp(1.45, 1.0, ease_out(ts / 0.26)), alpha=clamp(ts / 0.1))
        ts2 = lt - 0.5
        if ts2 > 0:
            sub = make_text_sprite("CARRYING THE CARD SLOWS YOU DOWN.", SEMI, 48, (226, 248, 255), glow=None, tracking=3)
            paste_sprite(img, sub, 960, 318 + (1 - ease_out(ts2 / 0.3)) * 14, alpha=clamp(ts2 / 0.25))
        edges = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ed = ImageDraw.Draw(edges)
        a = int(70 + 50 * math.sin(2 * math.pi * 2.0 * lt))
        ed.rectangle([0, 0, 20, H], fill=(255, 40, 70, a))
        ed.rectangle([W - 20, 0, W, H], fill=(255, 40, 70, a))
        img.alpha_composite(edges)
        return img
    # safe zone reached (10.5-11.0)
    lt2 = t - 10.5
    img = CACHE["s3s"].copy()
    paste_glow(img, (255, 246, 190), 1640, 90, 420, 0.75, 2.0)
    bx = 470
    pulse = 0.75 + 0.25 * math.sin(t * 14.0)
    paste_glow(img, (0, 212, 255), bx, 760, 300, 0.45 * pulse, 2.0)
    bar = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bar)
    bd.rectangle([bx - 9, 520, bx + 9, 1080], fill=(0, 212, 255, int(235 * pulse)))
    bd.rectangle([bx - 3, 520, bx + 3, 1080], fill=(230, 252, 255, int(230 * pulse)))
    img.alpha_composite(bar.filter(ImageFilter.GaussianBlur(1.5)))
    paste_scaled(img, load_still("g6_run"), 250 - 16 * clamp(lt2 * 3), 1040 + math.sin(lt2 * 2 * math.pi * 2.2) * 4, 520, alpha=0.94, angle=-6 + math.sin(lt2 * 20) * 1.6)
    hx = lerp(1300, 1010, ease_out(lt2 / 0.5))
    paste_glow(img, (255, 255, 255), hx, 600, 330, 0.35, 2.0)
    paste_scaled(img, load_still("p6-09_run"), hx, 1010 + math.sin(t * 2 * math.pi * 2.8) * 10, 640, angle=-7)
    paste_glow(img, (255, 226, 140), hx + 150, 640, 180, 0.4, 2.0)
    paste_scaled(img, load_still("pack_p6"), hx + 155, 645, 215, angle=-14, anchor="center")
    sp = make_text_sprite("SAFE ZONE", HEAD, 132, WHITE, max_width=1600, **heading_style(132, stroke_fill=(4, 22, 46)))
    paste_sprite(img, sp, 960, 190, alpha=clamp(lt2 / 0.08))
    return img


# ---------------------------------------------------------------- shot 4: 11.0-14.0 TAP YOUR PLOT
def _hatch_ring(img, cx, ground_y, t, alpha=1.0, front_only=False):
    paste_glow(img, (0, 212, 255), cx, ground_y, 420, 0.42 * alpha, 2.0)
    ring = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    if not front_only:
        rd.ellipse([cx - 300, ground_y - 108, cx + 300, ground_y + 108], outline=(0, 212, 255, int(255 * alpha)), width=10)
        rd.ellipse([cx - 250, ground_y - 90, cx + 250, ground_y + 90], outline=(150, 240, 255, int(190 * alpha)), width=4)
    if front_only:
        rd.arc([cx - 300, ground_y - 108, cx + 300, ground_y + 108], 0, 180, fill=(0, 212, 255, int(255 * alpha)), width=10)
        rd.arc([cx - 250, ground_y - 90, cx + 250, ground_y + 90], 0, 180, fill=(150, 240, 255, int(190 * alpha)), width=4)
        img.alpha_composite(ring)
        return
    for a in range(0, 360, 45):
        ar = math.radians(a + t * 40)
        rd.ellipse([cx + math.cos(ar) * 300 - 9, ground_y + math.sin(ar) * 108 - 9, cx + math.cos(ar) * 300 + 9, ground_y + math.sin(ar) * 108 + 9],
                   fill=(255, 255, 255, int(235 * alpha)))
    img.alpha_composite(ring)


def draw_s4(t):
    if "s4" not in CACHE:
        CACHE["s4"] = build_plot_bg()
    img = CACHE["s4"].copy()
    lt = t - 11.0
    cx, ground_y = 960, 860
    _hatch_ring(img, cx, ground_y, t)
    # tap ripples on the ground at 11.3 and 11.9
    for tap_t in (0.3, 0.9):
        rt = lt - tap_t
        if 0 <= rt < 0.6:
            ph = rt / 0.6
            r = 60 + ph * 420
            a = int(230 * (1 - ph))
            ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            ImageDraw.Draw(ov).ellipse([cx - r, ground_y - r * 0.36, cx + r, ground_y + r * 0.36], outline=(200, 250, 255, a), width=8)
            img.alpha_composite(ov)

    # card floats and shakes
    float_y = 560 - 34 * ease_out(clamp(lt / 1.2)) - 14 * math.sin(lt * 3.2)
    build = clamp((lt - 1.0) / 2.0)
    shake = 1.0 + 8.5 * build ** 2
    jx = math.sin(lt * 41) * shake
    jy = math.cos(lt * 33) * shake * 0.6
    paste_glow(img, (0, 212, 255), cx, float_y, 380, 0.40 + 0.35 * build, 2.0)
    paste_glow(img, (255, 255, 255), cx, float_y, 190, 0.18 + 0.55 * build, 2.0)
    # light leaking from the top seam
    beams = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(beams)
    rnd = random.Random(31)
    for i in range(10):
        ang = i * 2 * math.pi / 10 + rnd.uniform(-0.2, 0.2)
        ln = (140 + 430 * build) * rnd.uniform(0.7, 1.1)
        w = 0.06 + 0.06 * build
        p1 = (cx + math.cos(ang - w) * ln, float_y - 110 + math.sin(ang - w) * ln * 0.8)
        p2 = (cx + math.cos(ang + w) * ln, float_y - 110 + math.sin(ang + w) * ln * 0.8)
        bd.polygon([(cx, float_y - 110), p1, p2], fill=(190, 248, 255, int(120 * build)))
    img.alpha_composite(beams.filter(ImageFilter.GaussianBlur(8)))
    # shadow on the pad
    paste_glow(img, (0, 0, 0), cx, ground_y - 6, 220, 0.42, 2.0)
    pack = load_still("pack_p6")
    paste_scaled(img, pack, cx + jx, float_y + jy, 400, angle=-6 + math.sin(lt * 7) * (1.5 + 5 * build), anchor="center")
    # bright seam glow across the top of the card
    seam = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(seam)
    sd.rectangle([cx - 112 + jx, float_y - 196 + jy, cx + 112 + jx, float_y - 186 + jy], fill=(235, 253, 255, int(240 * build)))
    img.alpha_composite(seam.filter(ImageFilter.GaussianBlur(3)))
    img.alpha_composite(seam)

    sp = make_text_sprite("TAP YOUR PLOT", HEAD, 146, WHITE, max_width=1680, **heading_style(146, stroke_fill=(4, 22, 46)))
    ts = lt - 0.1
    if ts > 0:
        paste_sprite(img, sp, 960, 150, scale=lerp(1.4, 1.0, ease_out(ts / 0.25)), alpha=clamp(ts / 0.1))
    ts2 = lt - 0.35
    if ts2 > 0:
        sub = make_text_sprite("PLACE THE CARD. THE HATCH STARTS.", SEMI, 48, (226, 248, 255), glow=None, tracking=3)
        paste_sprite(img, sub, 960, 262 + (1 - ease_out(ts2 / 0.3)) * 14, alpha=clamp(ts2 / 0.25))
    caption_pill(img, "TAP", cx, 1012, size=46, pad_x=44, pad_y=14, alpha=clamp((lt - 0.2) / 0.2) * clamp((13.2 - t) / 0.3))
    return img


# ---------------------------------------------------------------- shot 5: 14.0-17.5 HATCH BURST
ZONE_CONFETTI = [(72, 142, 236), (128, 92, 224), (48, 166, 132), (255, 162, 70), (206, 178, 255), (176, 48, 80), CYAN, GOLD]


def draw_s5(t):
    if "s4" not in CACHE:
        CACHE["s4"] = build_plot_bg()
    img = CACHE["s4"].copy()
    lt = t - 14.0
    bt = t - BURST_T
    cx, ground_y = 960, 860
    _hatch_ring(img, cx, ground_y, t)
    pack = load_still("pack_p6")

    if bt < 0:
        # final wind-up: card floats, shakes hard, seam rips open
        build = clamp(lt / 0.6)
        shake = 3.0 + 12.0 * build ** 1.5
        jx = math.sin(lt * 60) * shake
        jy = math.cos(lt * 47) * shake * 0.6
        cy = 520
        paste_glow(img, (0, 212, 255), cx, cy, 420, 0.55 + 0.35 * build, 2.0)
        paste_glow(img, (255, 255, 255), cx, cy - 60, 240, 0.30 + 0.65 * build, 2.0)
        wp = pack.width
        hp = pack.height
        top_strip = pack.crop((0, 0, wp, int(hp * 0.40)))
        body = pack.crop((0, int(hp * 0.40), wp, hp))
        sep = 6 + 44 * build ** 2
        paste_scaled(img, body, cx + jx, cy + sep * 0.5 + jy, 400, angle=-6 + math.sin(lt * 70) * 3, anchor="center")
        paste_scaled(img, top_strip, cx + jx, cy - 68 - sep + jy, 400, angle=-6 + math.sin(lt * 70) * 3 - 10 * build, anchor="center")
        paste_glow(img, (240, 254, 255), cx + jx, cy - 70 - sep * 0.5 + jy, 200, 0.5 + 0.5 * build, 1.6)
        caption_pill(img, "TAP", cx, 1012, size=46, pad_x=44, pad_y=14, alpha=clamp((lt - 0.0) / 0.1))
        sp = make_text_sprite("TAP YOUR PLOT", HEAD, 146, WHITE, max_width=1680, **heading_style(146, stroke_fill=(4, 22, 46)))
        paste_sprite(img, sp, 960, 150, alpha=0.85)
        return img

    # ---- burst
    # white bloom + rays
    rnd = random.Random(21)
    rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    ray_a = clamp(1 - bt / 1.5)
    for i in range(24):
        ang = i * 2 * math.pi / 24 + bt * 0.5
        ln = 1350 * ease_out(bt / 0.5)
        w = 0.055 * (0.6 + 0.4 * (i % 2))
        p1 = (cx + math.cos(ang - w) * ln, 520 + math.sin(ang - w) * ln)
        p2 = (cx + math.cos(ang + w) * ln, 520 + math.sin(ang + w) * ln)
        col = (255, 255, 255) if i % 2 == 0 else (130, 240, 255)
        rd.polygon([(cx, 520), p1, p2], fill=col + (int(165 * ray_a),))
    img.alpha_composite(rays.filter(ImageFilter.GaussianBlur(4)))
    paste_glow(img, (255, 255, 255), cx, 520, 640, clamp(1 - bt / 1.1) * 0.95, 2.0)
    paste_glow(img, (160, 245, 255), cx, 600, 520, clamp(1 - bt / 1.6) * 0.65, 2.0)

    # hero steps out of the card
    step = ease_back(clamp((bt - 0.08) / 1.0), 1.3)
    hh = 650 * lerp(0.45, 1.0, clamp(step))
    hy = lerp(1000, 960, clamp(step)) + math.sin(bt * 2.2) * 5 * clamp(bt)
    if bt > 0.05:
        paste_glow(img, (255, 226, 130), cx, 740, 480, 0.42 * clamp(bt / 0.3), 2.0)
        paste_scaled(img, load_still("p2-09_idle"), cx, hy, hh, alpha=clamp((bt - 0.05) / 0.18))
        _hatch_ring(img, cx, ground_y, t, front_only=True)
        # soft ground shadow
        paste_glow(img, (0, 0, 0), cx, ground_y - 4, 180, 0.30, 2.0)

    # the top half rips off and spins away; the rest drops and fades
    wp, hp = pack.width, pack.height
    top = pack.crop((0, 0, wp, int(hp * 0.40)))
    bottom = pack.crop((0, int(hp * 0.40), wp, hp))
    if bt < 1.3:
        fa = clamp(1 - bt / 1.25)
        # top flies up, spins, shrinks
        ty = 440 - (520 * ease_out(bt / 0.9)) - 60 * bt
        tx = cx + 210 * ease_out(bt / 0.9) + math.sin(bt * 8) * 20
        paste_scaled(img, top, tx, ty, 400 * (1 - 0.45 * clamp(bt / 1.3)), alpha=fa, angle=-6 + 150 * bt, anchor="center")
        paste_scaled(img, bottom, cx - 190 * ease_out(bt / 0.9), 600 + 180 * bt, 400 * (1 - 0.3 * clamp(bt / 1.3)), alpha=fa, angle=-6 - 95 * bt, anchor="center")

    # confetti burst
    rnd = random.Random(33)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(130):
        ang = rnd.uniform(0, 2 * math.pi)
        sp = rnd.uniform(340, 1100)
        col = ZONE_CONFETTI[i % len(ZONE_CONFETTI)]
        k = (1 - math.exp(-bt * 2.2)) / 2.2
        px = cx + math.cos(ang) * sp * k * 1.7
        py = 520 + math.sin(ang) * sp * k * 1.5 + 270 * bt * bt
        r = rnd.uniform(6, 16) * (1 - 0.45 * clamp(bt / 2.2))
        a = int(235 * clamp(1 - bt / 2.6))
        if i % 3 == 0:
            od.rectangle([px - r, py - r * 0.5, px + r, py + r * 0.5], fill=col + (a,))
        else:
            od.ellipse([px - r, py - r, px + r, py + r], fill=col + (a,))
    img.alpha_composite(ov)
    # sparkles
    rnd = random.Random(44)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(26):
        ang = rnd.uniform(0, 2 * math.pi)
        rr = rnd.uniform(240, 640)
        sx, sy = 960 + math.cos(ang) * rr, 660 + math.sin(ang) * rr * 0.62
        tw = 0.5 + 0.5 * math.sin(t * 5 + i * 1.7)
        r = rnd.uniform(4, 11) * tw
        od.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(255, 250, 210, int(210 * tw * clamp(bt - 0.4))))
    img.alpha_composite(ov)

    # heading
    sp = make_text_sprite("HATCH YOUR HERO", HEAD, 142, WHITE, max_width=1680, **heading_style(142, stroke_fill=(4, 22, 46)))
    ts = bt - 0.28
    if ts > 0:
        paste_sprite(img, sp, 960, 126, scale=lerp(1.5, 1.0, ease_out(ts / 0.26)), alpha=clamp(ts / 0.1))
        bw = 780 * ease_out((ts - 0.1) / 0.4)
        if bw > 0:
            paste_glow(img, CYAN, 960, 212, 300, 0.45, 2.0)
            ImageDraw.Draw(img, "RGBA").rounded_rectangle([960 - bw / 2, 207, 960 + bw / 2, 216], radius=5, fill=CYAN + (235,))
    ts2 = bt - 0.6
    if ts2 > 0:
        sub = make_text_sprite("A REAL CHARACTER STEPS OUT.", SEMI, 48, (226, 248, 255), glow=None, tracking=3)
        paste_sprite(img, sub, 960, 252 + (1 - ease_out(ts2 / 0.3)) * 14, alpha=clamp(ts2 / 0.25))
    flash(img, clamp(1 - bt / 0.16) * 0.9, (255, 255, 255))
    return img


# ---------------------------------------------------------------- shot 6: 17.5-22.0 COINS EVERY SECOND
def draw_s6(t):
    if "s6" not in CACHE:
        plate = Image.open(HERE.parent / "set2" / "thumb_c_coin_army_1920x1080.png").convert("RGBA")
        plate = plate.resize((W, H), Image.LANCZOS)
        CACHE["s6"] = plate
        # navy glass column on the left that covers the old baked logo text
        scrim = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        arr = np.zeros((H, W, 4), dtype=np.uint8)
        xs = np.arange(W)
        a = np.where(xs <= 840, 255, 255 * np.clip(1 - (xs - 840) / 170.0, 0, 1) ** 1.4).astype(np.uint8)
        arr[:, :, 0], arr[:, :, 1], arr[:, :, 2] = 5, 20, 40
        arr[:, :, 3] = a[None, :]
        scrim = Image.fromarray(arr, "RGBA")
        CACHE["s6_scrim"] = scrim
    img = CACHE["s6"].copy()
    lt = t - 17.5
    img.alpha_composite(CACHE["s6_scrim"])
    d = ImageDraw.Draw(img, "RGBA")
    d.rectangle([0, 0, 30, H], fill=(0, 212, 255, 235))
    # pulsing gold glow behind the counter
    paste_glow(img, (255, 190, 60), 330, 800, 420, 0.16 + 0.06 * math.sin(t * 6), 2.0)

    ts = lt - 0.08
    sp1 = make_text_sprite("EARN COINS", HEAD, 94, WHITE, max_width=680, **heading_style(94, stroke_fill=(2, 14, 30)))
    sp2 = make_text_sprite("EVERY SECOND", HEAD, 72, CYAN, glow=CYAN, glow_radius=12, glow_gain=0.8, max_width=680, stroke=3, stroke_fill=(2, 14, 30))
    if ts > 0:
        slide = (1 - ease_out(ts / 0.35)) * -40
        paste_sprite(img, sp1, 96 + slide, 250, scale=lerp(1.2, 1.0, ease_out(ts / 0.3)), alpha=clamp(ts / 0.1), anchor="left")
    ts2 = lt - 0.3
    if ts2 > 0:
        slide = (1 - ease_out(ts2 / 0.35)) * -40
        paste_sprite(img, sp2, 96 + slide, 352, alpha=clamp(ts2 / 0.14), anchor="left")
    ts3 = lt - 0.55
    if ts3 > 0:
        al = clamp(ts3 / 0.3)
        l1 = make_text_sprite("Units walk your plot", SEMI, 48, (226, 248, 255))
        l2 = make_text_sprite("and pay out while you play.", SEMI, 48, (226, 248, 255))
        paste_sprite(img, l1, 96, 480, alpha=al, anchor="left")
        paste_sprite(img, l2, 96, 540, alpha=al, anchor="left")

    # coin counter ticking on the beat
    ticks = int(max(0, lt) / 0.5)
    coins = 12400 + ticks * 9 + int(60 * clamp((lt % 0.5) / 0.5) * (1 if lt > 0.5 else 0))
    if lt > 0.5:
        coins = min(coins, 12480)
    chip_a = clamp((lt - 0.7) / 0.3)
    if chip_a > 0:
        cy = 790
        paste_glow(img, (255, 200, 70), 150, cy, 90, 0.5 * chip_a, 2.0)
        d.ellipse([150 - 44, cy - 44, 150 + 44, cy + 44], fill=(255, 206, 70, int(255 * chip_a)), outline=(255, 240, 170, int(255 * chip_a)), width=5)
        d.ellipse([150 - 30, cy - 30, 150 + 30, cy + 30], outline=(196, 132, 20, int(255 * chip_a)), width=5)
        d.polygon([(150, cy - 18), (156, cy - 4), (171, cy - 2), (160, cy + 8), (163, cy + 23), (150, cy + 15), (137, cy + 23), (140, cy + 8), (129, cy - 2), (144, cy - 4)],
                  fill=(255, 244, 196, int(255 * chip_a)))
        num = make_text_sprite(f"{coins:,}", BOLD, 86, WHITE, glow=(255, 200, 70), glow_radius=8, glow_gain=0.7)
        paste_sprite(img, num, 214, cy - 22, alpha=chip_a, anchor="left")
        rate = make_text_sprite("+$69 / sec", BOLD, 54, GOLD, glow=(255, 170, 20), glow_radius=8, glow_gain=0.8, tracking=1)
        paste_sprite(img, rate, 214, cy + 46, alpha=chip_a, anchor="left")
        chip = make_text_sprite("UNITS EARNING COINS", SEMI, 34, (200, 240, 255), tracking=3)
        paste_sprite(img, chip, 96, 930, alpha=chip_a, anchor="left")
    # small bright ticks on the beat
    pulse = clamp(1 - (lt % 0.5) / 0.18)
    if lt > 0.5:
        flash_ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return img


# ---------------------------------------------------------------- shot 7: 22.0-27.0 UNITS PANEL
UNIT_CARDS = [
    ("p1-01_run", ["The Sound of", "Your Heart"]),
    ("p2-09_idle", ["Lookism"]),
    ("p3-07_run", ["Wind Breaker"]),
    ("p4-09_run", ["Noblesse"]),
    ("p6-09_run", ["Solo Leveling"]),
]


def draw_s7(t):
    if "s7" not in CACHE:
        bg = vgrad([(0.0, (4, 14, 34)), (0.5, (8, 26, 54)), (1.0, (3, 12, 28))])
        d = ImageDraw.Draw(bg)
        for y in range(0, H, 48):
            for x in range(0, W, 48):
                d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(26, 70, 120, 110))
        CACHE["s7_bg"] = bg
    img = CACHE["s7_bg"].copy()
    lt = t - 22.0
    paste_glow(img, (0, 150, 255), 960, 430, 1000, 0.22, 2.0)
    d = ImageDraw.Draw(img, "RGBA")
    panel = [120, 58, 1800, 952]
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov, "RGBA")
    od.rounded_rectangle(panel, radius=44, fill=(5, 20, 40, 228), outline=(0, 212, 255, 235), width=3)
    img.alpha_composite(ov)
    paste_glow(img, (0, 200, 255), 148, 140, 150, 0.35, 2.0)
    paste_sprite(img, make_text_sprite("UNITS", HEAD, 82, WHITE, glow=CYAN, glow_radius=10, glow_gain=0.8), 186, 138, anchor="left")
    paste_sprite(img, make_text_sprite("55 REAL 3D CHARACTERS", SEMI, 38, (180, 232, 255), tracking=4), 640, 138, anchor="left")
    rate = make_text_sprite("+$69 / sec", BOLD, 58, GOLD, glow=(255, 170, 20), glow_radius=8, glow_gain=0.8, tracking=1)
    paste_sprite(img, rate, 1742, 138, anchor="right" if False else "right")
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(168, 196), (1752, 196)], fill=(0, 212, 255, 140), width=3)

    cw, ch, gap = 296, 578, 24
    x0 = 172
    y0 = 232
    sel = int(lt / 0.5) % len(UNIT_CARDS)
    for i, (still_name, title_lines) in enumerate(UNIT_CARDS):
        x = x0 + i * (cw + gap)
        y = y0 - (10 if i == sel else 0)
        is_sel = i == sel
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov, "RGBA")
        if is_sel:
            paste_glow(ov, CYAN, x + cw // 2, y + ch // 2, 300, 0.28, 2.0)
        od.rounded_rectangle([x, y, x + cw, y + ch], radius=26, fill=(10, 28, 58, 240),
                             outline=(0, 212, 255, 255) if is_sel else (36, 78, 134, 255), width=5 if is_sel else 3)
        # stage strip inside the card
        od.rounded_rectangle([x + 14, y + 14, x + cw - 14, y + 344], radius=18, fill=(6, 18, 40, 255))
        img.alpha_composite(ov)
        col = CYAN if is_sel else (60, 130, 200)
        paste_glow(img, col, x + cw // 2, y + 210, 150, 0.34, 2.0)
        still = load_still(still_name)
        paste_scaled(img, still, x + cw // 2, y + 338, 292 if i in (1,) else 282, anchor="bottom")
        d = ImageDraw.Draw(img, "RGBA")
        # title (plain text, real manhwa zone name)
        ty = y + 382 if len(title_lines) > 1 else y + 404
        for li, line in enumerate(title_lines):
            sp = make_text_sprite(line, BOLD, 36, WHITE if is_sel else (222, 240, 255), glow=None)
            paste_sprite(img, sp, x + cw // 2, ty + li * 40)
        # buttons like the real panel: HIDE and SELL
        by = y + ch - 52
        d.rounded_rectangle([x + 18, by - 28, x + 138, by + 28], radius=28, fill=(0, 60, 96, 255), outline=(0, 212, 255, 235), width=3)
        d.rounded_rectangle([x + 158, by - 28, x + cw - 18, by + 28], radius=28, fill=(70, 46, 6, 255), outline=(255, 190, 60, 235), width=3)
        paste_sprite(img, make_text_sprite("HIDE", BOLD, 32, (226, 250, 255), tracking=2), x + 78, by)
        paste_sprite(img, make_text_sprite("SELL", BOLD, 32, (255, 236, 190), tracking=2), x + cw // 2 + 80, by)

    caption_pill(img, "Tap the ground. Your unit walks and earns.", 960, 1014, size=44, alpha=clamp((lt - 0.4) / 0.3))
    return img


# ---------------------------------------------------------------- shot 8: 27.0-30.0 END CARD
def draw_s8(t):
    if "s8" not in CACHE:
        CACHE["s8"] = build_end_bg()
        ic = Image.open(HERE / "assets" / "game_icon_512.png").convert("RGBA").resize((380, 380), Image.LANCZOS)
        mask = rounded_mask(380, 380, 70)
        imc = Image.new("RGBA", (380, 380), (0, 0, 0, 0))
        imc.paste(ic, (0, 0), mask)
        border = Image.new("RGBA", (408, 408), (0, 0, 0, 0))
        ImageDraw.Draw(border).rounded_rectangle([10, 10, 398, 398], radius=74, outline=(0, 225, 255, 255), width=7)
        border = border.filter(ImageFilter.GaussianBlur(5))
        edge = Image.new("RGBA", (384, 384), (0, 0, 0, 0))
        ImageDraw.Draw(edge).rounded_rectangle([1, 1, 381, 381], radius=72, outline=(120, 240, 255, 240), width=4)
        CACHE["icon"] = imc
        CACHE["icon_border"] = border
        CACHE["icon_edge"] = edge
    img = CACHE["s8"].copy()
    lt = t - 27.0
    # rotating rays
    rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    for i in range(16):
        ang = i * 2 * math.pi / 16 + t * 0.25
        w = 0.05
        p1 = (960 + math.cos(ang - w) * 1400, 300 + math.sin(ang - w) * 1400)
        p2 = (960 + math.cos(ang + w) * 1400, 300 + math.sin(ang + w) * 1400)
        rd.polygon([(960, 300), p1, p2], fill=(0, 180, 255, 24))
    img.alpha_composite(rays.filter(ImageFilter.GaussianBlur(6)))
    paste_glow(img, (0, 170, 255), 960, 300, 760, 0.55 + 0.08 * math.sin(lt * 3), 2.0)

    ic_a = clamp(lt / 0.25)
    ic_s = lerp(0.86, 1.0, ease_out(lt / 0.35))
    if ic_a > 0:
        b = CACHE["icon_border"].resize((int(408 * ic_s), int(408 * ic_s)), Image.LANCZOS)
        composite_alpha(img, b, 960 - b.width / 2, 300 - b.height / 2, ic_a)
        ic = CACHE["icon"].resize((int(380 * ic_s), int(380 * ic_s)), Image.LANCZOS)
        composite_alpha(img, ic, 960 - ic.width / 2, 300 - ic.height / 2, ic_a)
        e = CACHE["icon_edge"].resize((int(384 * ic_s), int(384 * ic_s)), Image.LANCZOS)
        composite_alpha(img, e, 960 - e.width / 2, 300 - e.height / 2, ic_a)
        rnd = random.Random(8)
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(14):
            ang = rnd.uniform(0, 2 * math.pi)
            rr = rnd.uniform(250, 410)
            sx, sy = 960 + math.cos(ang) * rr, 300 + math.sin(ang) * rr * 0.82
            tw = 0.5 + 0.5 * math.sin(t * 4 + i * 1.3)
            r = rnd.uniform(3, 9) * tw
            od.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(180, 244, 255, int(210 * tw * ic_a)))
        img.alpha_composite(ov)

    title = make_text_sprite("STEAL A MANHWA PACK", HEAD, 124, WHITE, max_width=1680, **heading_style(124, stroke=4))
    ts = lt - 0.05
    if ts > 0:
        paste_sprite(img, title, 960, 588, scale=lerp(1.18, 1.0, ease_out(ts / 0.3)), alpha=clamp(ts / 0.12))
    tag = make_text_sprite("Steal the pack. Hatch the hero.", BOLD, 66, (236, 250, 255), glow=CYAN, glow_radius=8, glow_gain=0.5, tracking=1, max_width=1500)
    ts2 = lt - 0.12
    if ts2 > 0:
        paste_sprite(img, tag, 960, 700, alpha=clamp(ts2 / 0.15))
    ls = lt - 0.18
    if ls > 0:
        al = clamp(ls / 0.18)
        slide = (1 - ease_out(ls / 0.3)) * 26
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov, "RGBA")
        box = [340, 778 + slide, 1580, 892 + slide]
        od.rounded_rectangle(box, radius=57, fill=(0, 120, 200, int(80 * al)), outline=(0, 212, 255, int(248 * al)), width=4)
        img.alpha_composite(ov)
        lk = make_text_sprite(LINK, BOLD, 66, (228, 251, 255), glow=CYAN, glow_radius=7, glow_gain=0.8, tracking=1)
        paste_sprite(img, lk, 960, 835 + slide, alpha=al)
    free = make_text_sprite("FREE ON ROBLOX", SEMI, 34, (150, 214, 245), tracking=6)
    ts3 = lt - 0.25
    if ts3 > 0:
        paste_sprite(img, free, 960, 942, alpha=clamp(ts3 / 0.2))
    return img


# ---------------------------------------------------------------- camera + router
def shot_index(t):
    if t < 4.0:
        return 0
    if t < 8.0:
        return 1
    if t < 11.0:
        return 2
    if t < 14.0:
        return 3
    if t < 17.5:
        return 4
    if t < 22.0:
        return 5
    if t < 27.0:
        return 6
    return 7


SHOT_RANGES = [(0.0, 4.0), (4.0, 8.0), (8.0, 11.0), (11.0, 14.0), (14.0, 17.5), (17.5, 22.0), (22.0, 27.0), (27.0, 30.0)]
SHOT_FOCUS = [(0.5, 0.58), (0.5, 0.56), (0.5, 0.58), (0.5, 0.55), (0.5, 0.52), (0.62, 0.52), (0.5, 0.5), (0.5, 0.5)]
SHOT_ZOOM = [(1.0, 1.07), (1.0, 1.06), (1.0, 1.06), (1.0, 1.06), (1.0, 1.05), (1.0, 1.08), (1.0, 1.04), (1.0, 1.03)]


def apply_camera(img, t, idx):
    t0, t1 = SHOT_RANGES[idx]
    u = clamp((t - t0) / (t1 - t0))
    z0, z1 = SHOT_ZOOM[idx]
    zoom = lerp(z0, z1, u)
    fx, fy = SHOT_FOCUS[idx]
    dx = dy = 0.0
    if idx == 4 and t >= BURST_T:
        b = t - BURST_T
        env = math.exp(-b * 8.5)
        dx = math.sin(b * 95.0) * 34.0 * env
        dy = math.cos(b * 78.0) * 24.0 * env
        zoom += 0.04 * env
    if abs(zoom - 1.0) < 0.002 and dx == 0 and dy == 0:
        return img
    cw, ch = W / zoom, H / zoom
    x0 = fx * (W - cw) + dx
    y0 = fy * (H - ch) + dy
    x0 = clamp(x0, 0, W - cw)
    y0 = clamp(y0, 0, H - ch)
    return img.crop((int(x0), int(y0), int(x0 + cw), int(y0 + ch))).resize((W, H), Image.BILINEAR)


def render_frame(frame):
    global VIGNETTE
    if VIGNETTE is None:
        VIGNETTE = make_vignette(0.5)
    t = frame / FPS
    idx = shot_index(t)
    img = [draw_s1, draw_s2, draw_s3, draw_s4, draw_s5, draw_s6, draw_s7, draw_s8][idx](t)
    img = img.convert("RGBA")
    img = apply_camera(img, t, idx)
    img.alpha_composite(VIGNETTE)
    # cut flashes on the beat
    for c in CUTS[1:]:
        if c <= t < c + 0.12:
            flash(img, (1 - (t - c) / 0.12) * 0.42, (190, 245, 255))
    if BURST_T <= t < BURST_T + 0.22:
        flash(img, (1 - (t - BURST_T) / 0.22) * 0.85, (255, 255, 255))
    return img.convert("RGB")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", default="", help="comma-separated frame numbers -> _preview_v3/")
    ap.add_argument("--start", type=int, default=0)
    ap.add_argument("--end", type=int, default=TOTAL)
    ap.add_argument("--encode", action="store_true")
    ap.add_argument("--crf", type=int, default=19)
    args = ap.parse_args()

    if args.frames:
        outdir = HERE / "_preview_v3"
        outdir.mkdir(exist_ok=True)
        for f in [int(x) for x in args.frames.split(",")]:
            t0 = time.time()
            render_frame(f).save(outdir / f"f{f:04d}.png")
            print(f"frame {f} in {time.time() - t0:.2f}s", flush=True)
        return

    fdir = HERE / "_frames_v3"
    fdir.mkdir(exist_ok=True)
    t0 = time.time()
    for f in range(args.start, args.end):
        render_frame(f).save(fdir / f"f{f:05d}.png", compress_level=1)
        if f % 30 == 0:
            print(f"frame {f}/{args.end}  {time.time() - t0:.1f}s", flush=True)
    print(f"chunk {args.start}-{args.end} done in {time.time() - t0:.1f}s", flush=True)

    if args.encode:
        import imageio_ffmpeg
        ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
        outdir = HERE / "out"
        outdir.mkdir(exist_ok=True)
        mp4 = outdir / "manhwa_pack_trailer_1080p.mp4"
        wav = HERE / "music" / "trailer_bed_v3.wav"
        cmd = [
            ffmpeg, "-y", "-framerate", str(FPS), "-i", str(fdir / "f%05d.png"), "-i", str(wav),
            "-c:v", "libx264", "-profile:v", "high", "-level", "4.1", "-pix_fmt", "yuv420p",
            "-preset", "slow", "-crf", str(args.crf), "-r", str(FPS), "-g", "60",
            "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-t", f"{DUR:.3f}",
            "-movflags", "+faststart", "-metadata", "title=Steal a Manhwa Pack - Trailer",
            str(mp4),
        ]
        print("ffmpeg:", " ".join(cmd), flush=True)
        subprocess.run(cmd, check=True)
        print(f"WROTE {mp4} ({mp4.stat().st_size / 1e6:.2f} MB)")
        # end card still (frame 870 = 29.0 s), from the rendered frames
        still = outdir / "manhwa_pack_trailer_still.png"
        Image.open(fdir / "f00870.png").save(still)
        print(f"WROTE {still}")


if __name__ == "__main__":
    main()
