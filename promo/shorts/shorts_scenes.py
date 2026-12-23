#!/usr/bin/env python3
"""Scenes for the three vertical shorts (1080x1920, 30 fps).

Clip 1 PULL AND RUN   : the pull, the guardian waking, the sprint home, end card.
Clip 2 THEY HATCH     : the card cracking, the hero stepping out, 12 heroes, 3 guardians, end card.
Clip 3 ONE MINUTE, SIX ZONES : six zone cards, the hatch, the plot full of characters, end card.
"""
import math
import random

from PIL import Image, ImageDraw, ImageFilter

from shorts_kit import (
    CYAN, FPS, GOLD, RED, SET2, TRAILER, VH, VW, WHITE, ZONE, ZONE_CARDS, ZONE_CONFETTI,
    clamp, composite_alpha, ease_back, ease_in, ease_io, ease_out, flash, lerp, load_still,
    paste_glow, paste_scaled, paste_text, pill_text, pop, rounded_mask, speed_lines_v, trim_alpha,
    vgrad, vignette,
)

# ---------------------------------------------------------------- cached backgrounds
_BG = {}


def _pull_bg():
    if "pull" not in _BG:
        im = vgrad([(0.0, (2, 7, 18)), (0.42, (5, 16, 36)), (0.60, (18, 16, 34)),
                    (0.615, (26, 20, 42)), (1.0, (9, 8, 20))])
        d = ImageDraw.Draw(im)
        hz = 1180
        for i in range(-7, 8):
            d.line([(540 + i * 78, hz), (540 + i * 260, VH)], fill=(46, 36, 66, 255), width=3)
        for j in range(8):
            y = hz + int((VH - hz) * (j / 7.0) ** 1.8)
            d.line([(0, y), (VW, y)], fill=(46, 36, 66, 255), width=3 if j < 5 else 4)
        rnd = random.Random(42)
        cracks = []
        cx, cy = 540, 1340
        for b in range(11):
            ang = b * 2 * math.pi / 11 + rnd.uniform(-0.25, 0.25)
            x, y = cx + rnd.uniform(-20, 20), cy + rnd.uniform(-10, 10)
            pts = [(x, y)]
            for s in range(rnd.randint(6, 9)):
                ln = rnd.uniform(48, 118) * (1.0 - 0.05 * s)
                ang += rnd.uniform(-0.55, 0.55)
                x = clamp(x + math.cos(ang) * ln, 10, VW - 10)
                y = max(hz + 8, min(VH - 10, y + math.sin(ang) * ln * 0.62))
                pts.append((x, y))
                if rnd.random() < 0.3:
                    a2 = ang + rnd.choice([-1, 1]) * rnd.uniform(0.5, 1.0)
                    bx, by = x, y
                    bp = [(x, y)]
                    for _ in range(rnd.randint(2, 4)):
                        bx = clamp(bx + math.cos(a2) * ln * 0.6, 10, VW - 10)
                        by = max(hz + 8, min(VH - 10, by + math.sin(a2) * ln * 0.36))
                        bp.append((bx, by))
                    cracks.append(bp)
            cracks.append(pts)
        _BG["pull"] = (im, cracks)
    return _BG["pull"]


def _run_bg():
    if "run" not in _BG:
        vp = (540, 640)
        im = vgrad([(0.0, (8, 6, 26)), (0.30, (22, 14, 58)), (0.335, (48, 36, 100)), (1.0, (30, 18, 70))])
        d = ImageDraw.Draw(im)
        d.polygon([(vp[0] - 70, vp[1]), (vp[0] + 70, vp[1]), (VW + 520, VH), (-520, VH)], fill=(86, 62, 168, 255))
        d.polygon([(vp[0] - 10, vp[1]), (vp[0] + 10, vp[1]), (VW * 0.58, VH), (VW * 0.42, VH)], fill=(104, 80, 196, 255))
        cols = [ZONE[2], ZONE[3], ZONE[6], ZONE[4], ZONE[5], ZONE[1]]
        for side in (-1, 1):
            for k in range(6):
                y0 = 120 + k * 128
                x_in = vp[0] + side * (95 + k * 105)
                x_out = -10 if side < 0 else VW + 10
                col = cols[(k + (0 if side < 0 else 3)) % 6]
                y_out_top = y0 - 40 if side < 0 else y0 + 16
                d.polygon([(x_in, y0), (x_out, y_out_top), (x_out, y0 + 144), (x_in, y0 + 110)],
                          fill=tuple(int(c * 0.5) for c in col) + (255,))
                d.line([(x_in, y0), (x_out, y_out_top)], fill=(0, 212, 255, 200), width=4)
        for side in (-1, 1):
            d.line([(vp[0] + side * 70, vp[1]), (vp[0] + side * 900, VH)], fill=(0, 212, 255, 230), width=12)
        _BG["run"] = im
    return _BG["run"]


def _safe_bg():
    if "safe" not in _BG:
        im = vgrad([(0.0, (92, 184, 255)), (0.36, (176, 226, 255)), (0.365, (160, 220, 253))])
        d = ImageDraw.Draw(im)
        hz_top, hz_wall, hz_floor = 694, 868, 896
        for cx, cy, s in ((180, 200, 1.0), (560, 110, 0.7), (900, 300, 0.85), (380, 420, 0.6)):
            for dx, dy, r in ((-70, 0, 60), (0, -24, 78), (80, 0, 62), (20, 16, 70), (-30, 16, 64)):
                d.ellipse([cx + (dx - r) * s, cy + (dy - r) * s * 0.7, cx + (dx + r) * s, cy + (dy + r) * s * 0.7],
                          fill=(242, 250, 255, 235))
        d.rectangle([0, hz_top, VW, hz_top + 4], fill=(244, 248, 255, 255))
        d.rectangle([0, hz_top, VW, hz_wall], fill=(12, 28, 58, 255))
        d.rectangle([0, hz_wall - 18, VW, hz_wall], fill=(0, 212, 255, 255))
        for x in range(0, VW, 300):
            d.rectangle([x + 95, hz_top + 50, x + 215, hz_wall - 50], fill=(8, 20, 44, 255),
                        outline=(34, 70, 122, 255), width=4)
        d.rectangle([0, hz_wall, VW, VH], fill=(104, 202, 86, 255))
        d.rectangle([0, hz_wall, VW, hz_floor], fill=(128, 220, 104, 255))
        top_l, top_r, bot_l, bot_r = 430, 650, 10, 1070

        def path_x(y):
            f = (y - hz_floor) / (VH - hz_floor)
            return top_l + (bot_l - top_l) * f, top_r + (bot_r - top_r) * f

        d.polygon([(top_l, hz_floor), (top_r, hz_floor), (bot_r, VH), (bot_l, VH)], fill=(215, 222, 236, 255))
        for k in range(1, 9):
            y = hz_floor + int((VH - hz_floor) * (k / 9.0) ** 1.25)
            xl, xr = path_x(y)
            d.line([(xl, y), (xr, y)], fill=(176, 186, 206, 255), width=5)
        d.line([(540, hz_floor), (540, VH)], fill=(176, 186, 206, 255), width=5)
        for f in (0.33, 0.66):
            d.line([(top_l + (bot_l - top_l) * f, hz_floor), (top_l + (bot_l - top_l) * f, VH)],
                   fill=(176, 186, 206, 255), width=4)
            d.line([(top_r + (bot_r - top_r) * f, hz_floor), (top_r + (bot_r - top_r) * f, VH)],
                   fill=(176, 186, 206, 255), width=4)
        d.line([(top_l, hz_floor), (bot_l, VH)], fill=(0, 212, 255, 255), width=12)
        d.line([(top_r, hz_floor), (bot_r, VH)], fill=(0, 212, 255, 255), width=12)
        for x, s, base in ((96, 1.15, hz_floor + 6), (988, 1.0, hz_floor + 6), (806, 0.62, hz_floor + 190)):
            d.rectangle([x - 16 * s, base - 84 * s, x + 16 * s, base], fill=(120, 78, 46, 255))
            d.ellipse([x - 82 * s, base - 230 * s, x + 82 * s, base - 62 * s], fill=(64, 172, 70, 255))
            d.ellipse([x - 56 * s, base - 216 * s, x + 34 * s, base - 128 * s], fill=(96, 208, 96, 255))
        _BG["safe"] = im
    return _BG["safe"]


def _hatch_bg():
    if "hatch" not in _BG:
        im = vgrad([(0.0, (86, 178, 255)), (0.39, (182, 230, 255)), (0.395, (182, 230, 255))])
        d = ImageDraw.Draw(im)
        for cx, cy, s in ((170, 190, 1.0), (610, 120, 0.72), (930, 280, 0.72), (390, 430, 0.55)):
            for dx, dy, r in ((-70, 0, 60), (0, -24, 78), (80, 0, 62), (20, 16, 70), (-30, 16, 64)):
                d.ellipse([cx + (dx - r) * s, cy + (dy - r) * s * 0.7, cx + (dx + r) * s, cy + (dy + r) * s * 0.7],
                          fill=(242, 250, 255, 235))
        d.rectangle([0, 742, VW, 748], fill=(244, 248, 255, 255))
        d.rectangle([0, 748, VW, 980], fill=(12, 28, 58, 255))
        d.rectangle([0, 962, VW, 980], fill=(0, 212, 255, 255))
        for x in range(0, VW, 270):
            d.rectangle([x + 76, 790, x + 188, 920], fill=(8, 20, 44, 255), outline=(34, 70, 122, 255), width=4)
        d.rectangle([0, 980, VW, VH], fill=(104, 202, 86, 255))
        d.rectangle([0, 980, VW, 1012], fill=(128, 220, 104, 255))
        cx, cy = 540, 1430
        d.ellipse([cx - 470, cy - 300, cx + 470, cy + 300], fill=(214, 221, 236, 255))
        for rx, ry, col in ((470, 300, (176, 186, 206)), (335, 212, (176, 186, 206)), (205, 130, (190, 200, 218))):
            d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], outline=col, width=5)
        for a in range(0, 360, 30):
            ar = math.radians(a)
            d.line([(cx + math.cos(ar) * 205, cy + math.sin(ar) * 130),
                    (cx + math.cos(ar) * 480, cy + math.sin(ar) * 306)], fill=(176, 186, 206, 255), width=4)
        _BG["hatch"] = im
    return _BG["hatch"]


def _plot_bg():
    if "plot" not in _BG:
        im = vgrad([(0.0, (44, 118, 206)), (0.20, (130, 206, 252)), (0.22, (150, 216, 253))])
        d = ImageDraw.Draw(im)
        for cx, cy, s in ((180, 150, 1.0), (600, 90, 0.7), (920, 220, 0.8)):
            for dx, dy, r in ((-70, 0, 60), (0, -24, 78), (80, 0, 62), (20, 16, 70), (-30, 16, 64)):
                d.ellipse([cx + (dx - r) * s, cy + (dy - r) * s * 0.7, cx + (dx + r) * s, cy + (dy + r) * s * 0.7],
                          fill=(242, 250, 255, 235))
        d.rectangle([0, 420, VW, 650], fill=(12, 28, 58, 255))
        d.rectangle([0, 632, VW, 650], fill=(0, 212, 255, 255))
        for x in range(0, VW, 300):
            d.rectangle([x + 96, 462, x + 216, 600], fill=(8, 20, 44, 255), outline=(34, 70, 122, 255), width=4)
        d.rectangle([0, 650, VW, VH], fill=(96, 196, 84, 255))
        d.rectangle([0, 650, VW, 682], fill=(126, 220, 104, 255))
        cx, cy = 540, 1330
        d.ellipse([cx - 520, cy - 470, cx + 520, cy + 470], fill=(214, 221, 236, 255))
        for rx, ry, col in ((520, 470, (176, 186, 206)), (390, 350, (176, 186, 206)), (260, 232, (190, 200, 218))):
            d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], outline=col, width=5)
        for a in range(0, 360, 30):
            ar = math.radians(a)
            d.line([(cx + math.cos(ar) * 260, cy + math.sin(ar) * 232),
                    (cx + math.cos(ar) * 528, cy + math.sin(ar) * 476)], fill=(176, 186, 206, 255), width=4)
        _BG["plot"] = im
    return _BG["plot"]


_mont_bg = {}


def _montage_bg(color):
    key = tuple(color)
    if key not in _mont_bg:
        im = vgrad([(0.0, (4, 16, 36)), (0.5, (8, 24, 52)), (1.0, (4, 14, 32))])
        d = ImageDraw.Draw(im)
        for i in range(-12, 26):
            x = i * 110
            c = tuple(int(v * 0.35) for v in color) + (70,)
            d.polygon([(x, 0), (x + 46, 0), (x + 46 - 760, VH), (x - 760, VH)], fill=c)
        d.rounded_rectangle([56, 440, VW - 56, 1640], radius=44, outline=(0, 212, 255, 150), width=3)
        _mont_bg[key] = im
    return _mont_bg[key]


_zone_bg_cache = {}


def _zone_bg(n):
    if n not in _zone_bg_cache:
        col = ZONE[n]
        mid = (min(255, int(col[0] * 0.42 + 8)), min(255, int(col[1] * 0.42 + 10)), min(255, int(col[2] * 0.42 + 20)))
        im = vgrad([(0.0, (4, 10, 26)), (0.46, mid), (1.0, (4, 8, 22))])
        d = ImageDraw.Draw(im)
        for i in range(-12, 26):
            x = i * 120
            c = tuple(int(v * 0.35) for v in col) + (64,)
            d.polygon([(x, 0), (x + 48, 0), (x + 48 - 820, VH), (x - 820, VH)], fill=c)
        d.rounded_rectangle([40, 110, VW - 40, 1690], radius=48, outline=(0, 212, 255, 100), width=3)
        _zone_bg_cache[n] = im
    return _zone_bg_cache[n]


# ---------------------------------------------------------------- end card (icon + game logo + link)
_END = {}


def _end_assets():
    if not _END:
        bg = vgrad([(0.0, (3, 12, 30)), (0.45, (8, 26, 54)), (1.0, (3, 10, 26))])
        d = ImageDraw.Draw(bg)
        for y in range(40, VH, 60):
            for x in range(40, VW, 60):
                d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(30, 80, 130, 130))
        icon = Image.open(TRAILER / "assets" / "game_icon_512.png").convert("RGBA").resize((400, 400), Image.LANCZOS)
        logo_raw = trim_alpha(Image.open(SET2 / "logo_steal_a_manhwa_pack_1024.png").convert("RGBA"))
        lw = 800
        logo = logo_raw.resize((lw, max(1, int(logo_raw.height * lw / logo_raw.width))), Image.LANCZOS)
        _END.update(bg=bg, icon=icon, logo=logo)
    return _END


def draw_end_card(lt, dur, tagline="55 HEROES. 6 ZONES."):
    E = _end_assets()
    img = E["bg"].copy()
    ICON_CY, LOGO_CY, PILL_CY, TAG_CY = 470, 850, 1090, 1235
    rays = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    for i in range(18):
        ang = i * 2 * math.pi / 18 + lt * 0.3
        w = 0.055
        p1 = (540 + math.cos(ang - w) * 1500, ICON_CY + math.sin(ang - w) * 1500)
        p2 = (540 + math.cos(ang + w) * 1500, ICON_CY + math.sin(ang + w) * 1500)
        rd.polygon([(540, ICON_CY), p1, p2], fill=(0, 180, 255, 24))
    img.alpha_composite(rays.filter(ImageFilter.GaussianBlur(6)))
    paste_glow(img, (0, 170, 255), 540, ICON_CY, 800, 0.55 + 0.08 * math.sin(lt * 3), 2.0)
    ic_s = ease_back(clamp(lt / 0.45), 1.4)
    if ic_s > 0.02:
        sz = int(400 * ic_s)
        ic = E["icon"].resize((max(2, sz), max(2, sz)), Image.LANCZOS)
        mask = rounded_mask(sz, sz, int(66 * ic_s))
        imc = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
        imc.paste(ic, (0, 0), mask)
        rad = int(70 * ic_s)
        border = Image.new("RGBA", (sz + 24, sz + 24), (0, 0, 0, 0))
        ImageDraw.Draw(border).rounded_rectangle([8, 8, sz + 15, sz + 15], radius=rad, outline=(0, 225, 255, 255), width=7)
        border = border.filter(ImageFilter.GaussianBlur(5))
        composite_alpha(img, border, 540 - sz / 2 - 12, ICON_CY - sz / 2 - 12, clamp(lt / 0.3))
        edge = Image.new("RGBA", (sz + 4, sz + 4), (0, 0, 0, 0))
        ImageDraw.Draw(edge).rounded_rectangle([1, 1, sz + 1, sz + 1], radius=rad, outline=(120, 240, 255, 235), width=4)
        composite_alpha(img, imc, 540 - sz / 2, ICON_CY - sz / 2, clamp(lt / 0.3))
        composite_alpha(img, edge, 540 - sz / 2 - 2, ICON_CY - sz / 2 - 2, clamp(lt / 0.3))
        rnd = random.Random(8)
        ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(18):
            ang = rnd.uniform(0, 2 * math.pi)
            rr = rnd.uniform(250, 400)
            sx, sy = 540 + math.cos(ang) * rr, ICON_CY + math.sin(ang) * rr
            tw = 0.5 + 0.5 * math.sin(lt * 4 + i * 1.3)
            r = rnd.uniform(3, 9) * tw
            od.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(180, 244, 255, int(210 * tw * clamp(lt / 0.4))))
        img.alpha_composite(ov)
    logo = E["logo"]
    ts = lt - 0.28
    if ts > 0:
        al = clamp(ts / 0.18)
        sc = lerp(0.82, 1.0, ease_out(ts / 0.30))
        nw, nh = max(1, int(logo.width * sc)), max(1, int(logo.height * sc))
        lg = logo.resize((nw, nh), Image.LANCZOS)
        x0, y0 = 540 - nw / 2, LOGO_CY - nh / 2
        composite_alpha(img, lg, x0, y0, al)
        from shorts_kit import safe_box
        safe_box("game logo lockup", x0, y0, x0 + nw, y0 + nh)
    ls = lt - 0.78
    if ls > 0:
        al = clamp(ls / 0.25)
        slide = (1 - ease_out(ls / 0.35)) * 30
        box = [120, PILL_CY - 56 + slide, 960, PILL_CY + 56 + slide]
        ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov, "RGBA")
        od.rounded_rectangle(box, radius=56, fill=(0, 120, 200, int(75 * al)), outline=(0, 212, 255, int(245 * al)), width=4)
        img.alpha_composite(ov)
        from shorts_kit import safe_box
        safe_box("link pill", box[0], box[1], box[2], box[3])
        paste_text(img, "roblox.com/games/135232626548054", "Rajdhani-Bold.ttf", 54, 540, PILL_CY + slide,
                   fill=(226, 250, 255), glow=CYAN, glow_radius=7, glow_gain=0.8, tracking=1, max_width=760,
                   alpha=al, label="link")
    gs = lt - 1.05
    if gs > 0:
        al = clamp(gs / 0.25)
        rise = (1 - ease_out(gs / 0.35)) * 18
        paste_text(img, tagline, "Michroma-Regular.ttf", 50, 540, TAG_CY + rise, fill=(226, 250, 255), glow=CYAN,
                   glow_radius=10, glow_gain=0.95, max_width=760, tracking=1, alpha=al)
        bw = 700 * ease_out((gs - 0.1) / 0.5)
        if bw > 0:
            paste_glow(img, CYAN, 540, 1330, 260, 0.35 * al, 2.0)
            ImageDraw.Draw(img, "RGBA").rounded_rectangle([540 - bw / 2, 1325, 540 + bw / 2, 1334], radius=4,
                                                          fill=CYAN + (int(220 * al),))
    img.alpha_composite(vignette())
    flash(img, clamp(1 - lt / 0.22) * 0.85, (255, 255, 255))
    return img


# ================================================================ CLIP 1: PULL AND RUN
T1_PULL_END, T1_RUN_END, T1_SAFE_END, DUR1 = 4.2, 9.0, 12.6, 18.0


def draw_scene_pull(t):
    bg, cracks = _pull_bg()
    img = bg.copy()
    alarm = 0.5 + 0.5 * math.sin(2 * math.pi * 1.5 * t)
    pulse = 0.55 + 0.35 * math.sin(2 * math.pi * 0.9 * t)
    grow = clamp(t / 1.2)
    paste_glow(img, (255, 30, 60), 540, 760, 1300, 0.22 + 0.22 * alarm, 1.6)
    gx, gy = 700, 780
    for k in range(4):
        rt = (t * 1.5 + k * 0.25) % 1.0
        r = 90 + rt * 560
        a = int(150 * (1 - rt))
        ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
        ImageDraw.Draw(ov).ellipse([gx - r, gy - r * 1.1, gx + r, gy + r * 1.1], outline=(255, 60, 90, a), width=5)
        img.alpha_composite(ov)
    base = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    bd = ImageDraw.Draw(base)
    for pts in cracks:
        bd.line(pts, fill=(2, 4, 10, 255), width=8, joint="curve")
    img.alpha_composite(base)
    glow_layer = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer)
    sharp = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sharp)
    for pts in cracks:
        n = max(1, int(len(pts) * clamp(grow * 1.3 - 0.1)))
        seg = pts[:n + 1]
        if len(seg) >= 2:
            gd.line(seg, fill=(0, 212, 255, int(190 * (0.55 + 0.45 * pulse))), width=5, joint="curve")
            sd.line(seg, fill=(150, 240, 255, int(210 * (0.6 + 0.4 * pulse))), width=2, joint="curve")
    img.alpha_composite(glow_layer.filter(ImageFilter.GaussianBlur(7)))
    img.alpha_composite(sharp)
    paste_glow(img, (0, 190, 255), 540, 1350, 640, 0.46 + 0.28 * pulse, 2.2)
    paste_glow(img, (120, 235, 255), 540, 1280, 280, 0.50 + 0.35 * pulse, 2.0)
    rays = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    rnd = random.Random(9)
    px0, py0 = 540, 1270
    for i in range(14):
        ang = i * 2 * math.pi / 14 + t * 0.35 + rnd.uniform(-0.1, 0.1)
        ln = 560 + 130 * math.sin(t * 2.2 + i)
        w = 0.06
        p1 = (px0 + math.cos(ang - w) * ln, py0 + math.sin(ang - w) * ln * 0.9)
        p2 = (px0 + math.cos(ang + w) * ln, py0 + math.sin(ang + w) * ln * 0.9)
        rd.polygon([(px0, py0), p1, p2], fill=(0, 212, 255, int(34 * (0.5 + 0.5 * pulse))))
    img.alpha_composite(rays.filter(ImageFilter.GaussianBlur(10)))
    # guardian g6 wakes BEHIND the hero
    wake = ease_out(t / 1.3)
    shake_g = math.sin(t * 60) * 9 * clamp((t - 3.05) / 0.25)
    g_base = 1310 + (1 - wake) * 330
    paste_glow(img, (255, 40, 80), 690, 900, 430, 0.30 + 0.32 * alarm, 2.0)
    paste_scaled(img, load_still("g6_run"), 700 + math.sin(t * 2.4) * 6 + shake_g, g_base,
                 700 * (0.92 + 0.08 * wake), alpha=1.0, angle=math.sin(t * 2.4) * 1.2)
    # hero pulls the pack out of the ground (hold-to-pull, 3.7 s)
    pull = ease_io(t / 3.7)
    done = clamp((t - 3.7) / 0.2)
    lean = -4 - 10 * pull + math.sin(t * 16) * 0.8 * (1 - done)
    paste_glow(img, (0, 200, 255), 560, 1180, 360, 0.32 + 0.25 * pull, 2.0)
    paste_scaled(img, load_still("p6-09_run"), 335, 1625, 900, alpha=1.0, angle=lean)
    cx = lerp(520, 655, pull)
    cy = lerp(1352, 1085, pull) + math.sin(t * 24) * (1 - pull) * 4
    paste_scaled(img, load_still("pack_p6"), cx, cy, 365, alpha=1.0, angle=-14 + 10 * pull + math.sin(t * 3) * 2,
                 anchor_bottom=False)
    rr = 172
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    bbox = [cx - rr, cy - rr, cx + rr, cy + rr]
    od.arc(bbox, -90, 270, fill=(0, 60, 90, 220), width=16)
    od.arc(bbox, -90, -90 + 360 * pull, fill=(0, 212, 255, 255), width=16)
    od.arc(bbox, -90, -90 + 360 * pull, fill=(190, 250, 255, 255), width=6)
    img.alpha_composite(ov)
    if done > 0:
        paste_glow(img, (190, 250, 255), cx, cy, 180, 0.7 * done * (1 - 0.5 * clamp((t - 3.9) / 0.3)), 2.0)
    rnd = random.Random(5)
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(36):
        bx = rnd.uniform(180, 900)
        sp = rnd.uniform(40, 120)
        by = 1560 - ((t * sp + rnd.uniform(0, 1000)) % 900)
        r = rnd.uniform(1.5, 4.0)
        a = int(190 * (0.4 + 0.6 * abs(math.sin(t * 2 + i))))
        od.ellipse([bx - r, by - r, bx + r, by + r], fill=(140, 240, 255, a))
    img.alpha_composite(ov)
    edges = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    ed = ImageDraw.Draw(edges)
    a = int(80 * alarm)
    ed.rectangle([0, 0, 22, VH], fill=(255, 40, 70, a))
    ed.rectangle([VW - 22, 0, VW, VH], fill=(255, 40, 70, a))
    img.alpha_composite(edges)
    # text
    paste_text(img, "PULL AND RUN", "Michroma-Regular.ttf", 62, 540, 186, fill=WHITE, glow=CYAN, glow_radius=12,
               glow_gain=1.0, stroke=4, stroke_fill=(2, 14, 30), max_width=820, tracking=2,
               scale=pop(t, 0.26), alpha=clamp(t / 0.10 + 0.75))
    bw = 430 * ease_out(t / 0.4)
    if bw > 0:
        paste_glow(img, CYAN, 540, 250, 220, 0.40, 2.0)
        ImageDraw.Draw(img, "RGBA").rounded_rectangle([540 - bw / 2, 244, 540 + bw / 2, 253], radius=5, fill=CYAN + (235,))
    paste_text(img, "PULL", "Michroma-Regular.ttf", 330, 540, 520 + 5 * math.sin(2 * math.pi * 0.6 * t),
               fill=WHITE, glow=CYAN, glow_radius=24, glow_gain=1.15, stroke=8, stroke_fill=(2, 40, 64),
               max_width=760, scale=pop(t, 0.26) * (1 + 0.008 * math.sin(2 * math.pi * 1.3 * t)),
               angle=-3, alpha=clamp(t / 0.08 + 0.85))
    paste_text(img, "HOLD TO PULL", "Rajdhani-SemiBold.ttf", 68, 540, 1545, fill=(236, 250, 255), glow=CYAN,
               glow_radius=10, glow_gain=0.9, stroke=4, stroke_fill=(3, 16, 34), tracking=4,
               alpha=clamp((t - 0.45) / 0.25))
    img.alpha_composite(vignette())
    flash(img, clamp((t - (T1_PULL_END - 0.15)) / 0.15) * 0.9, (255, 235, 240))
    return img


def draw_scene_run(t):
    img = _run_bg().copy()
    lt = t - T1_PULL_END
    vp = (540, 640)
    paste_glow(img, (140, 190, 255), vp[0], vp[1], 480, 0.55, 2.0)
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for k in range(14):
        ph = (k / 14.0 + (lt * 2.6) % (1 / 14.0)) % 1.0
        y0 = vp[1] + (VH - vp[1]) * (ph ** 2.0)
        y1 = vp[1] + (VH - vp[1]) * (min(1.0, ph + 0.035) ** 2.0)
        w0 = 2 + 30 * ph
        od.polygon([(540 - w0, y0), (540 + w0, y0), (540 + 2 * w0, y1), (540 - 2 * w0, y1)],
                   fill=(220, 235, 255, int(210 * (0.3 + 0.7 * ph))))
        for side in (-1, 1):
            x_g = 540 + side * (70 + (ph ** 0.9) * 830)
            x_g2 = 540 + side * (70 + (min(1.0, ph + 0.035) ** 0.9) * 830)
            y0g = vp[1] + (VH - vp[1]) * (ph ** 1.9)
            y1g = vp[1] + (VH - vp[1]) * (min(1.0, ph + 0.035) ** 1.9)
            od.line([(x_g, y0g), (x_g2, y1g)], fill=(0, 212, 255, int(220 * (0.3 + 0.7 * ph))), width=max(2, int(18 * ph)))
    img.alpha_composite(ov)
    speed_lines_v(img, 100 + (int(t * FPS) // 2) % 5, 30, vp[0], 820, 420, color=(190, 240, 255), alpha=0.42, width=4, length=360)
    chev = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    cd = ImageDraw.Draw(chev)
    rs0 = lt - 0.55
    if rs0 > 0:
        for i in range(6):
            ph = ((rs0 * 1.6 + i / 6.0) % 1.0)
            x = 40 + ph * 190
            a = int(175 * (1 - ph) * clamp(rs0 / 0.2))
            cd.polygon([(x, 700), (x + 40, 700), (x + 84, 748), (x + 40, 796), (x, 796), (x + 44, 748)], fill=(255, 50, 80, a))
            cd.polygon([(VW - x, 700), (VW - x - 40, 700), (VW - x - 84, 748), (VW - x - 40, 796), (VW - x, 796), (VW - x - 44, 748)],
                       fill=(255, 50, 80, a))
    img.alpha_composite(chev)
    bob = math.sin(lt * 2 * math.pi * 2.6)
    gx, gb = 745, 1290 + bob * 14
    paste_glow(img, (255, 40, 80), gx, gb - 330, 400, 0.42 + 0.1 * math.sin(lt * 9), 2.0)
    paste_scaled(img, load_still("g6_run"), gx, gb, 640, alpha=0.97, angle=-4 + bob * 1.6)
    hbob = math.sin(lt * 2 * math.pi * 2.9 + 1.0)
    hx, hb = 395, 1745 + hbob * 16
    paste_glow(img, (0, 212, 255), hx, hb - 380, 380, 0.42, 2.0)
    paste_scaled(img, load_still("p6-09_run"), hx, hb, 900, alpha=1.0, angle=-7 + hbob * 1.6)
    rnd = random.Random(int(t * FPS))
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(10):
        px = 250 + rnd.uniform(-25, 50) - i * 18
        py = 1660 + rnd.uniform(-35, 55)
        r = rnd.uniform(10, 30)
        od.ellipse([px - r, py - r, px + r, py + r], fill=(230, 235, 250, 46))
    img.alpha_composite(ov.filter(ImageFilter.GaussianBlur(6)))
    edges = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    ed = ImageDraw.Draw(edges)
    a = int(70 + 50 * math.sin(2 * math.pi * 2.0 * lt))
    ed.rectangle([0, 0, 20, VH], fill=(255, 40, 70, a))
    ed.rectangle([VW - 20, 0, VW, VH], fill=(255, 40, 70, a))
    img.alpha_composite(edges)
    paste_text(img, "PULL AND RUN", "Michroma-Regular.ttf", 58, 540, 180, fill=WHITE, glow=CYAN, glow_radius=12,
               stroke=4, stroke_fill=(2, 14, 30), max_width=820, tracking=2, alpha=0.95)
    ts = lt
    sc = pop(ts, 0.24) * (1.0 + 0.025 * math.sin(2 * math.pi * 3.0 * lt))
    jx = math.sin(ts * 47) * 7 * clamp(1 - ts / 0.5)
    jy = math.cos(ts * 39) * 5 * clamp(1 - ts / 0.5)
    paste_text(img, "RUN!", "Michroma-Regular.ttf", 330, 540 + jx, 490 + jy, fill=WHITE, glow=(255, 20, 60),
               glow_radius=24, glow_gain=1.2, stroke=8, stroke_fill=(120, 4, 24), max_width=760, scale=sc, angle=-3,
               alpha=clamp(ts / 0.05 + 0.75))
    paste_text(img, "RUN IT HOME", "Rajdhani-SemiBold.ttf", 68, 540, 1540, fill=(236, 250, 255), glow=CYAN,
               glow_radius=10, glow_gain=0.9, stroke=4, stroke_fill=(3, 16, 34), tracking=4,
               alpha=clamp((lt - 2.0) / 0.25))
    img.alpha_composite(vignette())
    flash(img, clamp(1 - lt / 0.18) * 0.85, (255, 235, 240))
    flash(img, clamp((lt - (T1_RUN_END - T1_PULL_END - 0.25)) / 0.25) * 0.9, (255, 235, 240))
    return img


def draw_scene_safe(t):
    img = _safe_bg().copy()
    lt = t - T1_RUN_END
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    ImageDraw.Draw(ov).rectangle([0, 896, VW, 962], fill=(20, 60, 30, 60))
    img.alpha_composite(ov.filter(ImageFilter.GaussianBlur(8)))
    paste_glow(img, (255, 246, 190), 880, 150, 480, 0.78, 2.0)
    y_b = 1180
    f = (y_b - 896) / (VH - 896)
    xl = 430 + (10 - 430) * f
    xr = 650 + (1070 - 650) * f
    pulse = 0.75 + 0.25 * math.sin(t * 8.0)
    paste_glow(img, (0, 212, 255), 540, y_b, 460, 0.48 * pulse, 2.0)
    bar = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bar)
    bd.rounded_rectangle([xl - 26, y_b - 11, xr + 26, y_b + 11], radius=11, fill=(0, 212, 255, int(238 * pulse)))
    bd.rounded_rectangle([xl - 26, y_b - 4, xr + 26, y_b + 4], radius=4, fill=(232, 252, 255, int(235 * pulse)))
    for i in range(10):
        cxh = xl + (xr - xl) * i / 9.0
        bd.ellipse([cxh - 9, y_b - 9, cxh + 9, y_b + 9], outline=(0, 212, 255, int(150 * pulse)), width=3)
    img.alpha_composite(bar.filter(ImageFilter.GaussianBlur(1.2)))
    gbob = math.sin(lt * 2 * math.pi * 2.2) * 4
    gx, gb = 520, y_b + 4 + gbob
    paste_glow(img, (255, 40, 80), gx, gb - 250, 300, 0.30, 2.0)
    paste_scaled(img, load_still("g6_run"), gx - 24 * clamp(lt * 2.5), gb - 12, 500, alpha=0.95, angle=-6 + math.sin(lt * 9) * 1.8)
    run_in = ease_out(lt / 1.0)
    hx = lerp(720, 560, run_in)
    hbob = math.sin(t * 2 * math.pi * 2.8) * 12 * (1 - 0.5 * clamp((lt - 1.6) / 1.0))
    paste_glow(img, (255, 255, 255), hx, 1300, 380, 0.35, 2.0)
    paste_scaled(img, load_still("p6-09_run"), hx, 1745 + hbob, 900, alpha=1.0,
                 angle=-7 * (1 - 0.4 * clamp((lt - 1.5) / 0.9)))
    rnd = random.Random(77)
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(24):
        sx = rnd.uniform(60, 1020)
        sy = rnd.uniform(1230, 1660)
        tw = 0.5 + 0.5 * math.sin(t * 4 + i)
        r = rnd.uniform(4, 11) * tw
        od.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(255, 255, 255, int(200 * tw)))
    img.alpha_composite(ov)
    paste_text(img, "PULL AND RUN", "Michroma-Regular.ttf", 58, 540, 180, fill=WHITE, glow=CYAN, glow_radius=12,
               stroke=4, stroke_fill=(4, 22, 46), max_width=820, tracking=2, alpha=0.95)
    ts = lt - 0.22
    if ts > 0:
        paste_text(img, "BRING IT HOME", "Michroma-Regular.ttf", 122, 540, 360, fill=WHITE, glow=CYAN, glow_radius=20,
                   glow_gain=1.15, stroke=5, stroke_fill=(4, 22, 46), max_width=820,
                   scale=pop(ts, 0.28), alpha=clamp(ts / 0.1))
        bw = 540 * ease_out((ts - 0.15) / 0.45)
        if bw > 0:
            paste_glow(img, CYAN, 540, 468, 220, 0.45, 2.0)
            ImageDraw.Draw(img, "RGBA").rounded_rectangle([540 - bw / 2, 462, 540 + bw / 2, 471], radius=5, fill=CYAN + (235,))
    img.alpha_composite(vignette())
    flash(img, clamp(1 - lt / 0.2) * 0.85, (255, 255, 255))
    flash(img, clamp((lt - (T1_SAFE_END - T1_RUN_END - 0.25)) / 0.25) * 0.9, (255, 255, 255))
    return img


def draw_clip1(t, frame):
    if t < T1_PULL_END:
        return draw_scene_pull(t)
    if t < T1_RUN_END:
        return draw_scene_run(t)
    if t < T1_SAFE_END:
        return draw_scene_safe(t)
    return draw_end_card(t - T1_SAFE_END, DUR1 - T1_SAFE_END)


# ================================================================ shared hatch scene (clip 2 full, clip 3 short)
MONTAGE_HEROES = [
    ("p1-01", "Common"), ("p1-04", "Rare"), ("p1-06", "Epic"), ("p1-08", "Legendary"),
    ("p1-09", "Mythic"), ("p2-04", "Rare"), ("p2-08", "Legendary"), ("p3-01", "Common"),
    ("p3-07", "Epic"), ("p3-09", "Mythic"), ("p4-09", "Mythic"), ("p6-02", "Rare"),
]
MONTAGE_GUARDIANS = [("g1_idle", 1), ("g3_idle", 3), ("g6_run", 6)]


def draw_hatch_scene(lt, burst_at, dur, title, sub1, sub2, hero="p2-09_idle", hero_h=860, end_flash=True):
    img = _hatch_bg().copy()
    cx, pad_y, pad_rx, pad_ry = 540, 1430, 330, 150
    paste_glow(img, (0, 212, 255), cx, pad_y, 460, 0.42, 2.0)
    ring = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    rd.ellipse([cx - pad_rx, pad_y - pad_ry, cx + pad_rx, pad_y + pad_ry], outline=(0, 212, 255, 255), width=11)
    rd.ellipse([cx - pad_rx + 50, pad_y - pad_ry + 26, cx + pad_rx - 50, pad_y + pad_ry - 26],
               outline=(150, 240, 255, 190), width=4)
    for a in range(0, 360, 45):
        ar = math.radians(a + lt * 40)
        rd.ellipse([cx + math.cos(ar) * pad_rx - 9, pad_y + math.sin(ar) * pad_ry - 9,
                    cx + math.cos(ar) * pad_rx + 9, pad_y + math.sin(ar) * pad_ry + 9], fill=(255, 255, 255, 235))
    img.alpha_composite(ring)
    bx, by = 540, 1040
    pack = load_still("pack_p6")
    if lt < burst_at:
        rise = ease_out(lt / min(0.55, burst_at * 0.4))
        build = clamp(lt / burst_at)
        shake = 1.0 + 9.0 * build ** 2
        jx = math.sin(lt * 38) * shake
        jy = math.cos(lt * 31) * shake * 0.6
        paste_glow(img, (0, 212, 255), bx, by, 380, 0.38 + 0.34 * build, 2.0)
        paste_glow(img, (255, 255, 255), bx, by, 200, 0.18 + 0.50 * build, 2.0)
        beams = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
        bd = ImageDraw.Draw(beams)
        rnd = random.Random(31)
        for i in range(10):
            ang = i * 2 * math.pi / 10 + rnd.uniform(-0.2, 0.2)
            ln = (170 + 430 * build) * rnd.uniform(0.7, 1.1)
            w = 0.07 + 0.05 * build
            p1 = (bx + math.cos(ang - w) * ln, by + math.sin(ang - w) * ln)
            p2 = (bx + math.cos(ang + w) * ln, by + math.sin(ang + w) * ln)
            bd.polygon([(bx, by), p1, p2], fill=(190, 248, 255, int(120 * build)))
        img.alpha_composite(beams.filter(ImageFilter.GaussianBlur(8)))
        px, py = bx + jx, by + (1 - rise) * 150 + jy
        paste_scaled(img, pack, px, py, 430, alpha=1.0, angle=-8 + math.sin(lt * 7) * (2 + 5 * build), anchor_bottom=False)
        # crack lines spread across the card as it builds (wordless cyan cracks)
        if build > 0.18:
            cracks = [
                [(-118, -150), (-78, -70), (-132, -10), (-70, 64), (-116, 146)],
                [(118, -158), (70, -84), (128, -18), (78, 56), (124, 140)],
                [(-10, -196), (26, -110), (-24, -40), (30, 46), (-6, 152)],
                [(-130, 30), (-50, 16), (18, 42), (128, 14)],
                [(60, -150), (96, -70), (52, -6), (84, 86)],
            ]
            lines = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
            ld = ImageDraw.Draw(lines)
            for k, pts in enumerate(cracks):
                frac = clamp((build - 0.18 - k * 0.08) / 0.5)
                if frac <= 0:
                    continue
                n = max(1, int((len(pts) - 1) * frac))
                ld.line([(px + x, py + y) for x, y in pts[:n + 1]], fill=(190, 250, 255, 255), width=5, joint="curve")
            img.alpha_composite(lines.filter(ImageFilter.GaussianBlur(6)))
            img.alpha_composite(lines)
    else:
        bt = lt - burst_at
        rays = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
        rd = ImageDraw.Draw(rays)
        ray_a = clamp(1 - bt / 1.5)
        for i in range(26):
            ang = i * 2 * math.pi / 26 + bt * 0.6
            ln = 1500 * ease_out(bt / 0.5)
            w = 0.055 * (0.6 + 0.4 * (i % 2))
            p1 = (bx + math.cos(ang - w) * ln, by + math.sin(ang - w) * ln)
            p2 = (bx + math.cos(ang + w) * ln, by + math.sin(ang + w) * ln)
            col = (255, 255, 255) if i % 2 == 0 else (130, 240, 255)
            rd.polygon([(bx, by), p1, p2], fill=col + (int(150 * ray_a),))
        img.alpha_composite(rays.filter(ImageFilter.GaussianBlur(4)))
        paste_glow(img, (255, 255, 255), bx, by, 680, clamp(1 - bt / 1.2) * 0.92, 2.0)
        hero_im = load_still(hero)
        step = ease_back(clamp((bt - 0.08) / 1.3), 1.2)
        hh = hero_h * lerp(0.55, 1.0, clamp(step))
        hy = lerp(pad_y + 12, pad_y - 28, clamp(step)) + math.sin(bt * 2.2) * 6 * clamp(bt)
        if bt > 0.06:
            paste_glow(img, (255, 226, 130), cx, 1160, 480, 0.36, 2.0)
            paste_scaled(img, hero_im, cx, hy, hh, alpha=clamp((bt - 0.06) / 0.25))
            front = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
            fd = ImageDraw.Draw(front)
            fd.arc([cx - pad_rx, pad_y - pad_ry, cx + pad_rx, pad_y + pad_ry], 0, 180, fill=(0, 212, 255, 255), width=11)
            fd.arc([cx - pad_rx + 50, pad_y - pad_ry + 26, cx + pad_rx - 50, pad_y + pad_ry - 26], 0, 180,
                   fill=(150, 240, 255, 190), width=4)
            img.alpha_composite(front)
        if bt < 1.2:
            half = pack.copy()
            pw, ph = half.size
            left = half.crop((0, 0, pw // 2, ph))
            right = half.crop((pw // 2, 0, pw, ph))
            sep = ease_out(bt / 0.9) * 560
            al = clamp(1 - bt / 1.15)
            paste_scaled(img, left, bx - 60 - sep, by - 100 * bt, 430, alpha=al, angle=18 + 44 * bt, anchor_bottom=False)
            paste_scaled(img, right, bx + 60 + sep, by - 100 * bt, 430, alpha=al, angle=-18 - 44 * bt, anchor_bottom=False)
        rnd = random.Random(33)
        ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(140):
            ang = rnd.uniform(0, 2 * math.pi)
            sp = rnd.uniform(340, 1150)
            col = ZONE_CONFETTI[i % len(ZONE_CONFETTI)]
            px = bx + math.cos(ang) * sp * (1 - math.exp(-bt * 2.2)) / 2.2 * 1.9
            py = by + math.sin(ang) * sp * (1 - math.exp(-bt * 2.2)) / 2.2 * 2.3 + 420 * bt * bt
            r = rnd.uniform(6, 17) * (1 - 0.45 * clamp(bt / 2.4))
            a = int(235 * clamp(1 - bt / 2.9))
            if i % 3 == 0:
                od.rectangle([px - r, py - r * 0.5, px + r, py + r * 0.5], fill=col + (a,))
            else:
                od.ellipse([px - r, py - r, px + r, py + r], fill=col + (a,))
        img.alpha_composite(ov)
        rnd = random.Random(44)
        ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        for i in range(26):
            ang = rnd.uniform(0, 2 * math.pi)
            rr = rnd.uniform(330, 700)
            sx, sy = 540 + math.cos(ang) * rr, 1040 + math.sin(ang) * rr
            tw = 0.5 + 0.5 * math.sin(lt * 5 + i * 1.7)
            r = rnd.uniform(4, 11) * tw
            od.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(255, 250, 210, int(210 * tw * clamp(bt - 0.6))))
        img.alpha_composite(ov)
    ts = lt
    paste_text(img, title, "Michroma-Regular.ttf", 110, 540, 240, fill=WHITE, glow=CYAN, glow_radius=20,
               glow_gain=1.15, stroke=5, stroke_fill=(4, 22, 46), max_width=820,
               scale=pop(ts, 0.28), alpha=clamp(ts / 0.10 + 0.75))
    if ts > 0:
        bw = 600 * ease_out((ts - 0.15) / 0.45)
        if bw > 0:
            paste_glow(img, CYAN, 540, 328, 220, 0.45, 2.0)
            ImageDraw.Draw(img, "RGBA").rounded_rectangle([540 - bw / 2, 322, 540 + bw / 2, 331], radius=5, fill=CYAN + (235,))
    if lt < burst_at:
        a1 = clamp(lt / 0.25) * clamp((burst_at - 0.12 - lt) / 0.12)
        if a1 > 0:
            paste_text(img, sub1, "Rajdhani-Bold.ttf", 68, 540, 1598, fill=(240, 252, 255), glow=CYAN, glow_radius=10,
                       glow_gain=0.9, stroke=4, stroke_fill=(3, 24, 48), tracking=4, alpha=a1)
    else:
        a2 = clamp((lt - burst_at - 0.55) / 0.25)
        if a2 > 0:
            paste_text(img, sub2, "Rajdhani-Bold.ttf", 68, 540, 1598, fill=(240, 252, 255), glow=(255, 200, 90),
                       glow_radius=10, glow_gain=0.95, stroke=4, stroke_fill=(3, 24, 48), tracking=4, alpha=a2)
    img.alpha_composite(vignette())
    flash(img, clamp((lt - burst_at + 0.02) / 0.06) * (1 - clamp((lt - burst_at) / 0.25)) * 0.95, (255, 255, 255))
    if end_flash:
        flash(img, clamp((lt - (dur - 0.16)) / 0.16) * 0.9, (255, 255, 255))
    return img


# ================================================================ CLIP 2: THEY HATCH
T2_HATCH_END, T2_HEROES_END, T2_GUARDS_END, DUR2 = 5.4, 11.4, 13.2, 18.0


def draw_heroes_section(lt):
    from shorts_kit import RARITY
    idx = max(0, min(11, int(lt / 0.5)))
    local = lt - idx * 0.5
    cid, rank = MONTAGE_HEROES[idx]
    col = RARITY[rank]
    img = _montage_bg(col).copy()
    paste_glow(img, col, 540, 1010, 700, 0.72, 1.8)
    paste_glow(img, (255, 255, 255), 540, 1010, 280, 0.32, 2.0)
    speed_lines_v(img, 200 + idx, 26, 540, 1010, 420, color=(220, 245, 255), alpha=0.36, width=4, length=380)
    sc = lerp(1.14, 1.0, ease_out(local / 0.5))
    bob = math.sin(local * 2 * math.pi * 2.2) * 8
    dx = math.sin(local * 60) * 6 * clamp(1 - local / 0.12)
    dy = math.cos(local * 52) * 4 * clamp(1 - local / 0.12)
    ang = (-3 if idx % 2 == 0 else 3) * (1 - ease_out(clamp(local / 0.3)))
    paste_scaled(img, load_still(cid + "_run"), 540 + dx, 1585 + bob + dy, 990 * sc, alpha=1.0, angle=ang)
    paste_text(img, "12 HEROES", "Michroma-Regular.ttf", 66, 540, 170, fill=WHITE, glow=CYAN, glow_radius=12,
               glow_gain=1.0, stroke=4, stroke_fill=(2, 14, 30), max_width=820, tracking=2, alpha=0.96)
    pill_text(img, rank.upper(), "Rajdhani-Bold.ttf", 64, 540, 292, col, fill=WHITE, glow=col, pad_x=38, pad_y=12,
              tracking=4, max_width=620)
    paste_text(img, f"{idx + 1:02d} / 12", "Rajdhani-Bold.ttf", 56, 540, 392, fill=(190, 220, 240), glow=None,
               glow_radius=10, tracking=2, alpha=0.92)
    flash(img, clamp(1 - local * 12.0) * 0.45, (255, 255, 255))
    flash(img, clamp((local - 0.42) / 0.08) * 0.7, (255, 255, 255))
    img.alpha_composite(vignette())
    return img


def draw_guards_section(lt):
    idx = max(0, min(2, int(lt / 0.6)))
    local = lt - idx * 0.6
    name, zn = MONTAGE_GUARDIANS[idx]
    col = ZONE[zn]
    img = _montage_bg(col).copy()
    paste_glow(img, col, 540, 1010, 720, 0.78, 1.8)
    paste_glow(img, (255, 40, 80), 540, 1010, 320, 0.30, 2.0)
    speed_lines_v(img, 300 + idx, 26, 540, 1010, 420, color=(255, 225, 230), alpha=0.36, width=4, length=380)
    sc = lerp(1.14, 1.0, ease_out(local / 0.6))
    dx = math.sin(local * 60) * 7 * clamp(1 - local / 0.14)
    dy = math.cos(local * 52) * 5 * clamp(1 - local / 0.14)
    ang = lerp(3 if idx % 2 == 0 else -3, 0, ease_out(clamp(local / 0.35)))
    paste_scaled(img, load_still(name), 540 + dx, 1590 + dy, 980 * sc, alpha=1.0, angle=ang)
    paste_text(img, "3 GUARDIANS", "Michroma-Regular.ttf", 66, 540, 170, fill=WHITE, glow=(255, 60, 90), glow_radius=12,
               glow_gain=1.0, stroke=4, stroke_fill=(30, 2, 10), max_width=820, tracking=2, alpha=0.96)
    pill_text(img, "GUARDIAN", "Rajdhani-Bold.ttf", 64, 540, 292, (255, 60, 90), fill=WHITE, glow=(255, 60, 90),
              pad_x=38, pad_y=12, tracking=4, max_width=620)
    paste_text(img, f"{idx + 1} / 3", "Rajdhani-Bold.ttf", 56, 540, 392, fill=(235, 215, 220), glow=None,
               glow_radius=10, tracking=2, alpha=0.92)
    flash(img, clamp(1 - local * 12.0) * 0.45, (255, 255, 255))
    flash(img, clamp((local - 0.48) / 0.12) * 0.95, (255, 255, 255))
    img.alpha_composite(vignette())
    return img


def draw_clip2(t, frame):
    if t < T2_HATCH_END:
        return draw_hatch_scene(t, 2.4, T2_HATCH_END, "THEY HATCH", "CRACK THE CARD", "A HERO STEPS OUT",
                                hero="p2-09_idle", hero_h=860, end_flash=True)
    if t < T2_HEROES_END:
        return draw_heroes_section(t - T2_HATCH_END)
    if t < T2_GUARDS_END:
        return draw_guards_section(t - T2_HEROES_END)
    return draw_end_card(t - T2_GUARDS_END, DUR2 - T2_GUARDS_END)


# ================================================================ CLIP 3: ONE MINUTE, SIX ZONES
ZONE_DUR = 2.0
T3_ZONES_END, T3_HATCH_END, T3_PLOT_END, DUR3 = 12.0, 14.7, 16.2, 20.0


def draw_zone_card(zi, lt):
    Z = ZONE_CARDS[zi]
    n = Z["n"]
    col = ZONE[n]
    img = _zone_bg(n).copy()
    paste_glow(img, col, 600, 1130, 800, 0.55 + 0.08 * math.sin(lt * 4.0), 1.8)
    paste_glow(img, (255, 255, 255), 540, 1020, 300, 0.20, 2.0)
    speed_lines_v(img, 400 + n, 28, 540, 1110, 440, color=(230, 245, 255), alpha=0.30, width=4, length=380)
    sc = lerp(1.12, 1.0, ease_out(lt / 0.45))
    dx = (1 if zi % 2 == 0 else -1) * (1 - ease_out(clamp(lt / 0.35))) * 44
    paste_glow(img, col, 600, 1120, 420, 0.38, 2.0)
    paste_scaled(img, load_still(Z["guardian"]), 620 + dx, 1585, 830 * sc, alpha=1.0,
                 angle=lerp(2.5 if zi % 2 == 0 else -2.5, 0, ease_out(clamp(lt / 0.4))))
    heroes = Z["heros"]
    if len(heroes) >= 1:
        hb = math.sin(lt * 2 * math.pi * 2.4) * 5
        hraw = 680 if len(heroes) == 1 else 600
        paste_scaled(img, load_still(heroes[0]), 205 + dx * 0.6, 1700 + hb, hraw * sc, alpha=1.0, angle=-3)
    if len(heroes) >= 2:
        hb = math.sin(lt * 2 * math.pi * 2.4 + 1.3) * 5
        paste_scaled(img, load_still(heroes[1]), 915 + dx * 0.6, 1700 + hb, 560 * sc, alpha=1.0, angle=3)
    paste_text(img, "ONE MINUTE, SIX ZONES", "Michroma-Regular.ttf", 46, 540, 176, fill=(236, 246, 255), glow=CYAN,
               glow_radius=10, glow_gain=0.95, max_width=820, tracking=2, alpha=0.95)
    ts = lt
    paste_text(img, f"ZONE {n:02d} / 06", "Rajdhani-Bold.ttf", 78, 540, 292, fill=WHITE, glow=col, glow_radius=12,
               glow_gain=1.0, stroke=4, stroke_fill=(4, 14, 30), tracking=10, max_width=760,
               scale=pop(ts, 0.26), alpha=clamp(ts / 0.08 + 0.75))
    lines = Z["lines"]
    if len(lines) == 1:
        tsize, y0, uy = 150, 480, 606
    else:
        tsize, y0, uy = 138, 405, 668
    for i, line in enumerate(lines):
        paste_text(img, line, "Rajdhani-Bold.ttf", tsize, 540, y0 + i * int(tsize * 1.06), fill=WHITE, glow=col,
                   glow_radius=22, glow_gain=1.15, stroke=6, stroke_fill=(4, 12, 28), max_width=820,
                   scale=pop(ts, 0.30), alpha=clamp(ts / 0.10 + 0.80))
    bw = 560 * ease_out((ts - 0.14) / 0.40)
    if bw > 0:
        bright = tuple(min(255, int(v * 0.6 + 120)) for v in col)
        paste_glow(img, bright, 540, uy, 240, 0.5, 2.0)
        d = ImageDraw.Draw(img, "RGBA")
        d.rounded_rectangle([540 - bw / 2, uy - 5, 540 + bw / 2, uy + 5], radius=5, fill=bright + (245,))
        d.rounded_rectangle([540 - bw / 2 + 6, uy - 2, 540 + bw / 2 - 6, uy + 2], radius=2, fill=(255, 255, 255, 230))
    bright = tuple(min(255, int(v * 0.5 + 127)) for v in col)
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for j in range(6):
        x = 540 + (j - 2.5) * 56
        if j == zi:
            od.ellipse([x - 14, 1600 - 14, x + 14, 1600 + 14], fill=bright + (250,))
        else:
            od.ellipse([x - 9, 1600 - 9, x + 9, 1600 + 9], fill=(255, 255, 255, 80))
    img.alpha_composite(ov)
    img.alpha_composite(vignette())
    if zi > 0:
        flash(img, clamp(1 - ts * 12.0) * 0.5, (255, 255, 255))
    flash(img, clamp((ts - (ZONE_DUR - 0.16)) / 0.16) * 0.9, (255, 255, 255))
    return img


def draw_plot_scene(lt):
    img = _plot_bg().copy()
    paste_glow(img, (255, 246, 190), 900, 100, 460, 0.6, 2.0)
    rows = [
        (["g1_idle", "g2_idle", "g3_idle", "g4_idle", "g5_idle", "g6_idle"], 400, 1105, 130, 164),
        (["p5-01_run", "p1-01_run", "p2-04_run", "p3-01_run", "p4-09_run", "p6-02_run", "p3-07_run"], 430, 1375, 90, 150),
        (["p1-04_run", "p1-06_run", "p1-08_run", "p1-09_run", "p2-08_run", "p3-09_run", "p6-09_run"], 480, 1690, 120, 140),
    ]
    order = 0
    for stills, h, base, x0, dx in rows:
        for i, nm in enumerate(stills):
            delay = 0.028 * order
            order += 1
            p = clamp((lt - delay) / 0.26)
            if p <= 0:
                continue
            sc = ease_back(p, 1.5)
            paste_scaled(img, load_still(nm), x0 + i * dx, base + (1 - p) * 34, h * max(0.05, sc), alpha=clamp(p * 2.2))
    rnd = random.Random(91)
    ov = Image.new("RGBA", (VW, VH), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for i in range(70):
        x = rnd.uniform(20, 1060)
        sp = rnd.uniform(260, 620)
        y = ((rnd.uniform(0, 900) + lt * sp) % 1050) + 420
        r = rnd.uniform(5, 13)
        col = ZONE_CONFETTI[i % len(ZONE_CONFETTI)]
        a = int(220 * clamp(lt / 0.2))
        if i % 3 == 0:
            od.rectangle([x - r, y - r * 0.5, x + r, y + r * 0.5], fill=col + (a,))
        else:
            od.ellipse([x - r, y - r, x + r, y + r], fill=col + (a,))
    img.alpha_composite(ov)
    paste_glow(img, (0, 190, 255), 540, 190, 420, 0.35, 2.0)
    paste_text(img, "55 HEROES. 6 ZONES.", "Michroma-Regular.ttf", 68, 540, 186, fill=WHITE, glow=CYAN, glow_radius=14,
               glow_gain=1.1, stroke=5, stroke_fill=(3, 16, 34), max_width=820, tracking=1,
               scale=pop(lt, 0.26), alpha=clamp(lt / 0.08 + 0.75))
    paste_text(img, "A PLOT FULL OF HEROES", "Rajdhani-Bold.ttf", 66, 540, 294, fill=(240, 252, 255), glow=CYAN,
               glow_radius=10, glow_gain=0.9, stroke=4, stroke_fill=(3, 16, 34), tracking=2, max_width=800,
               alpha=clamp((lt - 0.10) / 0.18))
    bw = 520 * ease_out((lt - 0.05) / 0.35)
    if bw > 0:
        ImageDraw.Draw(img, "RGBA").rounded_rectangle([540 - bw / 2, 340, 540 + bw / 2, 348], radius=4, fill=CYAN + (230,))
    img.alpha_composite(vignette())
    flash(img, clamp((lt - (T3_PLOT_END - T3_HATCH_END - 0.18)) / 0.18) * 0.95, (255, 255, 255))
    return img


def draw_clip3(t, frame):
    if t < T3_ZONES_END:
        zi = min(5, int(t / ZONE_DUR))
        return draw_zone_card(zi, t - zi * ZONE_DUR)
    if t < T3_HATCH_END:
        return draw_hatch_scene(t - T3_ZONES_END, 0.95, T3_HATCH_END - T3_ZONES_END, "HATCH YOUR HERO",
                                "CRACK THE CARD", "A HERO STEPS OUT", hero="p2-09_idle", hero_h=860, end_flash=True)
    if t < T3_PLOT_END:
        return draw_plot_scene(t - T3_HATCH_END)
    return draw_end_card(t - T3_PLOT_END, DUR3 - T3_PLOT_END)
