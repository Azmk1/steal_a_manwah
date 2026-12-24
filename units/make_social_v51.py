#!/usr/bin/env python3
"""Build the 0.51.0 plot-machines look images (390x844 and 844x390).
Run: PYTHONPATH=/tmp/pylib python3 units/make_social_v51.py
Outputs:
  promo/social_v51/plot_machines_390x844.png
  promo/social_v51/plot_machines_844x390.png
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "promo" / "trailer" / "fonts"
OUT = ROOT / "promo" / "social_v51"

NAVY_DEEP = (4, 12, 26)
NAVY = (10, 25, 50)
NAVY_TOP = (13, 32, 64)
NAVY_CARD = (9, 23, 46)
NAVY_INNER = (5, 16, 36)
CYAN = (0, 212, 255)
CYAN_SOFT = (120, 226, 255)
BLUE = (30, 144, 255)
WHITE = (240, 248, 255)
MUTED = (142, 172, 208)
LINE = (30, 70, 118)
GREEN = (120, 230, 140)
SHADOW = (1, 5, 12)


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), max(1, size))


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
        while size > 9 and self.textw(s, (f[0], size)) > maxw:
            size -= 1
        self.text(xy, s, (f[0], size), fill, anchor)

    def gradient_rect(self, box, c1, c2, r=0, outline=None, width=1):
        x0, y0, x1, y1 = [int(round(v * self.S)) for v in box]
        pw, ph = max(1, x1 - x0), max(1, y1 - y0)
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

    def glow(self, box, color, alpha):
        layer = Image.new("RGBA", (self.W * self.S, self.H * self.S), (0, 0, 0, 0))
        gd = ImageDraw.Draw(layer)
        gd.ellipse(self.P(*box), fill=color + (alpha,))
        self.img = Image.alpha_composite(self.img, layer)
        self.d = ImageDraw.Draw(self.img)

    def save(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        self.img.convert("RGB").resize((self.W, self.H), Image.LANCZOS).save(path)


def draw_background(c):
    W, H = c.W, c.H
    for y in range(H):
        t = y / max(1, H - 1)
        c.line([(0, y), (W, y)], lerp((8, 22, 44), (3, 9, 20), t), 1)
    grid = (20, 48, 82)
    for x in range(0, W, 24):
        c.line([(x, 0), (x, H)], grid, 0.4)
    for y in range(0, H, 24):
        c.line([(0, y), (W, y)], grid, 0.4)
    c.glow((W * 0.15, H * 0.18, W * 0.85, H * 0.55), (0, 150, 220), 24)


def glass_card(c, box, accent=CYAN, r=6, glow=True):
    x0, y0, x1, y1 = box
    if glow:
        c.rect((x0 - 4, y0 - 4, x1 + 4, y1 + 4), fill=(0, 170, 230, 20), r=r + 2)
    c.rect((x0 + 2, y0 + 4, x1 + 3, y1 + 5), fill=SHADOW + (150,), r=r)
    c.gradient_rect(box, NAVY_TOP, (5, 18, 38), r=r, outline=accent, width=1.5)
    tl = 11
    for (cx, cy, dx, dy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        c.line([(cx, cy), (cx + dx * tl, cy)], accent, 1.4)
        c.line([(cx, cy), (cx, cy + dy * tl)], accent, 1.4)


def draw_header(c, x0, y0, landscape):
    title = 22 if not landscape else 21
    sub = 11 if not landscape else 10
    c.text((x0, y0), "PLOT MACHINES", ("Michroma-Regular.ttf", title), WHITE, anchor="la")
    c.text((x0 + 2, y0 + title + 8), "ONE SMALL CLUSTER · GATE STAYS CLEAR", ("Rajdhani-SemiBold.ttf", sub), CYAN_SOFT, anchor="la")
    # Version chip on the right.
    chip = "0.51.0 · ROBLOX v51"
    cw = c.textw(chip, ("Rajdhani-Bold.ttf", 11)) + 20
    cx1 = c.W - x0
    cy0 = y0 + 1 if landscape else y0 + title + 4
    c.rect((cx1 - cw, cy0, cx1, cy0 + 22), fill=NAVY_CARD, outline=CYAN, width=1, r=11)
    c.text((cx1 - cw / 2, cy0 + 11), chip, ("Rajdhani-Bold.ttf", 11), CYAN, anchor="mm")


def draw_ring(c, cx, cy, rx, ry, color, label=None):
    c.glow((cx - rx * 1.35, cy - ry * 1.35, cx + rx * 1.35, cy + ry * 1.35), color, 34)
    c.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=NAVY_INNER, outline=color, width=2)
    c.ellipse((cx - rx * 0.62, cy - ry * 0.62, cx + rx * 0.62, cy + ry * 0.62), fill=NAVY, outline=color, width=1)
    c.ellipse((cx - rx * 0.28, cy - ry * 0.28, cx + rx * 0.28, cy + ry * 0.28), fill=lerp(NAVY, color, 0.25), outline=None)


def draw_map(c, box):
    x0, y0, x1, y1 = box
    # Plot front local X -10..21, Z 686 (fence, top) .. 670 (lane, bottom).
    XMIN, XMAX = -10.0, 21.0
    ZTOP, ZBOT = 686.0, 670.0

    def mx(x):
        return x0 + (x - XMIN) / (XMAX - XMIN) * (x1 - x0)

    def mz(z):
        return y0 + (ZTOP - z) / (ZTOP - ZBOT) * (y1 - y0)

    def mrect(ax, bx, z1, z2):
        return (mx(ax), mz(z2), mx(bx), mz(z1))

    # Floor panel.
    glass_card(c, box, accent=LINE, r=8, glow=False)
    c.rect((x0 + 2, y0 + 2, x1 - 2, y1 - 2), fill=(6, 19, 38), r=6)

    # Walkway strip at the bottom edge.
    wy = mz(671.55)
    c.rect((x0 + 3, wy, x1 - 3, y1 - 3), fill=(8, 26, 52))
    for xx in range(int(x0) + 8, int(x1) - 4, 14):
        c.line([(xx, wy + 3), (xx - 5, y1 - 5)], (24, 58, 98), 0.8)
    c.text(((x0 + x1) / 2, y1 - 12), "PLOT LANE · WALKWAY", ("Rajdhani-SemiBold.ttf", 9), MUTED, anchor="mm")

    # Front fence at the top with gate gap at X -8.5..8.5.
    fy = mz(685.0)
    c.line([(x0 + 4, fy), (mx(-8.5), fy)], (70, 112, 160), 2)
    c.line([(mx(8.5), fy), (x1 - 4, fy)], (70, 112, 160), 2)
    for px in (-9.5, -5, 0, 5, 9.0, 12.5, 16.0, 19.5):
        xx = mx(px)
        c.rect((xx - 2, fy - 5, xx + 2, fy + 4), fill=(34, 68, 108), outline=(90, 140, 190), width=0.8, r=1)
    c.text(((mx(-8.5) + mx(8.5)) / 2, fy - 12), "GATE · CLEAR", ("Rajdhani-Bold.ttf", 9), GREEN, anchor="mm")
    # Doormat / gate path hint.
    dm = mrect(-8.5, 8.5, 680.0, 685.0)
    c.rect(dm, fill=None, outline=(36, 86, 70), width=1, r=2)

    # Hatch pad / pedestal keep-clear hints at far left.
    c.ellipse((mx(-3.6), mz(682) - 14, mx(3.6), mz(682) + 14), outline=(34, 68, 108), width=1, fill=None)
    c.text((mx(0), mz(682)), "HATCH\nRING", ("Rajdhani-SemiBold.ttf", 7), (80, 120, 160), anchor="mm")

    # Helper Station: base + back panel + Intern.
    sx1, sx2, sz1, sz2 = 15.0, 18.8, 682.5, 684.3
    c.rect((mx(sx1) + 2, mz(sz2) + 3, mx(sx2) + 2, mz(sz1) + 3), fill=(1, 6, 14))
    c.rect(mrect(sx1, sx2, sz1, sz2), fill=(14, 34, 66), outline=(80, 140, 200), width=1.2, r=3)
    # Back panel slab on the fence side.
    c.rect(mrect(15.3, 18.5, 683.75, 684.3), fill=(24, 54, 98), outline=CYAN_SOFT, width=1, r=2)
    # Intern figure (top-down soft icon): head + shoulders.
    hx, hy = mx(16.9), mz(683.2)
    c.ellipse((hx - 9, hy - 9, hx + 9, hy + 9), fill=(22, 120, 122), outline=(205, 240, 235), width=1.2)
    c.ellipse((hx - 4.5, hy - 5.5, hx + 4.5, hy + 3.5), fill=(232, 198, 170))
    c.rect((hx - 10, hy + 3, hx + 10, hy + 12), fill=(26, 188, 172), outline=(205, 240, 235), width=0.8, r=3)
    c.text((hx, mz(sz1) + 8), "INTERN ON STAND", ("Rajdhani-Bold.ttf", 7), CYAN_SOFT, anchor="mm")

    # Treadmill rotated +90: 9.6 wide (X) x 6.4 deep (Z), console at east end.
    tx1, tx2, tz1, tz2 = 9.4, 19.0, 671.55, 677.95
    c.rect((mx(tx1) + 3, mz(tz2) + 4, mx(tx2) + 3, mz(tz1) + 4), fill=(1, 6, 14))
    c.rect(mrect(tx1, tx2, tz1, tz2), fill=(12, 30, 58), outline=(100, 160, 220), width=1.4, r=5)
    # Belt well and slats.
    c.rect(mrect(10.4, 17.8, 672.4, 677.1), fill=(6, 17, 36), outline=LINE, width=1, r=3)
    for bx in (11.6, 13.0, 14.4, 15.8, 17.2):
        c.line([(mx(bx), mz(672.8)), (mx(bx), mz(676.7))], (36, 92, 140), 1.4)
    # Side rails.
    c.line([(mx(10.0), mz(677.55)), (mx(18.2), mz(677.55))], CYAN, 1.2)
    c.line([(mx(10.0), mz(671.95)), (mx(18.2), mz(671.95))], (30, 144, 255), 1.2)
    # Console at east end, screen faces west (-X).
    c.rect(mrect(18.15, 18.9, 672.6, 677.0), fill=(20, 46, 86), outline=CYAN, width=1.4, r=3)
    c.rect(mrect(18.05, 18.25, 673.4, 676.2), fill=CYAN, outline=CYAN_SOFT, width=0.8, r=1)
    c.rect(mrect(11.0, 17.3, 673.7, 675.8), fill=(6, 17, 36), outline=LINE, width=0.8, r=2)
    c.text((mx(14.0), mz(674.75)), "TREADMILL · TURNED +90°", ("Rajdhani-Bold.ttf", 9), WHITE, anchor="mm")
    c.text((mx(14.0), mz(674.75) + 12), "console faces the gate", ("Rajdhani-SemiBold.ttf", 8), MUTED, anchor="mm")
    # Footprint ticks on the floor showing cluster bounds.
    c.line([(mx(9.4), mz(671.55)), (mx(9.4), mz(677.95))], (42, 94, 140), 0.8)
    c.line([(mx(19.0), mz(671.55)), (mx(19.0), mz(677.95))], (42, 94, 140), 0.8)

    # Speed ring + Helper ring, flat on the floor in front of the treadmill / station.
    srx = mx(11.85)
    sry = mz(680.35)
    hrx = mx(16.9)
    hry = mz(680.35)
    # Size radius 1.85 in X units, scaled to both axes.
    rx = 1.85 / (XMAX - XMIN) * (x1 - x0)
    ry = 1.85 / (ZTOP - ZBOT) * (y1 - y0)
    draw_ring(c, srx, sry, rx, ry * 0.55, CYAN)
    draw_ring(c, hrx, hry, rx, ry * 0.55, BLUE)
    c.text((srx, sry), "SPEED", ("Rajdhani-Bold.ttf", 8), WHITE, anchor="mm")
    c.text((hrx, hry), "HELPER", ("Rajdhani-Bold.ttf", 8), WHITE, anchor="mm")
    # Direction arrows: player stepping into each ring.
    c.line([(srx, sry + 17), (srx, sry + 8)], CYAN_SOFT, 1.4)
    c.line([(srx - 3, sry + 11), (srx, sry + 7), (srx + 3, sry + 11)], CYAN_SOFT, 1.4)
    c.line([(hrx, hry + 17), (hrx, hry + 8)], CYAN_SOFT, 1.4)
    c.line([(hrx - 3, hry + 11), (hrx, hry + 7), (hrx + 3, hry + 11)], CYAN_SOFT, 1.4)

    # Small legend chips on the left of the map.
    lx = mx(-9.2)
    ly = mz(674.4)
    c.text((lx, ly), "RIGHT FRONT POCKET", ("Rajdhani-Bold.ttf", 8), CYAN_SOFT, anchor="la")
    c.text((lx, ly + 12), "cluster X +9.4 .. +19.0", ("Rajdhani-SemiBold.ttf", 8), MUTED, anchor="la")
    c.text((lx, ly + 24), "rings do not collide", ("Rajdhani-SemiBold.ttf", 8), MUTED, anchor="la")
    # Return anchor points for callout lines (portrait layout).
    return {"speed": (srx, sry), "helper": (hrx, hry), "station": (hx, hy)}


def draw_callout(c, box, title, lines, accent, title_color, compact=False):
    glass_card(c, box, accent=accent, r=6)
    x0, y0, x1, y1 = box
    padx = 12
    if compact:
        c.text((x0 + padx, y0 + 14), title, ("Michroma-Regular.ttf", 10), title_color, anchor="lm")
        step = 16
        ty = y0 + 34
        for text, color in lines:
            c.fit_text((x0 + padx, ty), text, ("Rajdhani-SemiBold.ttf", 12), color, x1 - x0 - padx * 2, anchor="lm")
            ty += step
    else:
        c.text((x0 + padx, y0 + 18), title, ("Michroma-Regular.ttf", 12), title_color, anchor="lm")
        c.line([(x0 + padx, y0 + 32), (x1 - padx, y0 + 32)], (26, 64, 104), 0.8)
        step = 22
        ty = y0 + 48
        for text, color in lines:
            c.fit_text((x0 + padx, ty), text, ("Rajdhani-Bold.ttf", 15), color, x1 - x0 - padx * 2, anchor="lm")
            ty += step


SPEED_LINES = [
    ("NEXT $3,600  +31 SPEED", CYAN_SOFT),
    ("STEP INTO THE RING", MUTED),
]
HELPER_LINES = [
    ("NOW +$1/s", WHITE),
    ("NEXT EDITOR $14,000", WHITE),
    ("ADDS +$9/s · STEP IN", MUTED),
]


def draw_portrait():
    w, h = 390, 844
    c = Canvas(w, h)
    draw_background(c)
    draw_header(c, 22, 22, False)
    # Map panel.
    map_box = (18, 96, 372, 468)
    anchors = draw_map(c, map_box)
    # Callout cards under the map with short leader lines up to the map edge.
    sx, sy = anchors["speed"]
    hx, hy = anchors["helper"]
    speed_box = (22, 510, 368, 628)
    helper_box = (22, 680, 368, 822)
    # Leader lines from map bottom to cards.
    c.line([(sx, 468), (sx, 490), (176, 490), (176, 510)], CYAN, 1.2)
    c.line([(hx, 468), (hx, 500), (286, 500), (286, 680)], BLUE, 1.2)
    c.ellipse((sx - 3, 465, sx + 3, 471), fill=CYAN)
    c.ellipse((hx - 3, 465, hx + 3, 471), fill=BLUE)
    draw_callout(c, speed_box, "SPEED UPGRADE · LV 0", SPEED_LINES, CYAN, WHITE)
    draw_callout(c, helper_box, "HELPER · INTERN", HELPER_LINES, BLUE, CYAN)
    # Tiny guide under helper card.
    c.text((w / 2, 834), "ONE STEP-IN BUY PER ENTRY · HATCHED UNITS STAY THE MAIN EARNER", ("Rajdhani-SemiBold.ttf", 8), MUTED, anchor="mm")
    c.save(OUT / "plot_machines_390x844.png")


def draw_landscape():
    w, h = 844, 390
    c = Canvas(w, h)
    draw_background(c)
    draw_header(c, 20, 18, True)
    map_box = (18, 80, 472, 372)
    draw_map(c, map_box)
    speed_box = (496, 84, 826, 206)
    helper_box = (496, 224, 826, 372)
    draw_callout(c, speed_box, "SPEED UPGRADE · LV 0", SPEED_LINES, CYAN, WHITE, compact=True)
    draw_callout(c, helper_box, "HELPER · INTERN", HELPER_LINES, BLUE, CYAN, compact=True)
    c.text((496, 378), "SPEED RING + HELPER STATION · ONE SMALL CLUSTER AT THE PLOT FRONT", ("Rajdhani-SemiBold.ttf", 8), MUTED, anchor="lm")
    c.save(OUT / "plot_machines_844x390.png")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    draw_portrait()
    draw_landscape()
    print("saved", OUT / "plot_machines_390x844.png")
    print("saved", OUT / "plot_machines_844x390.png")


if __name__ == "__main__":
    main()
