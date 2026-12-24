#!/usr/bin/env python3
"""render_hud.py: renders every HUD screen in the System Window look (docs/HUD_LOOK.md) at
844x390 and 640x360 into promo/hudv2/, and checks each screen for clipped text, overlap with
the jump button or left thumbstick, and tap targets under 44 px.

Layout and colours come from the real modules: it runs `lune run layout/dump_look.luau`
(GuiTheme.Look / Type / Design + GuiLayout) and draws the same rects the HUD uses. Pure Python
stdlib (zlib PNG writer, no Pillow). Run from devtools/:

    python3 layout/render_hud.py
"""

import json
import os
import stat
import struct
import subprocess
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
DEVTOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(DEVTOOLS)
OUT_DIR = os.path.join(ROOT, "promo", "hudv2")
REPORT = os.path.join(OUT_DIR, "report.txt")


def find_lune():
    for base in (os.path.join(ROOT, "bin"), os.path.expanduser("~/.rokit/bin")):
        cand = os.path.join(base, "lune")
        if os.path.isfile(cand):
            return cand
    return "lune"


def load_data():
    out = subprocess.run([find_lune(), "run", "layout/dump_look.luau"], cwd=DEVTOOLS, capture_output=True, text=True)
    if out.returncode != 0:
        sys.stderr.write(out.stdout + out.stderr)
        raise SystemExit("dump_look.luau failed")
    text = out.stdout.strip().splitlines()[-1]
    return json.loads(text)


# ===== 5x7 bitmap font (uppercase only; lowercase is folded to uppercase) =====
FONT = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "J": ["00111", "00010", "00010", "00010", "00010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    " ": ["00000"] * 7,
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    ",": ["00000", "00000", "00000", "00000", "01100", "01100", "11000"],
    ":": ["00000", "01100", "01100", "00000", "01100", "01100", "00000"],
    ";": ["00000", "01100", "01100", "00000", "01100", "01100", "11000"],
    "!": ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    "?": ["01110", "10001", "00001", "00010", "00100", "00000", "00100"],
    "'": ["00100", "00100", "00000", "00000", "00000", "00000", "00000"],
    '"': ["01010", "01010", "00000", "00000", "00000", "00000", "00000"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    "+": ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
    "/": ["00001", "00010", "00010", "00100", "01000", "01000", "10000"],
    "%": ["11001", "11010", "00010", "00100", "01000", "01011", "10011"],
    "$": ["00100", "01111", "10100", "01110", "00101", "11110", "00100"],
    "#": ["01010", "01010", "11111", "01010", "11111", "01010", "01010"],
    "(": ["00010", "00100", "01000", "01000", "01000", "00100", "00010"],
    ")": ["01000", "00100", "00010", "00010", "00010", "00100", "01000"],
    "[": ["01110", "01000", "01000", "01000", "01000", "01000", "01110"],
    "]": ["01110", "00010", "00010", "00010", "00010", "00010", "01110"],
    "&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    "=": ["00000", "00000", "11111", "00000", "11111", "00000", "00000"],
    "_": ["00000", "00000", "00000", "00000", "00000", "00000", "11111"],
    "*": ["00000", "10101", "01110", "11111", "01110", "10101", "00000"],
    "<": ["00010", "00100", "01000", "10000", "01000", "00100", "00010"],
    ">": ["01000", "00100", "00010", "00001", "00010", "00100", "01000"],
    "·": ["00000", "00000", "00000", "01100", "01100", "00000", "00000"],
    "×": ["00000", "10001", "01010", "00100", "01010", "10001", "00000"],
    "★": ["00100", "01110", "11111", "11111", "01110", "01010", "00000"],
    "☆": ["00100", "01010", "10001", "10001", "10001", "01010", "00100"],
    "✕": ["00000", "10001", "01010", "00100", "01010", "10001", "00000"],
    "→": ["00000", "00100", "00010", "11111", "00010", "00100", "00000"],
    "|": ["00100", "00100", "00100", "00100", "00100", "00100", "00100"],
}


def rgba(c, a=1.0):
    return (c[0], c[1], c[2], a)


class Canvas:
    def __init__(self, w, h, bg=(8, 16, 36)):
        self.w = w
        self.h = h
        self.px = bytearray(w * h * 3)
        r, g, b = bg
        row = bytes((r, g, b)) * w
        self.px[:] = row * h

    def blend(self, x, y, c, a=1.0):
        if a <= 0:
            return
        xi, yi = int(round(x)), int(round(y))
        if xi < 0 or yi < 0 or xi >= self.w or yi >= self.h:
            return
        i = (yi * self.w + xi) * 3
        if a >= 1:
            self.px[i] = c[0]
            self.px[i + 1] = c[1]
            self.px[i + 2] = c[2]
            return
        self.px[i] = int(self.px[i] + (c[0] - self.px[i]) * a)
        self.px[i + 1] = int(self.px[i + 1] + (c[1] - self.px[i + 1]) * a)
        self.px[i + 2] = int(self.px[i + 2] + (c[2] - self.px[i + 2]) * a)

    def rect(self, x, y, w, h, c, a=1.0):
        x0, y0 = max(0, int(round(x))), max(0, int(round(y)))
        x1, y1 = min(self.w, int(round(x + w))), min(self.h, int(round(y + h)))
        if x1 <= x0 or y1 <= y0:
            return
        if a >= 1:
            row = bytes(c[:3]) * (x1 - x0)
            for yy in range(y0, y1):
                i = (yy * self.w + x0) * 3
                self.px[i : i + len(row)] = row
        else:
            for yy in range(y0, y1):
                for xx in range(x0, x1):
                    self.blend(xx, yy, c, a)

    def vgrad(self, x, y, w, h, top, bottom, a=1.0):
        x0, y0 = max(0, int(round(x))), max(0, int(round(y)))
        x1, y1 = min(self.w, int(round(x + w))), min(self.h, int(round(y + h)))
        if x1 <= x0 or y1 <= y0:
            return
        span = max(1, int(round(h)) - 1)
        for yy in range(y0, y1):
            t = min(1.0, max(0.0, (yy - int(round(y))) / span))
            c = (
                int(top[0] + (bottom[0] - top[0]) * t),
                int(top[1] + (bottom[1] - top[1]) * t),
                int(top[2] + (bottom[2] - top[2]) * t),
            )
            if a >= 1:
                row = bytes(c) * (x1 - x0)
                i = (yy * self.w + x0) * 3
                self.px[i : i + len(row)] = row
            else:
                for xx in range(x0, x1):
                    self.blend(xx, yy, c, a)

    def hgrad(self, x, y, w, h, left, right, a=1.0):
        x0, y0 = max(0, int(round(x))), max(0, int(round(y)))
        x1, y1 = min(self.w, int(round(x + w))), min(self.h, int(round(y + h)))
        if x1 <= x0 or y1 <= y0:
            return
        span = max(1, int(round(w)) - 1)
        for xx in range(x0, x1):
            t = min(1.0, max(0.0, (xx - int(round(x))) / span))
            c = (
                int(left[0] + (right[0] - left[0]) * t),
                int(left[1] + (right[1] - left[1]) * t),
                int(left[2] + (right[2] - left[2]) * t),
            )
            for yy in range(y0, y1):
                self.blend(xx, yy, c, a)

    def stroke(self, x, y, w, h, c, t=1, a=1.0):
        t = max(1, int(round(t)))
        self.rect(x, y, w, t, c, a)
        self.rect(x, y + h - t, w, t, c, a)
        self.rect(x, y, t, h, c, a)
        self.rect(x + w - t, y, t, h, c, a)

    def circle(self, cx, cy, r, c, a=1.0, fill=False, t=2):
        for yy in range(int(cy - r), int(cy + r) + 1):
            for xx in range(int(cx - r), int(cx + r) + 1):
                d = ((xx - cx) ** 2 + (yy - cy) ** 2) ** 0.5
                if fill and d <= r:
                    self.blend(xx, yy, c, a)
                elif abs(d - r) <= t / 2:
                    self.blend(xx, yy, c, a)

    def text_px(self, x, y, s, px, c, a=1.0):
        sx = 1
        sy = max(1, int(round(px / 7.0)))
        adv = 5 * sx + sx
        cx = int(round(x))
        cy = int(round(y))
        for ch in s.upper():
            g = FONT.get(ch, FONT["?"])
            for row_i, row in enumerate(g):
                for col_i, bit in enumerate(row):
                    if bit == "1":
                        self.rect(cx + col_i * sx, cy + row_i * sy, sx, sy, c, a)
            cx += adv

    def text_width(self, s, px):
        return int(round(len(s) * 6))

    def save(self, path):
        raw = bytearray()
        stride = self.w * 3
        for yy in range(self.h):
            raw.append(0)
            raw.extend(self.px[yy * stride : (yy + 1) * stride])

        def chunk(tag, data):
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

        png = b"\x89PNG\r\n\x1a\n"
        png += chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 2, 0, 0, 0))
        png += chunk(b"IDAT", zlib.compress(bytes(raw), 6))
        png += chunk(b"IEND", b"")
        with open(path, "wb") as f:
            f.write(png)


# ===== Text fit (mirrors GuiTheme.TextFit) and checks =====
class Screen:
    def __init__(self, name, scr, data):
        self.name = name
        self.scr = scr
        self.data = data
        self.s = scr["scale"]
        self.vw = scr["w"]
        self.vh = scr["h"]
        self.w = self.vw
        self.h = self.vh
        self.cv = Canvas(self.vw, self.vh)
        self.taps = []
        self.labels = []
        self.blockers = []
        self.issues = []
        self.jump = scr["jump"]
        self.stick = {"x": 16, "y": self.vh - 94, "w": 70, "h": 70}
        self.report_lines = []

    def fit_size(self, text, bw, bh, maxs, mins, cw=0.52):
        size = max(1, int(maxs))
        lo = max(1, min(size, int(mins)))

        def lines_at(sz):
            glyph = max(1.0, sz * cw)
            per = max(1, int(max(1, bw) // glyph))
            n = 0
            for para in (str(text) + "\n").split("\n")[:-1] or [""]:
                n += max(1, -(-len(para) // per))
            return max(1, n)

        while size > lo:
            if lines_at(size) * size * 1.22 <= max(1, bh):
                break
            size -= 1
        return size

    def label(self, x, y, w, h, text, maxs, mins=12, color=(240, 248, 255), align="left", cw=0.52,
              weight="body", wrap=False, check=True):
        s = self.s
        bw, bh = w / s, h / s
        px_d = self.fit_size(text, bw, bh, maxs, mins, cw)
        glyph = px_d * cw
        per = max(1, min(int(bw // glyph), int(w // 6)))
        lines = []
        if wrap:
            cur = ""
            for word in str(text).split(" "):
                cand = word if not cur else cur + " " + word
                if len(cand) <= per:
                    cur = cand
                else:
                    if cur:
                        lines.append(cur)
                    cur = word
            if cur:
                lines.append(cur)
        else:
            lines = [str(text)]
        line_h = px_d * s * 1.22
        px_real = max(6.0, px_d * s)
        total_h = len(lines) * line_h
        ty = y + max(0, (h - total_h) / 2)
        sy = max(1, int(round(px_real / 7.0)))
        for i, ln in enumerate(lines):
            tw = self.cv.text_width(ln, px_real)
            if align == "left":
                lx = x
            elif align == "center":
                lx = x + (w - tw) / 2
            else:
                lx = x + w - tw
            self.cv.text_px(lx, ty + i * line_h + (line_h - 7 * sy) / 2, ln, px_real, color)
        if check:
            fits = len(lines) * px_d * 1.22 <= bh + 1.0 and all(len(ln) * glyph <= bw + 1.5 for ln in lines) and px_d >= mins - 0.01
            self.labels.append((text, (x, y, w, h), px_d, fits))
            if not fits:
                self.issues.append(f"TEXT CLIPPED: {text!r} in {bw:.0f}x{bh:.0f} design at {px_d}px (floor {mins}, lines {len(lines)})")
        return px_d

    def tap(self, name, x, y, w, h):
        self.taps.append((name, x, y, w, h))
        if min(w, h) < 43.5:
            self.issues.append(f"TAP TARGET < 44 px: {name} is {w:.1f}x{h:.1f}")
        if x < -0.5 or y < -0.5 or x + w > self.vw + 0.5 or y + h > self.vh + 0.5:
            self.issues.append(f"OFF SCREEN: {name} at ({x:.1f},{y:.1f},{w:.1f},{h:.1f})")

    def block(self, name, x, y, w, h):
        self.blockers.append((name, x, y, w, h))

    def rects_overlap(a, b, gap=0.0):
        return not (a[0] + a[2] + gap <= b[0] or b[0] + b[2] + gap <= a[0] or a[1] + a[3] + gap <= b[1] or b[1] + b[3] + gap <= a[1])

    def finish_checks(self):
        jz = (self.jump["x"], self.jump["y"], self.jump["w"], self.jump["h"])
        sz = (self.stick["x"], self.stick["y"], self.stick["w"], self.stick["h"])
        for name, x, y, w, h in self.taps + self.blockers:
            r = (x, y, w, h)
            if name not in ("JUMP", "THUMBSTICK"):
                if Screen.rects_overlap(r, jz):
                    self.issues.append(f"OVERLAP with jump button: {name}")
                if Screen.rects_overlap(r, sz):
                    self.issues.append(f"OVERLAP with left thumbstick: {name}")
            if x < -0.5 or y < -0.5 or x + w > self.vw + 0.5 or y + h > self.vh + 0.5:
                self.issues.append(f"OFF SCREEN: {name}")
        if self.data.get("panel_checks"):
            for text, (x, y, w, h), px, fits in self.labels:
                if x < -0.5 or y < -0.5 or x + w > self.vw + 0.5 or y + h > self.vh + 0.5:
                    self.issues.append(f"TEXT OFF SCREEN: {text!r}")

    def draw_ref_zones(self):
        j = self.jump
        self.cv.circle(j["x"] + j["w"] / 2, j["y"] + j["h"] / 2, j["w"] / 2, (255, 120, 130), 0.55, t=2)
        self.cv.text_px(j["x"] + 14, j["y"] + j["h"] / 2 - 6, "JUMP", 12, (255, 150, 160), 0.8)
        st = self.stick
        self.cv.circle(st["x"] + st["w"] / 2, st["y"] + st["h"] / 2, st["w"] / 2, (150, 190, 255), 0.45, t=2)
        self.cv.text_px(st["x"] + 14, st["y"] + st["h"] / 2 - 4, "STICK", 10, (160, 200, 255), 0.7)
        self.block("JUMP", j["x"], j["y"], j["w"], j["h"])
        self.block("THUMBSTICK", st["x"], st["y"], st["w"], st["h"])


# ===== Drawing helpers =====
def col(data, hexstr):
    return (int(hexstr[1:3], 16), int(hexstr[3:5], 16), int(hexstr[5:7], 16))


def look_rgb(look, key):
    return tuple(look[key])


def hex_of(look, key):
    c = look[key]
    return "#%02x%02x%02x" % (c[0], c[1], c[2])


class Painter:
    def __init__(self, scr, data):
        self.scr = scr
        self.data = data
        self.look = dict(data["look"])
        self.look.update(data["palette"])
        self.L = self.look
        self.r = look_rgb
        self.state = self.look["States"]
        self.styles = self.look["ButtonStyles"]

    def S(self, v):
        return v * self.scr["scale"]

    def world(self, cv):
        # Night street feel behind the HUD, just to judge contrast.
        h = cv.h
        cv.vgrad(0, 0, cv.w, h, (16, 30, 66), (8, 12, 28))
        for i in range(9):
            bw = 40 + (i * 37) % 60
            bx = (i * 97) % max(1, cv.w - bw)
            bh = 60 + (i * 53) % 150
            cv.rect(bx, h - bh, bw, bh, (12, 20, 44), 0.75)
            for wy in range(h - bh + 10, h - 10, 18):
                for wx in range(bx + 6, bx + bw - 6, 14):
                    if (wx + wy + i) % 3 == 0:
                        cv.rect(wx, wy, 4, 7, (60, 110, 170), 0.35)

    def ticks(self, cv, x, y, w, h, length=None, thick=None, color=None, alpha=None):
        L = self.L
        length = length if length is not None else L["tickLength"]
        thick = thick if thick is not None else L["tickThickness"]
        color = tuple(color) if color is not None else tuple(L["edge"])
        alpha = 1.0 - (alpha if alpha is not None else L["tickTransparency"])
        t = max(1, int(round(thick)))
        for (cx, cy, dx, dy) in ((x, y, 1, 1), (x + w, y, -1, 1), (x, y + h, 1, -1), (x + w, y + h, -1, -1)):
            hx = cx if dx > 0 else cx - length
            hy = cy if dy > 0 else cy - t
            cv.rect(hx, hy, length, t, color, alpha)
            vx = cx if dx > 0 else cx - t
            vy = cy if dy > 0 else cy - length
            cv.rect(vx, vy, t, length, color, alpha)

    def scanlines(self, cv, x, y, w, h, height_hint=None, clip=None):
        L = self.L
        count = L["scanlineMax"]
        if height_hint and height_hint > 0:
            count = max(2, min(L["scanlineMax"], int(height_hint // L["scanlineSpacing"])))
        for i in range(1, count + 1):
            ly = y + h * i / (count + 1)
            if clip:
                cx0, cy0, cx1, cy1 = clip
                if ly < cy0 or ly > cy1:
                    continue
                cv.rect(max(x, cx0), ly, min(x + w, cx1) - max(x, cx0), L["scanlineThickness"], L["scanlineColor"], 1.0 - L["scanlineTransparency"])
            else:
                cv.rect(x, ly, w, L["scanlineThickness"], L["scanlineColor"], 1.0 - L["scanlineTransparency"])

    def glass(self, cv, x, y, w, h, top=None, bottom=None, alpha=None, edge=None, edge_alpha=None,
              corner=None, tick_len=None, tick_color=None, lines=True, ticks=True, height_hint=None,
              clip_scan=None, glow=False):
        L = self.L
        top = tuple(top) if top is not None else tuple(L["glassTop"])
        bottom = tuple(bottom) if bottom is not None else tuple(L["glassBottom"])
        alpha = 1.0 - (alpha if alpha is not None else L["glassTransparency"])
        edge = tuple(edge) if edge is not None else tuple(L["edge"])
        edge_alpha = 1.0 - (edge_alpha if edge_alpha is not None else L["edgeTransparency"])
        corner = corner if corner is not None else L["cornerRadius"]
        if glow:
            cv.rect(x - 3, y - 3, w + 6, h + 6, edge, 1.0 - L["glowTransparency"])
            cv.rect(x - 2, y - 2, w + 4, h + 4, (0, 4, 12), 1.0 - L["shadowTransparency"])
        cv.vgrad(x, y, w, h, top, bottom, alpha)
        # cut the sharp corners: 3 px bevel
        c = max(1, int(round(corner)))
        for i in range(c):
            cv.rect(x + i, y + i, 1, 1, (0, 0, 0), 0.0)
        cv.stroke(x, y, w, h, edge, max(1, int(round(L["edgeThickness"] * self.scr["scale"]))), edge_alpha)
        if lines and h >= self.S(L["scanlineMinHeight"]):
            self.scanlines(cv, x + 1, y + 1, w - 2, h - 2, height_hint if height_hint else h / self.scr["scale"], clip_scan)
        if ticks:
            self.ticks(cv, x + 1, y + 1, w - 2, h - 2, tick_len if tick_len is not None else self.S(L["tickLength"]),
                       max(1.0, L["tickThickness"] * self.scr["scale"]), tick_color or edge)

    def button(self, cv, x, y, w, h, text, style="primary", state="normal", px=12, cw=0.68, ticks=True):
        L = self.L
        if state == "disabled":
            c = self.state["disabled"]
            top, bottom, edge, ea, lab = c["fillTop"], c["fillBottom"], c["edge"], 1.0 - c["edgeTransparency"], c["label"]
        else:
            st = self.styles.get(style, self.styles["primary"])
            c = st.get(state, st["normal"])
            top, bottom, edge, ea, lab = c["top"], c["bottom"], c["edge"], 1.0 - c["edgeTransparency"], self.state["normal"]["label"]
        cv.vgrad(x, y, w, h, top, bottom, 0.96)
        cv.stroke(x, y, w, h, edge, max(1, int(round(1.3 * self.scr["scale"]))), ea)
        if ticks:
            self.ticks(cv, x + 1, y + 1, w - 2, h - 2, self.S(L["tickSmall"]), max(1.0, L["tickThin"] * self.scr["scale"]), edge, 0.08)
        return lab

    def save(self, name):
        path = os.path.join(OUT_DIR, name)
        self.cv.save(path)
        return path


def load_data():
    out = subprocess.run([find_lune(), "run", "layout/dump_look.luau"], cwd=DEVTOOLS, capture_output=True, text=True)
    if out.returncode != 0:
        sys.stderr.write(out.stdout + out.stderr)
        raise SystemExit("dump_look.luau failed")
    return json.loads(out.stdout.strip().splitlines()[-1])


DATA = None


def draw_hud(S, P, with_goal=False, with_toast=None, with_prompt=False, hatch_ring=False):
    scr = S.scr
    lay = scr["layout"]
    s = S.s
    cv = S.cv
    L = P.L
    P.world(cv)
    # Top bar
    tx = P.S(12)
    ty = P.S(lay["topBarY"])
    tw = P.S(lay["width"] - 24)
    th = P.S(lay["topBarH"])
    P.glass(cv, tx, ty, tw, th, height_hint=60, tick_len=P.S(8), lines=False)
    S.block("TopBar", tx, ty, tw, th)
    chip_h = th - P.S(10)
    sw = P.S(0.42 * (tw / s) - 8)
    speed_x = tx + P.S(6)
    speed_y = ty + P.S(5)
    P.glass(cv, speed_x, speed_y, sw, chip_h, lines=False, ticks=False, edge_alpha=0.35, alpha=0.12)
    S.label(speed_x + P.S(40), speed_y + P.S(3), P.S(80), P.S(14), "SPEED", 12, 12, tuple(L["cyanSoft"]), "left", 0.68)
    S.label(speed_x + P.S(40), speed_y + P.S(15), sw - P.S(92), chip_h - P.S(16), "1,250", 20, 12, (240, 248, 255), "left", 0.54)
    plus = max(44.0, 32 * s)
    PX, PY = speed_x + sw - P.S(4) - plus, speed_y + (chip_h - plus) / 2
    lab = P.button(cv, PX, PY, plus, plus, "+", "primary")
    S.label(PX, PY, plus, plus, "+", 16, 12, lab, "center", 0.68)
    S.tap("SpeedPlus", PX, PY, plus, plus)

    cw = P.S(0.58 * (tw / s) - 48)
    cash_x = tx + P.S(0.42 * (tw / s) + 2)
    P.glass(cv, cash_x, speed_y, cw, chip_h, lines=False, ticks=False, edge=tuple(L["blue"]), edge_alpha=0.35, alpha=0.12)
    S.label(cash_x + P.S(40), speed_y + P.S(2), cw - P.S(48), P.S(22), "$12.4K", 20, 12, (240, 248, 255), "left", 0.54)
    S.label(cash_x + P.S(40), speed_y + P.S(24), cw - P.S(48), P.S(14), "+$1.9K/S", 12, 12, (84, 230, 160), "left", 0.52)
    gear = max(44.0, 36 * s)
    gx = tx + tw - P.S(6) - gear
    gy = ty + (th - gear) / 2
    lab = P.button(cv, gx, gy, gear, gear, "gear", "secondary", px=16)
    S.label(gx, gy, gear, gear, "O", 16, 12, lab, "center", 0.68)
    S.tap("SettingsButton", gx, gy, gear, gear)
    S.tap("CashChip", cash_x, speed_y, cw, chip_h)

    # Action buttons
    aw = P.S(lay["actionW"])
    ah = P.S(lay["actionH"])
    cols = lay["actionCols"]
    gap = P.S(6)
    ax0 = P.S(12)
    ay0 = P.S(lay["actionsY"])
    styles = ["primary", "secondary", "secondary", "secondary", "secondary", "danger"]
    buttons = scr["actionNames"]
    for i, name in enumerate(buttons):
        col_i = i % cols
        row_i = i // cols
        bx = ax0 + col_i * (aw + gap)
        by = ay0 + row_i * (ah + gap)
        lab = P.button(cv, bx, by, aw, ah, name, styles[i], px=12 if aw > 70 else 12)
        S.label(bx + P.S(6), by, aw - P.S(12), ah, name, 12, 12, lab, "center", 0.68)
        if name == "SHOP":
            S.label(bx + aw - P.S(34), by + P.S(4), P.S(28), P.S(14), "FREE", 12, 12, (5, 18, 36), "center", 0.52)
            cv.rect(bx + aw - P.S(34), by + P.S(4), P.S(28), P.S(14), tuple(L["green"]), 1.0)
            S.label(bx + aw - P.S(34), by + P.S(4), P.S(28), P.S(14), "FREE", 12, 12, (5, 18, 36), "center", 0.52)
        S.tap(name, bx, by, aw, ah)
    S.block("Actions", ax0, ay0, P.S(lay["width"] - 24), P.S(lay["actionsH"]))

    # Utility row: SLOW MODE toggle
    ux, uy = P.S(12), P.S(lay["utilityY"])
    uh = P.S(lay["utilH"])
    sw_h = min(uh, max(26 * s, 44.0))
    sw_w = min(max(140.0, 44.0), max(52 * s, 44.0))
    switch_w_design = max(52.0, -(-44.0 // s))
    switch_w_design = min(140.0, switch_w_design)
    sw_w = switch_w_design * s
    slow_label_x = 7 + switch_w_design + 6
    row_w = max(150.0, slow_label_x + 84)
    uw = row_w * s
    P.glass(cv, ux, uy, uw, uh, lines=False, tick_len=P.S(8), alpha=0.06)
    S.label(ux + slow_label_x * s, uy, uw - (slow_label_x + 4) * s, uh, "SLOW MODE", 12, 12, tuple(L["text"]), "left", 0.68)
    sx = ux + P.S(7)
    sy = uy + (uh - sw_h) / 2
    cv.vgrad(sx, sy, sw_w, sw_h, tuple(L["glassTop"]), tuple(L["glassBottom"]), 0.96)
    cv.stroke(sx, sy, sw_w, sw_h, tuple(L["edge"]), 1, 0.6)
    kh = max(18, sw_h - 8)
    kw = max(18, int(sw_w * 0.42))
    cv.rect(sx + 2, sy + 4, kw, kh, tuple(L["dim"]), 1.0)
    S.tap("SlowSwitch", sx, sy, sw_w, sw_h)
    S.block("SlowModeRow", ux, uy, uw, uh)

    # Goal card
    if with_goal:
        gy = P.S(lay["goalY"])
        gw = P.S(lay["width"] - 24)
        gh = 62 * s
        P.glass(cv, P.S(12), gy, gw, gh, height_hint=62, tick_len=P.S(9), lines=False)
        S.label(P.S(12) + P.S(14), gy + P.S(7), gw - P.S(28), P.S(18), "OPEN YOUR FIRST PACK", 12, 12, tuple(L["cyanSoft"]), "left", 0.68)
        S.label(P.S(12) + P.S(14), gy + P.S(26), gw - P.S(28), P.S(16), "Walk to the glowing pack stand", 12, 12, (240, 248, 255), "left", 0.52)
        bar_y = gy + P.S(46)
        bar_h = P.S(8)
        cv.rect(P.S(12) + P.S(14), bar_y, gw - P.S(28), bar_h, tuple(L["bgInner"]), 1.0)
        cv.hgrad(P.S(12) + P.S(14), bar_y, (gw - P.S(28)) * 0.4, bar_h, tuple(L["cyan"]), tuple(L["blue"]), 1.0)
        cv.stroke(P.S(12) + P.S(14), bar_y, gw - P.S(28), bar_h, tuple(L["blue"]), 1, 0.5)
        S.block("GoalCard", P.S(12), gy, gw, gh)

    # Raw touch buttons
    raw = scr["raw"]
    for key, label, style in (("pull", "PULL", "primary"), ("train", "TRAIN", "teal"), ("sprint", "SPRINT", "secondary"),
                              ("slide", "SLIDE", "secondary"), ("dodge", "DODGE", "secondary")):
        r = raw[key]
        sizes = 88 if key in ("pull", "train") else 68
        ga = tuple(L["glassTop"]) if key not in ("train",) else (18, 132, 138)
        gb = tuple(L["glassBottom"]) if key not in ("train",) else (6, 26, 44)
        P.glass(cv, r["x"], r["y"], r["w"], r["h"], top=ga, bottom=gb, lines=False, tick_len=8)
        S.label(r["x"], r["y"] + r["h"] * 0.55, r["w"], r["h"] * 0.34, label, 12, 12, (240, 248, 255), "center", 0.68)
        S.tap(label, r["x"], r["y"], r["w"], r["h"])

    if hatch_ring:
        ring = scr["prompts"]["ring"]
        cv.circle(ring["x"] + ring["w"] / 2, ring["y"] + ring["h"] / 2, ring["w"] / 2 - 10, tuple(L["bgMid"]), 0.9, fill=True)
        cv.circle(ring["x"] + ring["w"] / 2, ring["y"] + ring["h"] / 2, ring["w"] / 2 - 4, tuple(L["blue"]), 0.8, t=3)
        for k in range(24):
            import math
            ang = k / 24 * math.pi * 2
            px = ring["x"] + ring["w"] / 2 + math.cos(ang) * (ring["w"] / 2 - 12)
            py = ring["y"] + ring["h"] / 2 + math.sin(ang) * (ring["h"] / 2 - 12)
            cv.circle(px, py, 3, (18, 40, 72), 1.0, fill=True)
        S.label(ring["x"], ring["y"] + ring["h"] / 2 - 14, ring["w"], 28, "E", 20, 12, tuple(L["cyan"]), "center", 0.68, check=False)
        S.block("HatchRing", ring["x"], ring["y"], ring["w"], ring["h"])
        st = scr["prompts"]["steal"]
        cv.vgrad(st["x"], st["y"], st["w"], st["h"], tuple(L["glassTop"]), tuple(L["glassBottom"]), 0.9)
        S.label(st["x"] + 8, st["y"], st["w"] - 16, st["h"], "HOLD PULL TO STEAL THE CARD", 13, 12, tuple(L["cyanSoft"]), "center", 0.52, wrap=True)
        S.block("StealHint", st["x"], st["y"], st["w"], st["h"])
        pl = scr["prompts"]["place"]
        cv.vgrad(pl["x"], pl["y"], pl["w"], pl["h"], tuple(L["glassTop"]), tuple(L["glassBottom"]), 0.9)
        S.label(pl["x"] + 8, pl["y"], pl["w"] - 16, pl["h"], "TAP THE GROUND IN YOUR PLOT TO PLACE THE CARD", 13, 12, (226, 240, 255), "center", 0.52, wrap=True)
        S.block("PlaceHint", pl["x"], pl["y"], pl["w"], pl["h"])

    if with_toast:
        t = scr["toast"]
        P.glass(cv, t["x"], t["y"], t["w"], t["h"], alpha=0.05, height_hint=t["h"] / s, lines=False, tick_len=P.S(8), edge_alpha=0.08)
        S.label(t["x"] + P.S(14), t["y"], t["w"] - P.S(28), t["h"], with_toast, 13, 12, (240, 248, 255), "center", 0.52, wrap=True)
        S.block("Toast", t["x"], t["y"], t["w"], t["h"])
    S.draw_ref_zones()


def draw_panel_shell(S, P, title, header_design=50, subtitle=None):
    scr = S.scr
    s = S.s
    cv = S.cv
    p = scr["panel"]
    cv.rect(0, 0, cv.w, cv.h, (2, 8, 18), 0.62)
    P.glass(cv, p["x"], p["y"], p["w"], p["h"], glow=True, height_hint=scr["panelH"], clip_scan=None)
    S.block("Panel", p["x"], p["y"], p["w"], p["h"])
    hh = header_design * s
    cv.vgrad(p["x"] + 1, p["y"] + 1, p["w"] - 2, hh, tuple(P.L["headerTop"]), tuple(P.L["headerBottom"]), 1.0)
    cv.hgrad(p["x"] + 1, p["y"] + hh - 2 * s, p["w"] - 2, max(1, int(round(2 * s))), tuple(P.L["headerLineTop"]), tuple(P.L["headerLineBottom"]), 1.0)
    is_tablet = scr["virtualW"] >= 800
    title_px = DATA["type"]["Tablet" if is_tablet else "Phone"]["PanelTitle"]
    S.label(p["x"] + 16 * s, p["y"], p["w"] - 80 * s, hh, title, title_px, 12, (240, 248, 255), "left", 0.68)
    if subtitle:
        S.label(p["x"] + 16 * s, p["y"] + hh * 0.55, p["w"] - 80 * s, hh * 0.4, subtitle, 12, 12, tuple(P.L["cyanSoft"]), "left", 0.52)
    close = max(44.0, 36 * s)
    bx = p["x"] + p["w"] - 8 * s - close
    by = p["y"] + 7 * s
    lab = P.button(cv, bx, by, close, close, "X", "secondary")
    S.label(bx, by, close, close, "X", 14, 12, lab, "center", 0.68)
    S.tap("CloseButton", bx, by, close, close)
    cx = p["x"] + 14 * s
    cy = p["y"] + (header_design + 8) * s
    cw = p["w"] - 28 * s
    ch = p["h"] - (header_design + 20) * s
    cv.rect(cx, cy, cw, ch, tuple(P.L["bgInner"]), 0.82)
    cv.stroke(cx, cy, cw, ch, tuple(P.L["edge"]), 1, 0.72)
    return cx, cy, cw, ch


def panel_units(S, P, scrolled=False):
    cv = S.cv
    s = S.s
    scr = S.scr
    cx, cy, cw, ch = draw_panel_shell(S, P, "UNITS")
    pad = 8 * s
    ix, iw = cx + pad, cw - pad * 2
    y = cy + pad

    def row(h):
        nonlocal y
        r = (ix, y, iw, h)
        y += h + 8 * s
        return r

    # Header stats card
    r = row(78 * s)
    P.glass(cv, *r, lines=False, tick_len=P.S(8))
    S.label(r[0] + 12 * s, r[1] + 5 * s, r[2] * 0.3, 18 * s, "TOTAL 14", 13, 12, (240, 248, 255), "left")
    S.label(r[0] + r[2] * 0.32, r[1] + 5 * s, r[2] * 0.3, 18 * s, "SHOWN 12", 13, 12, tuple(P.L["cyanSoft"]), "left")
    S.label(r[0] + r[2] * 0.6, r[1] + 5 * s, r[2] * 0.38 - 12 * s, 18 * s, "+$1.9K/S", 13, 12, (84, 230, 160), "right")
    S.label(r[0] + 12 * s, r[1] + 28 * s, r[2] - 24 * s, 38 * s, "Hidden units keep earning. Selling a duplicate pays 25% of its value and never removes your last copy.", 12, 12, tuple(P.L["muted"]), "left", 0.5, wrap=True)

    # Unit detail / preview card (hidden when the grid is scrolled up to fill the panel)
    if scrolled:
        y -= 8 * s
    r = row(128 * s) if not scrolled else (0, 0, 0, 0)
    if scrolled:
        y = y  # grid starts right under the stats card
    else:
        P.glass(cv, *r, height_hint=128, tick_len=P.S(9))
    if not scrolled:
        vp = 112 * s
        cv.rect(r[0] + 8 * s, r[1] + 8 * s, vp, vp, tuple(P.L["bgInner"]), 1.0)
        cv.stroke(r[0] + 8 * s, r[1] + 8 * s, vp, vp, tuple(P.L["edge"]), 1, 0.45)
        cv.circle(r[0] + 8 * s + vp / 2, r[1] + 8 * s + vp / 2, vp * 0.28, tuple(P.L["purple"]), 0.5, fill=True)
        S.label(r[0] + 8 * s, r[1] + 8 * s + vp - 18 * s, vp, 16 * s, "3D PREVIEW", 12, 12, tuple(P.L["muted"]), "center", 0.52, check=False)
        tx = r[0] + 128 * s
        tw = r[2] - 140 * s
        S.label(tx, r[1] + 8 * s, tw, 22 * s, "WHY RAELIANA ENDED UP AT THE DUKE'S MANSION", 14, 12, (240, 248, 255), "left", 0.52, wrap=True)
        S.label(tx, r[1] + 34 * s, tw, 16 * s, "MYTHIC · ROMANCE · +$275/S", 12, 12, tuple(P.L["cyanSoft"]), "left", 0.52)
        S.label(tx, r[1] + 54 * s, tw, 16 * s, "★★★☆☆ 2", 13, 12, (255, 182, 39), "left", 0.52)
        S.label(tx, r[1] + 74 * s, tw, 18 * s, "+$275/S", 14, 12, (84, 230, 160), "left", 0.52)
        S.label(tx, r[1] + 95 * s, tw, 30 * s, "The 3D preview only loads while this panel is open.", 12, 12, tuple(P.L["muted"]), "left", 0.5, wrap=True)

    # Unit tiles grid
    cols = scr["unitCols"]
    cell_w = scr["unitCellW"] * s
    gap = 8 * s
    tile_h = max(136.0, max(44.0, 30 * s) + 92 * s)
    grid_top = y if not scrolled else y
    rarities = [("Solo Leveling", "MYTHIC", (255, 70, 90), True), ("Omniscient Reader", "EPIC", tuple(P.L["purple"]), True),
                ("Eleceed", "LEGENDARY", (255, 182, 39), False), ("Nano Machine", "RARE", tuple(P.L["blue"]), False)]
    btn_h = max(44.0, 30 * s)
    for i, (name, rarity, rcol, rare) in enumerate(rarities):
        gx = ix + (i % cols) * (cell_w + gap)
        gy = grid_top + (i // cols) * (tile_h + gap)
        if gy + tile_h > cy + ch - pad + 1:
            break
        state = "rare" if rare else "normal"
        st = P.state[state]
        top = st["fillTop"] if rare else (20, 46, 86)
        cv.vgrad(gx, gy, cell_w, tile_h, top, tuple(P.L["glassBottom"]), 0.96)
        cv.stroke(gx, gy, cell_w, tile_h, rcol, 1, 0.85)
        P.ticks(cv, gx + 1, gy + 1, cell_w - 2, tile_h - 2, P.S(P.L["tickSmall"]), max(1.0, P.L["tickThin"] * s), rcol, 0.15)
        cv.rect(gx + 1, gy + 3, 4 * s, 26 * s, rcol, 1.0)
        S.label(gx + 12 * s, gy + 6 * s, cell_w - 20 * s, 34 * s, name, 12, 12, (240, 248, 255), "left", 0.52, wrap=True)
        S.label(gx + 12 * s, gy + 42 * s, cell_w - 20 * s, 14 * s, rarity, 12, 12, rcol, "left", 0.52)
        S.label(gx + 12 * s, gy + 58 * s, cell_w - 20 * s, 14 * s, "★★★☆☆ 2", 12, 12, (255, 182, 39), "left", 0.52)
        S.label(gx + 12 * s, gy + 74 * s, cell_w - 20 * s, 14 * s, "+$275/S", 12, 12, (84, 230, 160), "left", 0.52)
        by = gy + tile_h - btn_h - 6 * s
        half = (cell_w - 12 * s) / 2
        lab = P.button(cv, gx + 6 * s, by, half, btn_h, "HIDE", "secondary")
        S.label(gx + 6 * s, by, half, btn_h, "HIDE", 12, 12, lab, "center", 0.68)
        S.tap(f"HIDE_{i}", gx + 6 * s, by, half, btn_h)
        lab = P.button(cv, gx + 6 * s + half + 4 * s, by, half - 4 * s, btn_h, "SELL", "danger")
        S.label(gx + 6 * s + half + 4 * s, by, half - 4 * s, btn_h, "SELL", 12, 12, lab, "center", 0.68)
        S.tap(f"SELL_{i}", gx + 6 * s + half + 4 * s, by, half - 4 * s, btn_h)
    S.block("UnitsGrid", cx, cy, cw, ch)


def panel_pack(S, P):
    cv = S.cv
    s = S.s
    scr = S.scr
    cx, cy, cw, ch = draw_panel_shell(S, P, "STARTER PACK OPENED", header_design=58)
    pad = 8 * s
    ix, iw = cx + pad, cw - pad * 2
    y = cy + pad
    S.label(ix + 4 * s, y, iw - 8 * s, 16 * s, "5 CARDS · RARE 2 · EPIC 1 · MYTHIC 1", 12, 12, tuple(P.L["cyanSoft"]), "left", 0.52)
    y += 22 * s
    cols = scr["resultCols"]
    cell_w = scr["resultCellW"] * s
    tile_h = 78 * s
    gap = 8 * s
    cards = [("Solo Leveling", "MYTHIC · ACTION · +$275/S", (168, 85, 247), True),
             ("Eleceed", "LEGENDARY · ACTION · +$85/S", (255, 182, 39), True),
             ("Lookism", "RARE · DRAMA · +$25/S", tuple(P.L["blue"]), False),
             ("Nano Machine", "EPIC · ACTION · +$60/S", tuple(P.L["purple"]), False),
             ("Wind Breaker", "COMMON · SPORT · +$10/S", tuple(P.L["blue"]), False),
             ("Tower of God", "RARE · FANTASY · +$22/S", tuple(P.L["blue"]), False)]
    grid_bottom = cy + ch - max(44.0, 42 * s) - 10 * s
    for i, (name, info, rcol, rare) in enumerate(cards):
        gx = ix + (i % cols) * (cell_w + gap)
        gy = y + (i // cols) * (tile_h + gap)
        if gy + tile_h > grid_bottom + 1:
            break
        st = P.state["rare" if rare else "normal"]
        cv.vgrad(gx, gy, cell_w, tile_h, st["fillTop"] if rare else tuple(P.L["States"]["normal"]["fillTop"]), tuple(P.L["glassBottom"]), 0.96)
        cv.stroke(gx, gy, cell_w, tile_h, rcol, 1, 0.85)
        P.ticks(cv, gx + 1, gy + 1, cell_w - 2, tile_h - 2, P.S(P.L["tickSmall"]), max(1.0, P.L["tickThin"] * s), rcol, 0.15)
        cv.rect(gx + 5 * s, gy + 7 * s, 4, tile_h - 14 * s, rcol, 1.0)
        S.label(gx + 16 * s, gy + 8 * s, cell_w - 24 * s, 34 * s, name, 12, 12, (240, 248, 255), "left", 0.52, wrap=True)
        S.label(gx + 16 * s, gy + 46 * s, cell_w - 24 * s, 24 * s, info, 12, 12, rcol if rare else tuple(P.L["muted"]), "left", 0.5, wrap=True)
    ok_h = max(44.0, 42 * s)
    ok_w = max(140.0, 42 * s)
    ox = cx + cw / 2 - ok_w / 2
    oy = cy + ch + 2 * s - ok_h
    lab = P.button(cv, ox, oy, ok_w, ok_h, "OK", "primary")
    S.label(ox, oy, ok_w, ok_h, "OK", 12, 12, lab, "center", 0.68)
    S.tap("ResClose", ox, oy, ok_w, ok_h)


def panel_upgrades(S, P):
    cv = S.cv
    s = S.s
    cx, cy, cw, ch = draw_panel_shell(S, P, "UPGRADE BOARD")
    pad = 8 * s
    ix, iw = cx + pad, cw - pad * 2
    y = cy + pad
    tab_h = max(44.0, 38 * s)
    half = (iw - 8 * s) / 2
    lab = P.button(cv, ix, y, half, tab_h, "SPEED", "tab")
    S.label(ix, y, half, tab_h, "SPEED", 12, 12, lab, "center", 0.68)
    S.tap("TabSpeed", ix, y, half, tab_h)
    lab = P.button(cv, ix + half + 8 * s, y, half, tab_h, "UPGRADES", "primary", "active")
    S.label(ix + half + 8 * s, y, half, tab_h, "UPGRADES", 12, 12, lab, "center", 0.68)
    S.tap("TabUpgrades", ix + half + 8 * s, y, half, tab_h)
    y += tab_h + 8 * s
    # Summary stat tiles
    tile_w = (iw - 8 * s) / 2
    for i, (cap, val, vc) in enumerate((("SPEED / SEC", "1.9K", tuple(P.L["cyan"])), ("COINS / SEC", "+$2.1K", (84, 230, 160)))):
        tx = ix + i * (tile_w + 8 * s)
        P.glass(cv, tx, y, tile_w, 62 * s, lines=False, tick_len=P.S(7))
        S.label(tx + 10 * s, y + 6 * s, tile_w - 20 * s, 14 * s, cap, 12, 12, tuple(P.L["cyanSoft"]), "left", 0.68)
        S.label(tx + 10 * s, y + 26 * s, tile_w - 20 * s, 28 * s, val, 20, 12, vc, "left", 0.54)
    y += 62 * s + 8 * s
    # Upgrade rows
    rows = [("TREADMILL", "LV 7 / 25", "$1,240", True, "normal"), ("SHELF", "LV 3 / 25", "$680", True, "normal"),
            ("LUCK", "LV 8 / 8", "MAX", False, "disabled"), ("GRIP", "LV 4 / 4", "MAX", False, "disabled")]
    row_h = 70 * s
    btn_h = max(44.0, 42 * s)
    for i, (name, lvl, cost, enabled, state) in enumerate(rows):
        if y + row_h > cy + ch + 1:
            break
        P.glass(cv, ix, y, iw, row_h, lines=False, tick_len=P.S(7), alpha=0.04)
        icon = 34 * s
        cv.rect(ix + 10 * s, y + (row_h - icon) / 2, icon, icon, tuple(P.L["bgInner"]), 1.0)
        cv.stroke(ix + 10 * s, y + (row_h - icon) / 2, icon, icon, tuple(P.L["edge"]), 1, 0.5)
        S.label(ix + 54 * s, y + 10 * s, iw - 190 * s, 22 * s, name, 13, 12, (240, 248, 255), "left", 0.68)
        S.label(ix + 54 * s, y + 36 * s, iw - 190 * s, 18 * s, lvl, 12, 12, tuple(P.L["cyanSoft"]), "left", 0.52)
        bw = 116 * s
        bx = ix + iw - bw - 10 * s
        by = y + (row_h - btn_h) / 2
        lab = P.button(cv, bx, by, bw, btn_h, cost, "primary", state)
        S.label(bx, by, bw, btn_h, cost, 12, 12, lab, "center", 0.68)
        S.tap(f"Buy_{name}_{i}", bx, by, bw, btn_h)
        y += row_h + 8 * s


def panel_helpers(S, P):
    cv = S.cv
    s = S.s
    cx, cy, cw, ch = draw_panel_shell(S, P, "STUDIO ASSISTANTS")
    pad = 8 * s
    ix, iw = cx + pad, cw - pad * 2
    y = cy + pad
    S.label(ix + 4 * s, y, iw - 8 * s, 20 * s, "HELPERS EARN COINS WHILE YOU STEAL", 12, 12, tuple(P.L["cyanSoft"]), "left", 0.68)
    y += 26 * s
    rows = [("INTERN", "+$5/S", "HIRED", False), ("JUNIOR", "+$25/S", "BUY $1,500", True),
            ("DESIGNER", "+$90/S", "BUY $12,000", False), ("EDITOR", "+$300/S", "BUY $60,000", True)]
    row_h = 78 * s
    btn_h = max(44.0, 40 * s)
    for i, (name, inc, cost, enabled) in enumerate(rows):
        if y + row_h > cy + ch + 1:
            break
        P.glass(cv, ix, y, iw, row_h, lines=False, tick_len=P.S(7), alpha=0.04)
        icon = 36 * s
        cv.rect(ix + 14 * s, y + 14 * s, icon, icon, tuple(P.L["bgInner"]), 1.0)
        cv.stroke(ix + 14 * s, y + 14 * s, icon, icon, tuple(P.L["edge"]), 1, 0.5)
        S.label(ix + 60 * s, y + 12 * s, iw - 200 * s, 22 * s, name, 13, 12, (240, 248, 255), "left", 0.68)
        S.label(ix + 60 * s, y + 38 * s, iw - 200 * s, 22 * s, inc, 13, 12, (84, 230, 160), "left", 0.52)
        bw = 124 * s
        bx = ix + iw - bw - 12 * s
        by = y + (row_h - btn_h) / 2
        lab = P.button(cv, bx, by, bw, btn_h, cost, "primary", "normal" if enabled else "disabled")
        S.label(bx, by, bw, btn_h, cost, 12, 12, lab, "center", 0.68)
        S.tap(f"BuyHelper_{i}", bx, by, bw, btn_h)
        y += row_h + 8 * s


def panel_rebirth(S, P):
    cv = S.cv
    s = S.s
    cx, cy, cw, ch = draw_panel_shell(S, P, "REBIRTH")
    pad = 8 * s
    ix, iw = cx + pad, cw - pad * 2
    y = cy + pad
    hero_h = 178 * s
    if y + hero_h > cy + ch + 1:
        S.block("RebirthContent", cx, cy, cw, ch)
        return
    P.glass(cv, ix, y, iw, hero_h, height_hint=178, tick_len=P.S(9))
    icon = 46 * s
    cv.rect(ix + 12 * s, y + 12 * s, icon, icon, tuple(P.L["bgInner"]), 1.0)
    cv.stroke(ix + 12 * s, y + 12 * s, icon, icon, tuple(P.L["red"]), 1, 0.6)
    S.label(ix + 70 * s, y + 10 * s, iw - 190 * s, 24 * s, "REBIRTH 3", 15, 12, (240, 248, 255), "left", 0.68)
    S.label(ix + 70 * s, y + 36 * s, iw - 190 * s, 18 * s, "+25% INCOME PER REBIRTH", 12, 12, tuple(P.L["red"]), "left", 0.52)
    pw, ph = 86 * s, 28 * s
    cv.rect(ix + iw - 12 * s - pw, y + 9 * s, pw, ph, tuple(P.L["red"]), 0.9)
    S.label(ix + iw - 12 * s - pw, y + 9 * s, pw, ph, "NOT YET", 12, 12, (5, 18, 36), "center", 0.52)
    S.label(ix + 12 * s, y + 66 * s, 130 * s, 18 * s, "SPEED NEEDED", 12, 12, tuple(P.L["cyanSoft"]), "left", 0.68)
    bar_x, bar_w, bar_h = ix + 12 * s, iw - 24 * s, 12 * s
    bar_y = y + 86 * s
    cv.rect(bar_x, bar_y, bar_w, bar_h, tuple(P.L["bgInner"]), 1.0)
    cv.hgrad(bar_x, bar_y, bar_w * 0.62, bar_h, tuple(P.L["cyan"]), tuple(P.L["blue"]), 1.0)
    cv.stroke(bar_x, bar_y, bar_w, bar_h, tuple(P.L["edge"]), 1, 0.5)
    S.label(ix + 12 * s, y + 102 * s, 128 * s, 24 * s, "620 / 1,000", 16, 12, (240, 248, 255), "left", 0.54)
    S.label(bar_x, y + 128 * s, bar_w, 44 * s, "Resets Speed, coins and upgrades. Keeps cards, units, treadmill and rebirths.", 12, 12, tuple(P.L["muted"]), "left", 0.5, wrap=True)
    y += hero_h + 8 * s
    # Resets / keeps cards
    card_h = 106 * s
    half = (iw - 8 * s) / 2
    if y + card_h > cy + ch + 1:
        return
    for i, (title, lines, colr) in enumerate((("RESETS", ["SPEED", "COINS", "UPGRADES"], tuple(P.L["red"])), ("KEEPS", ["UNITS", "CARDS", "REBIRTH BONUS"], tuple(P.L["cyan"])))):
        tx = ix + i * (half + 8 * s)
        P.glass(cv, tx, y, half, card_h, lines=False, tick_len=P.S(7))
        S.label(tx + 12 * s, y + 8 * s, half - 24 * s, 18 * s, title, 12, 12, colr, "left", 0.68)
        for k, ln in enumerate(lines):
            S.label(tx + 12 * s, y + 32 * s + k * 22 * s, half - 24 * s, 18 * s, ln, 12, 12, (226, 240, 255), "left", 0.52)
    y += card_h + 8 * s
    btn_h = max(44.0, 50 * s)
    bw = iw
    if y + btn_h > cy + ch + 1:
        return
    lab = P.button(cv, ix, y, bw, btn_h, "CONFIRM REBIRTH", "danger", "disabled")
    S.label(ix, y, bw, btn_h, "CONFIRM REBIRTH", 15, 12, lab, "center", 0.68)
    S.tap("ConfirmRebirth", ix, y, bw, btn_h)


def panel_settings(S, P):
    cv = S.cv
    s = S.s
    cx, cy, cw, ch = draw_panel_shell(S, P, "SETTINGS")
    pad = 8 * s
    ix, iw = cx + pad, cw - pad * 2
    y = cy + pad

    def row(h):
        nonlocal y
        r = (ix, y, iw, h)
        y += h + 8 * s
        return r

    def visible(r):
        return r[1] + r[3] <= cy + ch + 1

    r = row(64 * s)
    if not visible(r):
        return
    P.glass(cv, *r, lines=False, tick_len=P.S(7))
    S.label(r[0] + 12 * s, r[1] + 8 * s, r[2] * 0.4, 20 * s, "SOUND", 13, 12, (240, 248, 255), "left", 0.68)
    S.label(r[0] + 12 * s, r[1] + 32 * s, r[2] * 0.4, 18 * s, "MUSIC AND EFFECTS", 12, 12, tuple(P.L["cyanSoft"]), "left", 0.52)
    bw = 132 * s
    bh = max(44.0, 42 * s)
    bx = r[0] + r[2] - bw - 12 * s
    by = r[1] + (r[3] - bh) / 2
    lab = P.button(cv, bx, by, bw, bh, "SOUND: ON", "secondary")
    S.label(bx, by, bw, bh, "SOUND: ON", 12, 12, lab, "center", 0.68)
    S.tap("MuteToggle", bx, by, bw, bh)

    r = row(64 * s)
    if not visible(r):
        return
    P.glass(cv, *r, lines=False, tick_len=P.S(7))
    S.label(r[0] + 12 * s, r[1] + 8 * s, r[2] * 0.4, 20 * s, "VOLUME", 13, 12, (240, 248, 255), "left", 0.68)
    S.label(r[0] + 12 * s, r[1] + 32 * s, r[2] * 0.4, 18 * s, "60%", 12, 12, tuple(P.L["cyanSoft"]), "left", 0.52)
    minus = max(44.0, 44 * s)
    mx = r[0] + r[2] - minus * 2 - 80 * s - 12 * s
    my = r[1] + (r[3] - minus) / 2
    bar_w = max(60.0, 80 * s)
    bx = mx + minus + 6 * s
    cv.rect(bx, r[1] + r[3] / 2 - 5 * s, bar_w, 10 * s, tuple(P.L["bgInner"]), 1.0)
    cv.hgrad(bx, r[1] + r[3] / 2 - 5 * s, bar_w * 0.6, 10 * s, tuple(P.L["cyan"]), tuple(P.L["blue"]), 1.0)
    cv.stroke(bx, r[1] + r[3] / 2 - 5 * s, bar_w, 10 * s, tuple(P.L["edge"]), 1, 0.5)
    lab = P.button(cv, mx, my, minus, minus, "-", "secondary")
    S.label(mx, my, minus, minus, "-", 15, 12, lab, "center", 0.68)
    S.tap("VolumeDown", mx, my, minus, minus)
    px = bx + bar_w + 6 * s
    lab = P.button(cv, px, my, minus, minus, "+", "secondary")
    S.label(px, my, minus, minus, "+", 15, 12, lab, "center", 0.68)
    S.tap("VolumeUp", px, my, minus, minus)

    r = row(70 * s)
    if not visible(r):
        return
    P.glass(cv, *r, lines=False, tick_len=P.S(7), edge=tuple(P.L["edge"]), edge_alpha=0.22)
    S.label(r[0] + 12 * s, r[1] + 8 * s, r[2] - 120 * s, 20 * s, "SLOW MODE", 13, 12, (240, 248, 255), "left", 0.68)
    S.label(r[0] + 12 * s, r[1] + 32 * s, r[2] - 120 * s, 32 * s, "SLOW MODE - less graphics, same speed", 12, 12, tuple(P.L["cyanSoft"]), "left", 0.5, wrap=True)
    tbw, tbh = 92 * s, max(44.0, 40 * s)
    tx = r[0] + r[2] - tbw - 12 * s
    ty = r[1] + (r[3] - tbh) / 2
    lab = P.button(cv, tx, ty, tbw, tbh, "OFF", "secondary")
    S.label(tx, ty, tbw, tbh, "OFF", 12, 12, lab, "center", 0.68)
    S.tap("SlowModeToggle", tx, ty, tbw, tbh)

    r = row(max(44.0, 42 * s))
    if not visible(r):
        return
    P.glass(cv, *r, lines=False, ticks=False, alpha=0.04)
    bw2 = 180 * s
    lab = P.button(cv, r[0] + 10 * s, r[1] + (r[3] - max(44.0, 42 * s)) / 2, bw2, max(44.0, 42 * s), "SHOW HELP AGAIN", "secondary")
    S.label(r[0] + 10 * s, r[1] + (r[3] - max(44.0, 42 * s)) / 2, bw2, max(44.0, 42 * s), "SHOW HELP AGAIN", 12, 12, lab, "center", 0.68)
    S.tap("ShowHelpAgain", r[0] + 10 * s, r[1] + (r[3] - max(44.0, 42 * s)) / 2, bw2, max(44.0, 42 * s))

    r = row(82 * s)
    if not visible(r):
        return
    P.glass(cv, *r, lines=False, tick_len=P.S(7))
    S.label(r[0] + 14 * s, r[1] + 3 * s, min(160 * s, r[2] - 28 * s), 18 * s, "GAME VERSION", 12, 12, tuple(P.L["cyanSoft"]), "left", 0.68)
    S.label(r[0] + 14 * s, r[1] + 22 * s, min(200 * s, r[2] - 28 * s), 24 * s, "0.39.0", 14, 12, (240, 248, 255), "left", 0.54)
    S.label(r[0] + 14 * s, r[1] + 50 * s, r[2] - 28 * s, 24 * s, "ROBLOX.COM/GAMES/135232626548054", 12, 12, tuple(P.L["cyanSoft"]), "left", 0.54)


def render_all():
    global DATA
    data = load_data()
    DATA = data
    os.makedirs(OUT_DIR, exist_ok=True)
    P = Painter(data["screens"][0], data)
    report = []
    total_issues = 0
    total_taps = 0
    for scr in data["screens"]:
        P.scr = scr
        vp = f"{scr['w']}x{scr['h']}"
        screens = [
            ("hud", lambda S: draw_hud(S, P)),
            ("toast", lambda S: draw_hud(S, P, with_toast="Treadmill upgraded to Lv 8")),
            ("goal_card", lambda S: draw_hud(S, P, with_goal=True)),
            ("hatch_popup", lambda S: draw_hud(S, P, hatch_ring=True)),
            ("pack_opening", lambda S: (P.world(S.cv), panel_pack(S, P))),
            ("units", lambda S: (P.world(S.cv), panel_units(S, P))),
            ("units_cards", lambda S: (P.world(S.cv), panel_units(S, P, scrolled=True))),
            ("upgrade_board", lambda S: (P.world(S.cv), panel_upgrades(S, P))),
            ("helpers", lambda S: (P.world(S.cv), panel_helpers(S, P))),
            ("rebirth_altar", lambda S: (P.world(S.cv), panel_rebirth(S, P))),
            ("settings", lambda S: (P.world(S.cv), panel_settings(S, P))),
        ]
        for name, fn in screens:
            S = Screen(name, scr, {"panel_checks": name not in ("hud", "toast", "goal_card", "hatch_popup")})
            fn(S)
            S.finish_checks()
            fname = f"{name}_{vp}.png"
            P.cv = S.cv
            P.save(fname)
            total_taps += len(S.taps)
            status = "PASS" if not S.issues else "FAIL"
            if S.issues:
                total_issues += len(S.issues)
            report.append(f"[{status}] {fname}  taps={len(S.taps)} labels={len(S.labels)}")
            for issue in S.issues:
                report.append(f"    {issue}")
            print(report[-1] if not S.issues else report[-1] + "  " + f"({len(S.issues)} issue(s))")
    report.insert(0, f"HUD LOOK RENDER: {len(report) - total_issues} screens checked, {total_issues} issue(s), {total_taps} tap targets")
    report.insert(1, "Viewports: 844x390 and 640x360. Look: docs/HUD_LOOK.md. Checks: text fit, jump button / left thumbstick overlap, tap target >= 44 px.")
    with open(REPORT, "w") as f:
        f.write("\n".join(report) + "\n")
    print(report[0])
    return 0 if total_issues == 0 else 1


if __name__ == "__main__":
    raise SystemExit(render_all())
