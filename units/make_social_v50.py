#!/usr/bin/env python3
"""Build the 0.50.0 leaderboard look images (390x844 and 844x390).

  PYTHONPATH=/tmp/pylib python3 units/make_social_v50.py

Outputs:
  promo/social_v50/leaderboard_390x844.png
  promo/social_v50/leaderboard_844x390.png
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "promo" / "trailer" / "fonts"
OUT = ROOT / "promo" / "social_v50"

NAVY_DEEP = (4, 12, 26)
NAVY = (10, 25, 50)
NAVY_TOP = (13, 32, 64)
NAVY_CARD = (9, 23, 46)
NAVY_INNER = (5, 16, 36)
CYAN = (0, 212, 255)
CYAN_SOFT = (120, 226, 255)
BLUE = (30, 144, 255)
GREEN = (120, 230, 140)
WHITE = (240, 248, 255)
MUTED = (142, 172, 208)
LINE = (30, 70, 118)
SHADOW = (1, 5, 12)

TOP10 = [
    ("Noctis", "+$12.4K/s"),
    ("Hana", "+$9.8K/s"),
    ("Jin", "+$8.1K/s"),
    ("Mira", "+$6.5K/s"),
    ("Kuro", "+$5.2K/s"),
    ("Sora", "+$4.9K/s"),
    ("Rin", "+$4.1K/s"),
    ("Ace", "+$3.6K/s"),
    ("Yuki", "+$3.0K/s"),
    ("Nova", "+$2.4K/s"),
]
OWN = ("#14", "Latecomer_77", "+$875/s")


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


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

    def ellipse(self, box, outline=None, width=1, fill=None):
        self.d.ellipse(self.P(*box), outline=outline, width=max(1, int(round(width * self.S))), fill=fill)

    def text(self, xy, s, f, fill, anchor="la"):
        self.d.text(self.P(*xy), s, font=font(f[0], max(1, int(round(f[1] * self.S)))), fill=fill, anchor=anchor)

    def textw(self, s, f):
        return self.d.textlength(s, font=font(f[0], max(1, int(round(f[1] * self.S))))) / self.S

    def fit_text(self, xy, s, f, fill, maxw, anchor="la"):
        size = f[1]
        while size > 11 and self.textw(s, (f[0], size)) > maxw:
            size -= 1
        self.text(xy, s, (f[0], size), fill, anchor)

    def gradient_rect(self, box, c1, c2, r=0, outline=None, width=1):
        x0, y0, x1, y1 = [int(round(v * self.S)) for v in box]
        pw, ph = x1 - x0, y1 - y0
        grad = Image.new("RGBA", (pw, ph), c1 + (255,))
        gd = ImageDraw.Draw(grad)
        for y in range(ph):
            gd.line([(0, y), (pw, y)], fill=lerp(c1, c2, y / max(1, ph - 1)) + (255,))
        mask = Image.new("L", (pw, ph), 0)
        md = ImageDraw.Draw(mask)
        if r > 0:
            md.rounded_rectangle([0, 0, pw - 1, ph - 1], radius=int(round(r * self.S)), fill=255)
        else:
            md.rectangle([0, 0, pw - 1, ph - 1], fill=255)
        self.img.paste(grad, (x0, y0), mask)
        if outline:
            self.rect(box, outline=outline, width=width, r=r)

    def save(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        self.img.convert("RGB").resize((self.W, self.H), Image.LANCZOS).save(path)


def draw_background(c, landscape):
    # Night navy backdrop with a soft cyan glow behind the panel and a faint scan grid.
    W, H = c.W, c.H
    for y in range(H):
        t = y / max(1, H - 1)
        col = lerp((8, 22, 44), (3, 9, 20), t)
        c.line([(0, y), (W, y)], col, 1)
    grid = (20, 48, 82)
    for x in range(0, W, 24):
        c.line([(x, 0), (x, H)], grid, 0.4)
    for y in range(0, H, 24):
        c.line([(0, y), (W, y)], grid, 0.4)
    cx, cy = W / 2, H / 2
    for r, alpha in ((240, 26), (170, 34), (110, 42)):
        glow = Image.new("RGBA", (c.W * c.S, c.H * c.S), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.ellipse(c.P(cx - r, cy - r * 0.7, cx + r, cy + r * 0.7), fill=(0, 150, 220, alpha))
        c.img = Image.alpha_composite(c.img, glow)
        c.d = ImageDraw.Draw(c.img)


def draw_panel_frame(c, box):
    x0, y0, x1, y1 = box
    # Glow, shadow, glass panel, edge, corner ticks and scanlines.
    c.rect((x0 - 5, y0 - 5, x1 + 5, y1 + 5), fill=(0, 170, 230, 24), r=7)
    c.rect((x0 + 2, y0 + 4, x1 + 4, y1 + 5), fill=SHADOW + (150,), r=5)
    c.gradient_rect(box, NAVY_TOP, (5, 18, 38), r=4, outline=CYAN, width=1.5)
    # Faint scanlines.
    for i in range(1, 8):
        yy = y0 + (y1 - y0) * i / 8
        c.line([(x0 + 2, yy), (x1 - 2, yy)], (14, 52, 86), 0.5)
    # Corner ticks.
    tl, th = 13, 1.4
    for (cx, cy, dx, dy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        c.line([(cx, cy), (cx + dx * tl, cy)], CYAN, th)
        c.line([(cx, cy), (cx, cy + dy * tl)], CYAN, th)


def draw_header(c, box, header_h, landscape):
    x0, y0, x1, _ = box
    c.gradient_rect((x0, y0, x1, y0 + header_h), (16, 38, 74), (8, 22, 46), r=4, outline=None)
    # Header underline gradient cyan to blue.
    steps = 40
    for i in range(steps):
        t = i / max(1, steps - 1)
        seg_x0 = x0 + 2 + (x1 - x0 - 4) * i / steps
        seg_x1 = x0 + 2 + (x1 - x0 - 4) * (i + 1) / steps
        c.line([(seg_x0, y0 + header_h - 2), (seg_x1, y0 + header_h - 2)], lerp(CYAN, BLUE, t), 2)
    title_size = 24 if not landscape else 20
    c.text((x0 + 16, y0 + header_h / 2 - 1), "LEADERBOARD", ("Michroma-Regular.ttf", title_size), WHITE, anchor="lm")
    # Close button circle with X.
    cr = 13 if not landscape else 12
    ccx, ccy = x1 - 26, y0 + header_h / 2
    c.ellipse((ccx - cr, ccy - cr, ccx + cr, ccy + cr), outline=(58, 92, 132), width=1.5, fill=(7, 19, 38))
    k = cr * 0.42
    c.line([(ccx - k, ccy - k), (ccx + k, ccy + k)], WHITE, 1.6)
    c.line([(ccx - k, ccy + k), (ccx + k, ccy - k)], WHITE, 1.6)


def draw_info_strip(c, x0, x1, y0, h):
    c.rect((x0, y0, x1, y0 + h), fill=NAVY_CARD, outline=LINE, width=1, r=4)
    fs = 13 if h >= 26 else 12
    c.text((x0 + 10, y0 + h / 2), "TOP 10  ·  INCOME PER SECOND", ("Rajdhani-SemiBold.ttf", fs), CYAN_SOFT, anchor="lm")


def draw_row(c, x0, x1, y0, h, rank, name, income, own=False):
    c.rect((x0, y0, x1, y0 + h), fill=NAVY_CARD, outline=CYAN if own else LINE, width=1.4 if own else 1, r=4)
    # Tiny corner accents.
    for (cx, cy, dx, dy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y0 + h, 1, -1), (x1, y0 + h, -1, -1)):
        c.line([(cx, cy), (cx + dx * 6, cy)], CYAN if own else (60, 120, 180), 1)
        c.line([(cx, cy), (cx, cy + dy * 6)], CYAN if own else (60, 120, 180), 1)
    fs = 15 if h >= 36 else (13 if h >= 28 else 12)
    rank_fs = 14 if h >= 36 else 12
    c.text((x0 + 12, y0 + h / 2), rank, ("Rajdhani-Bold.ttf", rank_fs), CYAN if rank in ("#1", "#2", "#3") or own else CYAN_SOFT, anchor="lm")
    max_name_w = (x1 - x0) - 12 - 44 - 96 - 14
    c.fit_text((x0 + 48, y0 + h / 2), name, ("Rajdhani-SemiBold.ttf", fs), WHITE, max_name_w, anchor="lm")
    c.text((x1 - 10, y0 + h / 2), income, ("Rajdhani-Bold.ttf", fs), GREEN, anchor="rm")


def draw_footer(c, x0, x1, y0, y1, landscape):
    h = y1 - y0
    c.rect((x0, y0, x1, y1), fill=NAVY_CARD, outline=CYAN, width=1.5, r=5)
    c.rect((x0 + 6, y0 + 7, x0 + 10, y1 - 7), fill=CYAN, r=1.5)
    fs_caption = 11 if landscape else 12
    fs_name = 15 if landscape else 16
    if landscape:
        c.text((x0 + 18, y0 + h * 0.3), "YOUR RANK", ("Michroma-Regular.ttf", 9), CYAN_SOFT, anchor="lm")
        c.text((x0 + 18, y0 + h * 0.72), OWN[1], ("Rajdhani-Bold.ttf", 14), WHITE, anchor="lm")
        c.text((x1 - 12, y0 + h * 0.32), OWN[0], ("Rajdhani-Bold.ttf", 15), CYAN, anchor="rm")
        c.text((x1 - 12, y0 + h * 0.72), OWN[2], ("Rajdhani-Bold.ttf", 14), GREEN, anchor="rm")
    else:
        c.text((x0 + 18, y0 + 14), "YOUR RANK", ("Michroma-Regular.ttf", fs_caption), CYAN_SOFT, anchor="lm")
        c.text((x1 - 12, y0 + 14), OWN[0], ("Rajdhani-Bold.ttf", 16), CYAN, anchor="rm")
        c.text((x0 + 18, y0 + h - 18), OWN[1], ("Rajdhani-Bold.ttf", fs_name), WHITE, anchor="lm")
        c.text((x1 - 12, y0 + h - 18), OWN[2], ("Rajdhani-Bold.ttf", fs_name), GREEN, anchor="rm")


def draw_portrait():
    w, h = 390, 844
    c = Canvas(w, h)
    draw_background(c, False)
    # Same panel box as the 390x844 HUD: 366 x 694, centered with 12 px side margins.
    box = (12, 75, 378, 769)
    draw_panel_frame(c, box)
    x0, y0, x1, y1 = box
    header_h = 50
    draw_header(c, box, header_h, False)
    inner_x0, inner_x1 = x0 + 14, x1 - 14
    info_y = y0 + header_h + 8
    draw_info_strip(c, inner_x0, inner_x1, info_y, 28)
    footer_h = 60
    footer_y1 = y1 - 12
    footer_y0 = footer_y1 - footer_h
    list_top = info_y + 28 + 6
    list_bottom = footer_y0 - 6
    # List well.
    c.rect((inner_x0, list_top, inner_x1, list_bottom), fill=NAVY_INNER, outline=LINE, width=1, r=4)
    pad = 6
    gap = 6
    row_h = 46
    total = 10 * row_h + 9 * gap
    top = list_top + pad + max(0, (list_bottom - list_top - 2 * pad - total) // 2)
    for i, (name, income) in enumerate(TOP10):
        ry = top + i * (row_h + gap)
        draw_row(c, inner_x0 + pad, inner_x1 - pad - 4, ry, row_h, f"#{i + 1}", name, income)
    draw_footer(c, inner_x0, inner_x1, footer_y0, footer_y1, False)
    c.save(OUT / "leaderboard_390x844.png")


def draw_landscape():
    w, h = 844, 390
    c = Canvas(w, h)
    draw_background(c, True)
    box = (16, 12, 828, 378)
    draw_panel_frame(c, box)
    x0, y0, x1, y1 = box
    header_h = 38
    draw_header(c, box, header_h, True)
    inner_x0, inner_x1 = x0 + 14, x1 - 14
    info_y = y0 + header_h + 6
    draw_info_strip(c, inner_x0, inner_x1, info_y, 22)
    footer_h = 44
    footer_y1 = y1 - 8
    footer_y0 = footer_y1 - footer_h
    list_top = info_y + 22 + 5
    list_bottom = footer_y0 - 5
    c.rect((inner_x0, list_top, inner_x1, list_bottom), fill=NAVY_INNER, outline=LINE, width=1, r=4)
    pad = 4
    gap = 2
    row_h = 21
    total = 10 * row_h + 9 * gap
    top = list_top + pad + max(0, (list_bottom - list_top - 2 * pad - total) // 2)
    for i, (name, income) in enumerate(TOP10):
        ry = top + i * (row_h + gap)
        draw_row(c, inner_x0 + pad, inner_x1 - pad - 4, ry, row_h, f"#{i + 1}", name, income)
    draw_footer(c, inner_x0, inner_x1, footer_y0, footer_y1, True)
    c.save(OUT / "leaderboard_844x390.png")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    draw_portrait()
    draw_landscape()
    print("saved", OUT / "leaderboard_390x844.png")
    print("saved", OUT / "leaderboard_844x390.png")


if __name__ == "__main__":
    main()
