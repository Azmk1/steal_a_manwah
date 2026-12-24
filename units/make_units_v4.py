#!/usr/bin/env python3
"""Build promo/units_v4 before/after UNITS panel images from real 390x390 unit renders.

  PYTHONPATH=/tmp/pylib python3 units/make_units_v4.py

Outputs (exact phone/landscape sizes):
  promo/units_v4/before_390x844.png
  promo/units_v4/after_390x844.png
  promo/units_v4/before_844x390.png
  promo/units_v4/after_844x390.png
  promo/units_v4/after_detail_390x844.png
  promo/units_v4/after_detail_844x390.png
"""
import json
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DES = ROOT / "units" / "designs.json"
RENDERS = ROOT / "promo" / "units_v3"
OUT = ROOT / "promo" / "units_v4"
FONTS = ROOT / "promo" / "trailer" / "fonts"

NAVY_DEEP = (4, 12, 26)
NAVY = (10, 25, 50)
NAVY_CARD = (9, 23, 46)
NAVY_INNER = (5, 15, 32)
NAVY_MID = (16, 38, 72)
CYAN = (0, 212, 255)
CYAN_SOFT = (120, 220, 255)
GOLD = (242, 185, 59)
GREEN = (120, 230, 140)
WHITE = (236, 244, 255)
MUTED = (150, 176, 205)
PURPLE = (168, 85, 247)
LINE = (30, 70, 118)
TIER_ACCENT = {
    "Common": (142, 152, 166),
    "Rare": (74, 139, 224),
    "Epic": (155, 92, 240),
    "Legendary": (242, 185, 59),
    "Mythic": (224, 54, 47),
}
STAR_DIM = (60, 78, 104)


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


class Canvas:
    def __init__(self, w, h, scale=2):
        self.W, self.H, self.S = w, h, scale
        self.img = Image.new("RGBA", (w * scale, h * scale), NAVY_DEEP + (255,))
        self.d = ImageDraw.Draw(self.img)

    def P(self, *vals):
        return tuple(int(round(v * self.S)) for v in vals)

    def rect(self, box, fill=None, outline=None, width=1, r=0):
        b = self.P(*box)
        w = max(1, int(round(width * self.S)))
        if r > 0:
            self.d.rounded_rectangle(b, radius=int(round(r * self.S)), fill=fill, outline=outline, width=w)
        else:
            self.d.rectangle(b, fill=fill, outline=outline, width=w)

    def line(self, pts, fill, width=1):
        self.d.line([self.P(x, y) for x, y in pts], fill=fill, width=max(1, int(round(width * self.S))))

    def text(self, xy, s, f, fill, anchor="la"):
        self.d.text(self.P(*xy), s, font=font(f[0], int(round(f[1] * self.S))), fill=fill, anchor=anchor)

    def textw(self, s, f):
        return self.d.textlength(s, font=font(f[0], int(round(f[1] * self.S)))) / self.S

    def fit_text(self, xy, s, f, fill, maxw, anchor="la"):
        size = f[1]
        while size > 7 and self.textw(s, (f[0], size)) > maxw:
            size -= 0.5
        self.text(xy, s, (f[0], size), fill, anchor)

    def save(self, name):
        OUT.mkdir(parents=True, exist_ok=True)
        self.img.convert("RGB").resize((self.W, self.H), Image.LANCZOS).save(OUT / name)
        print("wrote", (OUT / name).relative_to(ROOT), (self.W, self.H))


def draw_panel_background(c):
    W, H, S = c.W, c.H, c.S
    # faint scan lines / dots like the locked navy glass HUD
    for yy in range(0, H, 4):
        c.line([(0, yy), (W, yy)], (7, 18, 36, 255), 1)
    for gx in range(0, W, 26):
        for gy in range(0, H, 26):
            c.d.point(c.P(gx, gy), fill=(18, 42, 72, 255))
    # outer glass panel
    c.rect((8, 8, W - 8, H - 8), fill=NAVY + (242,), outline=CYAN + (210,), width=1.5, r=18)
    c.rect((12, 12, W - 12, H - 12), outline=(28, 68, 112, 255), width=1, r=15)
    # cyan corner ticks
    for cx, cy, sx, sy in [(22, 22, 1, 1), (W - 22, 22, -1, 1), (22, H - 22, 1, -1), (W - 22, H - 22, -1, -1)]:
        c.line([(cx, cy), (cx + 22 * sx, cy)], CYAN, 2)
        c.line([(cx, cy), (cx, cy + 22 * sy)], CYAN, 2)
    # top header bar
    c.text((24, 20), "UNITS", ("Michroma-Regular.ttf", 27), WHITE)
    bx = W - 46
    c.d.ellipse(c.P(bx, 19, bx + 26, 45), fill=NAVY_MID + (255,), outline=CYAN + (255,), width=int(2 * S))
    c.line([(bx + 8, 27), (bx + 18, 37)], WHITE, 1.8)
    c.line([(bx + 18, 27), (bx + 8, 37)], WHITE, 1.8)
    c.line([(20, 56), (W - 20, 56)], LINE + (255,), 1)


def draw_header_card(c, grid_top=72):
    """Stats strip above the grid. Returns y position where cards start."""
    W = c.W
    c.rect((16, grid_top, W - 16, grid_top + 46), fill=NAVY_CARD + (238,), outline=CYAN + (115,), width=1, r=8)
    c.text((26, grid_top + 6), "TOTAL 14", ("Rajdhani-Bold.ttf", 12.5), WHITE)
    c.text((110, grid_top + 6), "SHOWN 12", ("Rajdhani-Bold.ttf", 12.5), CYAN_SOFT)
    c.text((W - 26, grid_top + 6), "+$1.9K/s", ("Rajdhani-Bold.ttf", 12.5), GREEN, anchor="ra")
    c.fit_text(
        (26, grid_top + 23),
        "Hidden units keep earning. Selling a duplicate pays 25% and never removes your last copy.",
        ("Rajdhani-Medium.ttf", 9.2),
        MUTED,
        W - 52,
    )
    return grid_top + 54


def tier_pattern(c, x, y, w, h, tier, accent, radius=10):
    """Distinct code-drawn card back pattern per tier, clipped to the card."""
    S = c.S
    pw, ph = int(w * S), int(h * S)
    pat = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pat)
    a_main = (accent[0], accent[1], accent[2], 58)
    a_soft = (accent[0], accent[1], accent[2], 28)
    W, H = int(w), int(h)

    def L(x1, y1, x2, y2, col=a_soft, wd=1):
        pd.line([(int(x1 * S), int(y1 * S)), (int(x2 * S), int(y2 * S))], fill=col, width=max(1, int(wd * S)))

    if tier == "Common":
        # hairline: quiet horizontal rules
        for yy in range(4, H, 7):
            L(0, yy, W, yy, a_soft)
        L(0, 1, W, 1, a_main, 1)
    elif tier == "Rare":
        # chevron: repeated angled bands
        step = 16
        for yy in range(-H, H + step, step):
            L(0, yy, W * 0.5, yy + W * 0.5, a_main)
            L(W * 0.5, yy + W * 0.5, W, yy, a_main)
    elif tier == "Epic":
        # facet: diamond shard lattice
        step = 22
        for xx in range(-H, W + step, step):
            L(xx, 0, xx + H, H, a_main)
            L(xx + H, 0, xx, H, a_soft)
        for yy in [H * 0.33, H * 0.66]:
            L(0, yy, W, yy, a_soft)
    elif tier == "Legendary":
        # sunburst: rays from the top center
        cx, cy = W / 2, -6
        for deg in range(8, 180, 12):
            rad = math.radians(deg)
            L(cx, cy, cx + math.cos(rad) * H * 1.7, cy + math.sin(rad) * H * 1.7, a_main)
    elif tier == "Mythic":
        # crown: crest zigzag across the top plus vertical regal rays
        crown_y = 30
        pts = [(0, crown_y + 12)]
        n = 6
        for i in range(n):
            x0 = i * W / n
            pts += [(x0 + W / n * 0.5, crown_y), (x0 + W / n, crown_y + 12)]
        for i in range(len(pts) - 1):
            L(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], a_main, 1.4)
        L(0, crown_y + 17, W, crown_y + 17, a_main)
        for xx in range(8, W, 18):
            L(xx, crown_y + 20, xx, H, a_soft)
    mask = Image.new("L", (pw, ph), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, pw - 1, ph - 1), radius=int(radius * S), fill=255)
    pat.putalpha(ImageChops.multiply(pat.getchannel("A"), mask))
    c.img.alpha_composite(pat, (int(x * S), int(y * S)))


def draw_emblem(c, cx, cy, tier, accent, size=3.5):
    """Small tier glyph on the card frame."""
    if tier == "Common":
        c.line([(cx - size * 2, cy), (cx + size * 2, cy)], accent, 1.5)
    elif tier == "Rare":
        c.line([(cx - size * 1.5, cy + size), (cx, cy - size), (cx + size * 1.5, cy + size)], accent, 1.6)
    elif tier == "Epic":
        c.line([(cx, cy - size * 1.8), (cx + size * 1.5, cy), (cx, cy + size * 1.8), (cx - size * 1.5, cy), (cx, cy - size * 1.8)], accent, 1.5)
    elif tier == "Legendary":
        for deg in range(0, 360, 60):
            rad = math.radians(deg)
            c.line([(cx, cy), (cx + math.cos(rad) * size * 1.8, cy + math.sin(rad) * size * 1.8)], accent, 1.4)
        c.d.ellipse(c.P(cx - size * 0.5, cy - size * 0.5, cx + size * 0.5, cy + size * 0.5), fill=accent)
    elif tier == "Mythic":
        pts = [(cx - size * 2, cy + size * 1.2), (cx - size * 2, cy - size), (cx - size, cy), (cx, cy - size * 1.6), (cx + size, cy), (cx + size * 2, cy - size), (cx + size * 2, cy + size * 1.2)]
        c.line(pts + [pts[0]], accent, 1.5)


def paste_model(c, card, x, y, w, h, bg, scale_overlay=0.22):
    """Paste a real unit render into a viewer box, tinted to the navy glass palette."""
    S = c.S
    path = RENDERS / f"{card['id']}_390.png"
    tile = Image.open(path).convert("RGB")
    px = max(1, int(w * S))
    tile = tile.resize((px, px), Image.LANCZOS)
    tile = Image.blend(tile, Image.new("RGB", (px, px), bg), scale_overlay)
    px_box, py_box = int(x * S), int(y * S)
    full = Image.new("RGBA", (int(w * S), int(h * S)), (0, 0, 0, 0))
    full.paste(tile, ((int(w * S) - px) // 2, (int(h * S) - px) // 2))
    mask = Image.new("L", full.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, full.size[0] - 1, full.size[1] - 1), radius=int(7 * S), fill=255)
    full.putalpha(ImageChops.multiply(full.getchannel("A"), mask))
    c.img.alpha_composite(full, (px_box, py_box))


def draw_stars(c, x, y, rank=3, size=4.2):
    for i in range(5):
        cx = x + i * size * 2.5
        cy = y
        pts = []
        for k in range(10):
            rad = math.radians(-90 + k * 36)
            rr = size if k % 2 == 0 else size * 0.45
            pts.append((cx + math.cos(rad) * rr, cy + math.sin(rad) * rr))
        c.d.polygon([c.P(px, py) for px, py in pts], fill=GOLD if i < rank else STAR_DIM)


def draw_card(c, card, x, y, w, h, duplicate=True):
    tier = card["tier"]
    accent = TIER_ACCENT[tier]
    # base + code-drawn tier card back
    c.rect((x, y, x + w, y + h), fill=NAVY_CARD + (250,), r=11)
    tier_pattern(c, x, y, w, h, tier, accent, radius=11)
    c.rect((x, y, x + w, y + h), outline=accent + (255,), width=1.6, r=11)
    # inner tier hairline for depth
    c.rect((x + 3, y + 3, x + w - 3, y + h - 3), outline=accent + (72,), width=0.8, r=8)
    draw_emblem(c, x + w - 14, y + 16, tier, accent, 3.4)
    # viewer
    vx, vy, vw, vh = x + 8, y + 8, w - 16, 96
    c.rect((vx, vy, vx + vw, vy + vh), fill=(4, 12, 26, 255), outline=(34, 70, 112, 255), width=0.9, r=7)
    # accent glow strip inside the viewer top
    c.rect((vx + 1, vy + 1, vx + vw - 1, vy + 13), fill=accent + (18,), r=6)
    paste_model(c, card, vx + 2, vy + 2, vw - 4, vh - 4, (12, 30, 58), 0.2)
    c.rect((vx, vy, vx + vw, vy + vh), outline=accent + (118,), width=1, r=7)
    # name + tier
    ny = y + 111
    c.fit_text((x + 10, ny), card["name"], ("Rajdhani-Bold.ttf", 13.2), WHITE, w - 20)
    c.text((x + 10, ny + 18), tier.upper(), ("Rajdhani-SemiBold.ttf", 8.6), accent)
    # stars + income
    draw_stars(c, x + 13, ny + 38, 3, 3.8)
    c.text((x + w - 10, ny + 36), f"+${card['income']:g}/s", ("Rajdhani-Bold.ttf", 11.5), GREEN, anchor="ra")
    # buttons row: HIDE and optional SELL
    by = y + h - 30
    bh = 22
    if duplicate:
        bw = (w - 20 - 5) / 2
        c.rect((x + 8, by, x + 8 + bw, by + bh), fill=NAVY_MID + (255,), outline=CYAN + (200,), width=0.9, r=6)
        c.text((x + 8 + bw / 2, by + bh / 2), "HIDE", ("Rajdhani-Bold.ttf", 9.4), WHITE, anchor="mm")
        sx = x + 8 + bw + 5
        c.rect((sx, by, sx + bw, by + bh), fill=(46, 28, 64, 255), outline=PURPLE + (235,), width=0.9, r=6)
        c.text((sx + bw / 2, by + bh / 2), "SELL", ("Rajdhani-Bold.ttf", 9.4), WHITE, anchor="mm")
    else:
        c.rect((x + 8, by, x + w - 8, by + bh), fill=NAVY_MID + (255,), outline=CYAN + (200,), width=0.9, r=6)
        c.text((x + w / 2, by + bh / 2), "HIDE", ("Rajdhani-Bold.ttf", 9.4), WHITE, anchor="mm")


def draw_after_grid(w, h, picks, landscape=False):
    c = Canvas(w, h, 2)
    draw_panel_background(c)
    top = draw_header_card(c, 66 if not landscape else 60)
    if landscape:
        cols = 4
        gap = 8
        left = 16
        cw = (w - left * 2 - gap * (cols - 1)) / cols
        ch = min(240, h - top - 16)
        for i, card in enumerate(picks[:cols]):
            draw_card(c, card, left + i * (cw + gap), top, cw, ch, duplicate=(i % 2 == 0))
    else:
        cols = 2
        gap = 8
        left = 16
        cw = (w - left * 2 - gap) / cols
        ch = 240
        # grid clip so the third row scrolls under the panel edge
        grid_top = top
        tmp = Canvas(w, h, 2)
        tmp.img = c.img
        tmp.d = ImageDraw.Draw(tmp.img)
        row_cards = picks[:6]
        for i, card in enumerate(row_cards):
            col, row = i % cols, i // cols
            cx = left + col * (cw + gap)
            cy = grid_top + row * (ch + gap)
            if cy >= h - 16:
                continue
            draw_card(tmp, card, cx, cy, cw, ch, duplicate=(i % 2 == 0))
        # mask the bottom of the scrolling grid inside the panel
        mask = Image.new("L", c.img.size, 255)
        md = ImageDraw.Draw(mask)
        md.rectangle(c.P(0, 0, w, h - 10), fill=0) if False else None
        # redraw bottom panel edge over clipped cards
        c.rect((8, h - 12, w - 8, h - 8), fill=NAVY + (255,), r=0)
        c.rect((10, 10, w - 10, h - 10), outline=CYAN + (210,), width=1.5, r=18)
        for cx, cy, sx, sy in [(22, 22, 1, 1), (w - 22, 22, -1, 1), (22, h - 22, 1, -1), (w - 22, h - 22, -1, -1)]:
            c.line([(cx, cy), (cx + 22 * sx, cy)], CYAN, 2)
            c.line([(cx, cy), (cx, cy + 22 * sy)], CYAN, 2)
    return c


def draw_after_detail(w, h, card, landscape=False):
    c = Canvas(w, h, 2)
    draw_panel_background(c)
    tier = card["tier"]
    accent = TIER_ACCENT[tier]
    top = draw_header_card(c, 60 if landscape else 66)
    if landscape:
        # side layout used when the panel is short: viewer left, info + buttons right
        card_box = (16, top, w - 16, h - 16)
        c.rect(card_box, fill=NAVY_INNER + (248,), r=11)
        tier_pattern(c, card_box[0], card_box[1], card_box[2] - card_box[0], card_box[3] - card_box[1], tier, accent, radius=11)
        c.rect(card_box, outline=accent + (230,), width=1.6, r=11)
        vx, vy, vs = 32, top + 14, 196
        c.rect((vx, vy, vx + vs, vy + vs), fill=(4, 12, 26, 255), outline=accent + (150,), width=1.2, r=10)
        paste_model(c, card, vx + 3, vy + 3, vs - 6, vs - 6, (12, 30, 58), 0.2)
        draw_emblem(c, vx + vs - 18, vy + 18, tier, accent, 4)
        tx = vx + vs + 26
        rw = w - 34 - tx
        c.fit_text((tx, top + 18), card["name"], ("Rajdhani-Bold.ttf", 22), WHITE, rw)
        c.text((tx, top + 48), tier.upper(), ("Rajdhani-SemiBold.ttf", 11.5), accent)
        draw_stars(c, tx + 7, top + 74, 3, 5)
        c.text((tx + rw, top + 66), f"+${card['income']:g}/s", ("Rajdhani-Bold.ttf", 15), GREEN, anchor="ra")
        c.text((tx, top + 92), "LIVE 3D VIEW  •  IDLE + SLOW TURN", ("Rajdhani-Medium.ttf", 9.5), CYAN_SOFT)
        c.fit_text(
            (tx, top + 106),
            "Hidden units keep earning. Selling a duplicate pays 25% of its value and never removes your last copy.",
            ("Rajdhani-Medium.ttf", 9),
            MUTED,
            rw,
        )
        by = top + 150
        bw = 96
        c.rect((tx, by, tx + bw, by + 38), fill=NAVY_MID + (255,), outline=CYAN + (210,), width=1, r=8)
        c.text((tx + bw / 2, by + 19), "BACK", ("Rajdhani-Bold.ttf", 12), WHITE, anchor="mm")
        c.rect((tx + bw + 8, by, tx + bw * 2 + 8, by + 38), fill=NAVY_MID + (255,), outline=CYAN + (210,), width=1, r=8)
        c.text((tx + bw * 1.5 + 8, by + 19), "HIDE", ("Rajdhani-Bold.ttf", 12), WHITE, anchor="mm")
        c.rect((tx + bw * 2 + 16, by, tx + bw * 3 + 16, by + 38), fill=(46, 28, 64, 255), outline=PURPLE + (235,), width=1, r=8)
        c.text((tx + bw * 2.5 + 16, by + 19), "SELL", ("Rajdhani-Bold.ttf", 12), WHITE, anchor="mm")
    else:
        card_box = (16, top, w - 16, h - 16)
        c.rect(card_box, fill=NAVY_INNER + (248,), r=11)
        tier_pattern(c, card_box[0], card_box[1], card_box[2] - card_box[0], card_box[3] - card_box[1], tier, accent, radius=11)
        c.rect(card_box, outline=accent + (230,), width=1.6, r=11)
        vs = 216
        vx = (w - vs) / 2
        vy = top + max(14, (h - 16 - top - 402) / 2)
        c.rect((vx, vy, vx + vs, vy + vs), fill=(4, 12, 26, 255), outline=accent + (150,), width=1.2, r=12)
        c.rect((vx + 1, vy + 1, vx + vs - 1, vy + 20), fill=accent + (20,), r=10)
        paste_model(c, card, vx + 4, vy + 4, vs - 8, vs - 8, (12, 30, 58), 0.2)
        draw_emblem(c, vx + vs - 20, vy + 20, tier, accent, 4.2)
        ny = vy + vs + 14
        c.fit_text((28, ny), card["name"], ("Rajdhani-Bold.ttf", 22), WHITE, w - 56)
        c.text((28, ny + 30), tier.upper(), ("Rajdhani-SemiBold.ttf", 11.5), accent)
        draw_stars(c, 35, ny + 60, 3, 5)
        c.text((w - 28, ny + 51), f"+${card['income']:g}/s", ("Rajdhani-Bold.ttf", 16), GREEN, anchor="ra")
        c.line([(28, ny + 82), (w - 28, ny + 82)], LINE + (255,), 1)
        c.text((28, ny + 91), "LIVE 3D VIEW  •  IDLE + SLOW TURN", ("Rajdhani-Medium.ttf", 9.5), CYAN_SOFT)
        c.fit_text(
            (28, ny + 106),
            "Hidden units keep earning. Selling a duplicate pays 25% of its value and never removes your last copy.",
            ("Rajdhani-Medium.ttf", 9.4),
            MUTED,
            w - 56,
        )
        by = ny + 134
        bh = 38
        gap = 8
        bw = (w - 56 - gap * 2) / 3
        c.rect((28, by, 28 + bw, by + bh), fill=NAVY_MID + (255,), outline=CYAN + (210,), width=1, r=8)
        c.text((28 + bw / 2, by + bh / 2), "BACK", ("Rajdhani-Bold.ttf", 12), WHITE, anchor="mm")
        c.rect((28 + bw + gap, by, 28 + bw * 2 + gap, by + bh), fill=NAVY_MID + (255,), outline=CYAN + (210,), width=1, r=8)
        c.text((28 + bw * 1.5 + gap, by + bh / 2), "HIDE", ("Rajdhani-Bold.ttf", 12), WHITE, anchor="mm")
        c.rect((28 + bw * 2 + gap * 2, by, 28 + bw * 3 + gap * 2, by + bh), fill=(46, 28, 64, 255), outline=PURPLE + (235,), width=1, r=8)
        c.text((28 + bw * 2.5 + gap * 2, by + bh / 2), "SELL", ("Rajdhani-Bold.ttf", 12), WHITE, anchor="mm")
    return c


def draw_before_landscape(w, h, picks):
    """Flat 0.48-style panel (single accent outline, no card backs, no detail page)."""
    c = Canvas(w, h, 2)
    c.rect((0, 0, w, h), fill=NAVY_DEEP + (255,))
    c.rect((10, 8, w - 10, h - 8), fill=NAVY + (255,), outline=CYAN + (255,), width=1.5, r=14)
    for cx, cy, sx, sy in [(20, 18, 1, 1), (w - 20, 18, -1, 1), (20, h - 18, 1, -1), (w - 20, h - 18, -1, -1)]:
        c.line([(cx, cy), (cx + 22 * sx, cy)], CYAN, 2)
        c.line([(cx, cy), (cx, cy + 22 * sy)], CYAN, 2)
    c.text((26, 15), "UNITS", ("Michroma-Regular.ttf", 22), WHITE)
    bx = w - 44
    c.d.ellipse(c.P(bx, 14, bx + 24, 38), fill=NAVY_MID + (255,), outline=CYAN + (255,), width=int(2 * c.S))
    c.line([(bx + 7, 21), (bx + 17, 31)], WHITE, 1.6)
    c.line([(bx + 17, 21), (bx + 7, 31)], WHITE, 1.6)
    y = 50
    c.line([(24, y), (w - 24, y)], LINE + (255,), 1)
    c.text((24, y + 6), "TOTAL 14", ("Rajdhani-Bold.ttf", 11.5), WHITE)
    c.text((102, y + 6), "SHOWN 12", ("Rajdhani-Bold.ttf", 11.5), CYAN)
    c.text((w - 24, y + 6), "+$1.9K/s", ("Rajdhani-Bold.ttf", 11.5), GREEN, anchor="ra")
    c.text((24, y + 22), "Hidden units keep earning. Selling a duplicate never removes your last copy.", ("Rajdhani-Medium.ttf", 9), MUTED)
    gap = 10
    left = 22
    cw = (w - left * 2 - gap * 3) / 4
    ch = (h - (y + 40) - 20) / 1
    ch = min(ch, h - (y + 44) - 16)
    for i, card in enumerate(picks[:4]):
        x = left + i * (cw + gap)
        cy = y + 42
        col = TIER_ACCENT[card["tier"]]
        c.rect((x, cy, x + cw, cy + 292), fill=(9, 23, 46, 255), outline=col + (255,), width=1.8, r=10)
        vx, vy, vw, vh = x + 8, cy + 8, cw - 16, 120
        c.rect((vx, vy, vx + vw, vy + vh), fill=NAVY_INNER + (255,), outline=(28, 60, 100, 255), width=1, r=8)
        paste_model(c, card, vx + 2, vy + 2, vw - 4, vh - 4, (12, 30, 58), 0.18)
        ty = cy + 134
        c.fit_text((x + 12, ty), card["name"], ("Rajdhani-Bold.ttf", 14), WHITE, cw - 24)
        c.text((x + 12, ty + 20), card["tier"].upper(), ("Rajdhani-SemiBold.ttf", 9), col)
        draw_stars(c, x + 15, ty + 42, 3, 4)
        c.text((x + cw - 12, ty + 38), f"+${card['income']:g}/s", ("Rajdhani-Bold.ttf", 12), GREEN, anchor="ra")
        c.rect((x + 8, cy + 224, x + cw - 8, cy + 248), fill=(52, 32, 70, 255), outline=PURPLE + (255,), width=1, r=7)
        c.text((x + cw / 2, cy + 236), "SELL", ("Rajdhani-Bold.ttf", 10.5), WHITE, anchor="mm")
        c.rect((x + 8, cy + 254, x + cw - 8, cy + 278), fill=NAVY_MID + (255,), outline=CYAN + (255,), width=1, r=7)
        c.text((x + cw / 2, cy + 266), "HIDE", ("Rajdhani-Bold.ttf", 10.5), WHITE, anchor="mm")
    return c


def main():
    cards = json.loads(DES.read_text(encoding="utf-8"))["cards"]
    by_id = {c["id"]: c for c in cards}
    portrait_picks = [by_id[i] for i in ("p1-09", "p2-09", "p1-08", "p2-06", "p1-04", "p1-01")]
    landscape_picks = [by_id[i] for i in ("p1-09", "p1-08", "p2-06", "p1-04")]
    detail_card = by_id["p2-09"]

    OUT.mkdir(parents=True, exist_ok=True)
    # before portrait: the actual 0.48 review mock at 390x844
    old = Image.open(RENDERS / "units_panel_mock.png").convert("RGB").resize((390, 844), Image.LANCZOS)
    old.save(OUT / "before_390x844.png")
    print("wrote", (OUT / "before_390x844.png").relative_to(ROOT), old.size)
    draw_before_landscape(844, 390, landscape_picks).save("before_844x390.png")

    draw_after_grid(390, 844, portrait_picks).save("after_390x844.png")
    draw_after_grid(844, 390, landscape_picks, landscape=True).save("after_844x390.png")
    draw_after_detail(390, 844, detail_card).save("after_detail_390x844.png")
    draw_after_detail(844, 390, detail_card, landscape=True).save("after_detail_844x390.png")


if __name__ == "__main__":
    main()
