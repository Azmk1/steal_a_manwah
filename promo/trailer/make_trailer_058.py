#!/usr/bin/env python3
"""Compose the 0.58.0 "Trailer v3" for Steal a Manhwa Pack (1920x1080, 30 fps, 30.00 s).

Picture cuts (seconds, all on the 120 BPM 0.5 s beat grid):
  0.0 hook: card rips open, unit stands up
  4.0 steal: slip past the guardian, hold PULL, grab the pack
  7.0 chase: guardian alarm, run home
 10.0 summon: GOSU pulls one guardian off the player
 13.0 trails: Solar Streak between both Speed gates
 16.0 treadmill: lit Speed ring at plot front, units walking behind
 19.0 daily: DAILY GOALS panel + goal card
 22.0 leaderboard: LEADERBOARD panel + top 10 board
 25.0 end card: game name, real link, FREE
 30.0 end

Every frame is built from the repo's real model renders and the real HUD text:
promo/trailer/stills, promo/shorts/stills, promo/units_v3, launch/icon_512.png
and the 0.55.0 thumbnail compositor kit (promo/thumbs_v57/make_thumbs_v57.py).
No manhwa cover art, no likeness, no fake UI, no camera zoom or shake.

Usage (needs Pillow + numpy + ffmpeg in PATH):
  python3 promo/trailer/make_trailer_058.py --frames 45,160,250,340,430,520,600,700,870
  python3 promo/trailer/make_trailer_058.py --start 0 --end 225      # PNG chunk
  python3 promo/trailer/make_trailer_058.py --encode [--crf 21]      # MP4
  python3 promo/trailer/make_trailer_058.py --poster                 # 29.0 s PNG
"""
import argparse
import math
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "promo" / "shorts"))
sys.path.insert(0, str(ROOT / "promo" / "thumbs_v57"))
import shorts_kit as K  # noqa: E402
import make_thumbs_v57 as T  # noqa: E402

W, H = 1920, 1080
FPS = 30
BEAT = 0.5
CUTS = [0.0, 4.0, 7.0, 10.0, 13.0, 16.0, 19.0, 22.0, 25.0, 30.0]
SHOTS = [
    ("hook", 0.0, 4.0),
    ("steal", 4.0, 7.0),
    ("chase", 7.0, 10.0),
    ("summon", 10.0, 13.0),
    ("trails", 13.0, 16.0),
    ("treadmill", 16.0, 19.0),
    ("daily", 19.0, 22.0),
    ("leaderboard", 22.0, 25.0),
    ("end", 25.0, 30.0),
]
FRAMES = HERE / "_frames058"
PREVIEW = HERE / "_preview058"
OUTDIR = HERE / "out"
OUT_MP4 = OUTDIR / "manhwa_pack_trailer_v3_1080p.mp4"
OUT_POSTER = OUTDIR / "manhwa_pack_trailer_v3_poster.png"
BED = HERE / "music" / "trailer_bed_v3_058.wav"
WHITE = (245, 250, 255)
CYAN = T.CYAN
CYAN_SOFT = T.CYAN_SOFT
GOLD = T.LEGENDARY
LEGENDARY = T.LEGENDARY
EPIC = T.EPIC
MYTHIC = T.MYTHIC
GREEN = T.GREEN
RED = (255, 64, 72)
INK = T.INK
BG_CARD = T.BG_CARD
BG_DEEP = T.BG_DEEP
FONT_HEAD = T.FONT_HEAD
FONT_BOLD = T.FONT_BOLD
FONT_SEMI = T.FONT_SEMI

_c = {}


def clamp(x, lo=0.0, hi=1.0):
    return lo if x < lo else hi if x > hi else x


def ease_out(t):
    t = clamp(t)
    return 1.0 - (1.0 - t) ** 3


def ease_io(t):
    t = clamp(t)
    return t * t * (3.0 - 2.0 * t)


def ease_back(t, s=1.7):
    t = clamp(t)
    return 1.0 + (s + 1.0) * (t - 1.0) ** 3 + s * (t - 1.0) ** 2


def beatp(lt, freq=2.0, phase=0.0):
    return 0.5 + 0.5 * math.cos(math.tau * freq * lt + phase)


def cached(key, fn):
    if key not in _c:
        _c[key] = fn()
    return _c[key]


# ---------------------------------------------------------------- sprites and layers
def scaled_still(name, height, source="trailer", flip=False, key=None):
    def build():
        im = T.load_still(name) if source == "trailer" else T.load_short(name)
        if flip:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        w = max(1, int(round(im.width * height / im.height)))
        return im.resize((w, int(height)), Image.LANCZOS)
    return cached(key or ("st", source, name, height, flip), build)


def paste(dst, sp, cx, bottom, alpha=1.0, angle=0.0, scale=1.0, bob=0.0):
    cy = bottom - (sp.height * scale) / 2.0 + bob
    K.paste_sprite(dst, sp, cx, cy, scale=scale, angle=angle, alpha=alpha)


def paste_c(dst, sp, cx, cy, alpha=1.0, scale=1.0, angle=0.0):
    K.paste_sprite(dst, sp, cx, cy, scale=scale, angle=angle, alpha=alpha)


def text_spec(txt, size, fill=WHITE, glow=CYAN, font_file=FONT_HEAD, tracking=2, glow_radius=26, max_width=None):
    def build():
        eff, tw = K.fit_text_size(txt, font_file, size, tracking, max_width)
        f = K.font(font_file, eff)
        asc, desc = f.getmetrics()
        th = asc + desc
        sp = K.make_text_sprite(txt, font_file, eff, fill, glow, glow_radius, 1.0, 0, (0, 0, 0), None, tracking)
        return sp, tw, th
    return cached(("tx", txt, size, fill, glow, font_file, tracking, glow_radius, max_width), build)


def put_text_l(dst, txt, x, y, size, fill=WHITE, glow=CYAN, font_file=FONT_HEAD, tracking=2,
               glow_radius=26, max_width=None, alpha=1.0, scale=1.0):
    """Top-left anchored text (matches the thumbnail headlines)."""
    sp, tw, th = text_spec(txt, size, fill, glow, font_file, tracking, glow_radius, max_width)
    K.paste_sprite(dst, sp, x + tw / 2.0, y + th / 2.0, scale=scale, alpha=alpha)


def put_text_c(dst, txt, cx, cy, size, fill=WHITE, glow=CYAN, font_file=FONT_HEAD, tracking=2,
               glow_radius=26, max_width=None, alpha=1.0, scale=1.0):
    sp, tw, th = text_spec(txt, size, fill, glow, font_file, tracking, glow_radius, max_width)
    K.paste_sprite(dst, sp, cx, cy, scale=scale, alpha=alpha)


def chip_spec(txt, accent, size=24, fill=WHITE, tracking=2):
    def build():
        f = K.font(FONT_BOLD, size)
        tw = sum(ImageDraw.Draw(Image.new("RGBA", (8, 8))).textlength(ch, font=f) for ch in txt) + tracking * (len(txt) - 1)
        asc, desc = f.getmetrics()
        th = asc + desc
        w = int(tw + 18 * 2 + 16)
        h = int(th + 8 * 2 + 16)
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        T.chip(layer, txt, 8, 8, accent, size=size, fill=fill, tracking=tracking)
        return layer, w - 16, h - 16
    return cached(("chip", txt, accent, size, fill, tracking), build)


def put_chip(dst, txt, x, y, accent, size=24, fill=WHITE, tracking=2, alpha=1.0, scale=1.0):
    sp, w, h = chip_spec(txt, accent, size, fill, tracking)
    K.paste_sprite(dst, sp, x + w / 2.0, y + h / 2.0, scale=scale, alpha=alpha)


def rays_layer(w, h, cx, cy, r0, r1, n, colors, alpha, seed=0.0):
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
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
    return ov.filter(ImageFilter.GaussianBlur(1.2))


def ring_sprite(w, h, color, widths, radii, alpha=235, blur=16):
    """Transparent local sprite with one or more glowing ellipse outlines centered in the box."""
    cx, cy = w / 2.0, h / 2.0
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for rw, rh, wd in zip([r[0] for r in radii], [r[1] for r in radii], widths):
        od.ellipse([cx - rw, cy - rh, cx + rw, cy + rh], outline=color + (alpha,), width=wd)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(ov.filter(ImageFilter.GaussianBlur(blur)))
    out.alpha_composite(ov)
    return out


def shadow_sprite(rw, rh, alpha=150):
    def build():
        w, h = int(rw * 2 + 80), int(rh * 2 + 80)
        ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ImageDraw.Draw(ov).ellipse([40, 40, 40 + 2 * rw, 40 + 2 * rh], fill=(0, 4, 12, alpha))
        return ov.filter(ImageFilter.GaussianBlur(max(4, rh * 0.45)))
    return cached(("sh", rw, rh, alpha), build)


def card_sprite(scale=0.92, key="card92"):
    def build():
        layer = Image.new("RGBA", (220, 220), (0, 0, 0, 0))
        T.card_icon(layer, 110, 110, scale=scale)
        return layer
    return cached(("card", key), build)


def local_shadow(dst, cx, cy, rw, rh, alpha=150):
    sp = shadow_sprite(rw, rh, alpha)
    dst.alpha_composite(sp, (int(cx - sp.width / 2.0), int(cy - sp.height / 2.0)))


# ---------------------------------------------------------------- shot (a): hook (0-4 s)
def build_hook():
    dst = T.make_bg(GOLD, glow_xy=(520, 560), glow_radius=700, glow_alpha=0.2)
    T.draw_hatch_pad(dst, 520, 872, 410)
    d = ImageDraw.Draw(dst)
    for ang, ln in ((0.25, 210), (2.85, 190), (3.55, 160), (5.6, 170)):
        p0 = (520 + math.cos(ang) * 380, 872 + math.sin(ang) * 118)
        p1 = (520 + math.cos(ang) * (380 + ln), 872 + math.sin(ang) * (118 + ln * 0.34))
        d.line([p0, p1], fill=CYAN + (70,), width=3)
        mid = ((p0[0] + p1[0]) / 2 + 14, (p0[1] + p1[1]) / 2 - 8)
        d.line([mid, p1], fill=CYAN + (55,), width=2)
    T.ground_shadow(dst, 470, 838, 240, 50, alpha=150)
    T.ground_shadow(dst, 646, 836, 190, 44, alpha=160)
    T.build_tag(dst)
    return dst


def render_hook(t):
    lt = t
    dst = cached("base_hook", build_hook).copy()
    rays = cached("hook_rays", lambda: rays_layer(1000, 1000, 500, 500, 80, 405, 22, (GOLD, CYAN), 108, 0.2))
    # burst envelope peaks on the 2.0 s beat (hatch burst)
    if lt < 1.55:
        ra = 0.12
    elif lt < 2.0:
        ra = 0.12 + 0.72 * ease_io((lt - 1.55) / 0.45)
    else:
        ra = 0.84 * math.exp(-(lt - 2.0) / 1.4) + 0.26
    rs = 0.82 + 0.16 * clamp((lt - 1.4) / 1.0)
    rot = rays.rotate(10.0 * lt, resample=Image.BILINEAR)
    K.paste_sprite(dst, rot, 520, 610, scale=rs, alpha=min(1.0, ra))

    # golden burst glow behind card and unit
    ga = 0.24 + (0.42 * math.exp(-((lt - 2.0) / 0.35) ** 2) if lt > 1.5 else 0.0)
    K.paste_glow(dst, GOLD, 480, 610, 360, min(0.8, ga), 2.0)
    K.paste_glow(dst, CYAN, 600, 670, 360, 0.20 + 0.16 * (1 if lt >= 2.0 else ease_out((lt - 1.6) / 0.4)) * clamp((lt - 1.5) / 0.6), 2.2)

    # ripping card pack (real Blender still), rattle then rip seam then burst
    shake_env = 1.0 - ease_io((lt - 1.25) / 0.35)
    dx = 4.0 * math.sin(math.tau * 7.0 * lt) * clamp(shake_env)
    dy = 2.0 * math.sin(math.tau * 9.0 * lt + 0.7) * clamp(shake_env)
    pack = cached("hook_pack", lambda: scaled_still("pack_p6", 430, key="hook_pack"))
    bt = lt - 2.0
    pack_alpha = 1.0 if bt < 0 else max(0.0, 1.0 - bt / 0.55)
    if pack_alpha > 0.01:
        paste(dst, pack, 470 + dx, 828 + dy, alpha=pack_alpha)

    # rip seam growing over the opening card
    seam = [(469, 520), (452, 556), (470, 586), (450, 622), (468, 654), (452, 692)]
    prog = clamp((lt - 0.45) / 0.85)
    if prog > 0.01:
        layer = Image.new("RGBA", (260, 260), (0, 0, 0, 0))
        od = ImageDraw.Draw(layer)
        ox, oy = 370, 470
        nseg = len(seam) - 1
        want = prog * nseg
        pts = [seam[0]]
        for i in range(nseg):
            if want >= i + 1:
                pts.append(seam[i + 1])
            elif want > i:
                f = want - i
                pts.append((seam[i][0] + (seam[i + 1][0] - seam[i][0]) * f, seam[i][1] + (seam[i + 1][1] - seam[i][1]) * f))
                break
        sp = [(p[0] - ox + dx, p[1] - oy + dy) for p in pts]
        if len(sp) >= 2:
            od.line(sp, fill=(255, 250, 220, 255), width=9, joint="curve")
            layer = layer.filter(ImageFilter.GaussianBlur(5))
            od2 = ImageDraw.Draw(layer)
            od2.line(sp, fill=(255, 255, 244, 255), width=4, joint="curve")
            dst.alpha_composite(layer, (ox, oy))
        K.paste_glow(dst, (255, 246, 200), 458 + dx, 606 + dy, 105, 0.42 + 0.25 * prog, 2.0)

    # flying shards after the burst, on beat 2.0
    if bt >= 0:
        layer = Image.new("RGBA", (640, 600), (0, 0, 0, 0))
        od = ImageDraw.Draw(layer)
        ox, oy = 360, 360
        shards = [(((512, 552), (540, 528), (534, 570)), 95, -150), (((500, 512), (536, 496), (522, 530)), 150, -190),
                  (((540, 602), (574, 590), (552, 624)), 180, -95)]
        for tri, vx, vy in shards:
            al = clamp(1.0 - bt / 0.85)
            if al <= 0.01:
                continue
            pts = [(ox + p[0] - 470 + vx * bt, oy + p[1] - 520 + vy * bt + 200 * bt * bt) for p in tri]
            od.polygon(pts, fill=(255, 232, 148, int(240 * al)), outline=(255, 250, 226, int(255 * al)))
        dst.alpha_composite(layer, (0, 0))

    # unit standing up out of the hatch burst (real Blender still)
    hero = cached("hook_hero", lambda: scaled_still("p2-09_idle", 455, key="hook_hero"))
    rise = ease_out(clamp((lt - 1.55) / 0.65))
    hb = 0.0 if lt < 2.2 else 4.0 * math.sin(math.tau * 0.75 * (lt - 2.2))
    hub = 902.0 - 62.0 * rise + hb
    if rise > 0.01:
        K.paste_glow(dst, CYAN, 646, 760 + hb, 290, 0.24 * rise, 2.4)
        local_shadow(dst, 646, 842, 170 * rise, 40 * rise, 150)
        paste(dst, hero, 646, hub, alpha=rise)

    # ambient and burst sparks
    rng = np.random.default_rng(58)
    for i in range(30):
        ang = rng.uniform(0, math.tau)
        rad = rng.uniform(110, 470)
        spd = rng.uniform(140, 380)
        size = rng.uniform(10, 24)
        col = GOLD if rng.random() < 0.58 else CYAN
        if bt < 0:
            x = 505 + math.cos(ang) * (rad * 0.55 + 30 * math.sin(lt * 1.7 + i))
            y = 640 + math.sin(ang) * (rad * 0.42 + 20 * math.sin(lt * 2.1 + i * 1.3))
            al = 0.24 + 0.10 * math.sin(lt * 3.0 + i)
        else:
            x = 505 + math.cos(ang) * (rad * 0.42 + spd * bt)
            y = 640 + math.sin(ang) * (rad * 0.34 + spd * bt * 0.8) + 150 * bt * bt
            al = clamp(1.0 - bt / 1.2) * 0.85
        if al > 0.03:
            K.paste_glow(dst, col, int(x), int(y), int(size), al, 2.0)

    # text: headline and sub from the cut, RARE HATCH chip pops on the 2.0 s burst
    put_text_l(dst, "HATCHED!", 84, 74, 86, WHITE, GOLD, tracking=3, glow_radius=30, alpha=clamp((lt + 0.12) / 0.12))
    put_text_l(dst, "TAP YOUR PLOT. 30s HATCH.", 90, 188, 34, CYAN_SOFT, None, font_file=FONT_BOLD,
               tracking=2, glow_radius=0, alpha=clamp((lt + 0.10) / 0.10))
    if lt >= 1.85:
        p = clamp((lt - 1.85) / 0.22)
        sc = 0.82 + 0.18 * ease_back(p)
        put_chip(dst, "RARE HATCH!", 90, 246, EPIC, size=24, tracking=2, alpha=clamp((lt - 1.85) / 0.10), scale=sc)
    return dst


# ---------------------------------------------------------------- shot (b): steal (4-7 s)
def build_steal():
    dst = T.make_bg(MYTHIC, glow_xy=(480, 570), glow_radius=760, glow_alpha=0.18)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    lane = [(20, 820), (720, 760), (860, 830), (150, 1010), (-60, 1010)]
    od.polygon(lane, fill=(8, 24, 48, 200), outline=(0, 212, 255, 110))
    for i in range(5):
        k = i / 5.0
        y0 = 795 + k * 120
        od.line([(60 + k * 60, y0), (700 + k * 80, y0 - 44)], fill=CYAN + (75,), width=4)
    # buried pack hole in the lane
    od.ellipse([660 - 118, 832 - 28, 660 + 118, 832 + 28], fill=(3, 10, 24, 235), outline=CYAN + (130,), width=3)
    dst.alpha_composite(ov)
    T.ground_shadow(dst, 250, 856, 215, 50, alpha=165)
    T.glow_ring(dst, 660, 834, 128, 40, color=CYAN, width=4, alpha=145, blur=12)
    T.headline(dst, "STEAL A PACK", 84, 70, 84, fill=WHITE, glow=CYAN, tracking=2, glow_radius=30, max_width=1120)
    T.headline(dst, "SLIP PAST THE GUARDIAN. HOLD PULL.", 90, 184, 31, fill=CYAN_SOFT, glow=None,
               font_file=FONT_BOLD, tracking=2, glow_radius=0, max_width=1200)
    T.chip(dst, "FREE PACK", 90, 242, GOLD, size=26, fill=WHITE, tracking=2)
    T.build_tag(dst)
    return dst


def render_steal(t):
    lt = t - 4.0
    dst = cached("base_steal", build_steal).copy()
    guard = cached("steal_guard", lambda: scaled_still("g6_idle", 560, key="steal_guard"))
    hero = cached("steal_hero", lambda: scaled_still("p6-09_run", 330, key="steal_hero"))
    pack = cached("steal_pack", lambda: scaled_still("pack_p6", 300, key="steal_pack"))
    card = card_sprite(0.92, "card92")

    # guardian at the left, dim red pulse; player passes in front of it
    gb = 2.0 * math.sin(math.tau * 0.5 * lt)
    K.paste_glow(dst, MYTHIC, 250, 620, 310, 0.18 + 0.05 * math.sin(math.tau * 0.5 * lt), 2.0)
    paste(dst, guard, 250, 858, bob=gb)

    # player path: slide in from the left, pause to pull, grab, start back
    p_in = ease_out(clamp(lt / 1.15))
    px = 86 + (518 - 86) * p_in
    if lt > 2.55:
        px = 518 - 26.0 * ease_out(clamp((lt - 2.55) / 0.45))
    pbob = 5.0 * math.sin(math.tau * 1.0 * lt) if p_in < 1.0 else 2.0 * math.sin(math.tau * 1.5 * lt)
    # pull progress ring 1.15 -> 2.25 (2.5 s PULL equivalent, shown tight)
    pull = ease_io(clamp((lt - 1.15) / 1.10))
    ring_alpha = 1.0
    if lt < 1.05:
        ring_alpha = 0.0
    elif lt > 2.25:
        ring_alpha = clamp(1.0 - (lt - 2.25) / 0.25)
    wig = 2.0 * math.sin(lt * 26.0) if 1.15 < lt < 2.25 else 0.0
    pack_x, pack_bot, pack_alpha = 660.0 + wig, 820.0, 1.0
    if lt > 2.25:
        gp = ease_out(clamp((lt - 2.25) / 0.42))
        pack_x = 660.0 + (600.0 - 660.0) * gp
        pack_bot = 820.0 - 108.0 * gp
        pack_alpha = clamp(1.0 - (lt - 2.40) / 0.38)
    grip = ease_out(clamp((lt - 2.25) / 0.35))

    local_shadow(dst, px, 848, 150, 32, 160)
    K.paste_glow(dst, CYAN, px, 760, 210, 0.14, 2.4)
    paste(dst, hero, px, 846, bob=pbob)

    # pack and its PULL ring
    if pack_alpha > 0.01:
        paste(dst, pack, pack_x, pack_bot, alpha=pack_alpha)
    if ring_alpha > 0.01:
        ring = Image.new("RGBA", (360, 360), (0, 0, 0, 0))
        rd = ImageDraw.Draw(ring)
        box = [42, 42, 318, 318]
        rd.arc(box, start=-90, end=270, fill=CYAN + (70,), width=10)
        rd.arc(box, start=-90, end=-90 + 360 * pull, fill=WHITE + (255,), width=10)
        rd.arc(box, start=-90, end=-90 + 360 * pull, fill=CYAN_SOFT + (255,), width=5)
        glow = ring.filter(ImageFilter.GaussianBlur(7))
        K.paste_sprite(dst, glow, 660, 760, alpha=ring_alpha * 0.9)
        K.paste_sprite(dst, ring, 660, 760, alpha=ring_alpha)

    # grab burst at ~2.35 s, then the gold card in the player's hand
    bt = lt - 2.33
    if 0 <= bt < 0.6:
        K.paste_glow(dst, (255, 246, 200), 626, 724, 170, clamp(1.0 - bt / 0.6) * 0.9, 2.0)
        rng = np.random.default_rng(5)
        for i in range(16):
            ang = rng.uniform(0, math.tau)
            spd = rng.uniform(120, 300)
            al = clamp(1.0 - bt / 0.55) * 0.8
            K.paste_glow(dst, GOLD if i % 3 else CYAN, int(626 + math.cos(ang) * spd * bt),
                         int(724 + math.sin(ang) * spd * bt + 120 * bt * bt), 16, al, 2.0)
    if lt > 2.35:
        ap = ease_back(clamp((lt - 2.35) / 0.25))
        card_cy = 846 - 182 + pbob - 8 * grip
        paste_c(dst, card, px - 84, card_cy, scale=0.72 + 0.28 * ap, alpha=clamp((lt - 2.35) / 0.10))

    # quick speed accents when the player turns to run with the card
    if lt > 2.65:
        ov = Image.new("RGBA", (280, 300), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        ph = (lt - 2.65) * 160.0
        for i in range(3):
            y = 80 + i * 70
            x = 170 - (ph % 60)
            od.line([(x, y), (x + 70, y - 8)], fill=CYAN + (120 - i * 25,), width=4)
        dst.alpha_composite(ov, (410, 540))
    return dst


# ---------------------------------------------------------------- shot (c): chase (7-10 s)
def build_chase():
    dst = T.make_bg(MYTHIC, glow_xy=(460, 570), glow_radius=760, glow_alpha=0.2)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    lane = [(20, 820), (720, 760), (860, 830), (150, 1010), (-60, 1010)]
    od.polygon(lane, fill=(8, 24, 48, 200), outline=(0, 212, 255, 120))
    for i in range(5):
        k = i / 5.0
        y0 = 805 + k * 120
        od.line([(60 + k * 60, y0), (700 + k * 80, y0 - 44)], fill=CYAN + (80,), width=4)
    dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(0.5)))
    K.paste_glow(dst, MYTHIC, 640, 700, 340, 0.30, 2.2)
    T.ground_shadow(dst, 300, 852, 170, 38, alpha=170)
    T.ground_shadow(dst, 688, 858, 240, 56, alpha=180)
    T.build_tag(dst)
    return dst


def alarm_image(strength):
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    arr[:, :, 0], arr[:, :, 1], arr[:, :, 2] = RED
    xs = np.arange(W)[None, :]
    ys = np.arange(H)[:, None]
    d = np.minimum.reduce([
        np.broadcast_to(xs, (H, W)), np.broadcast_to(W - 1 - xs, (H, W)),
        np.broadcast_to(ys, (H, W)), np.broadcast_to(H - 1 - ys, (H, W)),
    ]).astype(np.float32)
    a = strength * np.clip(1.0 - d / 130.0, 0, 1) ** 2.1
    arr[:, :, 3] = np.clip(a * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def render_chase(t):
    lt = t - 7.0
    dst = cached("base_chase", build_chase).copy()
    hero = cached("chase_hero", lambda: scaled_still("p6-09_run", 380, key="chase_hero"))
    guard = cached("chase_guard", lambda: scaled_still("g6_run", 600, key="chase_guard"))
    card = card_sprite(0.92, "card92")

    # motion streaks behind the runner, moving left
    ov = Image.new("RGBA", (420, 260), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    ph = (lt * 230.0) % 70.0
    for i in range(4):
        y = 40 + i * 46
        x = 400 - ((i * 70 + ph) % 400)
        od.line([(x, y), (x + 120 - i * 10, y + 10)], fill=(255, 130, 140, 150 - i * 22), width=5)
    dst.alpha_composite(ov, (300, 590))

    # player running home with the card
    hb = 6.0 * math.sin(math.tau * 2.0 * lt)
    hx = 300 + 5.0 * math.sin(math.tau * 1.0 * lt)
    K.paste_glow(dst, CYAN, hx - 10, 760, 200, 0.12, 2.4)
    paste(dst, hero, hx, 852, bob=hb, angle=1.5 * math.sin(math.tau * 2.0 * lt))
    paste_c(dst, card, hx - 110, 666 + hb, scale=0.92, angle=8 * math.sin(math.tau * 2.0 * lt))

    # guardian in pursuit, red pulse on the beat
    gb = 7.0 * math.sin(math.tau * 2.0 * lt + 1.5)
    gx = 688 + 8.0 * math.sin(math.tau * 1.0 * lt + 0.6)
    K.paste_glow(dst, MYTHIC, 688, 600, 360, 0.26 + 0.16 * beatp(lt, 2.0), 2.0)
    paste(dst, guard, gx, 862, bob=gb, angle=1.8 * math.sin(math.tau * 2.0 * lt + 1.5))

    # red alarm edge pulses hard on every beat, strongest at the 7.0 cut
    s = clamp(0.50 + 0.16 * math.sin(math.tau * 2.0 * lt) + 0.26 * math.exp(-lt / 0.12), 0.30, 0.70)
    keys = cached("alarm_keys", lambda: [alarm_image(v) for v in (0.30, 0.45, 0.60, 0.70)])
    vals = [0.30, 0.45, 0.60, 0.70]
    for i in range(len(vals) - 1):
        if s <= vals[i + 1]:
            f = (s - vals[i]) / (vals[i + 1] - vals[i])
            dst.alpha_composite(Image.blend(keys[i], keys[i + 1], f))
            break
    else:
        dst.alpha_composite(keys[-1])

    # real FeelLogic chase banner text
    ca = 0.80 + 0.20 * beatp(lt, 2.0)
    put_chip(dst, "GUARDIAN SPOTTED", 84, 72, RED, size=25, tracking=2, alpha=ca)
    put_text_l(dst, "CHASE! RUN HOME", 84, 138, 78, (255, 242, 242), RED, tracking=2, glow_radius=30, max_width=1040)
    put_text_l(dst, "GUARDIAN OVERDRIVE AFTER 12s", 90, 248, 32, (255, 170, 178), None, font_file=FONT_BOLD,
               tracking=2, glow_radius=0)
    return dst


# ---------------------------------------------------------------- shot (d): summon (10-13 s)
def build_summon():
    dst = T.make_bg(EPIC, glow_xy=(480, 560), glow_radius=720, glow_alpha=0.22)
    K.paste_glow(dst, EPIC, 490, 640, 380, 0.26, 2.2)
    T.ground_shadow(dst, 490, 846, 190, 42, alpha=150)
    T.glow_ring(dst, 492, 850, 175, 58, color=EPIC, width=5, alpha=235, blur=16)
    T.glow_ring(dst, 492, 850, 118, 38, color=(215, 180, 255), width=3, alpha=200, blur=8)
    T.ground_shadow(dst, 196, 838, 140, 34, alpha=160)
    T.ground_shadow(dst, 752, 842, 215, 50, alpha=175)
    T.headline(dst, "GOSU", 84, 72, 92, fill=WHITE, glow=EPIC, tracking=4, glow_radius=32)
    T.headline(dst, "EPIC SUMMON", 90, 190, 38, fill=(220, 190, 255), glow=None, font_file=FONT_BOLD, tracking=3, glow_radius=0)
    T.headline(dst, "PULLS ONE GUARDIAN FOR 20s", 90, 244, 31, fill=CYAN_SOFT, glow=None, font_file=FONT_BOLD, tracking=2, glow_radius=0)
    T.build_tag(dst)
    return dst


def render_summon(t):
    lt = t - 10.0
    dst = cached("base_summon", build_summon).copy()
    hero = cached("summon_hero", lambda: scaled_still("p6-09_run", 330, key="summon_hero"))
    guard = cached("summon_guard", lambda: scaled_still("g3_idle", 540, flip=True, key="summon_guard"))
    gosu = cached("summon_gosu", lambda: T.summon_cutout().resize(
        (int(round(T.summon_cutout().width * 470 / T.summon_cutout().height)), 470), Image.LANCZOS))
    card = card_sprite(0.78, "card78")
    g_ring = cached("summon_ring", lambda: ring_sprite(480, 210, EPIC, (6,), ((185, 64),), alpha=235, blur=16))

    # expanding purple pulse on the 10.0 cut and every beat
    for k in range(2):
        p = ((lt - k * 0.5) / 0.55) if lt >= k * 0.5 else -1.0
        if 0 <= p < 1.0:
            paste_c(dst, g_ring, 492, 850, alpha=(1.0 - p) * 0.75, scale=0.72 + 0.55 * ease_out(p))

    # player escaping left with the card
    px = 202.0 - 14.0 * ease_out(clamp(lt / 1.6))
    pb = 5.0 * math.sin(math.tau * 2.0 * lt)
    local_shadow(dst, px, 838, 135, 32, 150)
    paste(dst, hero, px, 840, bob=pb, angle=1.5 * math.sin(math.tau * 2.0 * lt))
    paste_c(dst, card, px - 94, 688 + pb, scale=0.78)

    # guardian turned toward the summon
    gb = 3.0 * math.sin(math.tau * 1.0 * lt + 0.8)
    K.paste_glow(dst, MYTHIC, 760, 620, 260, 0.14, 2.2)
    paste(dst, guard, 752, 846, bob=gb, angle=2.2 * math.sin(math.tau * 1.0 * lt))

    # GOSU pops onto the 10.0 cut
    pop = ease_back(clamp(lt / 0.28))
    gsc = 0.82 + 0.18 * pop
    bob = 4.0 * math.sin(math.tau * 1.0 * lt)
    K.paste_glow(dst, EPIC, 490, 640, 330, 0.28 + 0.09 * beatp(lt, 2.0), 2.2)
    local_shadow(dst, 490, 848, 150, 36, 150)
    paste(dst, gosu, 490, 848, scale=gsc, bob=bob)

    # purple attention arcs and chevrons flowing from the guardian to GOSU
    ov = Image.new("RGBA", (340, 320), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    ox, oy = 490, 340
    for k, off in enumerate((0, 26, 52)):
        pts = T.bezier((748, 596 - off * 0.4), (672, 430 - off * 0.7), (540, 468 - off * 0.5), n=34)
        pts = [(p[0] - ox, p[1] - oy) for p in pts]
        ph = (lt * 1.6 + k * 0.31) % 1.0
        for i in range(len(pts) - 1):
            if ((i / 4.0 + ph) % 1.0) < 0.55:
                a = int(200 * (1 - (i / (len(pts) - 1)) * 0.6))
                od.line([pts[i], pts[i + 1]], fill=EPIC + (a,), width=6, joint="curve")
    dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(6)), (ox, oy))
    dst.alpha_composite(ov, (ox, oy))
    ove = Image.new("RGBA", (340, 320), (0, 0, 0, 0))
    ode = ImageDraw.Draw(ove)
    for k in range(3):
        pts = T.bezier((748, 596), (672, 430), (540, 468), n=34)
        p = pts[int(((lt * 0.85 + k / 3.0) % 1.0) * (len(pts) - 1))]
        px2, py2 = p[0] - ox, p[1] - oy
        ode.line([(px2 - 10, py2 - 13), (px2 - 23, py2), (px2 - 10, py2 + 13)], fill=(232, 208, 255, 245), width=7, joint="curve")
    dst.alpha_composite(ove, (ox, oy))

    # summon countdown chip: 20s -> 19s -> 18s, one step per second
    val = max(18, 20 - int(lt))
    frac = lt - int(lt)
    psc = 1.0 + 0.07 * math.exp(-frac / 0.09)
    put_chip(dst, "ACTIVE %ds" % val, 90, 306, EPIC, size=24, tracking=2, alpha=1.0, scale=psc)

    # purple motes rising around the summon
    rng = np.random.default_rng(106)
    for i in range(16):
        x0 = rng.uniform(360, 630)
        sp = rng.uniform(60, 130)
        y0 = rng.uniform(720, 900)
        al = rng.uniform(0.35, 0.75)
        yy = 900 - ((lt * sp + (900 - y0)) % 300)
        xx = x0 + 12 * math.sin(lt * 2.0 + i)
        K.paste_glow(dst, (215, 180, 255), int(xx), int(yy), 16, al * clamp((yy - 600) / 80.0), 2.0)
    return dst


# ---------------------------------------------------------------- shot (e): trails (13-16 s)
def build_trails():
    dst = T.make_bg(LEGENDARY, glow_xy=(500, 570), glow_radius=700, glow_alpha=0.2)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.polygon([(70, 900), (880, 860), (930, 940), (130, 1010)], fill=(8, 24, 48, 210), outline=CYAN + (90,))
    od.line([(90, 930), (860, 894)], fill=CYAN + (70,), width=3)
    dst.alpha_composite(ov)
    T.draw_speed_gate(dst, 215, 930, 262, 540, CYAN, "SPEED 100", "ZONE 2 · BOOKSTORE ROW")
    T.draw_speed_gate(dst, 806, 930, 246, 510, T.BLUE, "SPEED 200", "ZONE 3 · PRINT HOUSE")
    T.ground_shadow(dst, 520, 884, 150, 34, alpha=165)
    K.paste_glow(dst, LEGENDARY, 380, 800, 330, 0.25, 2.0)
    T.headline(dst, "SOLAR STREAK", 84, 70, 84, fill=(255, 250, 232), glow=LEGENDARY, tracking=2, glow_radius=30, max_width=1030)
    T.chip(dst, "LEGENDARY TRAIL", 90, 190, LEGENDARY, size=26, fill=WHITE, tracking=2)
    T.headline(dst, "SPRINT THROUGH THE SPEED GATES", 90, 254, 30, fill=CYAN_SOFT, glow=None,
               font_file=FONT_BOLD, tracking=2, glow_radius=0)
    T.build_tag(dst)
    return dst


def trail_layer():
    def build():
        tr = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        pts = T.bezier((104, 906), (300, 952), (510, 704), n=46)
        T.draw_solar_trail(tr, pts)
        return tr, pts
    return cached("trail_layer", build)


def render_trails(t):
    lt = t - 13.0
    dst = cached("base_trails", build_trails).copy()
    tr, pts = trail_layer()
    hero = cached("trail_hero", lambda: scaled_still("p6-09_run", 390, key="trail_hero"))
    bp = beatp(lt, 2.0)

    # both Speed gates wake up on the beat
    K.paste_glow(dst, CYAN, 215, 690, 250, 0.10 + 0.22 * bp, 2.0)
    K.paste_glow(dst, T.BLUE, 806, 700, 240, 0.10 + 0.24 * beatp(lt, 2.0, math.pi), 2.0)
    K.paste_glow(dst, LEGENDARY, 380, 800, 330, 0.22 + 0.10 * bp, 2.0)

    # the gold Solar Streak trail between the gates
    dst.alpha_composite(tr)
    # flowing bright sparks along the curve
    for k in range(5):
        ph = (lt * 0.72 + k / 5.0) % 1.0
        p = pts[int(ph * (len(pts) - 1))]
        al = math.sin(math.pi * ph) ** 0.7
        K.paste_glow(dst, LEGENDARY, int(p[0]), int(p[1]), 86, 0.55 * al, 2.0)
        K.paste_glow(dst, (255, 246, 206), int(p[0]), int(p[1]), 28, 0.75 * al, 1.8)

    # moving speed lines behind the runner
    ov = Image.new("RGBA", (540, 340), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    ph = (lt * 250.0) % 80.0
    for i in range(6):
        y = 40 + i * 42
        x = 40 + (i * 73 + 540 - ph) % 300
        od.line([(x, y), (x + 120 - i * 8, y - 12)], fill=(255, 240, 190, 130 - i * 13), width=4)
    dst.alpha_composite(ov, (560, 520))

    # runner carries the trail
    hb = 5.0 * math.sin(math.tau * 2.0 * lt)
    hx = 520 + 4.0 * math.sin(math.tau * 1.0 * lt)
    paste(dst, hero, hx, 888, bob=hb, angle=1.2 * math.sin(math.tau * 2.0 * lt))
    return dst


# ---------------------------------------------------------------- shot (f): treadmill (16-19 s)
def draw_treadmill_base(dst, x, y, w=330):
    """T.draw_treadmill without the static chevrons (they move per frame)."""
    deck = [(x, y), (x + w, y), (x + w + 34, y + 62), (x - 20, y + 62)]
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.polygon(deck, fill=(10, 26, 50, 255), outline=CYAN + (190,))
    belt = [(x + 34, y + 12), (x + w - 30, y + 12), (x + w - 8, y + 48), (x + 12, y + 48)]
    od.polygon(belt, fill=(4, 14, 30, 255), outline=T.BLUE + (170,))
    od.line([(x + 6, y + 4), (x - 14, y + 58)], fill=CYAN + (245,), width=6)
    od.line([(x + w - 4, y + 4), (x + w + 30, y + 58)], fill=CYAN + (245,), width=6)
    od.rectangle([x + w - 40, y - 98, x + w - 22, y + 4], fill=(12, 30, 58, 255), outline=CYAN + (180,), width=2)
    od.line([(x + w - 34, y - 82), (x + w + 14, y - 6), (x + w + 6, y + 6)], fill=(16, 40, 76, 255), width=10, joint="curve")
    od.line([(x + w - 34, y - 82), (x + w + 14, y - 6), (x + w + 6, y + 6)], fill=CYAN + (170,), width=2, joint="curve")
    od.rounded_rectangle([x + 2, y + 62, x + w + 28, y + 76], radius=6, fill=(8, 22, 44, 255), outline=CYAN + (160,), width=2)
    dst.alpha_composite(ov.filter(ImageFilter.GaussianBlur(10)))
    dst.alpha_composite(ov)
    T.glass_card(dst, x + w - 86, y - 148, 92, 60, top=(12, 34, 64), bottom=(6, 20, 42),
                 outline=CYAN, outline_alpha=235, radius=8, width=2)
    T.draw_text(dst, "TRAIN", x + w - 40, y - 118, FONT_BOLD, 22, CYAN_SOFT, anchor="mm", tracking=1)


def build_treadmill():
    dst = T.make_bg(CYAN, glow_xy=(500, 560), glow_radius=720, glow_alpha=0.2)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.polygon([(30, 742), (870, 716), (930, 902), (70, 1000)], fill=(8, 24, 48, 215), outline=CYAN + (110,))
    for i in range(6):
        x0 = 90 + i * 140
        od.line([(x0, 752), (x0 + 30, 985)], fill=CYAN + (45,), width=3)
    od.line([(40, 880), (905, 852)], fill=CYAN + (60,), width=3)
    dst.alpha_composite(ov)
    for cx, bottom in ((560, 778), (692, 788), (820, 798)):
        T.ground_shadow(dst, cx, bottom - 4, 84, 20, alpha=130)
    draw_treadmill_base(dst, 150, 770, w=290)
    T.ground_shadow(dst, 566, 866, 180, 44, alpha=150)
    lx, ly, lw, lh = 322, 338, 566, 162
    T.glass_card(dst, lx, ly, lw, lh, top=(12, 34, 64), bottom=(5, 20, 40), outline=CYAN,
                 outline_alpha=235, radius=12, width=3, ticks=True, shadow=True)
    T.draw_text(dst, "SPEED UPGRADE · LV 0", lx + lw / 2.0, ly + 36, FONT_HEAD, 27, WHITE, anchor="mm", tracking=1)
    T.draw_text(dst, "NEXT $3,600  +31 SPEED", lx + lw / 2.0, ly + 86, FONT_BOLD, 35, CYAN, anchor="mm", tracking=1)
    T.draw_text(dst, "STEP INTO THE RING", lx + lw / 2.0, ly + 130, FONT_SEMI, 25, T.MUTED, anchor="mm", tracking=2)
    T.headline(dst, "STEP INTO THE RING", 84, 72, 76, fill=WHITE, glow=CYAN, tracking=2, glow_radius=30, max_width=1000)
    T.headline(dst, "TREADMILL SPEED RING · PLOT FRONT", 90, 182, 31, fill=CYAN_SOFT, glow=None,
               font_file=FONT_BOLD, tracking=2, glow_radius=0)
    T.build_tag(dst)
    return dst


def render_treadmill(t):
    lt = t - 16.0
    dst = cached("base_treadmill", build_treadmill).copy()
    units = cached("tread_units", lambda: [
        scaled_still("p1-04_run", 236, key="tu1"),
        scaled_still("p6-02_run", 248, key="tu2"),
        scaled_still("p3-07_run", 238, flip=True, key="tu3"),
    ])
    ring = cached("tread_ring", lambda: ring_sprite(440, 200, CYAN, (6, 4), ((178, 60), (128, 42)), alpha=240, blur=18))
    bp = beatp(lt, 2.0)

    # units walking behind the ring (bob at 2 steps per second = 120 BPM)
    specs = ((560, 778), (692, 788), (820, 798))
    for i, (sp, (cx, bottom)) in enumerate(zip(units, specs)):
        bob = 4.0 * math.sin(math.tau * 2.0 * lt + i * 1.1)
        ang = 1.6 * math.sin(math.tau * 2.0 * lt + i * 1.1 + 0.5)
        paste(dst, sp, cx, bottom, bob=bob, angle=ang)

    # moving treadmill belt chevrons (belt runs toward the right/back)
    belt = Image.new("RGBA", (320, 70), (0, 0, 0, 0))
    bd = ImageDraw.Draw(belt)
    off = (lt * 90.0) % 30.0
    for i in range(10):
        bx = 40 + ((i * 30 + off) % 270)
        bx = max(34, min(286, bx))
        bd.line([(bx - 130, 23), (bx - 144, 47)], fill=CYAN + (150,), width=3)
    dst.alpha_composite(belt, (130, 765))

    # lit Speed ring: glow, beat pulse and an expanding ring on each beat
    K.paste_glow(dst, CYAN, 566, 825, 290, 0.28 + 0.12 * bp, 2.0)
    for k in range(2):
        p = ((lt - k * 0.5) / 0.55) if lt >= k * 0.5 else -1.0
        if 0 <= p < 1.0:
            paste_c(dst, ring, 566, 866, alpha=(1.0 - p) * 0.55, scale=0.82 + 0.30 * ease_out(p))
    paste_c(dst, ring, 566, 866, alpha=0.94 + 0.06 * bp, scale=1.0 + 0.022 * bp)
    K.paste_glow(dst, CYAN, 605, 420, 300, 0.05 + 0.05 * bp, 2.2)
    return dst


# ---------------------------------------------------------------- shot (g1): daily (19-22 s)
def render_daily(t):
    lt = t - 19.0
    dst = cached("base_daily", T.thumb_daily).copy()
    w2 = beatp(lt, 2.0)            # peaks at 19.0, 19.5, 20.0 ...
    w3 = beatp(lt, 2.0, math.pi)   # peaks at 19.25, 19.75 ...
    # claim buttons light on alternating beats
    K.paste_glow(dst, GOLD, 664, 655, 86, 0.24 + 0.34 * w2, 2.2)
    K.paste_glow(dst, GOLD, 664, 783, 86, 0.24 + 0.34 * w3, 2.2)
    K.paste_glow(dst, CYAN, 424, 590, 500, 0.06 + 0.06 * w2, 2.4)
    # rising gold coins from the panel
    for i in range(12):
        ph = (lt * 0.55 + i / 12.0) % 1.0
        x = 130 + (i * 53) % 560 + 10 * math.sin(lt * 2.0 + i)
        y = 880 - ph * 310
        al = math.sin(math.pi * ph) ** 1.1
        K.paste_glow(dst, (255, 226, 132), int(x), int(y), 24 if i % 2 else 32, al * 0.62, 1.9)
    # gentle sweep across the goal card
    sp = ((lt * 0.55) % 1.0)
    K.paste_glow(dst, CYAN, int(120 + sp * 560), 110, 90, 0.14 * math.sin(math.pi * sp), 2.0)
    return dst


# ---------------------------------------------------------------- shot (g2): leaderboard (22-25 s)
def render_leaderboard(t):
    lt = t - 22.0
    dst = cached("base_leaderboard", T.thumb_leaderboard).copy()
    bp = beatp(lt, 2.0)
    K.paste_glow(dst, GOLD, 345, 250, 140, 0.10 + 0.16 * bp, 2.0)
    K.paste_glow(dst, GOLD, 1492, 210, 160, 0.10 + 0.16 * beatp(lt, 2.0, math.pi), 2.0)
    K.paste_glow(dst, CYAN, 1400, 380, 420, 0.05 + 0.05 * bp, 2.4)

    # refresh scan band sliding down the board and the panel
    band = cached("scan_band", lambda: _scan_band(540, 30))
    yb = 220 + (lt * 240.0) % 560
    dst.alpha_composite(band.crop((0, 0, 500, 30)), (96, int(yb) - 15))
    yp = 196 + (lt * 240.0 + 260.0) % 440
    dst.alpha_composite(band.crop((0, 0, 668, 22)), (1150, int(yp) - 11))

    # gold motes drifting up the right side
    for i in range(10):
        ph = (lt * 0.42 + i / 10.0) % 1.0
        x = 1180 + (i * 67) % 680 + 14 * math.sin(lt * 1.8 + i)
        y = 900 - ph * 520
        al = math.sin(math.pi * ph) ** 1.1
        K.paste_glow(dst, GOLD if i % 3 else CYAN, int(x), int(y), 18 if i % 2 else 26, al * 0.5, 2.0)
    return dst


def _scan_band(w, h):
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[:, :, 0], arr[:, :, 1], arr[:, :, 2] = (170, 235, 255)
    ys = np.linspace(-1.0, 1.0, h, dtype=np.float32)[:, None]
    a = np.clip(1.0 - np.abs(ys) ** 1.4, 0, 1) ** 2.0 * 52.0
    arr[:, :, 3] = np.broadcast_to(a.astype(np.uint8), (h, w))
    return Image.fromarray(arr, "RGBA")


# ---------------------------------------------------------------- shot (h): end card (25-30 s)
def build_end():
    dst = T.make_bg(CYAN, glow_xy=(960, 300), glow_radius=780, glow_alpha=0.22, floor=False)
    # soft darker floor band and vignette so the centre text pops
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    va = np.zeros((H, W, 4), dtype=np.uint8)
    ys = np.arange(H)[:, None]
    bottom = np.clip((ys - 760) / 320.0, 0, 1) * 120
    va[:, :, 3] = np.broadcast_to(bottom.astype(np.uint8), (H, W))
    dst.alpha_composite(Image.fromarray(va, "RGBA"))
    T.build_tag(dst)
    return dst


def icon_sprite():
    def build():
        icon = Image.open(ROOT / "launch" / "icon_512.png").convert("RGBA").resize((300, 300), Image.LANCZOS)
        layer = Image.new("RGBA", (392, 392), (0, 0, 0, 0))
        T.grad_rect(layer, 16, 16, 360, 360, (12, 34, 64), (5, 20, 40), radius=58, outline=CYAN,
                    outline_alpha=235, width=4, shadow=True)
        mask = T.rounded_mask(300, 300, 42)
        ic = icon.copy()
        ic.putalpha(mask)
        layer.alpha_composite(ic, (46, 46))
        return layer
    return cached("icon_sprite", build)


def free_sprite():
    def build():
        w, h = 460, 132
        layer = Image.new("RGBA", (w + 16, h + 16), (0, 0, 0, 0))
        T.grad_rect(layer, 8, 8, w, h, (255, 224, 118), (232, 158, 28), radius=h // 2,
                    outline=(255, 240, 190), outline_alpha=255, width=4, shadow=True)
        f = K.font(FONT_HEAD, 66)
        asc, desc = f.getmetrics()
        T.draw_text(layer, "FREE", 8 + w / 2.0, 8 + h / 2.0 - (asc + desc) * 0.04, FONT_HEAD, 66, INK,
                    anchor="mm", tracking=6)
        return layer
    return cached("free_sprite", build)


def link_sprite():
    def build():
        url = "https://www.roblox.com/games/135232626548054"
        w, h = 1240, 128
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        T.glass_card(layer, 0, 0, w, h, top=(11, 36, 68), bottom=(5, 18, 38), outline=CYAN,
                     outline_alpha=245, radius=h // 2, width=4, ticks=False, shadow=True)
        put_text_c(layer, url, w / 2.0, h / 2.0 - 2, 54, WHITE, CYAN, font_file=FONT_BOLD, tracking=1,
                   glow_radius=16, max_width=w - 110)
        return layer
    return cached("link_sprite", build)


def rays_end():
    def build():
        return rays_layer(860, 860, 430, 430, 120, 400, 26, (CYAN, GOLD), 72, 0.35)
    return cached("rays_end", build)


def render_end(t):
    lt = t - 25.0
    dst = cached("base_end", build_end).copy()
    bp = beatp(lt, 2.0)
    icon = icon_sprite()
    rays = rays_end()
    white = 25.0
    title_a = clamp((lt - 0.05) / 0.22)
    sub_a = clamp((lt - 0.22) / 0.22)
    pill_a = clamp((lt - 0.34) / 0.24)
    badge_a = clamp((lt - 0.55) / 0.14)
    tag_a = clamp((lt - 0.80) / 0.24)

    # slow rotating rays behind the icon
    rot = rays.rotate(6.5 * lt, resample=Image.BILINEAR)
    paste_c(dst, rot, 960, 268, alpha=0.75 + 0.15 * bp)
    K.paste_glow(dst, CYAN, 960, 268, 420, 0.22 + 0.08 * bp, 2.2)
    K.paste_glow(dst, GOLD, 960, 520, 560, 0.07 + 0.04 * bp, 2.4)

    # game icon pops and floats gently
    ip = ease_back(clamp(lt / 0.32))
    isc = 0.74 + 0.26 * ip
    ibob = 5.0 * math.sin(math.tau * 0.5 * lt)
    paste_c(dst, icon, 960, 268 + ibob, scale=isc, alpha=clamp((lt + 0.08) / 0.10))

    # title + tagline
    tsp = 0.93 + 0.07 * ease_out(clamp((lt - 0.05) / 0.28))
    put_text_c(dst, "STEAL A MANHWA PACK", 960, 486, 104, WHITE, GOLD, tracking=3, glow_radius=34,
               max_width=1700, alpha=title_a, scale=tsp)

    # real link pill slides up into place
    pill_y = 716.0 - 16.0 * ease_out(clamp((lt - 0.34) / 0.26))
    paste_c(dst, link_sprite(), 960, pill_y, alpha=pill_a)

    # FREE badge pops on the beat and breathes
    fs = 0.64 + 0.36 * ease_back(clamp((lt - 0.55) / 0.26))
    if lt > 1.0:
        fs += 0.028 * bp
    K.paste_glow(dst, GOLD, 960, 852, 290, 0.26 + 0.12 * bp, 2.0)
    paste_c(dst, free_sprite(), 960, 852, scale=fs, alpha=badge_a)

    # tagline + no-Robux line (real store facts)
    put_text_c(dst, "STEAL A PACK. HATCH THE HERO.", 960, 582, 38, CYAN_SOFT, None, font_file=FONT_BOLD,
               tracking=3, glow_radius=0, alpha=sub_a)
    put_text_c(dst, "FREE TO PLAY · NO ROBUX ITEMS", 960, 944, 28, (150, 192, 226), None,
               font_file=FONT_SEMI, tracking=3, glow_radius=0, alpha=tag_a)

    # ambient drifting sparks
    rng = np.random.default_rng(250)
    for i in range(26):
        x0 = rng.uniform(120, 1800)
        y0 = rng.uniform(80, 980)
        amp = rng.uniform(10, 34)
        sp = rng.uniform(0.25, 0.7)
        al = rng.uniform(0.20, 0.55)
        col = CYAN if i % 3 else GOLD
        x = x0 + amp * math.sin(lt * sp * 2.0 + i)
        y = y0 - ((lt * 26.0 * sp + i * 17.0) % 130.0) + 65
        K.paste_glow(dst, col, int(x), int(y), 16 if i % 2 else 24, al * clamp((lt - 0.1) / 0.5), 2.0)
    return dst


# ---------------------------------------------------------------- dispatcher and main
RENDERERS = {
    "hook": render_hook, "steal": render_steal, "chase": render_chase, "summon": render_summon,
    "trails": render_trails, "treadmill": render_treadmill, "daily": render_daily,
    "leaderboard": render_leaderboard, "end": render_end,
}


def shot_for(t):
    for name, a, b in SHOTS:
        if a <= t < b:
            return name
    return SHOTS[-1][0]


def render_frame(idx):
    t = idx / FPS
    name = shot_for(t)
    img = RENDERERS[name](t)
    # short clean cut flash on every cut (0.10 s, no camera move)
    for c in CUTS[1:]:
        if c <= t < c + 0.10:
            a = 0.24 * (1.0 - (t - c) / 0.10) ** 2
            if a > 0.003:
                img.alpha_composite(Image.new("RGBA", (W, H), (225, 247, 255, int(255 * a))))
            break
    return img.convert("RGB")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", default=None, help="comma separated frame indices for preview PNGs")
    ap.add_argument("--start", type=int, default=None)
    ap.add_argument("--end", type=int, default=None)
    ap.add_argument("--outdir", default=str(FRAMES))
    ap.add_argument("--encode", action="store_true")
    ap.add_argument("--crf", type=int, default=21)
    ap.add_argument("--poster", action="store_true")
    ap.add_argument("--poster-time", type=float, default=29.0)
    args = ap.parse_args()

    if args.frames:
        PREVIEW.mkdir(parents=True, exist_ok=True)
        for s in args.frames.split(","):
            i = int(s)
            img = render_frame(i)
            path = PREVIEW / ("f%04d.png" % i)
            img.save(path, "PNG", compress_level=2)
            print("preview", path, img.size)
        return

    if args.poster:
        OUTDIR.mkdir(parents=True, exist_ok=True)
        img = render_frame(int(round(args.poster_time * FPS)))
        img.save(OUT_POSTER, "PNG", optimize=True)
        print("poster", OUT_POSTER, img.size, OUT_POSTER.stat().st_size, "bytes")
        return

    if args.start is not None and args.end is not None:
        od = Path(args.outdir)
        od.mkdir(parents=True, exist_ok=True)
        for i in range(args.start, args.end):
            img = render_frame(i)
            img.save(od / ("f%04d.png" % i), "PNG", compress_level=1)
        print("rendered %d..%d -> %s" % (args.start, args.end - 1, od), flush=True)
        return

    if args.encode:
        OUTDIR.mkdir(parents=True, exist_ok=True)
        if not BED.exists():
            raise SystemExit("missing audio bed: run promo/trailer/make_music_058.py first")
        missing = [i for i in range(900) if not (FRAMES / ("f%04d.png" % i)).exists()]
        if missing:
            raise SystemExit("missing %d frames, first %d" % (len(missing), missing[0]))
        cmd = [
            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
            "-framerate", str(FPS), "-start_number", "0", "-i", str(FRAMES / "f%04d.png"),
            "-i", str(BED),
            "-c:v", "libx264", "-preset", "slow", "-crf", str(args.crf), "-pix_fmt", "yuv420p",
            "-profile:v", "high", "-level", "4.1", "-r", str(FPS), "-g", "60",
            "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2",
            "-t", "30.0", "-movflags", "+faststart", str(OUT_MP4),
        ]
        subprocess.run(cmd, check=True)
        print("encoded", OUT_MP4, OUT_MP4.stat().st_size, "bytes")
        return

    ap.print_help()


if __name__ == "__main__":
    main()
