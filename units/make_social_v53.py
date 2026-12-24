#!/usr/bin/env python3
"""Build the 0.53.0 summons look images (390x844 and 844x390).
Run: PYTHONPATH=/tmp/pylib python3 units/make_social_v53.py
Outputs:
  promo/social_v53/summons_panel_390x844.png
  promo/social_v53/summons_panel_844x390.png
  promo/social_v53/summon_distract_390x844.png
  promo/social_v53/summon_distract_844x390.png
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "promo" / "trailer" / "fonts"
OUT = ROOT / "promo" / "social_v53"

NAVY_DEEP = (4, 12, 26)
NAVY_CARD = (9, 23, 46)
NAVY_INNER = (5, 16, 36)
CYAN = (0, 212, 255)
CYAN_SOFT = (120, 226, 255)
BLUE = (30, 144, 255)
WHITE = (240, 248, 255)
MUTED = (142, 172, 208)
GREEN = (120, 230, 140)
RED = (255, 92, 104)
SHADOW = (1, 5, 12)
DISABLED_TEXT = (140, 156, 184)

TIERS = {
    "Rare": (74, 139, 224),
    "Epic": (155, 92, 240),
    "Legendary": (242, 185, 59),
}
SUMMONS = [
    ("merc", "Teenage Mercenary", "Rare", 5000, "Shield guard: holds one guardian", "SHIELD", "🛡"),
    ("gosu", "GOSU", "Epic", 25000, "Staff taunter: steady hold", "STAFF", "✦"),
    ("breaker", "The Breaker", "Legendary", 100000, "Blade breaker: nearest guardian", "BLADE", "⚔"),
]
ICON_FALLBACK = {"merc": "S", "gosu": "*", "breaker": "X"}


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
        try:
            ft = font(f[0], max(1, int(round(f[1] * self.S))))
            self.d.text(self.P(*xy), s, font=ft, fill=fill, anchor=anchor)
        except Exception:
            self.d.text(self.P(*xy), s, font=font("Rajdhani-Bold.ttf", max(1, int(round(f[1] * self.S)))), fill=fill, anchor=anchor)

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
    for x in range(0, W, 24):
        c.line([(x, 0), (x, H)], (20, 48, 82), 0.4)
    for y in range(0, H, 24):
        c.line([(0, y), (W, y)], (20, 48, 82), 0.4)
    c.glow((W * 0.15, H * 0.18, W * 0.85, H * 0.55), (0, 150, 220), 24)


def glass_card(c, box, accent=CYAN, r=6, glow=True):
    x0, y0, x1, y1 = box
    if glow:
        c.alpha_ellipse((x0 - 3, y0 - 3, x1 + 3, y1 + 3), (0, 170, 230), 18)
    c.rect((x0 + 2, y0 + 4, x1 + 3, y1 + 5), fill=SHADOW + (150,), r=r)
    c.gradient_rect(box, (13, 32, 64), (5, 18, 38), r=r, outline=accent, width=1.5)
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
    else:
        top, bottom, edge, txt = (14, 34, 64), (5, 20, 40), CYAN, WHITE
    c.gradient_rect(box, top, bottom, r=5, outline=edge, width=1.2)
    c.fit_text(((x0 + x1) / 2, (y0 + y1) / 2 - 1), text, ("Rajdhani-Bold.ttf", size), txt, x1 - x0 - 12, anchor="mm")


def draw_icon(c, box, accent, tag, glyph, sid):
    x0, y0, x1, y1 = box
    c.gradient_rect(box, (10, 26, 52), NAVY_INNER, r=7, outline=accent, width=1.3)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2 - 6
    c.glow((cx - 20, cy - 18, cx + 20, cy + 18), accent, 56)
    if sid == "merc":
        # Shield: rounded shield outline with a cross bar.
        c.gradient_rect((cx - 11, cy - 13, cx + 11, cy + 8), (30, 72, 124), (10, 28, 56), r=7, outline=accent, width=1.6)
        c.line([(cx, cy - 12), (cx, cy + 13)], accent, 1.8)
        c.line([(cx - 9, cy - 2), (cx + 9, cy - 2)], accent, 1.8)
    elif sid == "gosu":
        # Staff with star tip.
        c.line([(cx - 7, cy + 14), (cx + 5, cy - 9)], accent, 2.2)
        c.glow((cx - 4, cy - 20, cx + 16, cy), accent, 90)
        c.ellipse((cx + 2, cy - 15, cx + 12, cy - 5), fill=WHITE, outline=accent, width=1.2)
        c.line([(cx + 7, cy - 19), (cx + 7, cy - 1)], CYAN_SOFT, 1.2)
        c.line([(cx - 2, cy - 10), (cx + 16, cy - 10)], CYAN_SOFT, 1.2)
    else:
        # Crossed blades.
        c.line([(cx - 12, cy + 12), (cx + 10, cy - 12)], WHITE, 2.2)
        c.line([(cx + 12, cy + 12), (cx - 10, cy - 12)], accent, 2.2)
        c.line([(cx - 9, cy + 7), (cx - 13, cy + 13)], accent, 1.8)
        c.line([(cx + 9, cy + 7), (cx + 13, cy + 13)], accent, 1.8)
    c.fit_text((cx, y1 - 13), tag, ("Rajdhani-Bold.ttf", 9), accent, x1 - x0 - 8, anchor="mm")


def draw_phone_hud(c, w, landscape=False, y_override=None):
    """Closed-HUD utility row: SLOW MODE pill, TRAILS and SUMMON buttons (104 x 44 each)."""
    if landscape:
        y = 16 if y_override is None else y_override
        sx, sw = 22, 148
    else:
        y = 764 if y_override is None else y_override
        sx, sw = 14, 150
    c.gradient_rect((sx, y, sx + sw, y + 38), (7, 22, 44), (5, 20, 40), r=19, outline=(38, 100, 160), width=1.2)
    c.rect((sx + 7, y + 6, sx + 59, y + 32), fill=(14, 34, 64), outline=(52, 96, 150), width=1, r=13)
    c.ellipse((sx + 10, y + 9, sx + 32, y + 31), fill=(84, 110, 150), outline=WHITE, width=1)
    c.text((sx + 70, y + 19), "SLOW MODE", ("Michroma-Regular.ttf", 9), WHITE, anchor="lm")
    bx = sx + sw + 6
    by = y - 3
    c.gradient_rect((bx, by, bx + 104, by + 44), (20, 52, 96), (6, 22, 46), r=6, outline=CYAN, width=1.4)
    c.rect((bx + 7, by + 9, bx + 31, by + 33), fill=NAVY_INNER, outline=CYAN, width=1, r=5)
    c.text((bx + 19, by + 21), "⁂", ("Rajdhani-Bold.ttf", 14), WHITE, anchor="mm")
    c.text((bx + 39, by + 21), "TRAILS", ("Michroma-Regular.ttf", 8), WHITE, anchor="lm")
    # SUMMON button beside TRAILS (same position as the HUD code: +110 px to the right).
    sx2 = bx + 110
    c.gradient_rect((sx2, by, sx2 + 104, by + 44), (24, 64, 116), (8, 26, 52), r=6, outline=CYAN, width=1.7)
    c.rect((sx2 + 7, by + 9, sx2 + 31, by + 33), fill=NAVY_INNER, outline=CYAN, width=1, r=5)
    c.line([(sx2 + 19, by + 12), (sx2 + 19, by + 30)], WHITE, 1.8)
    c.line([(sx2 + 11, by + 20), (sx2 + 27, by + 20)], WHITE, 1.8)
    c.text((sx2 + 38, by + 21), "SUMMON", ("Michroma-Regular.ttf", 7), WHITE, anchor="lm")


def row_state(sid):
    # merc owned + on cooldown, gosu owned + ready to call, breaker unowned + not affordable at 84,200 coins.
    owned = {"merc", "gosu"}
    coins = 84200
    if sid == "merc":
        return True, False, "READY IN 42s", "OWNED"
    if sid == "gosu":
        return True, True, "CALL", "OWNED"
    return False, False, "CALL", "BUY $100,000" if coins >= 100000 else "BUY $100,000"


def draw_panel(c, box, landscape=False):
    x0, y0, x1, y1 = box
    c.glow((x0 - 5, y0 - 5, x1 + 5, y1 + 5), (0, 160, 225), 26)
    glass_card(c, box, accent=CYAN, r=6, glow=False)
    hh = 38 if landscape else 50
    c.gradient_rect((x0 + 2, y0 + 2, x1 - 2, y0 + hh), (12, 34, 64), (10, 25, 50), r=5)
    c.line([(x0 + 3, y0 + hh), (x1 - 3, y0 + hh)], CYAN, 1.6)
    c.line([(x0 + 3, y0 + hh - 2), (x1 - 3, y0 + hh - 2)], BLUE, 1.2)
    c.text((x0 + 18, y0 + hh / 2), "SUMMON", ("Michroma-Regular.ttf", 15 if not landscape else 14), WHITE, anchor="lm")
    cb = (x1 - 42, y0 + 7, x1 - 10, y0 + 37)
    c.gradient_rect(cb, (20, 52, 96), (6, 22, 46), r=15, outline=CYAN, width=1.2)
    c.text(((cb[0] + cb[2]) / 2, (cb[1] + cb[3]) / 2), "X", ("Rajdhani-Bold.ttf", 12), WHITE, anchor="mm")

    pad = 14
    ix0, ix1 = x0 + pad, x1 - pad
    well_top = y0 + hh + 8
    well_b = (ix0, well_top, ix1, y1 - 10)
    c.gradient_rect(well_b, (5, 16, 36), (4, 14, 30), r=5, outline=(26, 70, 118), width=1)
    note = "One summon at a time. It pulls one guardian for 20s. Works while you steal. Slow Mode keeps the rig, caps its effects."
    if landscape:
        c.fit_text((ix0 + 10, well_top + 11), note, ("Rajdhani-Medium.ttf", 10), MUTED, ix1 - ix0 - 20, anchor="lm")
        row_top = well_top + 22
        row_h, gap = 66, 5
    else:
        c.wrap_text((ix0 + 10, well_top + 8), note, ("Rajdhani-Medium.ttf", 11), MUTED, ix1 - ix0 - 20, 14)
        row_top = well_top + 42
        row_h, gap = 112, 8

    for i, (sid, name, tier, price, blurb, tag, _glyph) in enumerate(SUMMONS):
        ry0 = row_top + i * (row_h + gap)
        ry1 = ry0 + row_h
        accent = TIERS[tier]
        row_box = (ix0 + 5, ry0, ix1 - 5, ry1)
        c.gradient_rect(row_box, (14, 34, 64), (6, 20, 42), r=4, outline=(22, 62, 106), width=1)
        c.rect((row_box[0] + 3, ry0 + 6, row_box[0] + 7, ry1 - 6), fill=accent, r=2)
        owned, callable, status, top_txt = row_state(sid)
        if landscape:
            pv = (row_box[0] + 14, ry0 + 8, row_box[0] + 84, ry1 - 8)
            draw_icon(c, pv, accent, tag, _glyph, sid)
            tx = pv[2] + 10
            c.fit_text((tx, ry0 + 14), name, ("Michroma-Regular.ttf", 9), WHITE, 128, anchor="lm")
            c.fit_text((tx, ry0 + 29), tier.upper(), ("Rajdhani-Bold.ttf", 10), accent, 128, anchor="lm")
            c.fit_text((tx, ry0 + 43), "OWNED" if owned else f"PRICE ${price:,}", ("Rajdhani-Bold.ttf", 10.5), GREEN if owned else WHITE, 128, anchor="lm")
            c.fit_text((tx, ry0 + 56), blurb, ("Rajdhani-Medium.ttf", 8.5), MUTED, 134, anchor="lm")
            bx1 = row_box[2] - 8
            buy_box = (bx1 - 102, ry0 + 8, bx1, ry0 + 31)
            call_box = (bx1 - 102, ry0 + 35, bx1, ry1 - 7)
            if owned:
                draw_button(c, buy_box, top_txt, "tab", False, 9)
            else:
                draw_button(c, buy_box, top_txt, "primary", False, 9)
            draw_button(c, call_box, status if owned else "CALL", "primary" if callable else "secondary", callable, 9)
        else:
            pv = (row_box[0] + 12, ry0 + 18, row_box[0] + 98, ry1 - 18)
            draw_icon(c, pv, accent, tag, _glyph, sid)
            tx = pv[2] + 10
            c.fit_text((tx, ry0 + 20), name, ("Michroma-Regular.ttf", 9.5), WHITE, 106, anchor="lm")
            c.fit_text((tx, ry0 + 42), tier.upper(), ("Rajdhani-Bold.ttf", 12), accent, 106, anchor="lm")
            c.fit_text((tx, ry0 + 61), "OWNED" if owned else f"PRICE ${price:,}", ("Rajdhani-Bold.ttf", 12), GREEN if owned else WHITE, 106, anchor="lm")
            c.wrap_text((tx, ry0 + 76), blurb, ("Rajdhani-Medium.ttf", 10.5), MUTED, 106, 12)
            bx1 = row_box[2] - 8
            buy_box = (bx1 - 96, ry0 + 12, bx1, ry0 + 58)
            call_box = (bx1 - 96, ry0 + 66, bx1, ry1 - 10)
            if owned:
                draw_button(c, buy_box, top_txt, "tab", False, 10.5)
            else:
                draw_button(c, buy_box, top_txt, "primary", False, 10.5)
            draw_button(c, call_box, status if owned else "CALL", "primary" if callable else "secondary", callable, 10.5)

    if not landscape:
        c.text((c.W / 2, y1 - 22), "COINS ONLY · ONE SUMMON ACTIVE AT A TIME · 60 s COOLDOWN", ("Rajdhani-SemiBold.ttf", 8), MUTED, anchor="mm")


def draw_panel_image(w, h, landscape):
    c = Canvas(w, h)
    draw_background(c)
    if landscape:
        draw_phone_hud(c, w, True)
        c.text((22, 68), "SUMMON PANEL · 844 × 390", ("Michroma-Regular.ttf", 10), CYAN_SOFT, anchor="la")
        draw_panel(c, (20, 86, 440, 384), True)
        glass_card(c, (460, 86, 826, 384), accent=CYAN, r=6, glow=False)
        c.text((480, 108), "THREE SUMMONS · ONE JOB", ("Michroma-Regular.ttf", 11), WHITE, anchor="la")
        c.text((480, 130), "Buy with coins, then CALL to pull one guardian off you for 20 s.", ("Rajdhani-Medium.ttf", 11), MUTED, anchor="la")
        for i, (sid, name, tier, price, blurb, tag, glyph) in enumerate(SUMMONS):
            y = 164 + i * 58
            accent = TIERS[tier]
            c.rect((480, y, 486, y + 42), fill=accent, r=2)
            c.fit_text((496, y + 12), name, ("Michroma-Regular.ttf", 10), WHITE, 170, anchor="lm")
            c.fit_text((496, y + 28), f"{tier.upper()}  ·  {price:,} coins", ("Rajdhani-Bold.ttf", 10.5), accent, 170, anchor="lm")
            c.fit_text((496, y + 41), blurb, ("Rajdhani-Medium.ttf", 8.5), MUTED, 180, anchor="lm")
            draw_icon(c, (688, y, 748, y + 44), accent, tag, glyph, sid)
        c.text((480, 354), "Only owned summons can be called. The risk and the card stay yours.", ("Rajdhani-SemiBold.ttf", 9), MUTED, anchor="la")
    else:
        c.rect((0, 0, w, h), fill=(2, 8, 18, 90))
        draw_phone_hud(c, w, False)
        draw_panel(c, (12, 110, 378, 612), False)
        c.text((w / 2, 78), "SUMMON PANEL · 390 × 844", ("Michroma-Regular.ttf", 10), CYAN_SOFT, anchor="mm")
        c.text((w / 2, 646), "CALL sends a server-owned NPC for 20 s.", ("Rajdhani-Medium.ttf", 11), MUTED, anchor="mm")
        c.text((w / 2, 664), "One guardian chases it instead of you.", ("Rajdhani-Medium.ttf", 11), MUTED, anchor="mm")
    name = f"summons_panel_{w}x{h}.png"
    c.save(OUT / name)
    return name


def draw_lane(c, horizon):
    W, H = c.W, c.H
    for y in range(0, H):
        t = y / max(1, H - 1)
        c.line([(0, y), (W, y)], lerp((10, 26, 54), (3, 9, 20), t), 1)
    c.glow((W * 0.15, horizon - 80, W * 0.85, horizon + 60), (0, 150, 230), 36)
    c.line([(0, horizon), (W, horizon)], (26, 64, 104), 1.2)
    vx = W / 2
    for off in (-0.42, 0.42):
        c.line([(vx + off * W * 1.9, H), (vx + off * 26, horizon)], (28, 72, 116), 1.4)
    for off in (-0.12, 0.12):
        c.line([(vx + off * W * 1.9, H), (vx + off * 26, horizon)], (40, 100, 154), 1.0)
    for i in range(7):
        t = i / 7
        y = horizon + (H - horizon) * (t * t * 0.95 + 0.06)
        c.line([(0, y), (W, y)], (16, 40, 70), 0.7)
    for bx, bh in ((-80, 42), (-40, 28), (40, 34), (86, 50)):
        x = W / 2 + bx * 1.4
        c.rect((x - 14, horizon - bh, x + 14, horizon), fill=(9, 24, 48), outline=(24, 64, 104), width=1)


def draw_r15_runner(c, cx, base_y, s=1.0, body=(18, 44, 82), trim=CYAN, head=(226, 196, 172), hood=False):
    """Abstract original standard-R15-style figure. No real character likeness."""
    dark = (10, 26, 52)
    c.alpha_ellipse((cx - 42 * s, base_y - 8 * s, cx + 42 * s, base_y + 12 * s), (0, 0, 0), 110)
    for bx in (-28, 4):
        c.gradient_rect((cx + bx * s, base_y - 66 * s, cx + (bx + 22) * s, base_y - 4 * s), dark, body, r=9 * s, outline=(26, 74, 124), width=1.2)
        c.rect((cx + (bx - 4) * s, base_y - 18 * s, cx + (bx + 30) * s, base_y + 4 * s), fill=(8, 22, 44), outline=trim, width=1.1, r=6 * s)
    c.gradient_rect((cx - 30 * s, base_y - 148 * s, cx + 30 * s, base_y - 60 * s), (24, 58, 102), (10, 28, 56), r=12 * s, outline=(40, 96, 150), width=1.4)
    c.rect((cx - 4 * s, base_y - 142 * s, cx + 4 * s, base_y - 68 * s), fill=trim, r=2 * s)
    c.gradient_rect((cx - 56 * s, base_y - 140 * s, cx - 30 * s, base_y - 72 * s), body, (8, 24, 50), r=9 * s, outline=(34, 84, 136), width=1.2)
    c.gradient_rect((cx + 30 * s, base_y - 136 * s, cx + 56 * s, base_y - 70 * s), (24, 58, 102), (8, 24, 50), r=9 * s, outline=(34, 84, 136), width=1.2)
    c.ellipse((cx - 21 * s, base_y - 198 * s, cx + 21 * s, base_y - 150 * s), fill=head, outline=(40, 80, 120), width=1.2)
    if hood:
        c.gradient_rect((cx - 24 * s, base_y - 206 * s, cx + 24 * s, base_y - 166 * s), body, dark, r=14 * s, outline=trim, width=1.3)
    else:
        c.ellipse((cx - 23 * s, base_y - 204 * s, cx + 23 * s, base_y - 176 * s), fill=(8, 20, 40), outline=trim, width=1)


def draw_guardian(c, cx, base_y, s=1.0, tilt=0.0, alert=True):
    """Big abstract original guardian (about 2x a unit): dark navy armour with red visor glow."""
    accent = (255, 92, 104)
    dark = (8, 16, 34)
    body = (28, 34, 56)
    c.alpha_ellipse((cx - 62 * s, base_y - 10 * s, cx + 62 * s, base_y + 16 * s), (0, 0, 0), 130)
    c.glow((cx - 54 * s, base_y - 250 * s, cx + 54 * s, base_y - 150 * s), (255, 60, 80), 34)
    # Legs.
    for bx, sw in ((-42, 32), (12, 32)):
        c.gradient_rect((cx + (bx + tilt * 8) * s, base_y - 110 * s, cx + (bx + sw + tilt * 4) * s, base_y - 2 * s), dark, body, r=12 * s, outline=(46, 54, 86), width=1.5)
        c.rect((cx + (bx - 6) * s, base_y - 24 * s, cx + (bx + sw + 8) * s, base_y + 4 * s), fill=(6, 12, 26), outline=accent, width=1.2, r=8 * s)
    # Torso and shoulder plates.
    c.gradient_rect((cx - 56 * s, base_y - 244 * s, cx + 56 * s, base_y - 108 * s), (40, 46, 76), (12, 18, 38), r=18 * s, outline=(64, 72, 108), width=1.8)
    c.rect((cx - 10 * s, base_y - 232 * s, cx + 10 * s, base_y - 120 * s), fill=(56, 40, 54), outline=accent, width=1.2, r=4 * s)
    c.gradient_rect((cx - 96 * s, base_y - 236 * s, cx - 50 * s, base_y - 156 * s), (34, 42, 72), dark, r=14 * s, outline=accent, width=1.4)
    c.gradient_rect((cx + 50 * s, base_y - 236 * s, cx + 96 * s, base_y - 156 * s), (34, 42, 72), dark, r=14 * s, outline=accent, width=1.4)
    # Claw arms.
    c.gradient_rect((cx - 88 * s, base_y - 164 * s, cx - 58 * s, base_y - 78 * s), body, dark, r=10 * s, outline=(54, 62, 96), width=1.4)
    c.gradient_rect((cx + 58 * s, base_y - 164 * s, cx + 88 * s, base_y - 78 * s), body, dark, r=10 * s, outline=(54, 62, 96), width=1.4)
    for k in range(3):
        c.line([(cx - 86 * s + k * 10 * s, base_y - 80 * s), (cx - 92 * s + k * 12 * s, base_y - 56 * s)], accent, 2 * s)
        c.line([(cx + 86 * s - k * 10 * s, base_y - 80 * s), (cx + 92 * s - k * 12 * s, base_y - 56 * s)], accent, 2 * s)
    # Helmet with glowing visor.
    c.gradient_rect((cx - 34 * s, base_y - 306 * s, cx + 34 * s, base_y - 240 * s), (44, 50, 82), dark, r=16 * s, outline=accent, width=1.6)
    c.gradient_rect((cx - 22 * s, base_y - 282 * s, cx + 22 * s, base_y - 264 * s), (255, 120, 120), accent, r=5 * s, outline=WHITE, width=0.8)
    if alert:
        c.text((cx, base_y - 332 * s), "!", ("Rajdhani-Bold.ttf", 20 * s), accent, anchor="mm")


def draw_summon_scene(c, cx, base_y, s, accent, sid, taunt=True):
    # Taunt ring and line from the summon toward the guardian (drawn to the right).
    if taunt:
        for r, a in ((52, 80), (38, 130), (24, 190)):
            c.alpha_ellipse((cx - r * s, base_y - 150 * s - r * s * 0.55, cx + r * s, base_y - 150 * s + r * s * 0.55), accent, a * 0.35)
        for k in range(3):
            y = base_y - (170 - k * 26) * s
            c.alpha_line([(cx + (52 + k * 8) * s, y), (cx + (112 + k * 14) * s, y - 4 * s)], accent, 200, 2.0)
    if sid == "merc":
        draw_r15_runner(c, cx, base_y, s, body=(26, 62, 112), trim=accent, hood=True)
        # Big shield on the right arm.
        c.gradient_rect((cx - 18 * s, base_y - 126 * s, cx + 22 * s, base_y - 62 * s), (34, 84, 140), (10, 28, 56), r=10 * s, outline=accent, width=2)
        c.line([(cx + 2 * s, base_y - 122 * s), (cx + 2 * s, base_y - 66 * s)], WHITE, 1.6)
        c.line([(cx - 12 * s, base_y - 94 * s), (cx + 16 * s, base_y - 94 * s)], WHITE, 1.6)
    elif sid == "gosu":
        draw_r15_runner(c, cx, base_y, s, body=(44, 34, 84), trim=accent, hood=False)
        c.line([(cx + 34 * s, base_y - 12 * s), (cx + 64 * s, base_y - 186 * s)], (206, 178, 255), 3 * s)
        c.glow((cx + 44 * s, base_y - 216 * s, cx + 88 * s, base_y - 172 * s), accent, 100)
        c.ellipse((cx + 52 * s, base_y - 210 * s, cx + 80 * s, base_y - 182 * s), fill=WHITE, outline=accent, width=1.6)
    else:
        draw_r15_runner(c, cx, base_y, s, body=(74, 50, 24), trim=accent, hood=False)
        c.line([(cx + 26 * s, base_y - 76 * s), (cx + 80 * s, base_y - 148 * s)], WHITE, 3 * s)
        c.line([(cx + 54 * s, base_y - 78 * s), (cx + 86 * s, base_y - 176 * s)], accent, 3 * s)


def draw_distract_image(w, h, landscape):
    c = Canvas(w, h)
    horizon = 250 if landscape else 330
    draw_lane(c, horizon)
    if landscape:
        draw_phone_hud(c, w, True)
        c.text((22, 68), "SUMMON DISTRACTION · 844 × 390", ("Michroma-Regular.ttf", 10), CYAN_SOFT, anchor="la")
        # Player far left with a stolen card streak; summon in the center; guardian pulled to the right.
        glass_card(c, (22, 86, 172, 114), accent=CYAN, r=8, glow=False)
        c.text((32, 100), "YOU · CARD IN HAND", ("Rajdhani-Bold.ttf", 10), WHITE, anchor="lm")
        draw_r15_runner(c, 112, 342, 0.76, body=(18, 44, 82), trim=CYAN)
        # Card streak at the player.
        c.gradient_rect((76, 294, 104, 318), (26, 70, 120), (8, 24, 48), r=4, outline=CYAN, width=1.4)
        c.text((90, 306), "CARD", ("Rajdhani-Bold.ttf", 7), CYAN_SOFT, anchor="mm")
        draw_summon_scene(c, 392, 342, 0.92, TIERS["Epic"], "gosu", True)
        c.glow((330, 190, 480, 310), TIERS["Epic"], 34)
        glass_card(c, (316, 98, 540, 144), accent=TIERS["Epic"], r=10, glow=False)
        c.text((428, 112), "GOSU · EPIC · 20 s", ("Michroma-Regular.ttf", 9), WHITE, anchor="mm")
        c.text((428, 130), "TAUNTING 1 GUARDIAN · HOLD 8 STUDS", ("Rajdhani-Bold.ttf", 9), TIERS["Epic"], anchor="mm")
        draw_guardian(c, 668, 356, 1.06, tilt=-0.3, alert=False)
        glass_card(c, (596, 98, 816, 144), accent=RED, r=10, glow=False)
        c.text((706, 112), "GUARDIAN · DISTRACTED", ("Michroma-Regular.ttf", 9), WHITE, anchor="mm")
        c.text((706, 130), "CHASING THE SUMMON, NOT YOU", ("Rajdhani-Bold.ttf", 9), RED, anchor="mm")
        # Timer bar and footer.
        c.rect((22, 362, 822 - 250, 372), fill=NAVY_INNER, outline=(30, 70, 118), width=1, r=5)
        c.gradient_rect((24, 364, 24 + 400, 370), TIERS["Epic"], CYAN, r=3)
        c.text((22, 352), "SUMMON ACTIVE 14 s / 20 s  ·  COOLDOWN 60 s PER SUMMON", ("Rajdhani-Bold.ttf", 9), MUTED, anchor="lm")
    else:
        draw_phone_hud(c, w, False, 20)
        c.text((w / 2, 84), "SUMMON DISTRACTION", ("Michroma-Regular.ttf", 10), CYAN_SOFT, anchor="mm")
        c.text((w / 2, 102), "390 × 844", ("Rajdhani-Bold.ttf", 9), MUTED, anchor="mm")
        # Player at bottom-left with a card, far from the guardian.
        # Guardian high right pulled toward the summon in the center.
        c.glow((90, 210, 310, 470), TIERS["Epic"], 30)
        glass_card(c, (20, 124, 370, 166), accent=TIERS["Epic"], r=10, glow=False)
        c.text((195, 138), "GOSU · EPIC · 20 s ACTIVE", ("Michroma-Regular.ttf", 9), WHITE, anchor="mm")
        c.text((195, 154), "TAUNTS ONE GUARDIAN · HOLDS IT FOR YOU", ("Rajdhani-Bold.ttf", 9), TIERS["Epic"], anchor="mm")
        draw_summon_scene(c, 172, 452, 1.05, TIERS["Epic"], "gosu", True)
        draw_guardian(c, 282, 478, 0.92, tilt=-0.25, alert=False)
        # Guardian tag.
        c.rect((196, 506, 356, 534), fill=NAVY_CARD, outline=RED, width=1.2, r=10)
        c.text((276, 520), "CHASING THE SUMMON", ("Rajdhani-Bold.ttf", 10), RED, anchor="mm")
        # Player behind, safe to steal, with the card.
        draw_r15_runner(c, 108, 672, 0.72, body=(18, 44, 82), trim=CYAN)
        c.gradient_rect((62, 590, 90, 614), (26, 70, 120), (8, 24, 48), r=4, outline=CYAN, width=1.4)
        c.text((76, 602), "CARD", ("Rajdhani-Bold.ttf", 7), CYAN_SOFT, anchor="mm")
        # Safe zone line and label.
        c.line([(0, 684), (w, 684)], (40, 110, 160), 1.2)
        c.text((24, 698), "YOU · CARD IN HAND · KEEP RUNNING HOME", ("Rajdhani-Bold.ttf", 10), WHITE, anchor="lm")
        c.wrap_text((24, 712), "The summon takes the guardian's attention at 8 studs. The risk and the card stay yours; another guardian can still catch you.", ("Rajdhani-Medium.ttf", 10.5), MUTED, w - 48, 13)
        # Active timer bar.
        c.rect((24, 748, w - 24, 758), fill=NAVY_INNER, outline=(30, 70, 118), width=1, r=5)
        c.gradient_rect((26, 750, 26 + 205, 756), TIERS["Epic"], CYAN, r=3)
    name = f"summon_distract_{w}x{h}.png"
    c.save(OUT / name)
    return name


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    made = [
        draw_panel_image(390, 844, False),
        draw_panel_image(844, 390, True),
        draw_distract_image(390, 844, False),
        draw_distract_image(844, 390, True),
    ]
    for name in made:
        print("saved", OUT / name)


if __name__ == "__main__":
    main()
