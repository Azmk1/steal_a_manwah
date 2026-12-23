#!/usr/bin/env python3
"""Compose the 30 s, 1920x1080, 30 fps trailer for Steal a Manhwa Pack.

  python3 promo/trailer/make_trailer.py            # render frames -> mp4 + poster + key frames
  python3 promo/trailer/make_trailer.py --frames 0,60,180   # only these frames (preview)

Needs the stills from build_stills.sh in promo/trailer/stills/, the game icon in
promo/trailer/assets/game_icon_512.png, the fonts in promo/trailer/fonts/ and the music in
promo/trailer/music/trailer_bed.wav.  ffmpeg comes from imageio-ffmpeg.
"""
import argparse
import json
import math
import random
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
W, H, FPS, TOTAL = 1920, 1080, 30, 900

# ---------------------------------------------------------------- palette
NAVY = (5, 20, 40)
NAVY2 = (10, 25, 50)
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


def hexc(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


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
        a = g.getchannel("A").point(lambda v: int(v * alpha))
        g.putalpha(a)
    dst.alpha_composite(g, (int(cx - radius), int(cy - radius)))


def composite_alpha(dst, src, x, y, alpha=1.0):
    if alpha <= 0.004:
        return
    if alpha < 0.999:
        src = src.copy()
        src.putalpha(src.getchannel("A").point(lambda v: int(v * alpha)))
    dst.alpha_composite(src, (int(x), int(y)))


_sprite_cache = {}


def make_text_sprite(text, font_file, size, fill, glow=None, glow_radius=18, glow_gain=1.0,
                     stroke=0, stroke_fill=(0, 0, 0), max_width=None, tracking=0):
    key = (text, font_file, size, fill, glow, glow_radius, glow_gain, stroke, stroke_fill, max_width, tracking)
    if key in _sprite_cache:
        return _sprite_cache[key]
    f = font(font_file, size)
    pad = int(glow_radius * 3 + stroke + 12)
    # measure
    tmp = Image.new("L", (10, 10))
    td = ImageDraw.Draw(tmp)
    if tracking:
        widths = [td.textlength(ch, font=f) for ch in text]
        tw = int(sum(widths) + tracking * (len(text) - 1))
        bbox_h = td.textbbox((0, 0), text, font=f)
    else:
        tw = int(td.textlength(text, font=f))
        bbox_h = td.textbbox((0, 0), text, font=f)
    if max_width is not None and tw > max_width:
        # shrink font size until it fits
        new_size = max(8, int(size * max_width / tw))
        return make_text_sprite(text, font_file, new_size, fill, glow, glow_radius, glow_gain, stroke, stroke_fill, max_width, tracking)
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
        crs.alpha_composite(gcol)  # double for a richer neon halo
    # crisp text: stroke then fill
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
    elif anchor == "top":
        x, y = cx - s.width / 2, cy
    else:
        x, y = cx, cy
    composite_alpha(dst, s, x, y, alpha)


def paste_scaled(dst, img, cx, cy_bottom, height, alpha=1.0, angle=0.0, anchor_bottom=True):
    """Paste an RGBA cutout at a target pixel height, bottom-centre anchored (or centre)."""
    if alpha <= 0.004:
        return
    s = img
    sc = height / img.height
    s = img.resize((max(1, int(img.width * sc)), max(1, int(height))), Image.LANCZOS)
    if abs(angle) > 0.05:
        s = s.rotate(angle, resample=Image.BICUBIC, expand=True)
    if anchor_bottom:
        x, y = cx - s.width / 2, cy_bottom - s.height
    else:
        x, y = cx - s.width / 2, cy_bottom - s.height / 2
    composite_alpha(dst, s, x, y, alpha)


_still_cache = {}


def load_still(name):
    if name not in _still_cache:
        p = HERE / "stills" / (name + ".png")
        im = Image.open(p).convert("RGBA")
        _still_cache[name] = im
    return _still_cache[name]


def trim_alpha(im, margin=6):
    bbox = im.getbbox()
    if not bbox:
        return im
    x0, y0, x1, y1 = bbox
    return im.crop((max(0, x0 - margin), max(0, y0 - margin), min(im.width, x1 + margin), min(im.height, y1 + margin)))


def rounded_mask(w, h, r):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], radius=r, fill=255)
    return m


def glass_panel(draw_img, box, radius=28, fill=(5, 20, 40, 205), line=(0, 212, 255, 235), width=3):
    d = ImageDraw.Draw(draw_img, "RGBA")
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=line, width=width)


# ---------------------------------------------------------------- shared overlays
def make_vignette(strength=0.55):
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    dx = (x - W / 2) / (W / 2)
    dy = (y - H / 2) / (H / 2)
    v = np.clip((dx * dx + dy * dy) * 0.55, 0, 1) * strength
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    arr[:, :, 3] = (v * 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


VIGNETTE = None


def flash(img, a, color=(255, 255, 255)):
    if a <= 0.004:
        return
    ov = Image.new("RGBA", (W, H), color + (int(255 * clamp(a)),))
    img.alpha_composite(ov)


def speed_lines(dst, seed, n, cx, cy, inner, color=(255, 255, 255), alpha=0.5, width=3, length=260):
    rnd = random.Random(seed)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for _ in range(n):
        ang = rnd.uniform(0, 2 * math.pi)
        r0 = rnd.uniform(inner, 1250)
        ln = rnd.uniform(length * 0.4, length)
        x0, y0 = cx + math.cos(ang) * r0, cy + math.sin(ang) * (r0 * 0.62)
        x1, y1 = cx + math.cos(ang) * (r0 + ln), cy + math.sin(ang) * ((r0 + ln) * 0.62)
        d.line([(x0, y0), (x1, y1)], fill=color + (int(255 * alpha),), width=width)
    dst.alpha_composite(ov)


# ---------------------------------------------------------------- scene 1: hook 0-4 s
S1_CRACKS = None


def build_scene1_bg():
    global S1_CRACKS
    im = vgrad([(0.0, (2, 7, 18)), (0.52, (5, 16, 36)), (0.56, (17, 26, 46)), (1.0, (5, 11, 22))])
    d = ImageDraw.Draw(im)
    # perspective stone tiles on the ground
    for i in range(-12, 13):
        x_top = 960 + i * 70
        x_bot = 960 + i * 260
        d.line([(x_top, 605), (x_bot, 1080)], fill=(30, 44, 70, 255), width=3)
    for j in range(10):
        y = 605 + int(475 * (j / 9.0) ** 1.7)
        d.line([(0, y), (W, y)], fill=(30, 44, 70, 255), width=3 if j < 6 else 4)
    # cracks radiating from the buried card
    rnd = random.Random(42)
    cracks = []
    cx, cy = 960, 760
    for b in range(11):
        ang = b * 2 * math.pi / 11 + rnd.uniform(-0.25, 0.25)
        x, y = cx + rnd.uniform(-20, 20), cy + rnd.uniform(-10, 10)
        pts = [(x, y)]
        for s in range(rnd.randint(6, 10)):
            ln = rnd.uniform(45, 110) * (1.0 - 0.05 * s)
            ang += rnd.uniform(-0.55, 0.55)
            x += math.cos(ang) * ln
            y += math.sin(ang) * ln * 0.55
            pts.append((x, y))
            if rnd.random() < 0.28:
                a2 = ang + rnd.choice([-1, 1]) * rnd.uniform(0.5, 1.0)
                bx, by = x, y
                bp = [(x, y)]
                for _ in range(rnd.randint(2, 4)):
                    bx += math.cos(a2) * ln * 0.6
                    by += math.sin(a2) * ln * 0.33
                    bp.append((bx, by))
                cracks.append(bp)
        cracks.append(pts)
    S1_CRACKS = cracks
    return im


def draw_scene1(t, frame):
    bg = build_scene1_bg() if not SCENE_CACHE.get("s1") else SCENE_CACHE["s1"]
    SCENE_CACHE["s1"] = bg
    img = bg.copy()
    pulse = 0.55 + 0.35 * math.sin(2 * math.pi * 0.9 * t)
    grow = clamp(t / 1.6)
    # dark crack base (always)
    base = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(base)
    for pts in S1_CRACKS:
        bd.line(pts, fill=(2, 4, 10, 255), width=7, joint="curve")
    img.alpha_composite(base)
    # cyan glow inside the cracks, revealed outward
    glow_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer)
    for pts in S1_CRACKS:
        n = max(1, int(len(pts) * clamp(grow * 1.3 - 0.1)))
        seg = pts[:n + 1]
        if len(seg) >= 2:
            gd.line(seg, fill=(0, 212, 255, int(190 * (0.55 + 0.45 * pulse))), width=4, joint="curve")
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(7))
    img.alpha_composite(glow_layer)
    sharp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sharp)
    for pts in S1_CRACKS:
        n = max(1, int(len(pts) * clamp(grow * 1.3 - 0.1)))
        seg = pts[:n + 1]
        if len(seg) >= 2:
            sd.line(seg, fill=(150, 240, 255, int(210 * (0.6 + 0.4 * pulse))), width=2, joint="curve")
    img.alpha_composite(sharp)

    # cyan ground light + card glow
    paste_glow(img, (0, 190, 255), 960, 770, 560, 0.50 + 0.28 * pulse, 2.2)
    paste_glow(img, (120, 235, 255), 960, 720, 250, 0.55 + 0.35 * pulse, 2.0)

    # rays from the card
    rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    rnd = random.Random(9)
    for i in range(14):
        ang = i * 2 * math.pi / 14 + t * 0.35 + rnd.uniform(-0.1, 0.1)
        ln = 520 + 120 * math.sin(t * 2.2 + i)
        w = 0.06
        p1 = (960 + math.cos(ang - w) * ln, 700 + math.sin(ang - w) * ln * 0.75)
        p2 = (960 + math.cos(ang + w) * ln, 700 + math.sin(ang + w) * ln * 0.75)
        rd.polygon([(960, 700), p1, p2], fill=(0, 212, 255, int(34 * (0.5 + 0.5 * pulse))))
    rays = rays.filter(ImageFilter.GaussianBlur(10))
    img.alpha_composite(rays)

    # the buried card (real pack model, p6)
    pack = load_still("pack_p6")
    shake_amt = 0.6 + 2.6 * clamp((t - 2.2) / 1.6)
    shake = math.sin(t * 21.0) * shake_amt
    rise = 10 * math.sin(2 * math.pi * 0.5 * t) * clamp(t / 1.5)
    ang = -10 + math.sin(t * 3.1) * 1.6 + shake * 0.5
    # zoom push at the cut
    cut = clamp((t - 3.55) / 0.45)
    zoom = 1.0 + ease_in(cut) * 0.55
    pcx, pcy = 960 + shake * 2.0, 700 + rise - 24 * cut
    paste_scaled(img, pack, pcx, pcy + 210 * zoom, 470 * zoom, alpha=1.0, angle=ang, anchor_bottom=False)
    # small floating embers
    rnd = random.Random(5)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(34):
        bx = rnd.uniform(300, 1620)
        sp = rnd.uniform(40, 120)
        by = 820 - ((t * sp + rnd.uniform(0, 900)) % 760)
        r = rnd.uniform(1.5, 4.0)
        a = int(190 * (0.4 + 0.6 * abs(math.sin(t * 2 + i))))
        od.ellipse([bx - r, by - r, bx + r, by + r], fill=(140, 240, 255, a))
    img.alpha_composite(ov)

    # "STEAL A PACK"
    sp = make_text_sprite("STEAL A PACK", "Michroma-Regular.ttf", 146, WHITE, glow=CYAN, glow_radius=16, glow_gain=1.1, stroke=4, stroke_fill=(2, 14, 30), max_width=1640)
    ts = t - 0.75
    if ts > 0:
        sc = lerp(1.55, 1.0, ease_out(ts / 0.28))
        al = clamp(ts / 0.10)
        bob = 6 * math.sin(2 * math.pi * 0.6 * t)
        paste_sprite(img, sp, 960, 250 + bob, scale=sc, alpha=al)
        # underline bar
        bw = 820 * ease_out((ts - 0.15) / 0.5)
        if bw > 0:
            paste_glow(img, CYAN, 960, 348, 300, 0.5 * al, 2.0)
            ImageDraw.Draw(img, "RGBA").rounded_rectangle([960 - bw / 2, 340, 960 + bw / 2, 350], radius=5, fill=CYAN + (235,))

    img.alpha_composite(VIGNETTE)
    flash(img, clamp((t - 3.88) / 0.12) * 0.85, (190, 245, 255))
    return img


# ---------------------------------------------------------------- scene 2: pull + RUN 4-9 s
def build_scene2_bg():
    im = vgrad([(0.0, (18, 5, 12)), (0.5, (54, 12, 28)), (0.56, (44, 10, 22)), (1.0, (14, 4, 10))])
    d = ImageDraw.Draw(im)
    # lane perspective (crimson zone 6)
    vp = (960, 420)
    for i in range(-8, 9):
        d.line([(vp[0] + i * 36, vp[1]), (vp[0] + i * 330, 1080)], fill=(120, 34, 58, 255), width=4)
    for j in range(9):
        y = vp[1] + int(660 * (j / 8.0) ** 1.8)
        d.line([(0, y), (W, y)], fill=(110, 30, 52, 255), width=3)
    # canyon walls as dark panels
    for side in (-1, 1):
        for k in range(5):
            x0 = 40 + k * 90 if side < 0 else W - 130 - k * 90
            col = (24, 7, 15)
            d.rectangle([x0, 150 - k * 22, x0 + 74, 640], fill=col)
    return im


def draw_scene2(t, frame):
    if not SCENE_CACHE.get("s2"):
        SCENE_CACHE["s2"] = build_scene2_bg()
    img = SCENE_CACHE["s2"].copy()
    lt = t - 4.0  # 0..5
    alarm = 0.5 + 0.5 * math.sin(2 * math.pi * 1.5 * lt)
    # red alarm wash
    paste_glow(img, (255, 30, 60), 960, 540, 1150, 0.26 + 0.26 * alarm, 1.6)
    # expanding alarm rings from the guardian (right side)
    gx, gy = 1330, 420
    for k in range(4):
        rt = (lt * 1.5 + k * 0.25) % 1.0
        r = 80 + rt * 420
        a = int(150 * (1 - rt))
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(ov).ellipse([gx - r, gy - r * 0.8, gx + r, gy + r * 0.8], outline=(255, 60, 90, a), width=5)
        img.alpha_composite(ov)

    # alarm chevrons (behind the characters)
    chev = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(chev)
    rs0 = lt - 2.25
    if rs0 > 0:
        for i in range(6):
            ph = ((rs0 * 1.6 + i / 6.0) % 1.0)
            x = 120 + ph * 360
            a = int(170 * (1 - ph) * clamp(rs0 / 0.2))
            cd.polygon([(x, 370), (x + 46, 370), (x + 96, 420), (x + 46, 470), (x, 470), (x + 50, 420)], fill=(255, 50, 80, a))
            cd.polygon([(W - x, 370), (W - x - 46, 370), (W - x - 96, 420), (W - x - 46, 470), (W - x, 470), (W - x - 50, 420)], fill=(255, 50, 80, a))
    img.alpha_composite(chev)

    # guardian g6 wakes BEHIND the hero
    wake = ease_out(lt / 1.3)
    g_base = 1010 + (1 - wake) * 300
    g_h = 800
    paste_glow(img, (255, 40, 80), gx, 600, 520, 0.35 + 0.35 * alarm, 2.0)
    g = load_still("g6_run")
    paste_scaled(img, g, gx + math.sin(lt * 2.4) * 6, g_base, g_h * (0.92 + 0.08 * wake), alpha=1.0, angle=math.sin(lt * 2.4) * 1.2)

    # hero + card pull on the left
    hx, h_base = 560, 1010
    pull = ease_io((lt - 0.35) / 2.5)  # 2.5 s hold-to-pull, like the game
    lean = -4 - 7 * pull + math.sin(lt * 16) * 0.8 * (1 - clamp((lt - 2.85) / 0.2))
    hero = load_still("p6-09_run")
    paste_glow(img, (0, 200, 255), hx + 190, 560, 300, 0.35 + 0.25 * pull, 2.0)
    paste_scaled(img, hero, hx, h_base, 700, alpha=1.0, angle=lean)

    # the card slides out of the ground (held in front of the hero)
    pack = load_still("pack_p6")
    cx = lerp(720, 790, pull)
    cy = lerp(760, 470, pull)
    sh = (1 - pull) * 2.0 + (0.4 if lt > 2.85 else 0.0)
    cy += math.sin(lt * 24) * sh * 3
    paste_scaled(img, pack, cx, cy, 330, alpha=1.0, angle=-16 + 10 * pull + math.sin(lt * 3) * 2, anchor_bottom=False)
    # pull ring (cyan arc) around the card
    if lt > 0.35:
        rr = 168
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        bbox = [cx - rr, cy - rr, cx + rr, cy + rr]
        od.arc(bbox, -90, 270, fill=(0, 60, 90, 220), width=16)
        od.arc(bbox, -90, -90 + 360 * pull, fill=(0, 212, 255, 255), width=16)
        od.arc(bbox, -90, -90 + 360 * pull, fill=(190, 250, 255, 255), width=6)
        img.alpha_composite(ov)
    # "RUN"
    sp = make_text_sprite("RUN", "Michroma-Regular.ttf", 330, WHITE, glow=(255, 20, 60), glow_radius=22, glow_gain=1.2, stroke=8, stroke_fill=(120, 4, 24), max_width=760)
    rs = lt - 2.25
    if rs > 0:
        sc = lerp(1.7, 1.0, ease_out(rs / 0.22)) * (1.0 + 0.025 * math.sin(2 * math.pi * 3.0 * (t - 6.25)))
        jx = math.sin(t * 47) * 7 * clamp(1 - rs / 0.5)
        jy = math.cos(t * 39) * 5 * clamp(1 - rs / 0.5)
        paste_sprite(img, sp, 600 + jx, 160 + jy, scale=sc, angle=-4, alpha=clamp(rs / 0.08))
    # white alarm edges flash
    edges = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ed = ImageDraw.Draw(edges)
    a = int(90 * alarm)
    ed.rectangle([0, 0, 26, H], fill=(255, 40, 70, a))
    ed.rectangle([W - 26, 0, W, H], fill=(255, 40, 70, a))
    img.alpha_composite(edges)
    img.alpha_composite(VIGNETTE)
    flash(img, clamp((t - 8.88) / 0.12) * 0.9, (255, 235, 240))
    return img


# ---------------------------------------------------------------- scene 3: chase + safe zone 9-15 s
def build_scene3_chase_bg():
    im = vgrad([(0.0, (8, 6, 26)), (0.38, (22, 14, 58)), (0.40, (60, 44, 120)), (1.0, (26, 18, 62))])
    d = ImageDraw.Draw(im)
    vp = (960, 392)
    # lane surface
    d.polygon([(vp[0] - 130, vp[1]), (vp[0] + 130, vp[1]), (W + 500, H), (-500, H)], fill=(86, 62, 168, 255))
    d.polygon([(vp[0] - 16, vp[1]), (vp[0] + 16, vp[1]), (W * 0.56, H), (W * 0.44, H)], fill=(104, 80, 196, 255))
    # side walls: comic panels in zone colours
    cols = [ZONE[2], ZONE[3], ZONE[6], ZONE[4], ZONE[5], ZONE[1]]
    for side in (-1, 1):
        for k in range(6):
            y0 = 80 + k * 88
            x_in = vp[0] + side * (140 + k * 150)
            x_out = -10 if side < 0 else W + 10
            col = cols[(k + (0 if side < 0 else 3)) % 6]
            d.polygon([(x_in, y0), (x_out, y0 - 40 if side < 0 else y0 + 20), (x_out, y0 + 92), (x_in, y0 + 74)], fill=tuple(int(c * 0.5) for c in col) + (255,))
            d.line([(x_in, y0), (x_out, y0 - 40 if side < 0 else y0 + 20)], fill=(0, 212, 255, 200), width=4)
    # lane guide lines
    for side in (-1, 1):
        d.line([(vp[0] + side * 130, vp[1]), (vp[0] + side * 1460, H)], fill=(0, 212, 255, 230), width=10)
    # far glow at the vanishing point
    return im


def build_scene3_safe_bg():
    im = vgrad([(0.0, (92, 184, 255)), (0.30, (176, 226, 255)), (0.245, (176, 226, 255)), (0.26, (150, 214, 252))])
    d = ImageDraw.Draw(im)
    # clouds
    for cx, cy, s in ((300, 130, 1.0), (700, 80, 0.7), (1300, 120, 0.9), (1720, 70, 0.65)):
        for dx, dy, r in ((-70, 0, 60), (0, -24, 78), (80, 0, 62), (20, 16, 70), (-30, 16, 64)):
            d.ellipse([cx + (dx - r) * s, cy + (dy - r) * s * 0.7, cx + (dx + r) * s, cy + (dy + r) * s * 0.7], fill=(242, 250, 255, 235))
    # navy back wall with cyan base strip + white cap
    d.rectangle([0, 296, W, 300], fill=(244, 248, 255, 255))
    d.rectangle([0, 300, W, 520], fill=(12, 28, 58, 255))
    d.rectangle([0, 500, W, 520], fill=(0, 212, 255, 255))
    for x in range(0, W, 320):
        d.rectangle([x + 110, 340, x + 230, 470], fill=(8, 20, 44, 255), outline=(34, 70, 122, 255), width=4)
    # green toy floor
    d.rectangle([0, 520, W, H], fill=(104, 202, 86, 255))
    d.rectangle([0, 520, W, 560], fill=(128, 220, 104, 255))
    # stone path (trapezoid) with tile lines
    d.polygon([(820, 560), (1100, 560), (1560, H), (360, H)], fill=(215, 222, 236, 255))
    for k in range(1, 7):
        y = 560 + int(520 * (k / 7.0) ** 1.25)
        d.line([(360 - k * 65, y), (1560 + k * 65, y)], fill=(176, 186, 206, 255), width=5)
    d.line([(960, 560), (960, H)], fill=(176, 186, 206, 255), width=5)
    for side in (-1, 1):
        d.line([(960 + side * 140, 560), (960 + side * 600, H)], fill=(176, 186, 206, 255), width=5)
    # cyan floor edge lines along the path
    d.line([(820, 560), (360, H)], fill=(0, 212, 255, 255), width=8)
    d.line([(1100, 560), (1560, H)], fill=(0, 212, 255, 255), width=8)
    # toy trees / blocks
    for x, s in ((140, 1.0), (1780, 0.9), (250, 0.6)):
        d.rectangle([x - 14 * s, 520 - 70 * s, x + 14 * s, 560], fill=(120, 78, 46, 255))
        d.ellipse([x - 70 * s, 520 - 190 * s, x + 70 * s, 520 - 50 * s], fill=(64, 172, 70, 255))
        d.ellipse([x - 48 * s, 520 - 180 * s, x + 28 * s, 520 - 108 * s], fill=(96, 208, 96, 255))
    return im


def draw_scene3(t, frame):
    if not SCENE_CACHE.get("s3c"):
        SCENE_CACHE["s3c"] = build_scene3_chase_bg()
    if not SCENE_CACHE.get("s3s"):
        SCENE_CACHE["s3s"] = build_scene3_safe_bg()
    if t < 12.3:
        # ---- chase down the lane
        lt = t - 9.0
        img = SCENE_CACHE["s3c"].copy()
        vp = (960, 392)
        paste_glow(img, (140, 190, 255), vp[0], vp[1], 420, 0.55, 2.0)
        # moving dashed centre line toward the camera
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for k in range(14):
            ph = (k / 14.0 + (lt * 2.6) % (1 / 14.0)) % 1.0
            y0 = vp[1] + (H - vp[1]) * (ph ** 2.0)
            y1 = vp[1] + (H - vp[1]) * ((ph + 0.035) ** 2.0)
            w0 = 2 + 22 * ph
            xc = vp[0] + (lt * 0) + 0
            p = [(xc - w0, y0), (xc + w0, y0), (xc + 2 * w0, y1), (xc - 2 * w0, y1)]
            od.polygon(p, fill=(220, 235, 255, int(210 * (0.3 + 0.7 * ph))))
            # side guide dashes
            for side in (-1, 1):
                x_g = vp[0] + side * (130 + (ph ** 0.9) * 1330)
                x_g2 = vp[0] + side * (130 + ((ph + 0.035) ** 0.9) * 1330)
                y0g = vp[1] + (H - vp[1]) * (ph ** 1.9)
                y1g = vp[1] + (H - vp[1]) * ((ph + 0.035) ** 1.9)
                od.line([(x_g, y0g), (x_g2, y1g)], fill=(0, 212, 255, int(220 * (0.3 + 0.7 * ph))), width=max(2, int(16 * ph)))
        img.alpha_composite(ov)
        speed_lines(img, 100 + (frame // 2) % 5, 26, vp[0], vp[1] + 140, 420, color=(190, 240, 255), alpha=0.42, width=4, length=320)
        # guardian behind (right, larger = closer to camera would be bad; keep behind and smaller)
        bob = math.sin(lt * 2 * math.pi * 2.6)
        gx, gb = 1210, 930 + bob * 14
        paste_glow(img, (255, 40, 80), gx, gb - 330, 400, 0.45, 2.0)
        g = load_still("g6_run")
        paste_scaled(img, g, gx, gb, 560, alpha=0.96, angle=-4 + bob * 1.5)
        # hero in the lead
        hbob = math.sin(lt * 2 * math.pi * 2.9 + 1.0)
        hx, hb = 800, 1010 + hbob * 16
        paste_glow(img, (0, 212, 255), hx, hb - 300, 360, 0.42, 2.0)
        hero = load_still("p6-09_run")
        paste_scaled(img, hero, hx, hb, 640, alpha=1.0, angle=-7 + hbob * 1.5)
        # dust / speed puffs behind hero
        rnd = random.Random(int(t * 30))
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(10):
            px = 520 + rnd.uniform(-20, 60) - (i * 22)
            py = 940 + rnd.uniform(-30, 60)
            r = rnd.uniform(10, 30)
            od.ellipse([px - r, py - r, px + r, py + r], fill=(230, 235, 250, 46))
        img.alpha_composite(ov.filter(ImageFilter.GaussianBlur(6)))
        # red alarm edges
        edges = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ed = ImageDraw.Draw(edges)
        a = int(70 + 50 * math.sin(2 * math.pi * 2.0 * lt))
        ed.rectangle([0, 0, 20, H], fill=(255, 40, 70, a))
        ed.rectangle([W - 20, 0, W, H], fill=(255, 40, 70, a))
        img.alpha_composite(edges)
        img.alpha_composite(VIGNETTE)
        # wipe to the safe zone
        w = clamp((t - 12.05) / 0.25)
        if w > 0:
            flash(img, ease_in(w), (190, 245, 255))
        return img
    # ---- safe zone
    lt = t - 12.3
    img = SCENE_CACHE["s3s"].copy()
    # sun glow top right
    paste_glow(img, (255, 246, 190), 1640, 90, 420, 0.75, 2.0)
    # cyan SAFE barrier at the left side of the path (guardian is blocked)
    bx = 470
    pulse = 0.75 + 0.25 * math.sin(t * 8.0)
    paste_glow(img, (0, 212, 255), bx, 760, 300, 0.45 * pulse, 2.0)
    bar = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bar)
    bd.rectangle([bx - 9, 520, bx + 9, 1080], fill=(0, 212, 255, int(235 * pulse)))
    bd.rectangle([bx - 3, 520, bx + 3, 1080], fill=(230, 252, 255, int(230 * pulse)))
    for yy in range(560, 1080, 84):
        for k in range(-1, 2):
            cxh = bx + k * 26 + ((yy // 84) % 2) * 13
            bd.ellipse([cxh - 7, yy - 7, cxh + 7, yy + 7], outline=(0, 212, 255, int(140 * pulse)), width=3)
    img.alpha_composite(bar.filter(ImageFilter.GaussianBlur(1.5)))
    # guardian stopped outside the barrier, pushed back with a jolt
    gbob = math.sin(lt * 2 * math.pi * 2.2) * 4
    gx, gb = 250, 1040
    g = load_still("g6_run")
    paste_scaled(img, g, gx - 10 * clamp(lt * 3), gb + gbob, 520, alpha=0.92, angle=-6 + math.sin(lt * 9) * 1.6)
    # hero on the sunny safe side, running in
    run_in = ease_out(lt / 1.1)
    hx = lerp(1300, 1010, run_in)
    hbob = math.sin(t * 2 * math.pi * 2.8) * 12 * (1 - 0.5 * clamp((lt - 1.6) / 1.0))
    paste_glow(img, (255, 255, 255), hx, 600, 330, 0.35, 2.0)
    hero = load_still("p6-09_run")
    paste_scaled(img, hero, hx, 1010 + hbob, 640, alpha=1.0, angle=-7 * (1 - 0.4 * clamp((lt - 1.5) / 1.0)))
    # sparkles
    rnd = random.Random(77)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(20):
        sx = rnd.uniform(560, 1860)
        sy = rnd.uniform(80, 980)
        tw = 0.5 + 0.5 * math.sin(t * 4 + i)
        r = rnd.uniform(4, 11) * tw
        od.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(255, 255, 255, int(190 * tw)))
    img.alpha_composite(ov)
    # "BRING IT HOME"
    sp = make_text_sprite("BRING IT HOME", "Michroma-Regular.ttf", 150, WHITE, glow=CYAN, glow_radius=18, glow_gain=1.15, stroke=5, stroke_fill=(4, 22, 46), max_width=1640)
    ts = lt - 0.35
    if ts > 0:
        sc = lerp(1.45, 1.0, ease_out(ts / 0.26))
        paste_sprite(img, sp, 960, 215, scale=sc, alpha=clamp(ts / 0.1))
        bw = 760 * ease_out((ts - 0.15) / 0.45)
        if bw > 0:
            ImageDraw.Draw(img, "RGBA").rounded_rectangle([960 - bw / 2, 312, 960 + bw / 2, 321], radius=4, fill=CYAN + (230,))
    img.alpha_composite(VIGNETTE)
    flash(img, clamp((lt - 2.5) / 0.2) * 0.85, (255, 255, 255))
    return img


# ---------------------------------------------------------------- scene 4: hatch 15-22 s
ZONE_CONFETTI = [ZONE[1], ZONE[2], ZONE[3], ZONE[4], ZONE[5], ZONE[6], CYAN, GOLD]


def build_scene4_bg():
    im = vgrad([(0.0, (86, 178, 255)), (0.30, (182, 230, 255)), (0.31, (182, 230, 255))])
    d = ImageDraw.Draw(im)
    for cx, cy, s in ((240, 120, 0.9), (660, 70, 0.65), (1400, 110, 0.85), (1760, 160, 0.6)):
        for dx, dy, r in ((-70, 0, 60), (0, -24, 78), (80, 0, 62), (20, 16, 70), (-30, 16, 64)):
            d.ellipse([cx + (dx - r) * s, cy + (dy - r) * s * 0.7, cx + (dx + r) * s, cy + (dy + r) * s * 0.7], fill=(242, 250, 255, 235))
    # navy wall and cyan strip
    d.rectangle([0, 334, W, 338], fill=(244, 248, 255, 255))
    d.rectangle([0, 338, W, 560], fill=(12, 28, 58, 255))
    d.rectangle([0, 540, W, 560], fill=(0, 212, 255, 255))
    for x in range(0, W, 360):
        d.rectangle([x + 130, 380, x + 250, 512], fill=(8, 20, 44, 255), outline=(34, 70, 122, 255), width=4)
    # green toy floor
    d.rectangle([0, 560, W, H], fill=(104, 202, 86, 255))
    d.rectangle([0, 560, W, 596], fill=(128, 220, 104, 255))
    # stone plaza (big ellipse) with tile rings
    d.ellipse([360, 640, 1560, 1080], fill=(214, 221, 236, 255))
    for rr, col in ((500, (176, 186, 206)), (360, (176, 186, 206)), (240, (190, 200, 218))):
        d.ellipse([960 - rr, 860 - rr * 0.36, 960 + rr, 860 + rr * 0.36], outline=col, width=5)
    for a in range(0, 360, 30):
        ar = math.radians(a)
        d.line([(960 + math.cos(ar) * 240, 860 + math.sin(ar) * 86), (960 + math.cos(ar) * 600, 860 + math.sin(ar) * 216)], fill=(176, 186, 206, 255), width=4)
    return im


def draw_scene4(t, frame):
    if not SCENE_CACHE.get("s4"):
        SCENE_CACHE["s4"] = build_scene4_bg()
    img = SCENE_CACHE["s4"].copy()
    lt = t - 15.0  # 0..7
    burst_at = 2.2
    cx, ground_y = 960, 860
    # hatch ring marker on the ground
    paste_glow(img, (0, 212, 255), cx, ground_y, 420, 0.42, 2.0)
    ring = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    rd.ellipse([cx - 300, ground_y - 108, cx + 300, ground_y + 108], outline=(0, 212, 255, 255), width=10)
    rd.ellipse([cx - 250, ground_y - 90, cx + 250, ground_y + 90], outline=(150, 240, 255, 190), width=4)
    for a in range(0, 360, 45):
        ar = math.radians(a + t * 40)
        rd.ellipse([cx + math.cos(ar) * 300 - 9, ground_y + math.sin(ar) * 108 - 9, cx + math.cos(ar) * 300 + 9, ground_y + math.sin(ar) * 108 + 9], fill=(255, 255, 255, 235))
    img.alpha_composite(ring)

    if lt < burst_at:
        # card rising out of the buried slot, shaking harder, light leaking out
        rise = ease_out(lt / 0.6)
        build = clamp(lt / burst_at)
        shake = 1.0 + 8.0 * build ** 2
        jx = math.sin(lt * 38) * shake
        jy = math.cos(lt * 31) * shake * 0.6
        paste_glow(img, (0, 212, 255), cx, 600, 360, 0.40 + 0.35 * build, 2.0)
        paste_glow(img, (255, 255, 255), cx, 600, 180, 0.20 + 0.55 * build, 2.0)
        # leaking beams
        beams = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        bd = ImageDraw.Draw(beams)
        rnd = random.Random(31)
        for i in range(10):
            ang = i * 2 * math.pi / 10 + rnd.uniform(-0.2, 0.2)
            ln = (160 + 420 * build) * rnd.uniform(0.7, 1.1)
            w = 0.07 + 0.05 * build
            p1 = (cx + math.cos(ang - w) * ln, 600 + math.sin(ang - w) * ln * 0.8)
            p2 = (cx + math.cos(ang + w) * ln, 600 + math.sin(ang + w) * ln * 0.8)
            bd.polygon([(cx, 600), p1, p2], fill=(190, 248, 255, int(120 * build)))
        img.alpha_composite(beams.filter(ImageFilter.GaussianBlur(8)))
        pack = load_still("pack_p6")
        paste_scaled(img, pack, cx + jx, lerp(700, 560, rise) + jy, 400, alpha=1.0, angle=-8 + math.sin(lt * 7) * (2 + 5 * build), anchor_bottom=False)
    else:
        bt = lt - burst_at  # 0..
        # burst rays
        rnd = random.Random(21)
        rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        rd = ImageDraw.Draw(rays)
        ray_a = clamp(1 - bt / 1.5)
        for i in range(24):
            ang = i * 2 * math.pi / 24 + bt * 0.6
            ln = 1300 * ease_out(bt / 0.5)
            w = 0.055 * (0.6 + 0.4 * (i % 2))
            p1 = (cx + math.cos(ang - w) * ln, 600 + math.sin(ang - w) * ln)
            p2 = (cx + math.cos(ang + w) * ln, 600 + math.sin(ang + w) * ln)
            col = (255, 255, 255) if i % 2 == 0 else (130, 240, 255)
            rd.polygon([(cx, 600), p1, p2], fill=col + (int(150 * ray_a),))
        img.alpha_composite(rays.filter(ImageFilter.GaussianBlur(4)))
        paste_glow(img, (255, 255, 255), cx, 600, 620, clamp(1 - bt / 1.2) * 0.9, 2.0)
        # hero steps out from behind the ring
        hero = load_still("p2-09_idle")
        step = ease_back(clamp((bt - 0.1) / 1.4), 1.2)
        hh = 640 * lerp(0.55, 1.0, clamp(step))
        hy = lerp(990, 952, clamp(step)) + math.sin(bt * 2.2) * 5 * clamp(bt)
        if bt > 0.08:
            paste_glow(img, (255, 226, 130), cx, 760, 460, 0.38, 2.0)
            paste_scaled(img, hero, cx, hy, hh, alpha=clamp((bt - 0.08) / 0.25), angle=0.0)
            # glow ring in front of feet
            front = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            fd = ImageDraw.Draw(front)
            fd.arc([cx - 300, ground_y - 108, cx + 300, ground_y + 108], 0, 180, fill=(0, 212, 255, 255), width=10)
            fd.arc([cx - 250, ground_y - 90, cx + 250, ground_y + 90], 0, 180, fill=(150, 240, 255, 190), width=4)
            img.alpha_composite(front)
        # card halves flying apart
        pack = load_still("pack_p6")
        if bt < 1.2:
            half = pack.copy()
            pw, ph = half.size
            left = half.crop((0, 0, pw // 2, ph))
            right = half.crop((pw // 2, 0, pw, ph))
            sep = ease_out(bt / 0.9) * 420
            paste_scaled(img, left, cx - 60 - sep, 560 - 60 * bt, 400, alpha=clamp(1 - bt / 1.1), angle=18 + 40 * bt, anchor_bottom=False)
            paste_scaled(img, right, cx + 60 + sep, 560 - 60 * bt, 400, alpha=clamp(1 - bt / 1.1), angle=-18 - 40 * bt, anchor_bottom=False)
        # confetti burst
        rnd = random.Random(33)
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(120):
            ang = rnd.uniform(0, 2 * math.pi)
            sp = rnd.uniform(320, 1050)
            col = ZONE_CONFETTI[i % len(ZONE_CONFETTI)]
            px = cx + math.cos(ang) * sp * (1 - math.exp(-bt * 2.2)) / 2.2 * 1.6
            py = 600 + math.sin(ang) * sp * (1 - math.exp(-bt * 2.2)) / 2.2 * 1.5 + 260 * bt * bt
            r = rnd.uniform(6, 16) * (1 - 0.45 * clamp(bt / 2.2))
            a = int(235 * clamp(1 - bt / 2.6))
            if i % 3 == 0:
                od.rectangle([px - r, py - r * 0.5, px + r, py + r * 0.5], fill=col + (a,))
            else:
                od.ellipse([px - r, py - r, px + r, py + r], fill=col + (a,))
        img.alpha_composite(ov)
        # twinkling sparkles around the hatched hero
        rnd = random.Random(44)
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(24):
            ang = rnd.uniform(0, 2 * math.pi)
            rr = rnd.uniform(260, 620)
            sx, sy = 960 + math.cos(ang) * rr, 700 + math.sin(ang) * rr * 0.62
            tw = 0.5 + 0.5 * math.sin(t * 5 + i * 1.7)
            r = rnd.uniform(4, 11) * tw
            od.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(255, 250, 210, int(210 * tw * clamp(bt - 0.6))))
        img.alpha_composite(ov)

    # "HATCH YOUR HERO"
    sp = make_text_sprite("HATCH YOUR HERO", "Michroma-Regular.ttf", 146, WHITE, glow=CYAN, glow_radius=18, glow_gain=1.15, stroke=5, stroke_fill=(4, 22, 46), max_width=1680)
    ts = lt - 0.30
    if ts > 0:
        sc = lerp(1.45, 1.0, ease_out(ts / 0.26))
        paste_sprite(img, sp, 960, 130, scale=sc, alpha=clamp(ts / 0.1))
        bw = 760 * ease_out((ts - 0.15) / 0.45)
        if bw > 0:
            paste_glow(img, CYAN, 960, 222, 300, 0.45, 2.0)
            ImageDraw.Draw(img, "RGBA").rounded_rectangle([960 - bw / 2, 216, 960 + bw / 2, 226], radius=5, fill=CYAN + (235,))
    img.alpha_composite(VIGNETTE)
    flash(img, clamp((lt - burst_at + 0.02) / 0.06) * (1 - clamp((lt - burst_at) / 0.22)), (255, 255, 255))
    flash(img, clamp((lt - 6.85) / 0.15) * 0.9, (255, 255, 255))
    return img


# ---------------------------------------------------------------- scene 5: montage 22-27 s
MONTAGE_HEROES = [
    ("p1-01", "Common"), ("p1-04", "Rare"), ("p1-06", "Epic"), ("p1-08", "Legendary"),
    ("p1-09", "Mythic"), ("p2-04", "Rare"), ("p2-08", "Legendary"), ("p3-01", "Common"),
    ("p3-07", "Epic"), ("p3-09", "Mythic"), ("p4-09", "Mythic"), ("p6-02", "Rare"),
]
MONTAGE_GUARDIANS = [("g1_idle", 1), ("g3_idle", 3), ("g6_idle", 6)]


def build_scene5_bg(color):
    im = vgrad([(0.0, (4, 16, 36)), (0.5, (8, 24, 52)), (1.0, (4, 14, 32))])
    d = ImageDraw.Draw(im)
    # diagonal speed stripes tinted with the cut colour
    for i in range(-12, 26):
        x = i * 110
        c = tuple(int(v * 0.35) for v in color) + (70,)
        d.polygon([(x, 0), (x + 46, 0), (x + 46 - 380, H), (x - 380, H)], fill=c)
    # glass frame edge lines
    d.rounded_rectangle([90, 54, W - 90, 824], radius=40, outline=(0, 212, 255, 150), width=3)
    return im


def draw_scene5(t, frame):
    lt = t - 22.0
    cut = int(lt / (4.0 / 12.0))
    cut = max(0, min(14, cut))
    if frame < 780:  # hero cuts: 22.0 - 26.0
        cut_f = lt / (4.0 / 12.0)
        idx = min(11, int(cut_f))
        local = cut_f - idx
        img = build_scene5_bg(RARITY[MONTAGE_HEROES[idx][1]])
        col = RARITY[MONTAGE_HEROES[idx][1]]
        paste_glow(img, col, 960, 430, 620, 0.75, 1.8)
        paste_glow(img, (255, 255, 255), 960, 430, 250, 0.35, 2.0)
        speed_lines(img, 200 + idx, 24, 960, 430, 360, color=(220, 245, 255), alpha=0.38, width=4, length=300)
        # character punch-in
        sc = lerp(1.14, 1.0, ease_out(local / 0.55))
        bob = math.sin(local * 2.4) * 6
        still = load_still(MONTAGE_HEROES[idx][0] + "_run")
        paste_scaled(img, still, 960, 800 + bob, 700 * sc, alpha=1.0, angle=lerp(-4, 0, ease_out(local / 0.6)))
        # rarity tag (top-left glass chip)
        tag = make_text_sprite(MONTAGE_HEROES[idx][1].upper(), "Rajdhani-Bold.ttf", 54, WHITE, glow=col, glow_radius=8, glow_gain=1.0, tracking=4)
        paste_sprite(img, tag, 960, 108, scale=1.0, alpha=0.95)
        tag_name = MONTAGE_HEROES[idx][0]
    else:
        cut_f = (lt - 4.0) / (1.0 / 3.0)
        idx = max(0, min(2, int(cut_f)))
        local = cut_f - idx
        name, zn = MONTAGE_GUARDIANS[idx]
        img = build_scene5_bg(ZONE[zn])
        col = ZONE[zn]
        paste_glow(img, col, 960, 430, 640, 0.8, 1.8)
        paste_glow(img, (255, 40, 80), 960, 430, 300, 0.30, 2.0)
        speed_lines(img, 300 + idx, 24, 960, 430, 360, color=(255, 225, 230), alpha=0.38, width=4, length=300)
        sc = lerp(1.14, 1.0, ease_out(local / 0.55))
        still = load_still(name)
        paste_scaled(img, still, 960, 806, 720 * sc, alpha=1.0, angle=lerp(3, 0, ease_out(local / 0.6)))
        tag = make_text_sprite("GUARDIAN", "Rajdhani-Bold.ttf", 54, WHITE, glow=(255, 60, 90), glow_radius=8, glow_gain=1.0, tracking=4)
        paste_sprite(img, tag, 960, 108, scale=1.0, alpha=0.95)
        tag_name = name
    # cut flash
    flash(img, clamp(1 - local * 12.0) * 0.55, (255, 255, 255))
    # bottom glass bar with the line
    bar = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bar, "RGBA")
    bd.rounded_rectangle([160, 858, W - 160, 1034], radius=34, fill=(5, 20, 40, 215), outline=(0, 212, 255, 220), width=3)
    img.alpha_composite(bar)
    sp = make_text_sprite("55 HEROES. 6 ZONES.", "Michroma-Regular.ttf", 96, WHITE, glow=CYAN, glow_radius=12, glow_gain=1.0, max_width=1440)
    appear = clamp((lt - 0.05) / 0.3)
    paste_sprite(img, sp, 960, 946, scale=lerp(1.2, 1.0, ease_out(appear)) * (1 + 0.012 * math.sin(lt * 6)), alpha=appear)
    img.alpha_composite(VIGNETTE)
    flash(img, clamp((lt - 4.86) / 0.14) * 0.92, (255, 255, 255))
    return img


# ---------------------------------------------------------------- scene 6: end card 27-30 s
def build_scene6_bg():
    im = vgrad([(0.0, (3, 12, 30)), (0.5, (8, 26, 54)), (1.0, (3, 10, 26))])
    d = ImageDraw.Draw(im)
    # fine grid dots
    for y in range(40, H, 60):
        for x in range(40, W, 60):
            d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(30, 80, 130, 130))
    return im


def draw_scene6(t, frame):
    if not SCENE_CACHE.get("s6"):
        SCENE_CACHE["s6"] = build_scene6_bg()
        SCENE_CACHE["icon"] = Image.open(HERE / "assets" / "game_icon_512.png").convert("RGBA").resize((420, 420), Image.LANCZOS)
    img = SCENE_CACHE["s6"].copy()
    lt = t - 27.0
    # slow rotating rays behind the icon
    rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    for i in range(16):
        ang = i * 2 * math.pi / 16 + t * 0.25
        w = 0.05
        p1 = (960 + math.cos(ang - w) * 1400, 370 + math.sin(ang - w) * 1400)
        p2 = (960 + math.cos(ang + w) * 1400, 370 + math.sin(ang + w) * 1400)
        rd.polygon([(960, 370), p1, p2], fill=(0, 180, 255, 22))
    img.alpha_composite(rays.filter(ImageFilter.GaussianBlur(6)))
    paste_glow(img, (0, 170, 255), 960, 370, 760, 0.55 + 0.08 * math.sin(lt * 3), 2.0)

    # icon art with rounded corners and cyan edge glow
    ic_s = ease_back(clamp(lt / 0.45), 1.4)
    if ic_s > 0.02:
        sz = int(420 * ic_s)
        ic = SCENE_CACHE["icon"].resize((max(2, sz), max(2, sz)), Image.LANCZOS)
        mask = rounded_mask(sz, sz, int(70 * ic_s))
        imc = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
        imc.paste(ic, (0, 0), mask)
        # cyan border glow
        border = Image.new("RGBA", (sz + 24, sz + 24), (0, 0, 0, 0))
        ImageDraw.Draw(border).rounded_rectangle([8, 8, sz + 15, sz + 15], radius=int(72 * ic_s), outline=(0, 225, 255, 255), width=7)
        border = border.filter(ImageFilter.GaussianBlur(5))
        composite_alpha(img, border, 960 - sz / 2 - 12, 366 - sz / 2 - 12, clamp(lt / 0.3))
        edge = Image.new("RGBA", (sz + 4, sz + 4), (0, 0, 0, 0))
        ImageDraw.Draw(edge).rounded_rectangle([1, 1, sz + 1, sz + 1], radius=int(70 * ic_s), outline=(120, 240, 255, 235), width=4)
        composite_alpha(img, imc, 960 - sz / 2, 366 - sz / 2, clamp(lt / 0.3))
        composite_alpha(img, edge, 960 - sz / 2 - 2, 366 - sz / 2 - 2, clamp(lt / 0.3))
        # sparkles around the icon
        rnd = random.Random(8)
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(16):
            ang = rnd.uniform(0, 2 * math.pi)
            rr = rnd.uniform(250, 420)
            sx, sy = 960 + math.cos(ang) * rr, 366 + math.sin(ang) * rr * 0.82
            tw = 0.5 + 0.5 * math.sin(t * 4 + i * 1.3)
            r = rnd.uniform(3, 9) * tw
            od.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(180, 244, 255, int(210 * tw)))
        img.alpha_composite(ov)

    # title
    sp = make_text_sprite("STEAL A MANHWA PACK", "Michroma-Regular.ttf", 132, WHITE, glow=CYAN, glow_radius=18, glow_gain=1.15, stroke=4, stroke_fill=(2, 14, 30), max_width=1660)
    ts = lt - 0.30
    if ts > 0:
        sc = lerp(1.25, 1.0, ease_out(ts / 0.35))
        paste_sprite(img, sp, 960, 682, scale=sc, alpha=clamp(ts / 0.18))
    # link pill
    ls = lt - 0.75
    if ls > 0:
        al = clamp(ls / 0.25)
        slide = (1 - ease_out(ls / 0.35)) * 30
        box = [360, 776 + slide, W - 360, 890 + slide]
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov, "RGBA")
        od.rounded_rectangle(box, radius=57, fill=(0, 120, 200, int(70 * al)), outline=(0, 212, 255, int(245 * al)), width=4)
        img.alpha_composite(ov)
        lk = make_text_sprite("roblox.com/games/135232626548054", "Rajdhani-Bold.ttf", 66, (226, 250, 255), glow=CYAN, glow_radius=7, glow_gain=0.8, tracking=1)
        paste_sprite(img, lk, 960, 833 + slide, scale=1.0, alpha=al)
    img.alpha_composite(VIGNETTE)
    fade = clamp(lt / 0.18)
    img.alpha_composite(Image.new("RGBA", (W, H), (0, 0, 0, int(255 * (1 - fade)))))
    return img


# ---------------------------------------------------------------- frame router
SCENE_CACHE = {}


def render_frame(frame):
    global VIGNETTE
    if VIGNETTE is None:
        VIGNETTE = make_vignette(0.55)
    t = frame / FPS
    if t < 4.0:
        return draw_scene1(t, frame)
    if t < 9.0:
        return draw_scene2(t, frame)
    if t < 15.0:
        return draw_scene3(t, frame)
    if t < 22.0:
        return draw_scene4(t, frame)
    if t < 27.0:
        return draw_scene5(t, frame)
    return draw_scene6(t, frame)


POSTER_FRAME = 858  # end card, title + link fully visible
KEY_FRAMES = {
    "01_hook": 66,
    "02_run": 222,
    "03_chase": 345,
    "04_bring_it_home": 420,
    "05_hatch": 570,
    "06_montage": 720,
    "07_guardians": 795,
    "08_end_card": 858,
}
POSTER_FRAME = KEY_FRAMES["08_end_card"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", default="", help="comma-separated frame numbers to preview only")
    ap.add_argument("--no-video", action="store_true")
    ap.add_argument("--out", default=str(HERE / "trailer_v2.mp4"))
    ap.add_argument("--crf", type=int, default=20)
    args = ap.parse_args()

    if args.frames:
        outdir = HERE / "_preview"
        outdir.mkdir(exist_ok=True)
        for f in [int(x) for x in args.frames.split(",")]:
            t0 = time.time()
            im = render_frame(f).convert("RGB")
            im.save(outdir / f"f{f:04d}.png")
            print(f"frame {f} in {time.time() - t0:.2f}s")
        return

    frames_dir = HERE / "_frames"
    if frames_dir.exists():
        shutil.rmtree(frames_dir)
    frames_dir.mkdir()
    t0 = time.time()
    for f in range(TOTAL):
        im = render_frame(f).convert("RGB")
        im.save(frames_dir / f"f{f:05d}.png", compress_level=1)
        if f % 60 == 0:
            print(f"frame {f}/{TOTAL}  {time.time() - t0:.1f}s", flush=True)
    print(f"frames done in {time.time() - t0:.1f}s", flush=True)

    # poster + key frames saved next to the video
    (HERE / "frames").mkdir(exist_ok=True)
    im_poster = Image.open(frames_dir / f"f{POSTER_FRAME:05d}.png")
    im_poster.save(HERE / "poster.png")
    im_poster.save(HERE / "poster.jpg", quality=92)
    for name, f in KEY_FRAMES.items():
        Image.open(frames_dir / f"f{f:05d}.png").save(HERE / "frames" / f"{name}.png")

    if args.no_video:
        return

    import imageio_ffmpeg
    ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    wav = HERE / "music" / "trailer_bed.wav"
    cmd = [
        ffmpeg, "-y", "-framerate", str(FPS), "-i", str(frames_dir / "f%05d.png"), "-i", str(wav),
        "-c:v", "libx264", "-profile:v", "high", "-level", "4.1", "-pix_fmt", "yuv420p",
        "-preset", "slow", "-crf", str(args.crf), "-r", str(FPS), "-g", "60",
        "-c:a", "aac", "-b:a", "160k", "-ar", "48000", "-shortest", "-movflags", "+faststart",
        "-metadata", "title=Steal a Manhwa Pack - Trailer", str(args.out),
    ]
    print("ffmpeg:", " ".join(cmd))
    subprocess.run(cmd, check=True)
    size = Path(args.out).stat().st_size
    print(f"WROTE {args.out} ({size / 1e6:.2f} MB)")
    if not args.frames:
        shutil.rmtree(frames_dir, ignore_errors=True)


if __name__ == "__main__":
    main()
