#!/usr/bin/env python3
"""Build the 0.52.0 movement-trails look images (390x844 and 844x390).
Run: PYTHONPATH=/tmp/pylib python3 units/make_social_v52.py
Outputs:
  promo/social_v52/trails_panel_390x844.png
  promo/social_v52/trails_panel_844x390.png
  promo/social_v52/trail_motion_390x844.png
  promo/social_v52/trail_motion_844x390.png
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "promo" / "trailer" / "fonts"
OUT = ROOT / "promo" / "social_v52"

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
DISABLED = (34, 48, 72)
DISABLED_TEXT = (140, 156, 184)

TIERS = {
    "Common": (142, 152, 166),
    "Rare": (74, 139, 224),
    "Epic": (155, 92, 240),
    "Legendary": (242, 185, 59),
    "Mythic": (224, 54, 47),
}
TRAILS = [
    ("dust", "Dust Runner", "Common", 2500, "Short soft smoke ribbon", 6),
    ("tide", "Tide Dash", "Rare", 8000, "Clean blue streak line", 8),
    ("pulse", "Violet Pulse", "Epic", 20000, "Thin long speed stripes", 7),
    ("solar", "Solar Streak", "Legendary", 60000, "Wide glowing gold band", 10),
    ("crimson", "Crimson Break", "Mythic", 150000, "Widest swirl with hot sparks", 12),
]
CORE = {
    "dust": (232, 238, 244),
    "tide": (220, 235, 255),
    "pulse": (240, 226, 255),
    "solar": (255, 246, 206),
    "crimson": (255, 214, 204),
}
FADE = {
    "dust": (102, 112, 126),
    "tide": (44, 99, 184),
    "pulse": (109, 57, 196),
    "solar": (196, 122, 18),
    "crimson": (140, 27, 24),
}


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), max(1, int(round(size))))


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
        self.d.line([self.P(x, y) for x, y in pts], fill=fill, width=max(1, int(round(width * self.S))), joint="curve")

    def ellipse(self, box, outline=None, width=1, fill=None):
        self.d.ellipse(self.P(*box), outline=outline, width=max(1, int(round(width * self.S))), fill=fill)

    def text(self, xy, s, f, fill, anchor="la"):
        self.d.text(self.P(*xy), s, font=font(f[0], max(1, int(round(f[1] * self.S)))), fill=fill, anchor=anchor)

    def textw(self, s, f):
        return self.d.textlength(s, font=font(f[0], max(1, int(round(f[1] * self.S))))) / self.S

    def fit_text(self, xy, s, f, fill, maxw, anchor="la"):
        size = f[1]
        while size > 8 and self.textw(s, (f[0], size)) > maxw:
            size -= 1
        self.text(xy, s, (f[0], size), fill, anchor)

    def wrap_text(self, xy, s, f, fill, maxw, lineh):
        words = s.split()
        lines, cur = [], ""
        for word in words:
            trial = (cur + " " + word).strip()
            if self.textw(trial, f) <= maxw or not cur:
                cur = trial
            else:
                lines.append(cur)
                cur = word
        if cur:
            lines.append(cur)
        for i, line in enumerate(lines):
            self.text((xy[0], xy[1] + i * lineh), line, f, fill, anchor="la")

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

    def alpha_line(self, pts, color, alpha, width=1):
        layer = Image.new("RGBA", (self.W * self.S, self.H * self.S), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        w = max(1, int(round(width * self.S)))
        ld.line([self.P(x, y) for x, y in pts], fill=color + (max(0, min(255, int(alpha))),), width=w, joint="curve")
        self.img = Image.alpha_composite(self.img, layer)
        self.d = ImageDraw.Draw(self.img)

    def alpha_ellipse(self, box, color, alpha):
        layer = Image.new("RGBA", (self.W * self.S, self.H * self.S), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse(self.P(*box), fill=color + (max(0, min(255, int(alpha))),))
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


def glass_card(c, box, accent=CYAN, r=6, glow=True, fill_top=NAVY_TOP, fill_bottom=(5, 18, 38)):
    x0, y0, x1, y1 = box
    if glow:
        c.rect((x0 - 4, y0 - 4, x1 + 4, y1 + 4), fill=None, outline=None, r=r + 2)
        c.alpha_ellipse((x0 - 3, y0 - 3, x1 + 3, y1 + 3), (0, 170, 230), 18)
    c.rect((x0 + 2, y0 + 4, x1 + 3, y1 + 5), fill=SHADOW + (150,), r=r)
    c.gradient_rect(box, fill_top, fill_bottom, r=r, outline=accent, width=1.5)
    tl = 9
    for (cx, cy, dx, dy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        c.line([(cx, cy), (cx + dx * tl, cy)], accent, 1.3)
        c.line([(cx, cy), (cx, cy + dy * tl)], accent, 1.3)


def draw_button(c, box, text, style="secondary", enabled=True, size=11):
    x0, y0, x1, y1 = box
    if not enabled:
        top, bottom, edge, txt = (24, 36, 58), (12, 20, 38), (84, 110, 150), DISABLED_TEXT
    elif style == "primary":
        top, bottom, edge, txt = (28, 82, 150), (8, 28, 58), CYAN, WHITE
    elif style == "tab":
        top, bottom, edge, txt = (16, 38, 72), (8, 22, 44), (52, 96, 150), DISABLED_TEXT
    elif style == "danger":
        top, bottom, edge, txt = (112, 22, 40), (42, 10, 22), (255, 70, 90), WHITE
    else:
        top, bottom, edge, txt = (14, 34, 64), (5, 20, 40), CYAN, WHITE
    c.gradient_rect(box, top, bottom, r=5, outline=edge, width=1.2)
    c.fit_text(((x0 + x1) / 2, (y0 + y1) / 2 - 1), text, ("Rajdhani-Bold.ttf", size), txt, x1 - x0 - 12, anchor="mm")


def draw_preview(c, box, tid, thickness):
    x0, y0, x1, y1 = box
    accent = TIERS[[t[2] for t in TRAILS if t[0] == tid][0]]
    c.rect(box, fill=NAVY_INNER, outline=accent, width=1.1, r=6)
    cy = (y0 + y1) / 2
    cx = (x0 + x1) / 2
    w = (x1 - x0) * 0.78
    h = max(3, thickness * 0.62)
    c.alpha_ellipse((cx - w / 2 - 3, cy - h * 2.2, cx + w / 2 + 3, cy + h * 2.2), accent, 56)
    # Ribbon core: layered horizontal bar with tier colour and light core line.
    c.gradient_rect((cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), CORE[tid], FADE[tid], r=h / 2)
    c.alpha_line([(cx - w / 2, cy - h / 4), (cx + w / 2, cy - h / 4)], accent, 180, max(1, h * 0.35))
    for i in range(2):
        sy = cy + (-1 if i == 0 else 1) * (h * 0.9 + 3)
        sx0 = cx - w / 2 - 4 + i * 8
        c.alpha_line([(sx0, sy), (sx0 + w * 0.42, sy)], CORE[tid], 190, 1.4)
        c.alpha_line([(sx0 + w * 0.5, sy), (sx0 + w * 0.74, sy)], CORE[tid], 110, 1.1)


def draw_phone_hud(c, w, landscape=False, y_override=None):
    """Closed-HUD utility row: SLOW MODE pill and the new TRAILS button."""
    if landscape:
        y = 16 if y_override is None else y_override
        sx, sw = 22, 148
    else:
        y = 764 if y_override is None else y_override
        sx, sw = 14, 150
    # Slow mode pill.
    c.gradient_rect((sx, y, sx + sw, y + 38), (7, 22, 44), (5, 20, 40), r=19, outline=(38, 100, 160), width=1.2)
    c.rect((sx + 7, y + 6, sx + 59, y + 32), fill=(14, 34, 64), outline=(52, 96, 150), width=1, r=13)
    c.ellipse((sx + 10, y + 9, sx + 32, y + 31), fill=(84, 110, 150), outline=WHITE, width=1)
    c.text((sx + 70, y + 19), "SLOW MODE", ("Michroma-Regular.ttf", 9), WHITE, anchor="lm")
    # TRAILS button, same size and position as the HUD code (104 x 44).
    bx = sx + sw + 6
    by = y - 3
    c.gradient_rect((bx, by, bx + 104, by + 44), (20, 52, 96), (6, 22, 46), r=6, outline=CYAN, width=1.4)
    c.rect((bx + 7, by + 9, bx + 31, by + 33), fill=NAVY_INNER, outline=CYAN, width=1, r=5)
    c.text((bx + 19, by + 21), "⁂", ("Rajdhani-Bold.ttf", 14), WHITE, anchor="mm")
    c.text((bx + 39, by + 21), "TRAILS", ("Michroma-Regular.ttf", 8), WHITE, anchor="lm")


def draw_panel(c, box, landscape=False):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    c.glow((x0 - 5, y0 - 5, x1 + 5, y1 + 5), (0, 160, 225), 26)
    c.rect((x0 + 3, y0 + 5, x1 + 4, y1 + 6), fill=SHADOW + (160,), r=6)
    glass_card(c, box, accent=CYAN, r=6, glow=False)
    hh = 38 if landscape else 50
    c.gradient_rect((x0 + 2, y0 + 2, x1 - 2, y0 + hh), (12, 34, 64), (10, 25, 50), r=5)
    c.line([(x0 + 3, y0 + hh), (x1 - 3, y0 + hh)], CYAN, 1.6)
    c.line([(x0 + 3, y0 + hh - 2), (x1 - 3, y0 + hh - 2)], BLUE, 1.2)
    c.text((x0 + 18, y0 + hh / 2), "TRAILS", ("Michroma-Regular.ttf", 15 if not landscape else 14), WHITE, anchor="lm")
    # X close button.
    cb = (x1 - 42, y0 + 7, x1 - 10, y0 + 37)
    c.gradient_rect(cb, (20, 52, 96), (6, 22, 46), r=15, outline=CYAN, width=1.2)
    c.text(((cb[0] + cb[2]) / 2, (cb[1] + cb[3]) / 2), "X", ("Rajdhani-Bold.ttf", 12), WHITE, anchor="mm")

    pad = 14
    ix0, ix1 = x0 + pad, x1 - pad
    well_top = y0 + hh + 8
    well_b = (ix0, well_top, ix1, y1 - 10)
    c.gradient_rect(well_b, (5, 16, 36), (4, 14, 30), r=5, outline=(26, 70, 118), width=1)

    if landscape:
        note = "One trail at a time. Shows only while you sprint, slide, dodge or wall run. Slow Mode hides trails."
        c.fit_text((ix0 + 10, well_top + 10), note, ("Rajdhani-Medium.ttf", 10), MUTED, ix1 - ix0 - 20, anchor="lm")
        row_top = well_top + 20
        row_h, gap = 41, 3
    else:
        note = "One trail at a time. Shows only while you sprint, slide, dodge or wall run. Slow Mode hides trails."
        c.wrap_text((ix0 + 10, well_top + 7), note, ("Rajdhani-Medium.ttf", 11), MUTED, ix1 - ix0 - 20, 14)
        row_top = well_top + 40
        row_h, gap = 108, 6

    owned = {"tide", "pulse"}
    equipped = "tide"
    coins = 84200
    for i, (tid, name, tier, price, blurb, thickness) in enumerate(TRAILS):
        ry0 = row_top + i * (row_h + gap)
        ry1 = ry0 + row_h
        accent = TIERS[tier]
        row_box = (ix0 + 5, ry0, ix1 - 5, ry1)
        c.gradient_rect(row_box, (14, 34, 64), (6, 20, 42), r=4, outline=(22, 62, 106), width=1)
        c.rect((row_box[0] + 3, ry0 + 6, row_box[0] + 7, ry1 - 6), fill=accent, r=2)
        is_owned = tid in owned
        is_eq = tid == equipped
        affordable = coins >= price
        if landscape:
            pv = (row_box[0] + 14, ry0 + 5, row_box[0] + 74, ry1 - 5)
            draw_preview(c, pv, tid, thickness)
            tx = pv[2] + 10
            c.fit_text((tx, ry0 + 11), name, ("Michroma-Regular.ttf", 9), WHITE, 112, anchor="lm")
            status = f"{tier.upper()}  ·  " + ("OWNED" if is_owned else f"PRICE ${price:,}")
            c.fit_text((tx, ry0 + 24), status, ("Rajdhani-Bold.ttf", 9.5), accent if not is_owned else GREEN, 118, anchor="lm")
            c.fit_text((tx, ry0 + 35), blurb, ("Rajdhani-Medium.ttf", 8), MUTED, 122, anchor="lm")
            bx1 = row_box[2] - 8
            eq_box = (bx1 - 84, ry0 + 5, bx1, ry1 - 5)
            if is_owned:
                top_box = (eq_box[0] - 92, ry0 + 5, eq_box[0] - 8, ry1 - 5)
                draw_button(c, top_box, "OWNED", "tab", False, 9)
                draw_button(c, eq_box, "EQUIPPED" if is_eq else "EQUIP", "primary" if is_eq else "secondary", not is_eq, 9)
            else:
                top_box = (eq_box[0] - 92, ry0 + 5, eq_box[0] - 8, ry1 - 5)
                draw_button(c, top_box, f"BUY ${price:,}", "primary", affordable, 9)
                draw_button(c, eq_box, "EQUIP", "secondary", False, 9)
        else:
            pv = (row_box[0] + 12, ry0 + 16, row_box[0] + 96, ry1 - 16)
            draw_preview(c, pv, tid, thickness)
            tx = pv[2] + 10
            c.fit_text((tx, ry0 + 20), name, ("Michroma-Regular.ttf", 10.5), WHITE, 120, anchor="lm")
            c.fit_text((tx, ry0 + 40), tier.upper(), ("Rajdhani-Bold.ttf", 11), accent, 120, anchor="lm")
            c.fit_text((tx, ry0 + 58), "OWNED" if is_owned else f"PRICE ${price:,}", ("Rajdhani-Bold.ttf", 11), GREEN if is_owned else WHITE, 120, anchor="lm")
            c.wrap_text((tx, ry0 + 72), blurb, ("Rajdhani-Medium.ttf", 10.5), MUTED, 120, 13)
            bx1 = row_box[2] - 8
            eq_box = (bx1 - 96, ry0 + 59, bx1, ry1 - 9)
            if is_owned:
                top_box = (bx1 - 96, ry0 + 10, bx1, ry0 + 51)
                draw_button(c, top_box, "OWNED", "tab", False, 10.5)
                draw_button(c, eq_box, "EQUIPPED" if is_eq else "EQUIP", "primary" if is_eq else "secondary", not is_eq, 10.5)
            else:
                top_box = (bx1 - 96, ry0 + 10, bx1, ry0 + 51)
                draw_button(c, top_box, f"BUY ${price:,}", "primary", affordable, 10.5)
                draw_button(c, eq_box, "EQUIP", "secondary", False, 10.5)

    if not landscape:
        c.text((c.W / 2, y1 - 21), "COINS ONLY · ONE TRAIL EQUIPPED AT A TIME", ("Rajdhani-SemiBold.ttf", 8), MUTED, anchor="mm")
    return owned, equipped


def draw_panel_image(w, h, landscape):
    c = Canvas(w, h)
    draw_background(c)
    if landscape:
        draw_phone_hud(c, w, True)
        c.text((22, 68), "TRAILS PANEL · 844 × 390", ("Michroma-Regular.ttf", 10), CYAN_SOFT, anchor="la")
        # Panel on the left with all five rows; right side lists the five tier looks.
        draw_panel(c, (20, 86, 420, 384), True)
        glass_card(c, (440, 86, 826, 384), accent=CYAN, r=6, glow=False)
        c.text((460, 106), "FIVE LOOKS · ONE PER TIER COLOUR", ("Michroma-Regular.ttf", 11), WHITE, anchor="la")
        c.text((460, 126), "BUY unlocks with coins. EQUIP wears one owned trail.", ("Rajdhani-Medium.ttf", 11), MUTED, anchor="la")
        for i, (tid, name, tier, price, blurb, thickness) in enumerate(TRAILS):
            y = 148 + i * 37
            accent = TIERS[tier]
            c.rect((460, y, 466, y + 28), fill=accent, r=2)
            c.fit_text((476, y + 10), name, ("Michroma-Regular.ttf", 9), WHITE, 128, anchor="lm")
            c.fit_text((476, y + 23), f"{tier.upper()} · ${price:,}", ("Rajdhani-Bold.ttf", 9.5), accent, 128, anchor="lm")
            draw_preview(c, (612, y + 2, 736, y + 28), tid, thickness)
            status = "EQUIPPED" if tid == "tide" else ("OWNED" if tid in ("tide", "pulse") else "")
            if status:
                c.text((746, y + 15), status, ("Rajdhani-Bold.ttf", 9), GREEN if status == "EQUIPPED" else CYAN_SOFT, anchor="lm")
        c.text((460, 356), "Slow Mode hides world trails and keeps previews still.", ("Rajdhani-SemiBold.ttf", 9), MUTED, anchor="la")
    else:
        # Phone: panel centered over a dimmed HUD with the TRAILS button visible below.
        draw_background(c)
        c.rect((0, 0, w, h), fill=(2, 8, 18, 90))
        draw_phone_hud(c, w, False)
        draw_panel(c, (12, 56, 378, 752), False)
        c.text((w / 2, 32), "TRAILS PANEL · 390 × 844", ("Michroma-Regular.ttf", 10), CYAN_SOFT, anchor="mm")
    name = f"trails_panel_{w}x{h}.png"
    c.save(OUT / name)
    return name


def draw_road(c, horizon, landscape=False):
    W, H = c.W, c.H
    for y in range(0, H):
        t = y / max(1, H - 1)
        c.line([(0, y), (W, y)], lerp((10, 26, 54), (3, 9, 20), t), 1)
    c.glow((W * 0.15, horizon - 80, W * 0.85, horizon + 60), (0, 150, 230), 40)
    c.line([(0, horizon), (W, horizon)], (26, 64, 104), 1.2)
    # Perspective lane floor and side lines.
    vx = W / 2
    for off in (-0.42, 0.42):
        c.line([(vx + off * W * 1.9, H), (vx + off * 26, horizon)], (28, 72, 116), 1.4)
    for off in (-0.12, 0.12):
        c.line([(vx + off * W * 1.9, H), (vx + off * 26, horizon)], (40, 100, 154), 1.0)
    for i in range(7):
        t = i / 7
        y = horizon + (H - horizon) * (t * t * 0.95 + 0.06)
        c.line([(0, y), (W, y)], (16, 40, 70), 0.7)
    # Distant gate posts / city blocks, abstract only.
    for i, (bx, bh) in enumerate(((-80, 42), (-40, 28), (40, 34), (86, 50))):
        x = W / 2 + bx * (1.7 if landscape else 1.0)
        c.rect((x - 14, horizon - bh, x + 14, horizon), fill=(9, 24, 48), outline=(24, 64, 104), width=1)
        for k in range(1, 3):
            c.line([(x - 9, horizon - bh + k * bh / 3), (x + 9, horizon - bh + k * bh / 3)], (34, 92, 140), 1)


def draw_runner(c, cx, base_y, scale=1.0):
    """Abstract original standard-R15-style runner, back view, sprint pose. No real character likeness."""
    s = scale
    body = (18, 44, 82)
    trim = (0, 212, 255)
    dark = (10, 26, 52)
    # Shadow on the lane.
    c.alpha_ellipse((cx - 44 * s, base_y - 8 * s, cx + 52 * s, base_y + 12 * s), (0, 0, 0), 110)
    # Back leg (kicked up behind) and front leg.
    c.gradient_rect((cx - 38 * s, base_y - 66 * s, cx - 12 * s, base_y - 4 * s), dark, body, r=10 * s, outline=(26, 74, 124), width=1.2)
    c.gradient_rect((cx - 46 * s, base_y - 20 * s, cx - 8 * s, base_y + 4 * s), dark, (6, 18, 38), r=6 * s, outline=(26, 74, 124), width=1.2)
    c.gradient_rect((cx + 8 * s, base_y - 84 * s, cx + 34 * s, base_y - 8 * s), body, (12, 32, 62), r=10 * s, outline=trim, width=1.3)
    c.rect((cx + 6 * s, base_y - 16 * s, cx + 44 * s, base_y + 6 * s), fill=(8, 22, 44), outline=trim, width=1.2, r=6 * s)
    # Torso (jacket) with cyan back stripe.
    c.gradient_rect((cx - 30 * s, base_y - 148 * s, cx + 30 * s, base_y - 60 * s), (24, 58, 102), (10, 28, 56), r=12 * s, outline=(40, 96, 150), width=1.4)
    c.rect((cx - 4 * s, base_y - 142 * s, cx + 4 * s, base_y - 68 * s), fill=trim, r=2 * s)
    c.line([(cx - 24 * s, base_y - 120 * s), (cx + 24 * s, base_y - 120 * s)], (30, 100, 160), 1.2)
    # Arms pumping: one forward, one back.
    c.gradient_rect((cx - 56 * s, base_y - 140 * s, cx - 30 * s, base_y - 72 * s), body, (8, 24, 50), r=9 * s, outline=(34, 84, 136), width=1.2)
    c.rect((cx - 60 * s, base_y - 82 * s, cx - 36 * s, base_y - 58 * s), fill=(10, 26, 52), outline=trim, width=1, r=7 * s)
    c.gradient_rect((cx + 30 * s, base_y - 136 * s, cx + 56 * s, base_y - 70 * s), (24, 58, 102), (8, 24, 50), r=9 * s, outline=(34, 84, 136), width=1.2)
    c.rect((cx + 40 * s, base_y - 80 * s, cx + 64 * s, base_y - 56 * s), fill=(10, 26, 52), outline=trim, width=1, r=7 * s)
    # Head and hair (simple, original).
    c.ellipse((cx - 21 * s, base_y - 198 * s, cx + 21 * s, base_y - 150 * s), fill=(226, 196, 172), outline=(40, 80, 120), width=1.2)
    c.ellipse((cx - 23 * s, base_y - 204 * s, cx + 23 * s, base_y - 176 * s), fill=(8, 20, 40), outline=trim, width=1)
    # Small forward motion ticks.
    for k in range(3):
        y = base_y - (170 - k * 28) * s
        c.line([(cx + 72 * s, y), (cx + 104 * s, y - 4 * s)], CYAN_SOFT, 1.4)


def bezier(points, steps=42):
    out = []
    n = len(points) - 1
    for i in range(steps + 1):
        t = i / steps
        cur = [(1 - t) ** n * points[0][0], (1 - t) ** n * points[0][1]]
        for j in range(1, n + 1):
            from math import comb
            cur[0] += comb(n, j) * (1 - t) ** (n - j) * t**j * points[j][0]
            cur[1] += comb(n, j) * (1 - t) ** (n - j) * t**j * points[j][1]
        out.append((cur[0], cur[1]))
    return out


def draw_ribbon(c, pts, tid, thickness=1.0, scale=1.0):
    main = TIERS[[t[2] for t in TRAILS if t[0] == tid][0]]
    core = CORE[tid]
    fade = FADE[tid]
    path = bezier(pts, 48)
    n = len(path)
    # Soft outer glow layers, widest and faintest first.
    for width, alpha, color in (
        (34 * scale, 26, main),
        (24 * scale, 44, main),
        (15 * scale, 70, main),
        (9 * scale * thickness, 150, main),
        (4.5 * scale * thickness, 210, core),
        (1.8 * scale, 235, (255, 255, 255)),
    ):
        layer = Image.new("RGBA", (c.W * c.S, c.H * c.S), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        for i in range(n - 1):
            t = i / max(1, n - 2)
            # Taper the ribbon as it trails away from the runner.
            w = max(1, int(round(width * (0.35 + 0.65 * (1 - t)) * c.S)))
            a = int(alpha * (0.25 + 0.75 * (1 - t)))
            ld.line([c.P(*path[i]), c.P(*path[i + 1])], fill=color + (a,), width=w)
        c.img = Image.alpha_composite(c.img, layer)
    c.d = ImageDraw.Draw(c.img)
    # Hot particles along the trail.
    for i in range(2, n - 1, 3):
        t = i / (n - 1)
        x, y = path[i]
        spread = (1 - t) * 26 * scale + 4
        for k in range(2):
            px = x + (k - 0.5) * spread + (i % 3 - 1) * 3
            py = y - 10 * scale + ((i * 7) % 23) * scale * 0.7
            r = (1.8 + (i % 4) * 0.7) * (1.2 - t * 0.4) * scale
            c.alpha_ellipse((px - r, py - r, px + r, py + r), core if k else main, 180 if k else 140)
    # Bright leading tip at the runner.
    x, y = path[0]
    c.glow((x - 18 * scale, y - 18 * scale, x + 18 * scale, y + 18 * scale), main, 90)


def draw_speed_lines(c, cx, cy, landscape=False):
    for i in range(16):
        ang = -0.5 + i * 0.075
        x = cx - 120 + (i * 37) % 260
        y = cy - 170 + (i * 53) % 300
        length = 16 + (i % 5) * 9
        alpha = 26 + (i % 4) * 18
        c.alpha_line([(x, y), (x - length, y + 6)], CYAN_SOFT, alpha, 1.1 if not landscape else 1.3)


def draw_motion_image(w, h, landscape):
    c = Canvas(w, h)
    horizon = 250 if landscape else 300
    draw_road(c, horizon, landscape)
    if landscape:
        cx, base = 600, 330
        scale = 0.86
        pts = [(560, 236), (450, 250), (300, 296), (150, 250), (40, 300)]
        draw_speed_lines(c, 500, 240, True)
        draw_ribbon(c, pts, "solar", 1.25, 1.0)
        draw_runner(c, cx, base, scale)
        # HUD-ish top bar.
        glass_card(c, (18, 12, 402, 62), accent=CYAN, r=14, glow=False)
        c.text((36, 37), "SPEED  421", ("Michroma-Regular.ttf", 10), WHITE, anchor="lm")
        c.text((220, 37), "$84.2K  +$124/s", ("Rajdhani-Bold.ttf", 13), GREEN, anchor="lm")
        draw_phone_hud(c, w, True, 70)
        chip = "SOLAR STREAK  ·  LEGENDARY  ·  SPRINTING"
        cw = c.textw(chip, ("Rajdhani-Bold.ttf", 11)) + 26
        c.rect((w - cw - 20, 72, w - 20, 96), fill=NAVY_CARD, outline=TIERS["Legendary"], width=1.2, r=12)
        c.text((w - cw / 2 - 20, 84), chip, ("Rajdhani-Bold.ttf", 11), TIERS["Legendary"], anchor="mm")
        c.text((22, 124), "Shows only while sprinting, sliding, dodging or wall running. Slow Mode hides it.", ("Rajdhani-Medium.ttf", 11), MUTED, anchor="la")
        c.text((22, 366), "TRAIL IN MOTION · 844 × 390", ("Michroma-Regular.ttf", 9), CYAN_SOFT, anchor="lm")
    else:
        cx, base = 196, 560
        scale = 1.05
        pts = [(160, 438), (74, 474), (-20, 530), (44, 634), (104, 660)]
        draw_speed_lines(c, 196, 360, False)
        draw_ribbon(c, pts, "solar", 1.25, 1.15)
        draw_runner(c, cx, base, scale)
        # Top bar and utility row similar to the HUD.
        glass_card(c, (14, 18, 376, 70), accent=CYAN, r=16, glow=False)
        c.text((32, 44), "SPEED  421", ("Michroma-Regular.ttf", 9), WHITE, anchor="lm")
        c.text((358, 44), "$84.2K  +$124/s", ("Rajdhani-Bold.ttf", 14), GREEN, anchor="rm")
        draw_phone_hud(c, w, False)
        chip = "SOLAR STREAK  ·  SPRINTING"
        cw = c.textw(chip, ("Rajdhani-Bold.ttf", 11)) + 24
        c.rect(((w - cw) / 2, 88, (w + cw) / 2, 112), fill=NAVY_CARD, outline=TIERS["Legendary"], width=1.2, r=12)
        c.text((w / 2, 100), chip, ("Rajdhani-Bold.ttf", 11), TIERS["Legendary"], anchor="mm")
        c.wrap_text((26, 650), "Shows only while sprinting, sliding, dodging or wall running. Slow Mode hides the trail and keeps speed the same.", ("Rajdhani-Medium.ttf", 11), MUTED, w - 52, 14)
        c.text((w / 2, 724), "TRAIL IN MOTION · 390 × 844", ("Michroma-Regular.ttf", 9), CYAN_SOFT, anchor="mm")
    name = f"trail_motion_{w}x{h}.png"
    c.save(OUT / name)
    return name


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    made = [
        draw_panel_image(390, 844, False),
        draw_panel_image(844, 390, True),
        draw_motion_image(390, 844, False),
        draw_motion_image(844, 390, True),
    ]
    for name in made:
        print("saved", OUT / name)


if __name__ == "__main__":
    main()
