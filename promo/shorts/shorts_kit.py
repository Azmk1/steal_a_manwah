#!/usr/bin/env python3
"""Shared drawing kit for the vertical shorts (1080x1920, 30 fps).

The helpers are the same ones the 30 s trailer uses in promo/trailer/make_trailer.py
(glass/glow look, Michroma + Rajdhani fonts, Pillow compositing), re-parameterised for
the vertical frame. Every text draw goes through paste_text()/pill_text(), which fail
the build if a glyph box enters the bottom 260 px or the right 120 px.
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent          # promo/shorts
ROOT = HERE.parents[1]                           # repo root
TRAILER = ROOT / "promo" / "trailer"
SET2 = ROOT / "promo" / "set2"
LOCAL_STILLS = HERE / "stills"
TRAILER_STILLS = TRAILER / "stills"
FONTS = TRAILER / "fonts"

VW, VH, FPS = 1080, 1920, 30
SAFE_RIGHT = VW - 120    # 960
SAFE_BOTTOM = VH - 260   # 1660

# ---------------------------------------------------------------- palette (same as the trailer / GuiTheme)
NAVY = (5, 20, 40)
CYAN = (0, 212, 255)
BLUE = (30, 144, 255)
GOLD = (255, 210, 74)
RED = (255, 59, 92)
WHITE = (255, 255, 255)
RARITY = {
    "Common": (138, 148, 166),
    "Rare": (30, 144, 255),
    "Epic": (139, 92, 246),
    "Legendary": (245, 179, 1),
    "Mythic": (255, 59, 92),
}
ZONE = {1: (72, 142, 236), 2: (128, 92, 224), 3: (48, 166, 132), 4: (255, 162, 70), 5: (206, 178, 255), 6: (176, 48, 80)}
ZONE_CONFETTI = [ZONE[1], ZONE[2], ZONE[3], ZONE[4], ZONE[5], ZONE[6], CYAN, GOLD]

# Six zones: real titles from audio/asset_ids_v2.json, plain text only; guardian and hero stills are
# Blender renders of the real models (promo/trailer/stills + promo/shorts/stills).
ZONE_CARDS = [
    {"n": 1, "lines": ["The Sound of", "Your Heart"], "guardian": "g1_idle", "heros": ["p1-01_run", "p1-09_run"]},
    {"n": 2, "lines": ["Lookism"], "guardian": "g2_idle", "heros": ["p2-04_run", "p2-09_run"]},
    {"n": 3, "lines": ["Wind Breaker"], "guardian": "g3_idle", "heros": ["p3-01_run", "p3-07_run"]},
    {"n": 4, "lines": ["Noblesse"], "guardian": "g4_idle", "heros": ["p4-09_run"]},
    {"n": 5, "lines": ["Tower of God"], "guardian": "g5_idle", "heros": ["p5-01_run", "p5-09_run"]},
    {"n": 6, "lines": ["Solo Leveling"], "guardian": "g6_idle", "heros": ["p6-02_run", "p6-09_run"]},
]


# ---------------------------------------------------------------- math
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


def pop(ts, dur=0.28, start=0.70):
    """Text entry pop that grows UP to 1.0 (max ~1.02 with ease_back), never wider than the text."""
    return lerp(start, 1.0, ease_back(clamp(ts / dur), 1.4))


# ---------------------------------------------------------------- text safe-area guard
_SAFE = {"right": 0.0, "bottom": 0.0, "count": 0}


def reset_safe_stats():
    _SAFE.update(right=0.0, bottom=0.0, count=0)


def safe_box(label, x0, y0, x1, y1):
    if x0 < -0.5 or y0 < -0.5 or x1 > SAFE_RIGHT + 0.5 or y1 > SAFE_BOTTOM + 0.5:
        raise RuntimeError(
            f"text {label!r} leaves the safe area (x <= {SAFE_RIGHT}, y <= {SAFE_BOTTOM}): "
            f"box=({x0:.1f}, {y0:.1f}, {x1:.1f}, {y1:.1f})")
    _SAFE["right"] = max(_SAFE["right"], x1)
    _SAFE["bottom"] = max(_SAFE["bottom"], y1)
    _SAFE["count"] += 1


# ---------------------------------------------------------------- image helpers
def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def vgrad(stops, w=VW, h=VH):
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


def rounded_mask(w, h, r):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], radius=max(1, int(r)), fill=255)
    return m


# ---------------------------------------------------------------- text sprites (same look as the trailer)
_sprite_cache = {}


def make_text_sprite(text, font_file, size, fill, glow=None, glow_radius=18, glow_gain=1.0,
                     stroke=0, stroke_fill=(0, 0, 0), max_width=None, tracking=0):
    key = (text, font_file, size, fill, glow, glow_radius, glow_gain, stroke, stroke_fill, max_width, tracking)
    if key in _sprite_cache:
        return _sprite_cache[key]
    f = font(font_file, size)
    pad = int(glow_radius * 3 + stroke + 12)
    tmp = Image.new("L", (10, 10))
    td = ImageDraw.Draw(tmp)
    widths = None
    if tracking:
        widths = [td.textlength(ch, font=f) for ch in text]
        tw = int(sum(widths) + tracking * (len(text) - 1))
    else:
        tw = int(td.textlength(text, font=f))
    if max_width is not None and tw > max_width:
        new_size = max(8, int(size * max_width / tw))
        return make_text_sprite(text, font_file, new_size, fill, glow, glow_radius, glow_gain, stroke,
                                stroke_fill, max_width, tracking)
    asc, desc = f.getmetrics()
    th = asc + desc
    w, h = tw + 2 * pad, th + 2 * pad
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)

    def draw_tracked(d, x0, y0, sfill, sw=0):
        if tracking:
            x = x0
            for ch, cw in zip(text, widths):
                d.text((x, y0), ch, font=f, fill=sfill, stroke_width=sw, stroke_fill=sfill)
                x += cw + tracking
        else:
            d.text((x0, y0), text, font=f, fill=sfill, stroke_width=sw, stroke_fill=sfill)

    draw_tracked(md, pad, pad, 255, stroke)
    crs = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if glow is not None:
        gm = mask.filter(ImageFilter.GaussianBlur(glow_radius))
        if glow_gain != 1.0:
            gm = gm.point(lambda v: min(255, int(v * glow_gain)))
        gcol = Image.new("RGBA", (w, h), glow + (0,))
        gcol.putalpha(gm)
        crs.alpha_composite(gcol)
        crs.alpha_composite(gcol)
    if stroke:
        sm = Image.new("L", (w, h), 0)
        draw_tracked(ImageDraw.Draw(sm), pad, pad, 255, stroke)
        scol = Image.new("RGBA", (w, h), stroke_fill + (0,))
        scol.putalpha(sm)
        crs.alpha_composite(scol)
    fm = Image.new("L", (w, h), 0)
    draw_tracked(ImageDraw.Draw(fm), pad, pad, 255, 0)
    fcol = Image.new("RGBA", (w, h), fill + (0,))
    fcol.putalpha(fm)
    crs.alpha_composite(fcol)
    _sprite_cache[key] = crs
    return crs


def paste_sprite(dst, sprite, cx, cy, scale=1.0, angle=0.0, alpha=1.0):
    if alpha <= 0.004 or scale <= 0.01:
        return
    s = sprite
    if abs(scale - 1.0) > 0.002:
        s = s.resize((max(1, int(s.width * scale)), max(1, int(s.height * scale))), Image.LANCZOS)
    if abs(angle) > 0.05:
        s = s.rotate(angle, resample=Image.BICUBIC, expand=True)
    composite_alpha(dst, s, cx - s.width / 2, cy - s.height / 2, alpha)


def paste_scaled(dst, img, cx, cy_bottom, height, alpha=1.0, angle=0.0, anchor_bottom=True):
    """Paste an RGBA cutout at a target pixel height, bottom-centre (or centre) anchored."""
    if alpha <= 0.004:
        return
    sc = height / img.height
    s = img.resize((max(1, int(img.width * sc)), max(1, int(height))), Image.LANCZOS)
    if abs(angle) > 0.05:
        s = s.rotate(angle, resample=Image.BICUBIC, expand=True)
    if anchor_bottom:
        x, y = cx - s.width / 2, cy_bottom - s.height
    else:
        x, y = cx - s.width / 2, cy_bottom - s.height / 2
    composite_alpha(dst, s, x, y, alpha)


def _measure(text, f, tracking):
    td = ImageDraw.Draw(Image.new("L", (4, 4)))
    if tracking:
        return float(sum(td.textlength(ch, font=f) for ch in text) + tracking * (len(text) - 1))
    return float(td.textlength(text, font=f))


def fit_text_size(text, font_file, size, tracking=0, max_width=None):
    tw = 0.0
    for _ in range(6):
        f = font(font_file, size)
        tw = _measure(text, f, tracking)
        if max_width is None or tw <= max_width:
            return size, tw
        size = max(8, int(size * max_width / tw))
    return size, tw


def paste_text(dst, text, font_file, size, cx, cy, fill=WHITE, glow=CYAN, glow_radius=14, glow_gain=1.0,
               stroke=0, stroke_fill=(2, 14, 30), max_width=None, tracking=0, scale=1.0, angle=0.0,
               alpha=1.0, label=None):
    """Draw one centred text line and fail if its glyph box leaves the safe area."""
    if alpha <= 0.004 or scale <= 0.01:
        return None
    eff, tw = fit_text_size(text, font_file, size, tracking, max_width)
    f = font(font_file, eff)
    asc, desc = f.getmetrics()
    th = asc + desc
    sprite = make_text_sprite(text, font_file, eff, fill, glow, glow_radius, glow_gain, stroke, stroke_fill, None, tracking)
    hw, hh = tw / 2.0 * scale, th / 2.0 * scale
    rad = math.radians(angle)
    ca, sa = math.cos(rad), math.sin(rad)
    xs, ys = [], []
    for sx in (-hw, hw):
        for sy in (-hh, hh):
            xs.append(cx + sx * ca - sy * sa)
            ys.append(cy + sx * sa + sy * ca)
    safe_box(label or text, min(xs), min(ys), max(xs), max(ys))
    paste_sprite(dst, sprite, cx, cy, scale=scale, angle=angle, alpha=alpha)
    return sprite


def pill_text(dst, text, font_file, size, cx, cy, col, fill=WHITE, glow=None, pad_x=34, pad_y=12,
              bg=(5, 20, 40, 205), alpha=1.0, tracking=2, max_width=None):
    """Glass chip with centred text; the whole chip must stay in the safe area."""
    if alpha <= 0.004:
        return
    eff, tw = fit_text_size(text, font_file, size, tracking, max_width)
    f = font(font_file, eff)
    asc, desc = f.getmetrics()
    th = asc + desc
    x0, y0, x1, y1 = cx - tw / 2 - pad_x, cy - th / 2 - pad_y, cx + tw / 2 + pad_x, cy + th / 2 + pad_y
    safe_box(text + " chip", x0, y0, x1, y1)
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov, "RGBA")
    od.rounded_rectangle([x0, y0, x1, y1], radius=int((y1 - y0) / 2), fill=bg[:3] + (int(bg[3] * alpha),),
                         outline=col + (int(240 * alpha),), width=3)
    dst.alpha_composite(ov)
    paste_text(dst, text, font_file, eff, cx, cy, fill=fill, glow=glow or col, glow_radius=8, glow_gain=1.0,
               tracking=tracking, alpha=alpha)


# ---------------------------------------------------------------- stills and promo art
_still_cache = {}


def load_still(name):
    if name in _still_cache:
        return _still_cache[name]
    for d in (LOCAL_STILLS, TRAILER_STILLS):
        p = d / (name + ".png")
        if p.exists():
            im = Image.open(p).convert("RGBA")
            _still_cache[name] = im
            return im
    raise FileNotFoundError(f"missing still {name}.png - run: bash promo/shorts/build_stills.sh")


def trim_alpha(im):
    bbox = im.getbbox()
    return im.crop(bbox) if bbox else im


# ---------------------------------------------------------------- shared overlays
_vignette_im = None


def vignette():
    global _vignette_im
    if _vignette_im is None:
        y, x = np.mgrid[0:VH, 0:VW].astype(np.float32)
        dx = (x - VW / 2) / (VW / 2)
        dy = (y - VH / 2) / (VH / 2)
        v = np.clip((dx * dx + dy * dy) * 0.55, 0, 1) * 0.5
        arr = np.zeros((VH, VW, 4), dtype=np.uint8)
        arr[:, :, 3] = (v * 255).astype(np.uint8)
        _vignette_im = Image.fromarray(arr, "RGBA")
    return _vignette_im


def flash(img, a, color=(255, 255, 255)):
    if a <= 0.004:
        return
    img.alpha_composite(Image.new("RGBA", (VW, VH), color + (int(255 * clamp(a)),)))


def speed_lines_v(dst, seed, n, cx, cy, inner, color=(255, 255, 255), alpha=0.5, width=3, length=260):
    rnd = random.Random(seed)
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for _ in range(n):
        ang = rnd.uniform(0, 2 * math.pi)
        r0 = rnd.uniform(inner, 1300)
        ln = rnd.uniform(length * 0.4, length)
        d.line([(cx + math.cos(ang) * r0, cy + math.sin(ang) * r0),
                (cx + math.cos(ang) * (r0 + ln), cy + math.sin(ang) * (r0 + ln))],
               fill=color + (int(255 * alpha),), width=width)
    dst.alpha_composite(ov)
