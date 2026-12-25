#!/usr/bin/env python3
"""core_v80.py - drawing core for the UI text V80 mockups (Steal a Manhwa Pack).

DESIGN AND MOCKUP ONLY. No Place1.rbxl access, no publish.
Part of promo/uitxt_v80/; used by render_uitxt_v80.py.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
FONT_DIR = HERE / "fonts"
OUT = HERE

SS = 2  # supersample factor
W, H = 390, 844
MIN_REAL_360 = 12.0  # every drawn text must be >= 12.0 real px at 360x780
SCALE_360 = 360.0 / 390.0

# ---------------------------------------------------------------- tokens
C = {
    "bg0": "#040e1e", "bg1": "#051428", "bg2": "#0a1932", "bg3": "#0e2240", "bg4": "#143662",
    "header1": "#12305e", "header2": "#0a1d3a",
    "row1": "#0d2548", "row2": "#081a36",
    "cardGlow": "#0b2244",
    "cyan": "#00d4ff", "cyanSoft": "#78e2ff", "blue": "#1e90ff", "blueDeep": "#0c3e8c",
    "blueFill": "#1257b8", "blueFill2": "#0d4aa2",
    "white": "#f0f8ff", "text": "#dbe9fb", "muted": "#9db4d4", "dim": "#546e96",
    "disabled": "#8c9cb8", "green": "#54e6a0", "gold": "#ffc95c",
    "red": "#ff465a", "redText": "#ff8a97", "redTop": "#4a1524", "redBottom": "#1c0a12", "redFill": "#8e2338",
    "purple": "#a855f7", "purpleText": "#cfa8ff", "purpleTop": "#2f1758", "purpleBottom": "#140c30",
    "ink": "#051224",
    "common": "#a9bdd8", "rare": "#6fb8ff", "epic": "#cfa8ff", "legendary": "#ffc95c", "mythic": "#ff8a97",
    "disTop": "#18243a", "disBottom": "#0c1426", "disEdge": "#546e96",
}
RARITY_EDGE = {"Common": "#8fa3bf", "Rare": "#1e90ff", "Epic": "#a855f7", "Legendary": "#ffb627", "Mythic": "#ff465a"}
RARITY_TEXT = {"Common": C["common"], "Rare": C["rare"], "Epic": C["epic"], "Legendary": C["legendary"], "Mythic": C["mythic"]}

# ---------------------------------------------------------------- type scale
# design px on the 390-wide canvas. Two weights of one family: Montserrat SemiBold + Medium.
ROLES = {
    "display": dict(size=30, weight="sb", lh=1.12),
    "title": dict(size=18, weight="sb", lh=1.28),
    "body": dict(size=15, weight="md", lh=1.36),
    "label": dict(size=13, weight="sb", lh=1.28),
    "hint": dict(size=13, weight="md", lh=1.30),
}

_font_cache: dict[tuple[str, int], ImageFont.FreeTypeFont] = {}


def font(weight: str, px: float) -> ImageFont.FreeTypeFont:
    key = (weight, int(round(px * SS)))
    if key not in _font_cache:
        name = "Montserrat-SemiBold.ttf" if weight == "sb" else "Montserrat-Medium.ttf"
        _font_cache[key] = ImageFont.truetype(str(FONT_DIR / name), key[1])
    return _font_cache[key]


def hexrgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgba(h: str, a: float = 1.0) -> tuple[int, int, int, int]:
    r, g, b = hexrgb(h)
    return r, g, b, int(max(0, min(255, round(a * 255))))


def mix(a: str, b: str, t: float) -> str:
    ar, ag, ab = hexrgb(a)
    br, bg, bb = hexrgb(b)
    return "#%02x%02x%02x" % (round(ar + (br - ar) * t), round(ag + (bg - ag) * t), round(ab + (bb - ab) * t))


# ---------------------------------------------------------------- number formatting (new rules)
def _hu(v: float, nd: int) -> float:
    m = 10 ** nd
    return math.floor(v * m + 0.5) / m


def fmt_num(n: float) -> str:
    """0-9,999 -> 1,234 ; 10,000+ -> 12.4K / 123K / 1.2M / 12.4M / 123M / 1.2B (no 1000K)."""
    n = max(0.0, float(n))
    if n < 9999.5:
        return f"{int(math.floor(n + 0.5)):,}"
    for div, suf in ((1e12, "T"), (1e9, "B"), (1e6, "M"), (1e3, "K")):
        if n >= div:
            v = n / div
            if v < 99.95:
                r = _hu(v, 1)
                if r >= 100:
                    return f"{int(r):.0f}{suf}"
                s = f"{r:.1f}"
                if s.endswith(".0"):
                    s = s[:-2]
                return s + suf
            r = int(_hu(v, 0))
            if r >= 1000:
                return fmt_num(r * div)
            return f"{r:,}{suf}" if r >= 1000 else f"{r}{suf}"
    return fmt_num(n)


def fmt_money(n: float) -> str:
    return ("-$" if n < 0 else "$") + fmt_num(abs(n))


def fmt_rate(n: float) -> str:
    n = max(0.0, float(n))
    if 0 < n < 9.95:
        r = _hu(n, 1)
        s = f"{r:.1f}"
        return s[:-2] if s.endswith(".0") else s
    return fmt_num(n)


def fmt_mult(m: float) -> str:
    s = f"{float(m):.2f}"
    if s.endswith("0") and not s.endswith(".00"):
        s = s[:-1]
    return "×" + s


def fmt_pct(v: float) -> str:
    """Percent for odds: one decimal under 10, integer at 10+ (66.5%, 25%, 6%, 1.5%)."""
    if v < 9.95:
        r = _hu(v, 1)
        s = f"{r:.1f}"
        return (s[:-2] if s.endswith(".0") else s) + "%"
    return f"{int(_hu(v, 0))}%"


def fmt_clock(sec: int) -> str:
    sec = max(0, int(sec))
    h, rem = divmod(sec, 3600)
    m, s = divmod(rem, 60)
    if h > 0:
        return f"{h}h {m}m"
    return f"{m}m {s}s"


# ---------------------------------------------------------------- screen surface + registry
class Screen:
    def __init__(self, name: str, bg_kind: str = "backdrop", world: str | None = None):
        self.name = name
        self.img = Image.new("RGBA", (W * SS, H * SS), rgba(C["bg0"]))
        self.d = ImageDraw.Draw(self.img)
        self.texts: list[dict] = []
        self.taps: list[dict] = []
        if bg_kind == "world":
            self._world(world or "street")
        else:
            self._backdrop()

    # ---- backgrounds
    def _backdrop(self):
        self._vgrad(0, 0, W, H, "#081b36", "#030c1a")
        # soft cyan haze at the top and a faint grid of light in the centre
        glow = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.ellipse([S(-90), S(-150), S(480), S(310)], fill=rgba("#0f3f78", 0.55))
        gd.ellipse([S(40), S(560), S(350), S(900)], fill=rgba("#0a2a55", 0.35))
        glow = glow.filter(ImageFilter.GaussianBlur(S(46)))
        self.img.alpha_composite(glow)
        self.d = ImageDraw.Draw(self.img)
        # faint diagonal streaks
        for i in range(-3, 10):
            x = i * 56
            self.d.line([S(x), S(H), S(x + 240), S(0)], fill=(120, 180, 255, 7), width=S(1))
        self._scan()

    def _scan(self):
        lay = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        ld = ImageDraw.Draw(lay)
        for y in range(0, H, 4):
            ld.line([0, S(y), S(W), S(y)], fill=(0, 0, 0, 16), width=SS)
        self.img.alpha_composite(lay)
        self.d = ImageDraw.Draw(self.img)

    def _world(self, kind: str):
        self._vgrad(0, 0, W, H, "#071a36", "#030a16")
        # distant skyline: flat navy blocks with a few lit windows
        d = self.d
        blocks = [(0, 300, 54, 190), (40, 250, 40, 240), (76, 330, 60, 160), (230, 270, 48, 220),
                  (272, 320, 56, 170), (322, 240, 68, 250)]
        for bx, by, bw, bh in blocks:
            d.rectangle([S(bx), S(by), S(bx + bw), S(by + bh)], fill=rgba("#081c38", 1))
            d.line([S(bx), S(by), S(bx + bw), S(by)], fill=rgba("#15406e", 0.9), width=SS)
            for wy in range(by + 18, by + bh - 14, 26):
                for wx in range(bx + 10, bx + bw - 8, 18):
                    if (wx * 7 + wy * 3) % 5 < 2:
                        d.rectangle([S(wx), S(wy), S(wx + 7), S(wy + 10)], fill=rgba("#2c6f9e", 0.55))
        # neon sign strips
        d.rectangle([S(86), S(352), S(120), S(357)], fill=rgba("#00d4ff", 0.55))
        d.rectangle([S(268), S(332), S(314), S(337)], fill=rgba("#a855f7", 0.45))
        # horizon + lane floor
        d.rectangle([S(0), S(488), S(W), S(H)], fill=rgba("#05101f", 1))
        self._vgrad(0, 488, W, H - 488, "#07203c", "#020912")
        d = self.d
        d.line([S(0), S(488), S(W), S(488)], fill=rgba("#1b4a78", 0.8), width=S(1.5))
        # perspective lane lines
        for x0, x1 in ((60, -40), (195, 195), (330, 430)):
            d.line([S(x0), S(488), S(x1), S(H)], fill=rgba("#12365f", 0.55), width=S(1.5))
        # plot hatch pad ring (left) and a simple player silhouette (right of centre)
        d.ellipse([S(-22), S(560), S(168), S(642)], outline=rgba("#00d4ff", 0.32), width=S(3))
        d.ellipse([S(0), S(574), S(146), S(630)], outline=rgba("#00d4ff", 0.16), width=S(1.5))
        # simple R15-scale silhouette: 140 px tall at 1:1 for a 5.46-stud player on the lane
        self.silhouette(268, 470, 140)
        # soft fog at the horizon
        fog = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        fd = ImageDraw.Draw(fog)
        fd.rectangle([0, S(440), S(W), S(520)], fill=rgba("#0e2f5a", 0.35))
        fog = fog.filter(ImageFilter.GaussianBlur(S(18)))
        self.img.alpha_composite(fog)
        self.d = ImageDraw.Draw(self.img)

    def silhouette(self, cx: float, feet_y: float, h: float, alpha: float = 1.0):
        """Blocky R15-proportion silhouette (head 21.7%, legs 40.2%, torso 38%)."""
        d = self.d
        body = "#0c2a4e"
        rim = rgba("#78e2ff", 0.55)
        hh = h * 0.217
        leg = h * 0.402
        torso = h * 0.30
        arm_w = h * 0.10
        tor_w = h * 0.30
        hw = h * 0.205
        top = feet_y - h
        # head
        d.rounded_rectangle([S(cx - hw / 2), S(top), S(cx + hw / 2), S(top + hh)], radius=S(3), fill=rgba(body, alpha))
        # torso
        ty = top + hh + h * 0.012
        d.rounded_rectangle([S(cx - tor_w / 2), S(ty), S(cx + tor_w / 2), S(ty + torso)], radius=S(3), fill=rgba(body, alpha))
        # arms
        d.rounded_rectangle([S(cx - tor_w / 2 - arm_w - 1), S(ty + 2), S(cx - tor_w / 2 - 1), S(ty + torso * 0.98)], radius=S(3), fill=rgba(body, alpha))
        d.rounded_rectangle([S(cx + tor_w / 2 + 1), S(ty + 2), S(cx + tor_w / 2 + arm_w + 1), S(ty + torso * 0.98)], radius=S(3), fill=rgba(body, alpha))
        # legs
        ly = ty + torso + h * 0.012
        gap = h * 0.012
        d.rounded_rectangle([S(cx - tor_w / 2), S(ly), S(cx - gap), S(feet_y)], radius=S(3), fill=rgba(body, alpha))
        d.rounded_rectangle([S(cx + gap), S(ly), S(cx + tor_w / 2), S(feet_y)], radius=S(3), fill=rgba(body, alpha))
        # rim light on the right edge
        d.line([S(cx + tor_w / 2), S(ty + 2), S(cx + tor_w / 2), S(ty + torso)], fill=rim, width=S(1.5))
        d.line([S(cx + hw / 2), S(top + 2), S(cx + hw / 2), S(top + hh - 2)], fill=rim, width=S(1.5))

    # ---- primitive fills
    def _vgrad(self, x, y, w, h, top, bottom, radius=0, alpha=1.0):
        gw, gh = max(1, S(w)), max(1, S(h))
        grad = Image.new("RGBA", (gw, gh))
        gd = ImageDraw.Draw(grad)
        tc, bc = hexrgb(top), hexrgb(bottom)
        for i in range(gh):
            t = i / max(1, gh - 1)
            col = (round(tc[0] + (bc[0] - tc[0]) * t), round(tc[1] + (bc[1] - tc[1]) * t),
                   round(tc[2] + (bc[2] - tc[2]) * t), int(255 * alpha))
            gd.line([0, i, gw, i], fill=col)
        if radius > 0:
            mask = Image.new("L", (gw, gh), 0)
            ImageDraw.Draw(mask).rounded_rectangle([0, 0, gw - 1, gh - 1], radius=S(radius), fill=255)
            grad.putalpha(Image.composite(grad.getchannel("A"), Image.new("L", (gw, gh), 0), mask))
        self.img.alpha_composite(grad, (S(x), S(y)))
        self.d = ImageDraw.Draw(self.img)

    def glow(self, x, y, w, h, color, radius=8, spread=7, alpha=0.22, blur=7):
        lay = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        ld = ImageDraw.Draw(lay)
        ld.rounded_rectangle([S(x - spread), S(y - spread), S(x + w + spread), S(y + h + spread)],
                             radius=S(radius + spread), outline=rgba(color, alpha), width=S(spread + 2))
        lay = lay.filter(ImageFilter.GaussianBlur(S(blur)))
        self.img.alpha_composite(lay)
        self.d = ImageDraw.Draw(self.img)

    def _blend(self, box, draw_fn):
        """Draw on a local RGBA layer and alpha-composite it (PIL ImageDraw replaces alpha)."""
        x0, y0, x1, y1 = box
        x0, y0, x1, y1 = max(0, x0), max(0, y0), min(self.img.size[0], x1), min(self.img.size[1], y1)
        if x1 <= x0 or y1 <= y0:
            return
        lay = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        draw_fn(ImageDraw.Draw(lay), x0, y0)
        self.img.alpha_composite(lay, (x0, y0))
        self.d = ImageDraw.Draw(self.img)

    def rrect(self, x, y, w, h, radius, fill=None, outline=None, width=1.0):
        px, py = S(x), S(y)
        pw, ph = S(x + w) - px + 1, S(y + h) - py + 1
        fa = fill[3] if fill and len(fill) == 4 else 255
        oa = outline[3] if outline and len(outline) == 4 else 255
        if (fill is not None and fa < 255) or (outline is not None and oa < 255):
            wpx = max(1, int(round(width * SS)))
            def fn(ld, ox, oy):
                ld.rounded_rectangle([px - ox, py - oy, px - ox + pw, py - oy + ph], radius=S(radius),
                                     fill=fill, outline=outline, width=wpx)
            self._blend((px - 2, py - 2, px + pw + 3, py + ph + 3), fn)
        else:
            self.d.rounded_rectangle([px, py, px + w * SS, py + h * SS], radius=S(radius),
                                     fill=fill, outline=outline, width=max(1, int(round(width * SS))))

    def line(self, x1, y1, x2, y2, color, width=1.0):
        a = color[3] if len(color) == 4 else 255
        wpx = max(1, int(round(width * SS)))
        if a < 255:
            xs, ys = [S(x1), S(x2)], [S(y1), S(y2)]
            def fn(ld, ox, oy):
                ld.line([xs[0] - ox, ys[0] - oy, xs[1] - ox, ys[1] - oy], fill=color, width=wpx)
            self._blend((min(xs) - wpx - 1, min(ys) - wpx - 1, max(xs) + wpx + 2, max(ys) + wpx + 2), fn)
        else:
            self.d.line([S(x1), S(y1), S(x2), S(y2)], fill=color, width=wpx)

    def dim(self, alpha=150):
        lay = Image.new("RGBA", self.img.size, (2, 8, 18, alpha))
        self.img.alpha_composite(lay)
        self.d = ImageDraw.Draw(self.img)

    # ---- surfaces
    def glass(self, x, y, w, h, radius=6, top="#0e2240", bottom="#051428", edge=None, edge_a=0.30,
              width=1.5, glow=True, glow_color=None, ticks=False, sheen=True):
        if glow:
            self.glow(x, y, w, h, glow_color or (edge or C["cyan"]), radius=radius, spread=4, alpha=0.16, blur=6)
        # 2px dark backing
        self.rrect(x - 1, y - 1, w + 2, h + 2, radius + 1, fill=rgba("#020812", 0.55))
        self._vgrad(x, y, w, h, top, bottom, radius=radius)
        if sheen:
            # 1px inner top highlight
            hi = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
            hd = ImageDraw.Draw(hi)
            hd.rounded_rectangle([S(x + 1), S(y + 1), S(x + w - 1), S(y + h - 1)], radius=S(max(1, radius - 1)),
                                 outline=rgba("#9fd8ff", 0.10), width=max(1, SS // 2))
            self.img.alpha_composite(hi)
            self.d = ImageDraw.Draw(self.img)
        if edge is not None and edge_a > 0:
            self.rrect(x, y, w, h, radius, outline=rgba(edge, edge_a), width=width)
        if ticks:
            self.corner_ticks(x, y, w, h, edge or C["cyan"], length=9, thick=2)

    def corner_ticks(self, x, y, w, h, color, length=9, thick=2, a=0.95):
        c = rgba(color, a)
        for (cx, cy, dx, dy) in ((x, y, 1, 1), (x + w, y, -1, 1), (x, y + h, 1, -1), (x + w, y + h, -1, -1)):
            self.d.rectangle([S(cx + (0 if dx > 0 else -length)), S(cy + (0 if dy > 0 else -thick)),
                              S(cx + (length if dx > 0 else 0)), S(cy + (thick if dy > 0 else 0))], fill=c)
            self.d.rectangle([S(cx + (0 if dx > 0 else -thick)), S(cy + (0 if dy > 0 else -length)),
                              S(cx + (thick if dx > 0 else 0)), S(cy + (length if dy > 0 else 0))], fill=c)

    # ---- text
    def measure(self, text: str, role: str) -> float:
        r = ROLES[role]
        f = font(r["weight"], r["size"])
        return f.getlength(text) / SS

    def wrap(self, text: str, role: str, width: float) -> list[str]:
        r = ROLES[role]
        f = font(r["weight"], r["size"])
        out: list[str] = []
        for para in text.split("\n"):
            words = para.split(" ")
            line = ""
            for wd in words:
                cand = (line + " " + wd).strip()
                if f.getlength(cand) / SS <= width + 0.01 or not line:
                    line = cand
                    # break a single word that is too long
                    while f.getlength(line) / SS > width + 0.01 and len(line) > 1:
                        cut = len(line) - 1
                        out.append(line[:cut])
                        line = line[cut:]
                else:
                    out.append(line)
                    line = wd
            out.append(line)
        return out if out else [""]

    def text(self, x, y, w, h, text, role="body", color=None, align="left", valign="top",
             max_lines: int | None = None, upper=False, check=True, max_w: float | None = None,
             allow_scale=False):
        """Draw text at its role size. Never shrinks in the mockup: records fit instead."""
        r = ROLES[role]
        size = r["size"]
        color = color or C["text"]
        shown = text.upper() if upper else text
        bw = max_w if max_w is not None else w
        lines = self.wrap(shown, role, bw)
        line_h = size * r["lh"]
        if max_lines is not None and len(lines) > max_lines:
            lines = lines[:max_lines]
            fit = False
        else:
            fit = True
        need_h = len(lines) * line_h
        if need_h > h + 0.6:
            fit = False
        widest = max((self.measure(ln, role) for ln in lines), default=0.0)
        if widest > bw + 0.6:
            fit = False
        if valign == "middle":
            ty = y + (h - need_h) / 2
        elif valign == "bottom":
            ty = y + h - need_h
        else:
            ty = y
        f = font(r["weight"], size)
        for i, ln in enumerate(lines):
            ly = ty + i * line_h
            if align == "center":
                ax, anchor = x + bw / 2, "ma"
            elif align == "right":
                ax, anchor = x + bw, "ra"
            else:
                ax, anchor = x, "la"
            # optical: PIL anchor 'a' places ascender top; add small leading so caps sit right
            self.d.text((S(ax), S(ly + size * 0.02)), ln, font=f, fill=rgba(color), anchor=anchor)
        if check:
            self.texts.append(dict(screen=self.name, role=role, size=size, text=text, upper=upper,
                                   box=(x, y, bw, h), lines=len(lines), need_h=need_h, widest=widest,
                                   fit=fit, max_lines=max_lines))
        return need_h

    def text_block_h(self, text, role, width, max_lines=None):
        lines = self.wrap(text, role, width)
        if max_lines:
            lines = lines[:max_lines]
        return len(lines) * ROLES[role]["size"] * ROLES[role]["lh"]

    # ---- shared widgets
    def tag(self, x, y, text, color, text_color=None, h=24, pad=9, style="outline", role="label", upper=True):
        shown = text.upper() if upper else text
        tw = self.measure(shown, role)
        w = tw + pad * 2
        if style == "fill":
            self.rrect(x, y, w, h, 5, fill=rgba(color, 0.92))
            self.text(x, y + (h - ROLES[role]["size"] * ROLES[role]["lh"]) / 2 - 0.5, w, h, text, role=role,
                      color=text_color or C["ink"], align="center", upper=upper, check=True)
        else:
            self.rrect(x, y, w, h, 5, fill=rgba(color, 0.12), outline=rgba(color, 0.55), width=1.0)
            self.text(x, y + (h - ROLES[role]["size"] * ROLES[role]["lh"]) / 2 - 0.5, w, h, text, role=role,
                      color=text_color or color, align="center", upper=upper)
        return w

    def button(self, name, x, y, w, h, label, style="secondary", role="label", state="normal",
               sub=None, dots=False, icon=None, badge=None, check_tap=True):
        if state == "disabled":
            top, bottom, edge, edge_a, txt = C["disTop"], C["disBottom"], C["disEdge"], 0.55, C["disabled"]
            glow = False
        elif style == "primary" or state == "active":
            top, bottom, edge, edge_a, txt = C["blueFill"], C["blueFill2"], C["cyanSoft"], 0.85, "#ffffff"
            glow = state != "active"
        elif style == "danger":
            top, bottom, edge, edge_a, txt = C["redTop"], C["redBottom"], C["red"], 0.75, "#ffffff"
            glow = False
        elif style == "purple":
            top, bottom, edge, edge_a, txt = C["purpleTop"], C["purpleBottom"], C["purple"], 0.75, "#f3e8ff"
            glow = False
        elif style == "ghost":
            top, bottom, edge, edge_a, txt = "#0a1c36", "#071529", C["cyan"], 0.22, C["text"]
            glow = False
        else:
            top, bottom, edge, edge_a, txt = C["row1"], C["row2"], C["cyan"], 0.34, C["white"]
            glow = False
        self.glass(x, y, w, h, radius=6, top=top, bottom=bottom, edge=edge, edge_a=edge_a,
                   width=1.4, glow=glow, ticks=False, sheen=True)
        if state == "active":
            # pressed inner highlight line at the top
            self.line(x + 6, y + 2, x + w - 6, y + 2, rgba(C["cyanSoft"], 0.75), 1.5)
        elif state == "normal" and style in ("primary", "danger", "purple"):
            self.line(x + 6, y + 1.5, x + w - 6, y + 1.5, rgba("#ffffff", 0.28), 1.2)
        inner_x, inner_w = x + 8, w - 16
        if sub:
            self.text(inner_x, y + 4, inner_w, 24, label, role=role, color=txt, align="center", valign="middle")
            self.text(inner_x, y + h - 27, inner_w, 22, sub, role="hint", color=txt if state != "disabled" else C["disabled"],
                      align="center", valign="middle")
        else:
            pad_l = 22 if dots else 0
            if dots:
                for i, on in enumerate((True, False, False)):
                    cx = x + 14 + i * 6
                    self.d.ellipse([S(cx - 2.2), S(y + h / 2 - 2.2), S(cx + 2.2), S(y + h / 2 + 2.2)],
                                   fill=rgba(C["cyan"] if on else C["dim"], 0.95))
            self.text(x + 6 + pad_l, y, w - 12 - pad_l, h, label, role=role, color=txt, align="center", valign="middle")
        if badge:
            bw = self.measure(badge, "label") + 12
            bx = x + w - bw - 5
            by = y - 9
            self.rrect(bx, by, bw, 20, 10, fill=rgba(C["cyan"], 0.95), outline=rgba(C["bg0"], 0.9), width=1.5)
            self.text(bx, by - 0.5, bw, 20, badge, role="label", color=C["ink"], align="center", valign="middle")
        if check_tap:
            self.taps.append(dict(screen=self.name, name=name, x=x, y=y, w=w, h=h))
        return (x, y, w, h)

    def close_button(self, x, y, name="Close"):
        self.button(name, x, y, 48, 48, "", style="secondary")
        c = rgba(C["white"], 0.95)
        self.d.line([S(x + 17), S(y + 17), S(x + 31), S(y + 31)], fill=c, width=S(2.2))
        self.d.line([S(x + 31), S(y + 17), S(x + 17), S(y + 31)], fill=c, width=S(2.2))

    def sliders_icon(self, x, y, s=48, color=None):
        c = rgba(color or C["text"], 0.95)
        cx, cy = x + s / 2, y + s / 2
        for i, (off, knob) in enumerate(((-8, 4), (0, -5), (8, 2))):
            ly = cy + off
            self.d.line([S(cx - 8), S(ly), S(cx + 8), S(ly)], fill=c, width=S(1.8))
            kx = cx + knob
            self.d.ellipse([S(kx - 3), S(ly - 3), S(kx + 3), S(ly + 3)], fill=rgba(C["bg2"], 1), outline=c, width=S(1.8))

    def bar(self, x, y, w, h, ratio, color=None, track="#08203f", edge_a=0.25):
        r = h / 2
        self.rrect(x, y, w, h, r, fill=rgba(track, 1), outline=rgba(C["cyan"], edge_a), width=1.0)
        ratio = max(0.0, min(1.0, ratio))
        if ratio > 0:
            fw = max(h, w * ratio)
            self._vgrad(x, y, fw, h, mix(color or C["cyan"], "#ffffff", 0.18), color or C["cyan"], radius=r)

    def toggle(self, x, y, on, w=52, h=30):
        track = C["blueFill"] if on else "#12233f"
        edge = C["cyanSoft"] if on else C["dim"]
        self.rrect(x, y, w, h, h / 2, fill=rgba(track, 1), outline=rgba(edge, 0.85 if on else 0.5), width=1.4)
        if on:
            self.glow(x, y, w, h, C["cyan"], radius=h / 2, spread=3, alpha=0.22, blur=5)
        kx = x + w - h / 2 if on else x + h / 2
        self.d.ellipse([S(kx - h / 2 + 4), S(y + 4), S(kx + h / 2 - 4), S(y + h - 4)], fill=rgba("#ffffff", 0.96))

    def stat(self, x, y, w, caption, value, value_color=None, caption_color=None, role="title", align="left"):
        self.text(x, y, w, 18, caption, role="label", color=caption_color or C["muted"], upper=True, align=align)
        self.text(x, y + 19, w, 26, value, role=role, color=value_color or C["white"], align=align)

    def divider(self, x, y, w, a=0.14):
        self.line(x, y, x + w, y, rgba(C["cyan"], a), 1.0)

    # ---- panel shell (390 design canvas, clears the jump circle: bottom at 740)
    def panel(self, title, right_hint=None, top=44, bottom=740):
        x, y, w, h = 12, top, W - 24, bottom - top
        self.panel_rect = (x, y, w, h)
        self.glass(x, y, w, h, radius=8, top=C["bg2"], bottom=C["bg1"], edge=C["cyan"], edge_a=0.36, width=1.5,
                   glow=True, glow_color=C["cyan"], ticks=True)
        # header band
        hh = 60
        lay = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        ld = ImageDraw.Draw(lay)
        ld.rounded_rectangle([S(x + 1), S(y + 1), S(x + w - 1), S(y + hh)], radius=S(7), fill=(255, 255, 255, 255))
        mask = Image.new("L", self.img.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle([S(x + 1), S(y + 1), S(x + w - 1), S(y + hh)], radius=S(7), fill=255)
        ImageDraw.Draw(mask).rectangle([S(x + 1), S(y + hh - 10), S(x + w - 1), S(y + hh)], fill=255)
        hdr = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        hd = ImageDraw.Draw(hdr)
        hd.rectangle([S(x + 1), S(y + 1), S(x + w - 1), S(y + hh)], fill=rgba(C["header2"], 1))
        hd.rectangle([S(x + 1), S(y + 1), S(x + w - 1), S(y + 26)], fill=rgba(C["header1"], 0.55))
        hdr.putalpha(mask)
        self.img.alpha_composite(hdr)
        self.d = ImageDraw.Draw(self.img)
        # header underline: cyan -> blue
        self._hgrad(x + 1, y + hh, w - 2, 2, C["cyan"], C["blue"], alpha=0.95)
        hint_w = (self.measure(right_hint, "hint") + 18) if right_hint else 0
        if right_hint:
            self.text(x + 16 + hint_w, y + 8, w - 16 - hint_w - 14, hh - 16, right_hint, role="hint", color=C["muted"],
                      align="right", valign="middle", max_w=hint_w - 6)
        self.text(x + 18, y + 8, w - 18 - 68 - hint_w, hh - 16, title, role="title",
                  color=C["white"], valign="middle")
        self.close_button(x + w - 12 - 48, y + 6)
        self.cx0, self.cy0 = x + 16, y + hh + 12
        self.cw = w - 32
        self.cbottom = y + h - 14
        return self.cx0, self.cy0, self.cw, self.cbottom

    def _hgrad(self, x, y, w, h, left, right, alpha=1.0):
        gw, gh = max(1, S(w)), max(1, S(h))
        grad = Image.new("RGBA", (gw, gh))
        gd = ImageDraw.Draw(grad)
        lc, rc = hexrgb(left), hexrgb(right)
        for i in range(gw):
            t = i / max(1, gw - 1)
            gd.line([i, 0, i, gh], fill=(round(lc[0] + (rc[0] - lc[0]) * t), round(lc[1] + (rc[1] - lc[1]) * t),
                                         round(lc[2] + (rc[2] - lc[2]) * t), int(255 * alpha)))
        self.img.alpha_composite(grad, (S(x), S(y)))
        self.d = ImageDraw.Draw(self.img)

    def row(self, x, y, w, h, accent=None, edge_a=0.16):
        self.glass(x, y, w, h, radius=6, top=C["row1"], bottom=C["row2"], edge=accent or C["cyan"],
                   edge_a=edge_a if accent is None else 0.42, width=1.0, glow=False, sheen=False, ticks=False)
        if accent:
            self._vgrad(x + 1, y + 7, 3, h - 14, accent, accent, radius=1.5, alpha=0.95)

    def scrollbar(self, x, y, h, ratio=0.72, pos=0.0):
        self.rrect(x, y, 4, h, 2, fill=rgba("#0a2242", 0.9))
        th = max(28, h * ratio)
        ty = y + (h - th) * pos
        self.rrect(x, ty, 4, th, 2, fill=rgba(C["cyan"], 0.55))

    def save(self, target_dir: Path | None = None, save_360=True):
        d = target_dir or OUT
        d.mkdir(parents=True, exist_ok=True)
        full = self.img.resize((W, H), Image.LANCZOS).convert("RGB")
        full.save(d / f"{self.name}_390x844.png")
        if save_360:
            small = full.resize((360, 780), Image.LANCZOS)
            small.save(d / f"{self.name}_360x780.png")
        return full


def S(v: float) -> int:
    return int(round(v * SS))
