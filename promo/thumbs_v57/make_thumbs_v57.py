#!/usr/bin/env python3
"""Render the seven 0.57.0 1920x1080 thumbnails into launch/thumbs_v57/.

Uses the existing promo compositor kit (promo/shorts/shorts_kit.py: Michroma + Rajdhani
fonts, glow/text sprites, Pillow compositing), the real Blender model stills from
promo/trailer/stills and promo/shorts/stills, and the real GuiTheme palette and HUD text
from the extracted 0.55.0 scripts. Every idea shows only things the 0.55.0 build shows.

Layout rule: one focal subject on the left, dark clean centre and lower-right corner for
Roblox overlays, small "0.55.0" build tag in the bottom-left corner.
"""
import math
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "promo" / "shorts"))
import shorts_kit as K  # noqa: E402  (existing promo compositor kit)

W, H = 1920, 1080
STILLS = ROOT / "promo" / "trailer" / "stills"
SHORT_STILLS = ROOT / "promo" / "shorts" / "stills"
OUT = ROOT / "launch" / "thumbs_v57"

# GuiTheme palette (devtools/extracted/ReplicatedStorage.GuiTheme.luau) + tier accents.
BG_DEEP = (5, 20, 40)
BG_MID = (10, 25, 50)
BG_PANEL = (8, 22, 44)
BG_CARD = (14, 34, 64)
BG_INNER = (4, 14, 30)
BG_RAISED = (20, 46, 86)
BG_CHIP = (7, 22, 44)
CYAN = (0, 212, 255)
CYAN_SOFT = (120, 226, 255)
BLUE = (30, 144, 255)
BLUE_DEEP = (12, 62, 140)
RED = (255, 70, 90)
GOLD = (255, 182, 39)
GREEN = (84, 230, 160)
WHITE = (240, 248, 255)
TEXT = (226, 240, 255)
MUTED = (142, 172, 208)
DIM = (84, 110, 150)
INK = (5, 18, 36)
DISABLED = (38, 52, 78)
DISABLED_DEEP = (24, 36, 58)
DISABLED_TEXT = (140, 156, 184)

COMMON = (142, 152, 166)
RARE = (74, 139, 224)
EPIC = (155, 92, 240)
LEGENDARY = (242, 185, 59)
MYTHIC = (224, 54, 47)

FONT_HEAD = "Michroma-Regular.ttf"
FONT_BOLD = "Rajdhani-Bold.ttf"
FONT_SEMI = "Rajdhani-SemiBold.ttf"
FONT_MED = "Rajdhani-Medium.ttf"

_cache = {}


def load_still(name):
    if name not in _cache:
        _cache[name] = Image.open(STILLS / (name + ".png")).convert("RGBA")
    return _cache[name]


def load_short(name):
    if name not in _cache:
        _cache[name] = Image.open(SHORT_STILLS / (name + ".png")).convert("RGBA")
    return _cache[name]


def mix(a, b, t):
    return tuple(int(round(a[i] * (1 - t) + b[i] * t)) for i in range(3))


# ---------------------------------------------------------------- background
def make_bg(accent, glow_xy=(520, 565), glow_radius=640, glow_alpha=0.17, floor=True):
    bg = K.vgrad([(0.0, (8, 24, 48)), (0.52, (6, 21, 42)), (1.0, (4, 14, 30))], W, H)
    K.paste_glow(bg, accent, glow_xy[0], glow_xy[1], glow_radius, glow_alpha, 2.0)
    K.paste_glow(bg, CYAN, glow_xy[0], glow_xy[1], int(glow_radius * 0.58), glow_alpha * 0.6, 2.2)
    if floor:
        horizon = 648
        vp = (560, 636)
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(-9, 22):
            xb = 560 + i * 130
            xh = vp[0] + (xb - 560) * 0.16
            od.line([(xh, horizon), (xb, H)], fill=(0, 212, 255, 30), width=2)
        for k in range(1, 9):
            t = k / 9.0
            y = horizon + (H - horizon) * (t ** 1.85)
            od.line([(0, y), (W, y)], fill=(0, 212, 255, 18), width=2)
        arr = np.array(ov)
        xs = np.arange(W)[None, :]
        ys = np.arange(H)[:, None]
        fade_x = np.clip((1140 - xs) / 480.0, 0, 1)
        fade_y = np.clip((ys - (horizon - 12)) / 90.0, 0, 1)
        arr[:, :, 3] = (arr[:, :, 3].astype(np.float32) * fade_x * fade_y).astype(np.uint8)
        bg.alpha_composite(Image.fromarray(arr, "RGBA"))
        # soft horizon glow on the left only
        K.paste_glow(bg, accent, 480, horizon, 520, 0.10, 2.6)
    # gentle dark vignette on the clean right side
    vig = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    va = np.zeros((H, W, 4), dtype=np.uint8)
    xs = np.arange(W)[None, :]
    ys = np.arange(H)[:, None]
    right_fade = np.clip((xs - 980) / 600.0, 0, 1) * 46
    bottom_fade = np.clip((ys - 820) / 240.0, 0, 1) * 40
    va[:, :, 3] = np.clip(right_fade + bottom_fade, 0, 72).astype(np.uint8)
    vig = Image.fromarray(va, "RGBA")
    bg.alpha_composite(vig)
    return bg


# ---------------------------------------------------------------- text and shapes
def draw_text(dst, txt, x, y, font_file, size, color, anchor="lm", tracking=0):
    f = K.font(font_file, size)
    d = ImageDraw.Draw(dst)
    if not tracking:
        d.text((x, y), txt, font=f, fill=color, anchor=anchor)
        return
    widths = [d.textlength(ch, font=f) for ch in txt]
    total = sum(widths) + tracking * (len(txt) - 1)
    if anchor[0] == "m":
        sx = x - total / 2.0
    elif anchor[0] == "r":
        sx = x - total
    else:
        sx = x
    asc, desc = f.getmetrics()
    if anchor[1] == "m":
        sy = y - (asc + desc) / 2.0
    elif anchor[1] == "b":
        sy = y - (asc + desc)
    else:
        sy = y
    for ch, cw in zip(txt, widths):
        d.text((sx, sy), ch, font=f, fill=color)
        sx += cw + tracking


def headline(dst, txt, x, y, size, fill=WHITE, glow=CYAN, font_file=FONT_HEAD, tracking=2,
             glow_radius=26, max_width=None, alpha=1.0):
    eff, tw = K.fit_text_size(txt, font_file, size, tracking, max_width)
    f = K.font(font_file, eff)
    asc, desc = f.getmetrics()
    th = asc + desc
    sp = K.make_text_sprite(txt, font_file, eff, fill, glow, glow_radius, 1.0, 0, (0, 0, 0), None, tracking)
    K.paste_sprite(dst, sp, x + tw / 2.0, y + th / 2.0, alpha=alpha)
    return eff, th


def rounded_mask(w, h, r, tl=True, tr=True, br=True, bl=True):
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=max(1, int(r)), fill=255)
    if not tl:
        d.rectangle([0, 0, r, r], fill=255)
    if not tr:
        d.rectangle([w - 1 - r, 0, w - 1, r], fill=255)
    if not br:
        d.rectangle([w - 1 - r, h - 1 - r, w - 1, h - 1], fill=255)
    if not bl:
        d.rectangle([0, h - 1 - r, r, h - 1], fill=255)
    return m


def grad_rect(dst, x, y, w, h, top, bottom, radius=10, outline=None, outline_alpha=255, width=2,
              corners=(True, True, True, True), shadow=False):
    x, y, w, h = int(x), int(y), int(w), int(h)
    if w <= 0 or h <= 0:
        return
    ys = np.linspace(0, 1, h, dtype=np.float32)
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    for c in range(3):
        arr[:, :, c] = np.clip(top[c] + (bottom[c] - top[c]) * ys, 0, 255).astype(np.uint8)[:, None]
    arr[:, :, 3] = 255
    layer = Image.fromarray(arr, "RGBA")
    mask = rounded_mask(w, h, radius, *corners)
    layer.putalpha(mask)
    if shadow:
        sh = Image.new("RGBA", (w + 12, h + 12), (0, 0, 0, 0))
        sm = Image.new("L", (w + 12, h + 12), 0)
        ImageDraw.Draw(sm).rounded_rectangle([6, 6, w + 5, h + 5], radius=radius, fill=150)
        sm = sm.filter(ImageFilter.GaussianBlur(5))
        sh.putalpha(sm)
        dst.alpha_composite(sh, (x - 6, y - 6))
    dst.alpha_composite(layer, (x, y))
    if outline is not None:
        ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        col = outline + (outline_alpha,)
        od.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, outline=col, width=width)
        if not corners[0]:
            od.line([(0, 0), (radius, 0)], fill=(0, 0, 0, 0), width=width + 2)
            od.line([(0, 0), (0, radius)], fill=(0, 0, 0, 0), width=width + 2)
        if not corners[1]:
            od.line([(w - 1 - radius, 0), (w - 1, 0)], fill=(0, 0, 0, 0), width=width + 2)
            od.line([(w - 1, 0), (w - 1, radius)], fill=(0, 0, 0, 0), width=width + 2)
        dst.alpha_composite(ov, (x, y))


def glass_card(dst, x, y, w, h, top=BG_MID, bottom=BG_DEEP, outline=CYAN, outline_alpha=200,
               radius=10, width=2, ticks=False, shadow=False):
    grad_rect(dst, x, y, w, h, top, bottom, radius=radius, outline=outline,
              outline_alpha=outline_alpha, width=width, shadow=shadow)
    if ticks:
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        col = outline + (210,)
        L = 13
        for (cx, cy, sx, sy) in ((x + 4, y + 4, 1, 1), (x + w - 5, y + 4, -1, 1),
                                 (x + 4, y + h - 5, 1, -1), (x + w - 5, y + h - 5, -1, -1)):
            od.line([(cx, cy), (cx + sx * L, cy)], fill=col, width=2)
            od.line([(cx, cy), (cx, cy + sy * L)], fill=col, width=2)
        dst.alpha_composite(ov)


def scanlines(dst, x, y, w, h, count=5, alpha=18):
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(count):
        yy = y + int((i + 1) * h / (count + 1))
        od.line([(x + 8, yy), (x + w - 8, yy)], fill=(0, 212, 255, alpha), width=1)
    dst.alpha_composite(ov)


def chip(dst, txt, x, y, accent, size=24, font_file=FONT_BOLD, fill=WHITE, pad_x=18, pad_y=8,
         tracking=2, bg=(5, 20, 40)):
    f = K.font(font_file, size)
    d = ImageDraw.Draw(dst)
    widths = [d.textlength(ch, font=f) for ch in txt]
    tw = sum(widths) + tracking * (len(txt) - 1)
    asc, desc = f.getmetrics()
    th = asc + desc
    w = int(tw + pad_x * 2)
    h = int(th + pad_y * 2)
    grad_rect(dst, x, y, w, h, bg, mix(bg, accent, 0.18), radius=h // 2, outline=accent,
              outline_alpha=235, width=2)
    draw_text(dst, txt, x + pad_x, y + h / 2.0, font_file, size, fill, anchor="lm", tracking=tracking)
    return w, h


def button(dst, x, y, w, h, txt, style="secondary", size=22):
    colors = {
        "primary": (BLUE, BLUE_DEEP, CYAN, WHITE),
        "secondary": (BG_RAISED, BG_CARD, CYAN, TEXT),
        "gold": (GOLD, (150, 96, 10), (255, 220, 120), INK),
        "disabled": (DISABLED, DISABLED_DEEP, DIM, DISABLED_TEXT),
    }[style]
    grad_rect(dst, x, y, w, h, colors[0], colors[1], radius=8, outline=colors[2], outline_alpha=230, width=2)
    draw_text(dst, txt, x + w / 2.0, y + h / 2.0 - 1, FONT_BOLD, size, colors[3], anchor="mm")


def build_tag(dst):
    d = ImageDraw.Draw(dst)
    d.line([(70, 1024), (88, 1024)], fill=CYAN + (255,), width=3)
    draw_text(dst, "0.55.0", 100, 1024, FONT_SEMI, 24, (118, 148, 186), anchor="lm", tracking=2)


def alarm_edge(dst, color=RED, strength=0.55, spread=120.0):
    arr = np.array(dst.convert("RGB")).astype(np.float32)
    xs = np.arange(W)[None, :]
    ys = np.arange(H)[:, None]
    d = np.minimum.reduce([
        np.broadcast_to(xs, (H, W)),
        np.broadcast_to(W - 1 - xs, (H, W)),
        np.broadcast_to(ys, (H, W)),
        np.broadcast_to(H - 1 - ys, (H, W)),
    ]).astype(np.float32)
    a = strength * np.clip(1.0 - d / spread, 0, 1) ** 2.1
    col = np.array(color, dtype=np.float32)[None, None, :]
    out = arr * (1 - a[..., None]) + col * a[..., None]
    dst.paste(Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).convert("RGBA"))


def rays(dst, cx, cy, r0, r1, n=20, colors=(CYAN, GOLD), alpha=190, seed=0):
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(n):
        a0 = (i / n) * math.tau + seed
        half = (math.tau / n) * 0.22
        col = colors[i % len(colors)] + (alpha if i % 2 == 0 else alpha // 2,)
        pts = [
            (cx + math.cos(a0 - half * 0.4) * r0, cy + math.sin(a0 - half * 0.4) * r0),
            (cx + math.cos(a0 - half) * r1, cy + math.sin(a0 - half) * r1),
            (cx + math.cos(a0 + half) * r1, cy + math.sin(a0 + half) * r1),
            (cx + math.cos(a0 + half * 0.4) * r0, cy + math.sin(a0 + half * 0.4) * r0),
        ]
        od.polygon(pts, fill=col)
    ov = ov.filter(ImageFilter.GaussianBlur(1.2))
    dst.alpha_composite(ov)


def ground_shadow(dst, cx, cy, rw, rh, alpha=130):
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(ov).ellipse([cx - rw, cy - rh, cx + rw, cy + rh], fill=(0, 4, 12, alpha))
    ov = ov.filter(ImageFilter.GaussianBlur(max(4, rh * 0.45)))
    dst.alpha_composite(ov)


def glow_ring(dst, cx, cy, rw, rh=None, color=CYAN, width=5, alpha=230, blur=14):
    rh = rw * 0.34 if rh is None else rh
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.ellipse([cx - rw, cy - rh, cx + rw, cy + rh], outline=color + (alpha,), width=width)
    dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(blur)))
    dst.alpha_composite(ov)
    d = ImageDraw.Draw(dst)
    d.ellipse([cx - rw, cy - rh, cx + rw, cy + rh], outline=color + (255,), width=width)


def stick(dst, img, cx, bottom, height, flip=False, alpha=1.0):
    im = img
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    sc = height / im.height
    s = im.resize((max(1, int(im.width * sc)), max(1, int(height))), Image.LANCZOS)
    K.composite_alpha(dst, s, cx - s.width / 2.0, bottom - s.height, alpha)


def card_icon(dst, cx, cy, scale=1.0, angle=-14):
    """Small gold card in the runner's hand (matches the pack/card gold accent)."""
    cw, ch = int(48 * scale), int(66 * scale)
    ys = np.linspace(0, 1, ch, dtype=np.float32)
    arr = np.zeros((ch, cw, 4), dtype=np.uint8)
    for i, (a, b) in enumerate(zip((255, 242, 196), (170, 59, 24))):
        arr[:, :, i] = np.clip(a + (b - a) * ys, 0, 255).astype(np.uint8)[:, None]
    arr[:, :, 3] = 255
    card = Image.fromarray(arr, "RGBA")
    mask = rounded_mask(cw, ch, max(3, int(7 * scale)))
    card.putalpha(mask)
    d = ImageDraw.Draw(card)
    d.rounded_rectangle([0, 0, cw - 1, ch - 1], radius=max(3, int(7 * scale)), outline=(255, 250, 226, 255), width=max(2, int(3 * scale)))
    ix, iy = cw // 2, ch // 2
    r = int(12 * scale)
    d.polygon([(ix, iy - r), (ix + r, iy), (ix, iy + r), (ix - r, iy)], fill=(24, 42, 74, 235), outline=(255, 244, 200, 255))
    d.rectangle([int(cw * 0.22), int(ch * 0.76), int(cw * 0.78), int(ch * 0.82)], fill=(255, 244, 200, 230))
    if abs(angle) > 0.1:
        card = card.rotate(angle, resample=Image.BICUBIC, expand=True)
    K.paste_glow(dst, GOLD, cx, cy, int(64 * scale), 0.5, 2.0)
    K.composite_alpha(dst, card, cx - card.width / 2.0, cy - card.height / 2.0)


# ---------------------------------------------------------------- scene elements
def draw_hatch_pad(dst, cx, cy, rw):
    rh = rw * 0.32
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.ellipse([cx - rw, cy - rh, cx + rw, cy + rh], fill=(10, 30, 58, 255), outline=CYAN + (190,), width=4)
    od.ellipse([cx - rw * 0.78, cy - rh * 0.74, cx + rw * 0.78, cy + rh * 0.74], outline=BLUE + (200,), width=3)
    dst.alpha_composite(ov)
    glow_ring(dst, cx, cy, rw * 0.86, rh * 0.82, color=CYAN, width=5, alpha=240, blur=18)
    glow_ring(dst, cx, cy, rw * 0.52, rh * 0.5, color=CYAN_SOFT, width=3, alpha=180, blur=10)
    # hatch ticks around the outer ring
    d = ImageDraw.Draw(dst)
    for i in range(16):
        a = (i / 16.0) * math.tau
        x0, y0 = cx + math.cos(a) * rw * 0.93, cy + math.sin(a) * rh * 0.93
        x1, y1 = cx + math.cos(a) * rw * 1.03, cy + math.sin(a) * rh * 1.03
        d.line([(x0, y0), (x1, y1)], fill=CYAN + (190,), width=3)


def draw_speed_gate(dst, cx, base_y, w, h, accent, speed_label, zone_label):
    x0, x1 = cx - w / 2.0, cx + w / 2.0
    top = base_y - h
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    # portal fill
    portal = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pd = ImageDraw.Draw(portal)
    pd.rounded_rectangle([x0 + 14, top + 18, x1 - 14, base_y - 2], radius=60, fill=accent + (20,))
    dst.alpha_composite(portal)
    # pillars
    pw = 30
    for px in (x0, x1 - pw):
        grad_rect(dst, px, top + 26, pw, h - 26, (18, 44, 82), (7, 22, 44), radius=8,
                  outline=accent, outline_alpha=225, width=3)
        od.line([(px + pw / 2.0, top + 50), (px + pw / 2.0, base_y - 26)], fill=accent + (230,), width=5)
        grad_rect(dst, px - 10, base_y - 16, pw + 20, 26, (20, 46, 86), (8, 22, 44), radius=6,
                  outline=accent, outline_alpha=180, width=2)
    # arch beam
    grad_rect(dst, x0 - 12, top, w + 24, 42, (20, 46, 90), (10, 25, 50), radius=18,
              outline=accent, outline_alpha=235, width=3)
    od.line([(x0 + 18, top + 12), (x1 - 18, top + 12)], fill=accent + (200,), width=3)
    dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(10)))
    dst.alpha_composite(ov)
    # sign plate
    sw, sh = w - 8, 82
    sx, sy = cx - sw / 2.0, top - sh + 16
    glass_card(dst, sx, sy, sw, sh, top=(12, 32, 62), bottom=(7, 20, 42), outline=accent,
               outline_alpha=235, radius=8, width=2)
    draw_text(dst, speed_label, cx, sy + sh * 0.34, FONT_HEAD, 23, WHITE, anchor="mm", tracking=1)
    draw_text(dst, zone_label, cx, sy + sh * 0.72, FONT_BOLD, 19, accent, anchor="mm", tracking=1)


def draw_solar_trail(dst, pts, widths=(54, 36, 16), core=(255, 246, 206), col=LEGENDARY, fade=(196, 122, 18)):
    n = len(pts)
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    main = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    md = ImageDraw.Draw(main)
    for i in range(n - 1):
        t = i / max(1, n - 2)
        c = mix(col, fade, t)
        wdt = widths[0] * (1 - 0.55 * t)
        gd.line([pts[i], pts[i + 1]], fill=col + (int(155 * (1 - 0.55 * t)),), width=int(wdt * 1.6), joint="curve")
        md.line([pts[i], pts[i + 1]], fill=c + (int(230 * (1 - 0.55 * t)),), width=max(4, int(wdt)), joint="curve")
    dst.alpha_composite(glow.filter(ImageFilter.GaussianBlur(20)))
    dst.alpha_composite(main)
    core_l = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core_l)
    for i in range(n - 1):
        t = i / max(1, n - 2)
        cd.line([pts[i], pts[i + 1]], fill=core + (int(250 * (1 - 0.3 * t)),), width=max(3, int(10 * (1 - 0.45 * t))), joint="curve")
    dst.alpha_composite(core_l.filter(ImageFilter.GaussianBlur(2)))
    dst.alpha_composite(core_l)
    # spark dots along the trail
    d = ImageDraw.Draw(dst)
    for i, p in enumerate(pts):
        if i % 7 == 3:
            r = 3 + (i % 5)
            d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=(255, 244, 196, 230))


def bezier(p0, p1, p2, n=42):
    out = []
    for i in range(n):
        t = i / (n - 1.0)
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        out.append((x, y))
    return out


def draw_treadmill(dst, x, y, w=330):
    """Compact dark treadmill with cyan belt strips and a small console (plot treadmill look)."""
    # deck (slight top-down angle)
    deck = [(x, y), (x + w, y), (x + w + 34, y + 62), (x - 20, y + 62)]
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.polygon(deck, fill=(10, 26, 50, 255), outline=CYAN + (190,))
    # belt surface
    belt = [(x + 34, y + 12), (x + w - 30, y + 12), (x + w - 8, y + 48), (x + 12, y + 48)]
    od.polygon(belt, fill=(4, 14, 30, 255), outline=BLUE + (170,))
    # belt chevrons
    for i in range(8):
        bx = x + 46 + i * (w - 100) / 8.0
        od.line([(bx, y + 18), (bx - 14, y + 42)], fill=CYAN + (120,), width=3)
    # cyan side strips
    od.line([(x + 6, y + 4), (x - 14, y + 58)], fill=CYAN + (245,), width=6)
    od.line([(x + w - 4, y + 4), (x + w + 30, y + 58)], fill=CYAN + (245,), width=6)
    # console post and handrail on the right
    od.rectangle([x + w - 40, y - 98, x + w - 22, y + 4], fill=(12, 30, 58, 255), outline=CYAN + (180,), width=2)
    od.line([(x + w - 34, y - 82), (x + w + 14, y - 6), (x + w + 6, y + 6)], fill=(16, 40, 76, 255), width=10, joint="curve")
    od.line([(x + w - 34, y - 82), (x + w + 14, y - 6), (x + w + 6, y + 6)], fill=CYAN + (170,), width=2, joint="curve")
    od.rounded_rectangle([x + 2, y + 62, x + w + 28, y + 76], radius=6, fill=(8, 22, 44, 255), outline=CYAN + (160,), width=2)
    dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(10)))
    dst.alpha_composite(ov)
    glass_card(dst, x + w - 86, y - 148, 92, 60, top=(12, 34, 64), bottom=(6, 20, 42),
               outline=CYAN, outline_alpha=235, radius=8, width=2)
    draw_text(dst, "TRAIN", x + w - 40, y - 118, FONT_BOLD, 22, CYAN_SOFT, anchor="mm", tracking=1)


# ---------------------------------------------------------------- 1. hatch moment
def thumb_hatch():
    dst = make_bg(GOLD, glow_xy=(520, 560), glow_radius=700, glow_alpha=0.2)
    # light burst behind the ripping card
    rays(dst, 485, 610, 55, 365, n=22, colors=(GOLD, CYAN), alpha=110, seed=0.2)
    K.paste_glow(dst, GOLD, 470, 600, 430, 0.38, 2.0)
    K.paste_glow(dst, CYAN, 560, 660, 420, 0.30, 2.2)

    draw_hatch_pad(dst, 520, 872, 410)
    # floor cracks from the hatch pad
    d = ImageDraw.Draw(dst)
    for ang, ln in ((0.25, 210), (2.85, 190), (3.55, 160), (5.6, 170)):
        p0 = (520 + math.cos(ang) * 380, 872 + math.sin(ang) * 118)
        p1 = (520 + math.cos(ang) * (380 + ln), 872 + math.sin(ang) * (118 + ln * 0.34))
        d.line([p0, p1], fill=CYAN + (70,), width=3)
        mid = ((p0[0] + p1[0]) / 2 + 14, (p0[1] + p1[1]) / 2 - 8)
        d.line([mid, p1], fill=CYAN + (55,), width=2)

    # ripping card pack (real Blender still) splitting open
    pack = load_still("pack_p6")
    ground_shadow(dst, 470, 838, 240, 50, alpha=150)
    stick(dst, pack, 470, 828, 430)
    # bright rip seam across the opening card + flying shards
    seam = [(469, 520), (452, 556), (470, 586), (450, 622), (468, 654), (452, 692)]
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.line(seam, fill=(255, 250, 220, 255), width=9, joint="curve")
    dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(14)))
    dst.alpha_composite(ov)
    d2 = ImageDraw.Draw(dst)
    d2.line(seam, fill=(255, 255, 244, 255), width=4, joint="curve")
    for tri in (((512, 552), (540, 528), (534, 570)), ((500, 512), (536, 496), (522, 530)),
                ((540, 602), (574, 590), (552, 624))):
        d2.polygon(tri, fill=(255, 232, 148, 240), outline=(255, 250, 226, 255))
    K.paste_glow(dst, (255, 246, 200), 458, 606, 110, 0.55, 2.0)

    # unit standing up out of the burst (real Blender still)
    hero = load_still("p2-09_idle")
    ground_shadow(dst, 646, 836, 190, 44, alpha=160)
    stick(dst, hero, 646, 840, 455)
    K.paste_glow(dst, CYAN, 646, 770, 300, 0.22, 2.4)

    # sparks
    rng = np.random.default_rng(57)
    d = ImageDraw.Draw(dst)
    for _ in range(42):
        ang = rng.uniform(0, math.tau)
        rad = rng.uniform(120, 470)
        x = 520 + math.cos(ang) * rad
        y = 650 + math.sin(ang) * rad * 0.72
        if x > 900:
            continue
        r = rng.uniform(2, 6)
        col = GOLD if rng.random() < 0.55 else CYAN
        d.ellipse([x - r, y - r, x + r, y + r], fill=col + (220,))

    headline(dst, "HATCHED!", 84, 74, 86, fill=WHITE, glow=GOLD, tracking=3, glow_radius=30)
    headline(dst, "TAP YOUR PLOT. 30s HATCH.", 90, 188, 34, fill=CYAN_SOFT, glow=None,
             font_file=FONT_BOLD, tracking=2, glow_radius=0)
    chip(dst, "RARE HATCH!", 90, 246, EPIC, size=24, fill=WHITE, tracking=2)
    build_tag(dst)
    return dst


# ---------------------------------------------------------------- 2. guardian chase
def thumb_chase():
    dst = make_bg(MYTHIC, glow_xy=(460, 570), glow_radius=760, glow_alpha=0.2)
    # zone lane on the left
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    lane = [(20, 820), (720, 760), (860, 830), (150, 1010), (-60, 1010)]
    od.polygon(lane, fill=(8, 24, 48, 200), outline=(0, 212, 255, 120))
    for i in range(5):
        t = i / 5.0
        y0 = 805 + t * 120
        od.line([(60 + t * 60, y0), (700 + t * 80, y0 - 44)], fill=CYAN + (80,), width=4)
    dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(0.5)))
    K.paste_glow(dst, MYTHIC, 640, 700, 340, 0.30, 2.2)

    # player running home (real Blender still)
    hero = load_still("p6-09_run")
    ground_shadow(dst, 300, 852, 170, 38, alpha=170)
    stick(dst, hero, 300, 852, 380, flip=False)
    # card in the player's hand
    card_icon(dst, 190, 666, scale=0.92)

    # guardian in pursuit (real Blender still), larger and towering behind
    guard = load_still("g6_run")
    ground_shadow(dst, 688, 858, 240, 56, alpha=180)
    stick(dst, guard, 688, 862, 600)
    K.paste_glow(dst, MYTHIC, 688, 600, 360, 0.26, 2.0)

    # motion streaks between them
    d = ImageDraw.Draw(dst)
    for i, (x0, y0, x1, y1) in enumerate(((330, 640, 460, 660), (350, 700, 500, 720), (318, 760, 470, 785))):
        d.line([(x0, y0), (x1, y1)], fill=(255, 130, 140, 150 - i * 25), width=5)

    alarm_edge(dst, RED, strength=0.55, spread=130)
    # small second pulse band
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.rounded_rectangle([20, 20, W - 21, H - 21], radius=26, outline=RED + (150,), width=4)
    dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(8)))

    chip(dst, "GUARDIAN SPOTTED", 84, 72, RED, size=25, fill=WHITE, tracking=2)
    headline(dst, "CHASE! RUN HOME", 84, 138, 78, fill=(255, 242, 242), glow=RED, tracking=2,
             glow_radius=30, max_width=1040)
    headline(dst, "GUARDIAN OVERDRIVE AFTER 12s", 90, 248, 32, fill=(255, 170, 178), glow=None,
             font_file=FONT_BOLD, tracking=2, glow_radius=0)
    build_tag(dst)
    return dst


# ---------------------------------------------------------------- 3. summon distract
def summon_cutout():
    im = Image.open(ROOT / "promo" / "units_v3" / "p3-06_390.png").convert("RGB")
    arr = np.array(im)
    bg = np.array([36, 20, 56])
    h, w, _ = arr.shape
    diff = arr.astype(np.int32) - bg.astype(np.int32)
    close = np.sqrt((diff * diff).sum(axis=2)) <= 20
    mask = np.zeros((h, w), dtype=bool)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if close[y, x] and not mask[y, x]:
                mask[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if close[y, x] and not mask[y, x]:
                mask[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not mask[ny, nx] and close[ny, nx]:
                mask[ny, nx] = True
                dq.append((ny, nx))
    alpha = np.where(mask, 0, 255).astype(np.uint8)
    a_img = Image.fromarray(alpha, "L").filter(ImageFilter.GaussianBlur(0.5))
    out = im.convert("RGBA")
    out.putalpha(a_img)
    return out.crop(out.getbbox())


def thumb_summon():
    dst = make_bg(EPIC, glow_xy=(480, 560), glow_radius=720, glow_alpha=0.22)
    K.paste_glow(dst, EPIC, 490, 640, 380, 0.26, 2.2)
    # purple summon circle at the caster's feet
    ground_shadow(dst, 490, 846, 190, 42, alpha=150)
    glow_ring(dst, 492, 850, 175, 58, color=EPIC, width=5, alpha=235, blur=16)
    glow_ring(dst, 492, 850, 118, 38, color=(215, 180, 255), width=3, alpha=200, blur=8)

    # player escaping left with the card (real still)
    hero = load_still("p6-09_run")
    ground_shadow(dst, 196, 838, 140, 34, alpha=160)
    stick(dst, hero, 196, 840, 330)
    card_icon(dst, 102, 688, scale=0.78)

    # guardian turned toward the summon (real still, flipped so it faces left)
    guard = load_still("g3_idle")
    ground_shadow(dst, 752, 842, 215, 50, alpha=175)
    stick(dst, guard, 752, 846, 540, flip=True)

    # GOSU summon (real 0.55.0 model render, trimmed from its preview plate)
    gosu = summon_cutout()
    ground_shadow(dst, 490, 850, 150, 36, alpha=150)
    stick(dst, gosu, 490, 848, 470)

    # purple attention arcs pulling the guardian's focus to the summon
    for k, off in enumerate((0, 26, 52)):
        pts = bezier((748, 596 - off * 0.4), (672, 430 - off * 0.7), (540, 468 - off * 0.5), n=32)
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(len(pts) - 1):
            t = i / (len(pts) - 1)
            od.line([pts[i], pts[i + 1]], fill=EPIC + (int(190 * (1 - t * 0.65)),), width=6, joint="curve")
        dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(7)))
        dst.alpha_composite(ov)
    # chevrons pointing at the summon
    d = ImageDraw.Draw(dst)
    for px, py in ((640, 500), (598, 474), (558, 460)):
        d.line([(px - 10, py - 14), (px - 24, py), (px - 10, py + 14)], fill=(225, 196, 255, 245), width=7, joint="curve")

    headline(dst, "GOSU", 84, 72, 92, fill=WHITE, glow=EPIC, tracking=4, glow_radius=32)
    headline(dst, "EPIC SUMMON", 90, 190, 38, fill=(220, 190, 255), glow=None, font_file=FONT_BOLD,
             tracking=3, glow_radius=0)
    headline(dst, "PULLS ONE GUARDIAN FOR 20s", 90, 244, 31, fill=CYAN_SOFT, glow=None, font_file=FONT_BOLD,
             tracking=2, glow_radius=0)
    chip(dst, "ACTIVE 17s", 90, 306, EPIC, size=24, fill=WHITE, tracking=2)
    build_tag(dst)
    return dst


# ---------------------------------------------------------------- 4. trail between gates
def thumb_trail():
    dst = make_bg(LEGENDARY, glow_xy=(500, 570), glow_radius=700, glow_alpha=0.2)
    # lane pad
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.polygon([(70, 900), (880, 860), (930, 940), (130, 1010)], fill=(8, 24, 48, 210), outline=CYAN + (90,))
    od.line([(90, 930), (860, 894)], fill=CYAN + (70,), width=3)
    dst.alpha_composite(ov)

    # two Speed gates, the runner and the gold Solar Streak trail between them
    draw_speed_gate(dst, 215, 930, 262, 540, CYAN, "SPEED 100", "ZONE 2 · BOOKSTORE ROW")
    draw_speed_gate(dst, 806, 930, 246, 510, BLUE, "SPEED 200", "ZONE 3 · PRINT HOUSE")

    pts = bezier((104, 906), (300, 952), (510, 704), n=46)
    draw_solar_trail(dst, pts)
    K.paste_glow(dst, LEGENDARY, 380, 800, 330, 0.25, 2.0)

    hero = load_still("p6-09_run")
    ground_shadow(dst, 520, 884, 150, 34, alpha=165)
    stick(dst, hero, 520, 888, 390)

    # speed lines
    d = ImageDraw.Draw(dst)
    for i in range(6):
        y = 560 + i * 42
        x0 = 610 + (i % 3) * 22
        d.line([(x0, y), (x0 + 120 - i * 8, y - 12)], fill=(255, 240, 190, 120 - i * 14), width=4)

    headline(dst, "SOLAR STREAK", 84, 70, 84, fill=(255, 250, 232), glow=LEGENDARY, tracking=2,
             glow_radius=30, max_width=1030)
    chip(dst, "LEGENDARY TRAIL", 90, 190, LEGENDARY, size=26, fill=WHITE, tracking=2)
    headline(dst, "SPRINT THROUGH THE SPEED GATES", 90, 254, 30, fill=CYAN_SOFT, glow=None,
             font_file=FONT_BOLD, tracking=2, glow_radius=0)
    build_tag(dst)
    return dst


# ---------------------------------------------------------------- 5. treadmill speed ring
def thumb_treadmill():
    dst = make_bg(CYAN, glow_xy=(500, 560), glow_radius=720, glow_alpha=0.2)
    # plot deck in the left half
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.polygon([(30, 742), (870, 716), (930, 902), (70, 1000)], fill=(8, 24, 48, 215), outline=CYAN + (110,))
    for i in range(6):
        x0 = 90 + i * 140
        od.line([(x0, 752), (x0 + 30, 985)], fill=CYAN + (45,), width=3)
    od.line([(40, 880), (905, 852)], fill=CYAN + (60,), width=3)
    dst.alpha_composite(ov)

    # units walking behind the ring (real stills)
    for name, cx, bottom, hgt, flip in (
        ("p1-04_run", 560, 778, 236, False),
        ("p6-02_run", 692, 788, 248, False),
        ("p3-07_run", 820, 798, 238, True),
    ):
        ground_shadow(dst, cx, bottom - 4, 84, 20, alpha=130)
        stick(dst, load_still(name), cx, bottom, hgt, flip=flip)

    # treadmill and its cyan speed ring in the plot front
    draw_treadmill(dst, 150, 770, w=290)
    ground_shadow(dst, 566, 866, 180, 44, alpha=150)
    glow_ring(dst, 566, 866, 178, 60, color=CYAN, width=6, alpha=240, blur=20)
    glow_ring(dst, 566, 866, 128, 42, color=CYAN_SOFT, width=4, alpha=210, blur=10)
    K.paste_glow(dst, CYAN, 566, 820, 280, 0.30, 2.0)

    # floating Speed ring label (real PlotMachineLogic text, 3 lines)
    lx, ly, lw, lh = 322, 338, 566, 162
    glass_card(dst, lx, ly, lw, lh, top=(12, 34, 64), bottom=(5, 20, 40), outline=CYAN,
               outline_alpha=235, radius=12, width=3, ticks=True, shadow=True)
    draw_text(dst, "SPEED UPGRADE · LV 0", lx + lw / 2.0, ly + 36, FONT_HEAD, 27, WHITE, anchor="mm", tracking=1)
    draw_text(dst, "NEXT $170  +31 SPEED", lx + lw / 2.0, ly + 86, FONT_BOLD, 35, CYAN, anchor="mm", tracking=1)
    draw_text(dst, "STEP INTO THE RING", lx + lw / 2.0, ly + 130, FONT_SEMI, 25, MUTED, anchor="mm", tracking=2)

    headline(dst, "STEP INTO THE RING", 84, 72, 76, fill=WHITE, glow=CYAN, tracking=2,
             glow_radius=30, max_width=1000)
    headline(dst, "TREADMILL SPEED RING · PLOT FRONT", 90, 182, 31, fill=CYAN_SOFT, glow=None,
             font_file=FONT_BOLD, tracking=2, glow_radius=0)
    build_tag(dst)
    return dst


# ---------------------------------------------------------------- shared HUD panels
def draw_panel(dst, x, y, w, h, title):
    glass_card(dst, x, y, w, h, top=(9, 24, 48), bottom=BG_DEEP, outline=CYAN, outline_alpha=230,
               radius=14, width=3, ticks=True, shadow=True)
    grad_rect(dst, x, y, w, 64, (12, 34, 64), (10, 25, 50), radius=14, outline=CYAN,
              outline_alpha=120, width=2, corners=(True, True, False, False))
    draw_text(dst, title, x + 24, y + 32, FONT_HEAD, 34, WHITE, anchor="lm", tracking=3)
    d = ImageDraw.Draw(dst)
    d.line([(x + 3, y + 65), (x + w - 3, y + 65)], fill=CYAN + (230,), width=3)
    grad_rect(dst, x + w - 58, y + 11, 44, 42, BG_RAISED, BG_CARD, radius=8, outline=CYAN,
              outline_alpha=200, width=2)
    draw_text(dst, "X", x + w - 36, y + 31, FONT_BOLD, 25, TEXT, anchor="mm")


LB_ROWS = [
    ("ManhwaKing", "12.4K"), ("PackHunter", "9.8K"), ("SeoulReader", "7.6K"),
    ("NightPull", "5.2K"), ("RiftRunner", "4.1K"), ("CardShark", "3.4K"),
    ("ZoneSix", "2.9K"), ("Moonlit", "2.6K"), ("TraineeX", "2.2K"), ("PlotOne", "1.9K"),
]


# ---------------------------------------------------------------- 6. daily panel + goal card
def thumb_daily():
    dst = make_bg(CYAN, glow_xy=(430, 520), glow_radius=700, glow_alpha=0.16)
    px, py, pw = 84, 264, 680

    # first-goal HUD card (real FirstHelpLogic text)
    gx, gy, gw, gh = 84, 76, 680, 152
    glass_card(dst, gx, gy, gw, gh, top=BG_CARD, bottom=BG_CHIP, outline=CYAN,
               outline_alpha=170, radius=16, width=2, shadow=True)
    draw_text(dst, "Hatch your first unit", gx + 26, gy + 32, FONT_HEAD, 25, CYAN_SOFT, anchor="lm", tracking=1)
    draw_text(dst, "Tap your plot. 30s hatch.", gx + 26, gy + 74, FONT_BOLD, 37, WHITE, anchor="lm", tracking=1)
    grad_rect(dst, gx + 26, gy + 112, gw - 52, 16, BG_INNER, BG_INNER, radius=8, outline=BLUE,
              outline_alpha=170, width=2)
    fw = int((gw - 56) * 0.35)
    grad_rect(dst, gx + 28, gy + 114, fw, 12, CYAN, BLUE, radius=6)

    # DAILY GOALS panel (real DailyLogic set 1 + real HudClient labels)
    rows_h = [112, 118, 118, 118]
    ph = 64 + 16 + rows_h[0] + 12 + sum(rows_h[1:]) + 2 * 10 + 54 + 18
    draw_panel(dst, px, py, pw, ph, "DAILY GOALS")
    cx, cw = px + 20, pw - 40
    ry = py + 64 + 16

    # streak row
    glass_card(dst, cx, ry, cw, rows_h[0], top=BG_CARD, bottom=BG_CHIP, outline=BLUE,
               outline_alpha=155, radius=10, width=2)
    grad_rect(dst, cx + 6, ry + 10, 6, rows_h[0] - 20, CYAN, CYAN, radius=3)
    draw_text(dst, "DAILY STREAK", cx + 24, ry + 26, FONT_HEAD, 17, CYAN_SOFT, anchor="lm", tracking=2)
    draw_text(dst, "3 DAYS", cx + 24, ry + 58, FONT_HEAD, 25, WHITE, anchor="lm", tracking=1)
    draw_text(dst, "Next streak bonus: day 7 (+$700)", cx + 24, ry + 88, FONT_SEMI, 22, MUTED, anchor="lm")
    for i in range(7):
        mx = cx + cw - 20 - (7 - i) * 28
        my = ry + rows_h[0] - 34
        on = i < 3
        grad_rect(dst, mx, my, 22, 22, CYAN if on else BG_INNER, CYAN if on else BG_INNER,
                  radius=4, outline=CYAN if on else BLUE, outline_alpha=235 if on else 120, width=2)
    ry += rows_h[0] + 12

    goals = [
        ("Hatch 3 units", "2 / 3", 2 / 3, 200, "disabled", "CLAIM"),
        ("Run a treadmill level", "1 / 1", 1.0, 250, "gold", "CLAIM"),
        ("Earn $400 from income", "400 / 400", 1.0, 180, "gold", "CLAIM"),
    ]
    _m = ImageDraw.Draw(dst)
    avail = (cx + cw - 166) - (cx + 24) - 26
    lsize = 29
    while lsize > 18 and any(
        _m.textlength(g[0], font=K.font(FONT_BOLD, lsize)) > avail - _m.textlength(g[1], font=K.font(FONT_SEMI, 23))
        for g in goals
    ):
        lsize -= 1
    label_size = lsize
    for label, prog, ratio, reward, style, btn in goals:
        glass_card(dst, cx, ry, cw, 118, top=BG_CARD, bottom=BG_CHIP, outline=BLUE,
                   outline_alpha=155, radius=10, width=2)
        grad_rect(dst, cx + 6, ry + 10, 6, 118 - 20, BLUE, BLUE, radius=3)
        draw_text(dst, label, cx + 24, ry + 28, FONT_BOLD, label_size, WHITE, anchor="lm")
        draw_text(dst, prog, cx + cw - 166, ry + 27, FONT_SEMI, 23, CYAN_SOFT, anchor="rm")
        bx, bw = cx + 24, cw - 166 - 24
        grad_rect(dst, bx, ry + 48, bw, 11, BG_INNER, BG_INNER, radius=5, outline=BLUE,
                  outline_alpha=170, width=2)
        if ratio > 0:
            grad_rect(dst, bx + 2, ry + 50, max(8, int((bw - 4) * ratio)), 7, CYAN, BLUE, radius=3)
        draw_text(dst, "Reward: +$" + str(reward), cx + 24, ry + 82, FONT_MED, 22, GREEN, anchor="lm")
        button(dst, cx + cw - 144, ry + 32, 128, 54, btn, style=style, size=22)
        ry += 118 + 10

    draw_text(dst, "Resets in 7h 34m", cx + 4, ry + 16, FONT_SEMI, 22, MUTED, anchor="lm")
    build_tag(dst)
    return dst


# ---------------------------------------------------------------- 7. board + leaderboard panel
def thumb_leaderboard():
    dst = make_bg(GOLD, glow_xy=(400, 500), glow_radius=700, glow_alpha=0.15)
    K.paste_glow(dst, CYAN, 1500, 360, 500, 0.13, 2.4)

    # ---- in-world top 10 base board (left)
    bx, by, bw, bh = 62, 84, 566, 760
    # pedestal legs and base
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.polygon([(bx + 96, by + bh - 8), (bx + 160, by + bh - 8), (bx + 144, 966), (bx + 112, 966)],
               fill=(9, 26, 50, 255), outline=CYAN + (130,))
    od.polygon([(bx + bw - 160, by + bh - 8), (bx + bw - 96, by + bh - 8), (bx + bw - 112, 966), (bx + bw - 144, 966)],
               fill=(9, 26, 50, 255), outline=CYAN + (130,))
    od.rounded_rectangle([bx + 44, 958, bx + bw - 44, 982], radius=8, fill=(12, 32, 60, 255), outline=CYAN + (160,), width=2)
    dst.alpha_composite(ov)
    glass_card(dst, bx, by, bw, bh, top=(10, 28, 54), bottom=(5, 18, 36), outline=CYAN,
               outline_alpha=210, radius=12, width=5, ticks=True, shadow=True)
    # physical frame screws
    d = ImageDraw.Draw(dst)
    for sx, sy in ((bx + 18, by + 18), (bx + bw - 18, by + 18), (bx + 18, by + bh - 18), (bx + bw - 18, by + bh - 18)):
        d.ellipse([sx - 5, sy - 5, sx + 5, sy + 5], fill=(30, 62, 108), outline=CYAN + (180,), width=2)

    draw_text(dst, "TOP 10", bx + bw / 2.0, by + 46, FONT_HEAD, 44, WHITE, anchor="mm", tracking=5)
    draw_text(dst, "INCOME PER SECOND", bx + bw / 2.0, by + 92, FONT_HEAD, 17, CYAN_SOFT, anchor="mm", tracking=2)
    d.line([(bx + 26, by + 118), (bx + bw - 26, by + 118)], fill=CYAN + (200,), width=3)
    row_y = by + 132
    for i, (name, inc) in enumerate(LB_ROWS):
        rh = 58
        if i % 2 == 0:
            glass_card(dst, bx + 18, row_y, bw - 36, rh - 4, top=BG_CARD, bottom=BG_CARD,
                       outline=BLUE, outline_alpha=90, radius=6, width=1)
        draw_text(dst, "#" + str(i + 1), bx + 34, row_y + rh / 2.0 - 2, FONT_HEAD, 19,
                  CYAN if i < 3 else CYAN_SOFT, anchor="lm")
        draw_text(dst, name, bx + 96, row_y + rh / 2.0 - 2, FONT_BOLD, 27, WHITE, anchor="lm")
        draw_text(dst, "+$" + inc + "/s", bx + bw - 34, row_y + rh / 2.0 - 2, FONT_BOLD, 24, GREEN, anchor="rm")
        row_y += rh

    # ---- LEADERBOARD panel (upper right, above the lower-right overlay corner)
    px, py, pw, ph = 1134, 64, 716, 704
    draw_panel(dst, px, py, pw, ph, "LEADERBOARD")
    ix, iw = px + 18, pw - 36
    iy = py + 78
    glass_card(dst, ix, iy, iw, 38, top=BG_CARD, bottom=BG_CARD, outline=BLUE, outline_alpha=150,
               radius=7, width=1)
    draw_text(dst, "TOP 10 · INCOME PER SECOND", ix + 12, iy + 18, FONT_HEAD, 16, CYAN_SOFT, anchor="lm", tracking=1)
    ly = iy + 46
    for i, (name, inc) in enumerate(LB_ROWS):
        rh, gap = 41, 4
        glass_card(dst, ix, ly, iw, rh, top=BG_CARD, bottom=BG_CHIP, outline=BLUE,
                   outline_alpha=155, radius=7, width=1, ticks=True)
        draw_text(dst, "#" + str(i + 1), ix + 12, ly + rh / 2.0 - 1, FONT_HEAD, 18,
                  CYAN if i < 3 else CYAN_SOFT, anchor="lm")
        draw_text(dst, name, ix + 72, ly + rh / 2.0 - 1, FONT_BOLD, 26, WHITE, anchor="lm")
        draw_text(dst, "+$" + inc + "/s", ix + iw - 14, ly + rh / 2.0 - 1, FONT_BOLD, 24, GREEN, anchor="rm")
        ly += rh + gap
    fy = py + ph - 18 - 82
    glass_card(dst, ix, fy, iw, 82, top=BG_CARD, bottom=BG_CHIP, outline=CYAN, outline_alpha=195,
               radius=8, width=2, ticks=True)
    grad_rect(dst, ix + 6, fy + 9, 5, 64, CYAN, CYAN, radius=2)
    draw_text(dst, "YOUR RANK", ix + 22, fy + 20, FONT_HEAD, 15, CYAN_SOFT, anchor="lm", tracking=2)
    draw_text(dst, "#14", ix + iw - 14, fy + 22, FONT_HEAD, 24, CYAN, anchor="rm")
    draw_text(dst, "Latecomer_77", ix + 22, fy + 54, FONT_BOLD, 27, WHITE, anchor="lm")
    draw_text(dst, "+$875/s", ix + iw - 14, fy + 54, FONT_BOLD, 25, GREEN, anchor="rm")

    build_tag(dst)
    return dst


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = [
        ("thumb_01_hatch_burst_1920x1080.png", thumb_hatch),
        ("thumb_02_guardian_chase_1920x1080.png", thumb_chase),
        ("thumb_03_summon_distract_1920x1080.png", thumb_summon),
        ("thumb_04_trail_speed_gates_1920x1080.png", thumb_trail),
        ("thumb_05_treadmill_speed_ring_1920x1080.png", thumb_treadmill),
        ("thumb_06_daily_goal_cards_1920x1080.png", thumb_daily),
        ("thumb_07_leaderboard_board_1920x1080.png", thumb_leaderboard),
    ]
    only = sys.argv[1:]
    if only:
        jobs = [(n, f) for n, f in jobs if any(o in n for o in only)]
        if not jobs:
            raise SystemExit("no thumb matches " + " ".join(only))
    for name, fn in jobs:
        img = fn().convert("RGB")
        assert img.size == (W, H), (name, img.size)
        path = OUT / name
        img.save(path, "PNG", optimize=True)
        print(f"{path.relative_to(ROOT)}  {path.stat().st_size} bytes  {img.size[0]}x{img.size[1]}")


if __name__ == "__main__":
    main()
