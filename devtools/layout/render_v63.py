#!/usr/bin/env python3
"""render_v63.py -- 0.63.0 Cost Label Layout Check.

Draws the live HUD (same geometry, fonts, colours and strings as the place) at
640x360, 844x390 and 1080x1920 into promo/hudv2/v63/, and exits 1 on any real
layout fault:

  * text that spills its own button, is cut at a scroll/panel edge, or sits
    under another tap target,
  * two tap targets that overlap,
  * a tap target under 44 px (real px),
  * a panel / billboard inside the Roblox topbar (top 36 px) or the phone
    home bar (bottom 34 px), or outside the safe bounds.

Data comes from layout/dump_v63.luau (live GuiTheme, GuiLayout, GameConfig,
GameLogic, CardData, TrailsLogic, SummonsLogic, DailyLogic, PlotMachineLogic,
FirstHelpLogic).  Fonts are the real promo/trailer/fonts TTFs.

Run from devtools/:
    PATH=<lune dir>:$PATH python3 layout/render_v63.py
Set LAYOUT_V62=1 to reproduce the 0.62.0 layout (before the 0.63.0 fixes).
"""
from __future__ import annotations

import json
import math
import os
import shutil
import subprocess
import sys
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
DEVTOOLS = ROOT.parent
REPO = DEVTOOLS.parent
FONT_DIR = REPO / "promo" / "trailer" / "fonts"
OUT_DIR = REPO / "promo" / "hudv2" / "v63"
REPORT_TITLE = "0.63.0 Cost Label Layout Check (layout 0.63.0 fixed)"

FIX = os.environ.get("LAYOUT_V62", "") != "1"

FONT_FILES = {
    "heading": "Michroma-Regular.ttf",
    "body": "Rajdhani-Medium.ttf",
    "bold": "Rajdhani-Bold.ttf",
    "semi": "Rajdhani-SemiBold.ttf",
}
LINE_H = 1.2
MIN_TEXT = 12
HOME_BAR = 34
TOP_BAR = 36

COL = {
    "bgDeep": (3, 9, 19),
    "bgTop": (8, 22, 44),
    "bgInner": (8, 24, 48),
    "bgChip": (10, 28, 54),
    "bgCard": (12, 34, 64),
    "glassTop": (22, 58, 108),
    "glassBottom": (7, 22, 44),
    "headerTop": (18, 50, 94),
    "headerBottom": (6, 22, 46),
    "edge": (0, 212, 255),
    "cyan": (0, 212, 255),
    "cyanSoft": (120, 226, 255),
    "blue": (30, 144, 255),
    "text": (240, 248, 255),
    "white": (255, 255, 255),
    "muted": (142, 172, 208),
    "green": (80, 230, 140),
    "dim": (84, 110, 150),
    "disabledText": (120, 140, 165),
    "gold": (255, 215, 70),
    "purple": (190, 120, 240),
}
RARITY = {
    "Common": (170, 190, 215),
    "Rare": (80, 160, 255),
    "Epic": (190, 120, 240),
    "Legendary": (255, 190, 60),
    "Mythic": (255, 90, 90),
}
STYLES = {
    "primary": ((24, 68, 124), (7, 28, 60), (0, 212, 255)),
    "secondary": ((13, 38, 74), (5, 19, 42), (52, 120, 210)),
    "tab": ((8, 24, 48), (5, 18, 38), (40, 90, 160)),
    "disabled": ((18, 30, 52), (10, 18, 36), (64, 88, 124)),
    "danger": ((110, 36, 52), (54, 14, 28), (255, 96, 120)),
}
ZONE_COLORS = [(100, 220, 90), (255, 215, 70), (240, 200, 140), (245, 245, 250), (140, 200, 255), (190, 120, 240)]
SPEED_ALIAS = {"lv0": "lv0_afford"}


# ---------- fonts and text metrics ----------
@lru_cache(maxsize=None)
def load_font(kind: str, px: int):
    return ImageFont.truetype(str(FONT_DIR / FONT_FILES[kind]), int(px))


def text_w(text: str, kind: str, px: int) -> float:
    return load_font(kind, px).getlength(text)


def wrap_lines(text: str, kind: str, px: int, width: float):
    f = load_font(kind, px)
    out = []
    for para in text.split("\n"):
        cur = ""
        for word in para.split(" "):
            cand = word if cur == "" else cur + " " + word
            if cur == "" or f.getlength(cand) <= width + 0.01:
                cur = cand
            else:
                out.append(cur)
                cur = word
        out.append(cur)
    return out


def est_lines(text: str, box_w: float, size: float, char_w: float) -> int:
    if text == "":
        return 1
    glyph = max(1.0, size * char_w)
    per = max(1, int(math.floor(max(1.0, box_w) / glyph)))
    lines = 0
    for para in (text + "\n").split("\n")[:-1]:
        lines += max(1, int(math.ceil(len(para) / per)))
    return max(1, lines)


def est_fit(text: str, box_w: float, box_h: float, max_size: float, min_size: float, char_w: float) -> int:
    hi = max(1, int(math.floor(max_size)))
    lo = max(1, min(hi, int(math.floor(min_size))))
    size = hi
    while size > lo:
        needed = est_lines(text, box_w, size, char_w) * size * 1.22
        if needed <= max(1.0, box_h):
            break
        size -= 1
    return max(lo, size)


def bounds_for(text: str, box_w: float, box_h: float, max_size: float, min_size: float, char_w: float):
    """GuiTheme.scaledBounds + HudClient.fitLabel (readable floor 12)."""
    floor = max(MIN_TEXT, int(math.floor(min_size)))
    hi = est_fit(text, box_w, box_h, max(floor, max_size), floor, char_w)
    return max(floor, hi), floor


def real_ok(text: str, kind: str, px: int, box_w: float, box_h: float, wrap_on: bool):
    if wrap_on:
        lines = wrap_lines(text, kind, px, box_w)
        wmax = max(text_w(l, kind, px) for l in lines)
        return (wmax <= box_w + 0.5 and len(lines) * px * LINE_H <= box_h + 0.5), lines
    return (text_w(text, kind, px) <= box_w + 0.5 and px * LINE_H <= box_h + 0.5), [text]


def money(n) -> str:
    return "$" + f"{int(round(n)):,}"


def fmt_num(n) -> str:
    n = float(n)
    if n >= 1e12:
        return f"{n / 1e12:.1f}T"
    if n >= 1e9:
        return f"{n / 1e9:.1f}B"
    if n >= 1e6:
        return f"{n / 1e6:.1f}M"
    if n >= 1e3:
        return f"{n / 1e3:.1f}K"
    return str(int(math.floor(n)))


def fmt_rate(n) -> str:
    n = float(n)
    if 0 < n < 10:
        t = f"{n:.1f}"
        if t.endswith(".0"):
            t = t[:-2]
        return t
    return fmt_num(n)


def fmt_speed(n) -> str:
    n = float(n)
    if n >= 1e6:
        return fmt_num(n)
    return f"{int(round(n)):,}"


def fmt_mult(n) -> str:
    s = f"{float(n):.2f}"
    s = s[:-1] if s.endswith("0") else s
    if s.endswith("."):
        s += "0"
    return s


# ---------- geometry helpers ----------
def rect(x, y, w, h):
    return {"x": float(x), "y": float(y), "w": float(w), "h": float(h)}


def inter(a, b):
    x0 = max(a["x"], b["x"])
    y0 = max(a["y"], b["y"])
    x1 = min(a["x"] + a["w"], b["x"] + b["w"])
    y1 = min(a["y"] + a["h"], b["y"] + b["h"])
    return rect(x0, y0, max(0.0, x1 - x0), max(0.0, y1 - y0))


def pen(a, b) -> float:
    """Penetration depth (smaller axis) of two rectangles, 0 when they do not overlap."""
    c = inter(a, b)
    if c["w"] <= 0 or c["h"] <= 0:
        return 0.0
    return min(c["w"], c["h"])


def outside(r, box) -> float:
    """How far rect r sticks out of box (positive = outside)."""
    return max(box["x"] - r["x"], r["x"] + r["w"] - (box["x"] + box["w"]), box["y"] - r["y"], r["y"] + r["h"] - (box["y"] + box["h"]))


def rgba(c, a=255):
    return (c[0], c[1], c[2], a)


def blend(a, b, t=0.5):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def page_offsets(content_h: float, well_h: float, anchors, cap=None):
    maxoff = max(0.0, content_h - well_h)
    if maxoff <= 0.5:
        return [0]
    cands = [0.0, maxoff] + [min(maxoff, max(0.0, a - 8.0)) for a in anchors]
    cands = sorted(set(round(c) for c in cands))
    kept = []
    for c in cands:
        if not kept or c - kept[-1] >= 30:
            kept.append(c)
    if kept[-1] != round(maxoff):
        kept[-1] = round(maxoff)
    if cap and len(kept) > cap:
        step = (len(kept) - 1) / (cap - 1)
        kept = sorted(set(kept[int(round(i * step))] for i in range(cap)))
        kept[-1] = round(maxoff)
    return kept


class R:
    def __init__(self, data):
        self.d = data
        self.screens = data["screens"]
        self.issues, self.spills, self.notes = [], [], []
        self.files = []
        self.results = []  # (screen, variant, viewsize, pages, issues)
        self.mode = "panel"
        self.taps = []
        self.labels = []
        self.name = ""
        self.panel = None
        self.well = None
        self.topbar = None

    # ----- canvas / state -----
    def begin(self, name, w, h):
        self.name = name
        self.W, self.H = w, h
        top = COL["bgTop"]
        bot = COL["bgDeep"]
        col = Image.new("RGB", (1, h))
        for y in range(h):
            t = y / max(1, h - 1)
            col.putpixel((0, y), blend(top, bot, t))
        self.img = col.resize((w, h))
        self.dr = ImageDraw.Draw(self.img, "RGBA")
        self.draw = self.dr
        self.taps, self.labels = [], []
        self.mode = "panel"
        self.panel = None
        self.well = None
        self.topbar = None
        self.board_rect = None
        self.topbar_design = None
        self.card_raw = None
        self.in_content = False
        self.tap_scale = 1.0

    def issue(self, msg):
        self.issues.append(f"{self.name}: {msg}")

    def card(self, x, y, w, h, top, bottom, stroke, radius=8, width=1.0):
        fill = blend(top, bottom, 0.5)
        self.draw.rounded_rectangle([x, y, x + w, y + h], radius=radius, fill=rgba(fill), outline=rgba(stroke, 210) if stroke else None, width=max(1, int(round(width))))

    def bar(self, x, y, w, h, color, radius=0):
        if w <= 0 or h <= 0:
            return
        self.draw.rounded_rectangle([x, y, x + w, y + h], radius=radius, fill=rgba(color))

    # ----- labels -----
    def label(self, x, y, w, h, text, color, kind="body", size=12, align="center", fit=None, wrap=False,
              own_tap=None, static=False, max_px=None, valign="mid"):
        text = str(text)
        if fit is not None:
            est_w, est_h, max_size, min_size, char_w = fit
            hi, lo = bounds_for(text, est_w, est_h, max_size, min_size, char_w)
        else:
            hi = lo = max(MIN_TEXT, int(size))
            hi = lo = min(hi, max_px) if max_px else hi
        rendered = hi
        fits = False
        lines = [text]
        while rendered >= lo:
            ok, lines = real_ok(text, kind, rendered, w, h, wrap)
            if ok:
                fits = True
                break
            rendered -= 1
        if not fits:
            rendered = lo
            ok, lines = real_ok(text, kind, lo, w, h, wrap)
            fits = ok
        f = load_font(kind, rendered)
        lh = rendered * LINE_H
        total = lh * len(lines)
        top = y if valign == "top" else y + (h - total) / 2.0
        maxw = 0.0
        for i, line in enumerate(lines):
            lw = f.getlength(line)
            maxw = max(maxw, lw)
            cy = top + i * lh + lh / 2.0
            if align == "left":
                ax, anchor = x, "lm"
            elif align == "right":
                ax, anchor = x + w, "rm"
            else:
                ax, anchor = x + w / 2.0, "mm"
            self.draw.text((ax, cy), line, font=f, fill=rgba(color), anchor=anchor)
        if align == "left":
            px0 = x
        elif align == "right":
            px0 = x + w - maxw
        else:
            px0 = x + (w - maxw) / 2.0
        painted = rect(px0, top, maxw, total)
        lab = {
            "text": text,
            "rect": painted,
            "box": rect(x, y, w, h),
            "size": rendered,
            "fits": fits,
            "own_tap": own_tap,
            "static": static,
            "lines": len(lines),
        }
        self.labels.append(lab)
        if not fits:
            wmax = max(text_w(l, kind, rendered) for l in lines)
            self.spills.append(
                f"{self.name}: '{text[:44]}' needs {wmax:.0f}x{len(lines) * rendered * LINE_H:.0f}px at {rendered}px floor in box {w:.0f}x{h:.0f}px"
            )
        return lab

    # ----- buttons / taps -----
    def tap(self, name, r, static=False):
        vis = r if (static or self.well is None or not self.in_content) else inter(r, self.well)
        self.taps.append({"name": name, "rect": r, "visible": vis, "static": static, "scale": self.tap_scale})

    def button(self, name, x, y, w, h, text, style="primary", enabled=True, font="heading", label_size=12,
               min_label=12, char_w=0.68, static=False, tap=True, radius=8, text_color=None, pad=8):
        top, bot, stroke = STYLES[style if enabled or style in ("tab",) else "disabled"]
        if not enabled and style in ("primary", "secondary"):
            top, bot, stroke = STYLES["disabled"]
        self.card(x, y, w, h, top, bot, stroke, radius=radius, width=1.1)
        lx = x + pad
        lw = max(24.0, w - pad * 2)
        lh = max(12.0, h - 12.0)
        ly = y + (h - lh) / 2.0
        color = text_color or (COL["white"] if (enabled or style == "tab") else COL["disabledText"])
        est = (lw, lh, max(MIN_TEXT, label_size), max(MIN_TEXT, min_label), char_w)
        if tap:
            self.tap(name, rect(x, y, w, h), static=static)
        return self.label(lx, ly, lw, lh, text, color, font, label_size, "center", fit=est,
                          own_tap=name if tap else None, static=static)

    # ----- panel frame -----
    def close_size(self, s, design=36):
        if FIX:
            return 44.0
        return float(math.ceil(max(design, 44.0 / s)))

    def page_close(self):
        """Close button size for the current screen (raw px)."""
        return self._close_raw

    def panel_frame(self, title, header_h=50, with_close=True):
        p = self.panel
        self.card(p["x"] - 4, p["y"] - 4, p["w"] + 8, p["h"] + 8, COL["bgChip"], COL["bgChip"], COL["edge"], radius=8, width=2)
        self.card(p["x"], p["y"], p["w"], p["h"], COL["glassTop"], COL["glassBottom"], COL["edge"], radius=8, width=1.2)
        self.draw.rounded_rectangle([p["x"] + 1, p["y"] + 1, p["x"] + p["w"] - 1, p["y"] + header_h], radius=8, fill=rgba(blend(COL["headerTop"], COL["headerBottom"])))
        self.bar(p["x"], p["y"] + header_h - 2, p["w"], 2, COL["blue"])
        if title:
            self.label(p["x"] + 16, p["y"], p["w"] - 70, header_h, title, COL["white"], "heading", 19, "left", static=True)
        if with_close:
            close = self._close_raw
            self.button("CloseButton", p["x"] + p["w"] - 8 - close, p["y"] + 7, close, close, "X", "secondary", True,
                        "bold", 14, 12, 0.52, static=True, radius=close / 2, pad=4)
        if self.well is None:
            self.well = rect(p["x"] + 14, p["y"] + header_h + 8, p["w"] - 28, p["h"] - header_h - 20)

    def start_content(self, well):
        self.well = well
        self.layer = Image.new("RGBA", (self.W, 1700), (0, 0, 0, 0))
        self.ld = ImageDraw.Draw(self.layer)
        self.draw = self.ld
        self.in_content = True
        self.ld.rounded_rectangle([well["x"], well["y"] - 40, well["x"] + well["w"], well["y"] + 1650], radius=8, fill=rgba(COL["bgInner"], 240))
        self.cx = well["x"] + 8
        self.cy = well["y"] + 8
        self.row_w = well["w"] - 36
        self.row_y = 0.0
        self.anchors = []
        self.content_h = 0.0

    def row(self, h, plain=False, accent=None, anchor=True, row_w=None):
        w = self.row_w if row_w is None else row_w
        r = rect(self.cx, self.cy + self.row_y, w, h)
        if anchor:
            self.anchors.append(self.row_y)
        if not plain:
            self.card(r["x"], r["y"], r["w"], r["h"], COL["bgCard"], COL["glassBottom"], COL["edge"], radius=8, width=1.0)
            if accent:
                self.bar(r["x"] + 5, r["y"] + 6, 4, h - 12, accent, 2)
        self.row_y += h + 8
        return r

    def end_rows(self, cap=None, ends_only=False):
        self.content_h = 8 + self.row_y + 8
        if ends_only:
            maxoff = max(0.0, self.content_h - self.well["h"])
            offs = [0] if maxoff <= 0.5 else [0, round(maxoff)]
        else:
            offs = page_offsets(self.content_h, self.well["h"], self.anchors, cap)
        return offs

    def finish_pages(self, offs, method="rows"):
        well = self.well
        suffix_base = self.name
        for off in offs:
            canvas = self.img.copy()
            box = (int(round(well["x"])), int(round(well["y"] + off)), int(round(well["x"] + well["w"])), int(round(well["y"] + off + well["h"])))
            crop = self.layer.crop(box)
            canvas.paste(crop, (int(round(well["x"])), int(round(well["y"]))), crop)
            d2 = ImageDraw.Draw(canvas)
            # scrollbar
            if self.content_h > well["h"] + 1:
                track = well["h"] - 8
                th = max(24.0, track * well["h"] / self.content_h)
                ty = well["y"] + 4 + (track - th) * (off / max(1.0, self.content_h - well["h"]))
                d2.rounded_rectangle([well["x"] + well["w"] - 8, ty, well["x"] + well["w"] - 4, ty + th], radius=2, fill=rgba(COL["cyan"], 190))
            suffix = "" if len(offs) == 1 else f"_s{int(off)}"
            self.save(f"{suffix_base}{suffix}.png", canvas)
        self.draw = self.dr
        self.in_content = False
        self.check_all()

    def save(self, fname, img):
        OUT_DIR.mkdir(parents=True, exist_ok=True)
        img.save(OUT_DIR / fname)
        self.files.append(fname)

    # ----- checks -----
    def check_all(self):
        mode = self.mode
        # 1. tap sizes and overlaps
        for t in self.taps:
            sc = t.get("scale", 1.0)
            w, h = t["rect"]["w"] * sc, t["rect"]["h"] * sc
            if w < 44 - 0.01 or h < 44 - 0.01:
                self.issue(f"TAP UNDER 44 px: {t['name']} is {w:.1f}x{h:.1f} px")
        for i in range(len(self.taps)):
            for j in range(i + 1, len(self.taps)):
                a, b = self.taps[i], self.taps[j]
                if a["static"] != b["static"]:
                    ra = a["visible"] if not a["static"] else a["rect"]
                    rb = b["visible"] if not b["static"] else b["rect"]
                else:
                    ra, rb = a["rect"], b["rect"]
                p = pen(ra, rb)
                if p > 0.5:
                    self.issue(f"TAPS OVERLAP: {a['name']} and {b['name']} overlap {p:.1f} px")
        # 2. labels
        for lab in self.labels:
            r = lab["rect"]
            if lab["own_tap"]:
                t = next(t for t in self.taps if t["name"] == lab["own_tap"])
                o = outside(r, t["rect"])
                if o > 0.75:
                    self.issue(f"BUTTON LABEL SPILLS: '{lab['text'][:40]}' is {r['w']:.0f}px wide at {lab['size']}px in a {t['rect']['w']:.0f}px button (outside by {o:.0f}px)")
            elif lab["static"]:
                cont = self.panel if mode == "panel" else (self.topbar_design if mode == "hud" else self.board_rect)
                if cont is not None:
                    o = outside(r, cont)
                    if o > 1.0:
                        self.issue(f"LABEL CROSSES EDGE: '{lab['text'][:40]}' sticks out {o:.0f}px of the {'panel' if mode == 'panel' else 'bar' if mode == 'hud' else 'board' if mode == 'world' else 'card'}")
            else:
                if self.well is not None:
                    left = self.well["x"] - 1
                    right = self.well["x"] + self.well["w"] - (4 + 1)
                    if r["x"] < left or r["x"] + r["w"] > right:
                        self.issue(f"TEXT CLIPPED AT WELL EDGE: '{lab['text'][:40]}' spans x {r['x']:.0f}..{r['x'] + r['w']:.0f} in well {self.well['x']:.0f}..{self.well['x'] + self.well['w']:.0f}")
            if mode in ("panel", "hud", "card"):
                for t in self.taps:
                    if t["name"] == lab["own_tap"]:
                        continue
                    if lab["static"]:
                        tr = t["rect"] if t["static"] else t["visible"]
                    elif t["static"]:
                        tr = inter(t["rect"], self.well) if self.well is not None else None
                    else:
                        tr = t["rect"]
                    if tr is None or tr["w"] <= 0 or tr["h"] <= 0:
                        continue
                    p = pen(r, tr)
                    if p > 1.0:
                        self.issue(f"LABEL UNDER TAP: '{lab['text'][:40]}' sits under {t['name']} by {p:.1f} px")
        # 3. safe area
        if mode == "panel" and self.panel is not None:
            p = self.panel
            if p["y"] < TOP_BAR - 0.5:
                self.issue(f"SAFE AREA: panel top {p['y']:.1f}px is inside the Roblox topbar ({TOP_BAR}px)")
            if p["y"] + p["h"] > self.H - HOME_BAR + 0.5:
                self.issue(f"SAFE AREA: panel bottom {p['y'] + p['h']:.1f}px is inside the phone home bar ({self.H - HOME_BAR}px)")
            for t in self.taps:
                tr = t["rect"] if t["static"] else t["visible"]
                if tr["w"] <= 0 or tr["h"] <= 0:
                    continue
                o = outside(tr, p)
                if o > 0.5:
                    self.issue(f"TAP OUTSIDE PANEL: {t['name']} sticks out {o:.1f}px")
        elif mode == "hud" and self.topbar is not None:
            tb = self.topbar
            if tb["y"] < TOP_BAR - 0.5:
                self.issue(f"SAFE AREA: top bar top {tb['y']:.1f}px is inside the Roblox topbar ({TOP_BAR}px)")
            if tb["y"] + tb["h"] > self.H - HOME_BAR + 0.5:
                self.issue(f"SAFE AREA: top bar bottom {tb['y'] + tb['h']:.1f}px is inside the phone home bar ({self.H - HOME_BAR}px)")
        elif mode == "card" and getattr(self, "card_raw", None) is not None:
            b = self.card_raw
            if b["y"] < TOP_BAR - 0.5:
                self.issue(f"SAFE AREA: card top {b['y']:.1f}px is inside the Roblox topbar ({TOP_BAR}px)")
            if b["y"] + b["h"] > self.H - HOME_BAR + 0.5:
                self.issue(f"SAFE AREA: card bottom {b['y'] + b['h']:.1f}px is inside the phone home bar ({self.H - HOME_BAR}px)")
            if b["x"] < -0.5 or b["x"] + b["w"] > self.W + 0.5:
                self.issue(f"SAFE AREA: card x {b['x']:.0f}..{b['x'] + b['w']:.0f} leaves the screen {self.W}px wide")
        elif mode == "world" and self.board_rect is not None:
            b = self.board_rect
            if b["y"] < TOP_BAR - 0.5 or b["y"] + b["h"] > self.H - HOME_BAR + 0.5:
                self.issue(f"SAFE AREA: billboard y {b['y']:.0f}..{b['y'] + b['h']:.0f} is not clear of the topbar/home bar")
        n_issues = len(self.issues)
        n_pages = self.pages if isinstance(self.pages, int) else len(self.pages)
        self.results.append({"screen": self.name, "size": f"{self.W}x{self.H}", "pages": n_pages, "issues": n_issues})

    # =====================================================================
    # Screens
    # =====================================================================
    def topbar_screen(self, st, key, coins, speed="124", card_inc=94, helper_inc=30, rebirth=1.0):
        s = st["scale"]
        hl = st["layout"]
        D = self.d["design"]
        vw = st["w"]
        name = f"hud_topbar_{key}_{vw}x{st['h']}"
        self.begin(name, st["w"], st["h"])
        self.mode = "hud"
        self.tap_scale = s
        topW = float(st["virtualW"]) - D["margin"] * 2
        topH = float(hl["topBarH"])
        y0 = float(hl["topBarY"])
        self.topbar = rect(D["margin"] * s, y0 * s, topW * s, topH * s)
        self.topbar_design = rect(0, 0, topW, topH)
        self.panel = None
        # draw the bar at design size on its own RGBA layer, then scale to screen px
        tb = Image.new("RGBA", (int(round(topW)), int(round(topH))), (0, 0, 0, 0))
        self.main_dr = self.draw
        self.layer = tb
        self.ld = ImageDraw.Draw(tb)
        self.draw = self.ld
        self.in_content = False
        self.well = None
        self.panel = None
        self._tb_mode = True
        self.card(0, 0, topW, topH, COL["bgCard"], COL["bgChip"], COL["edge"], radius=18, width=1.0)
        chipH = topH - 10
        # speed chip
        sx, sw = 6.0, 0.42 * topW - 8.0
        self.card(sx, 5, sw, chipH, COL["bgInner"], COL["bgInner"], COL["edge"], radius=14, width=1.0)
        self.card(sx + 5, 0.05 * chipH, 32, 32, COL["bgChip"], COL["bgChip"], COL["edge"], radius=10, width=1.0)
        self.label(sx + 43, 4, 60, 16, "SPEED", COL["cyanSoft"], "heading", 12, "left", static=True)
        plus = float(math.ceil(max(32.0, 44.0 / s)))  # relayout: speedPlus.Size = touchTargetSize(32, s)
        sv_w = sw - 86.0
        self.label(sx + 43, 18, sv_w, 28, fmt_speed(speed), COL["white"], "bold", 20, "left",
                   fit=(64, 28, 20, 12, 0.54), static=True)
        self.button("SpeedPlus", sx + sw - 4 - plus, chipH / 2 - plus / 2, plus, plus, "+", "primary", True,
                    "heading", 16, 12, 0.68, static=True, radius=plus / 2, pad=4)
        # cash chip
        cx0, cw = 0.42 * topW + 2.0, 0.58 * topW - 48.0
        self.card(cx0, 5, cw, chipH, COL["bgInner"], COL["bgInner"], COL["blue"], radius=14, width=1.0)
        self.card(cx0 + 5, 9, 32, 32, COL["bgChip"], COL["bgChip"], COL["blue"], radius=10, width=1.0)
        self.label(cx0 + 43, 3, cw - 48, 25, money(coins), COL["white"], "bold", 20, "left",
                   fit=(90, 25, 20, 11, 0.54), static=True)
        helper_on = helper_inc > 0
        inc_text = "+$" + fmt_rate(card_inc) + "/s  x" + fmt_mult(rebirth)
        if helper_on:
            self.label(cx0 + 43, 22, cw - 48, 14, inc_text, COL["green"], "bold", 12, "left",
                       fit=(92, 14, 12, 12, 0.52), static=True)
            self.label(cx0 + 43, 37, cw - 48, 12, "+$" + fmt_rate(helper_inc) + "/s HELP", COL["cyanSoft"], "body", 12, "left",
                       fit=(92, 12, 12, 12, 0.52), static=True)
        else:
            self.label(cx0 + 43, 26, cw - 48, 16, inc_text, COL["green"], "bold", 12, "left",
                       fit=(92, 16, 12, 12, 0.52), static=True)
        # settings gear
        gear = float(math.ceil(max(36.0, 44.0 / s)))
        self.button("SmallButton", topW - 6 - gear, topH / 2 - gear / 2, gear, gear, "X", "secondary", True,
                    "body", 17, 12, 0.68, static=True, radius=gear / 2, pad=4)
        # scale the design-size bar to screen px
        px_w, px_h = int(round(topW * s)), int(round(topH * s))
        tb_s = tb.resize((px_w, px_h), Image.LANCZOS)
        ox, oy = int(round(D["margin"] * s)), int(round(y0 * s))
        self.img.paste(tb_s, (ox, oy), tb_s)
        self.draw = self.main_dr
        self.pages = 1
        self.tap_scale = 1.0
        # tap sizes in screen px (labels stay in design px for the fit checks)
        for t in self.taps:
            t["scale"] = s
        # saved copy
        self.save(f"{name}.png", self.img)
        self.check_all()

    # ----- shared panel row widgets -----
    def stat_tile(self, r, name, x, y, w, h, caption, value, value_color):
        self.card(x, y, w, h, COL["bgChip"], COL["bgInner"], COL["blue"], radius=9, width=1.0)
        self.label(x + 10, y + 4, w - 16, 16, caption, COL["cyanSoft"], "heading", 12, "left")
        self.label(x + 10, y + 17, w - 14, 24, value, value_color, "bold", 14, "left", fit=(92, 24, 14, 12, 0.54))

    def speed_panel(self, st, sc_key):
        sp = next(x for x in self.d["speed"] if x["key"] == SPEED_ALIAS.get(sc_key, sc_key))
        vw = st["w"]
        name = f"speed_panel_{sc_key}_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self.well = rect(self.panel["x"] + 14, self.panel["y"] + 58, self.panel["w"] - 28, self.panel["h"] - 70)
        self._close_raw = self.close_size(s, 36)
        self.panel_frame("SPEED", 50)
        self.start_content(self.well)
        close = self._close_raw
        tabH = 44.0 if FIX else float(math.ceil(max(38.0, 44.0 / s)))
        btnH = 46.0 if FIX else float(math.ceil(max(46.0, 44.0 / s)))
        openH = 46.0 if FIX else float(math.ceil(max(46.0, 44.0 / s)))
        r = self.row(tabH, plain=True)
        hw = r["w"] / 2 - 4
        self.button("TabSpeed", r["x"], r["y"], hw, tabH, "SPEED", "primary", True, "heading", 11, 8, 0.68, radius=10)
        self.button("TabUpgrades", r["x"] + r["w"] / 2 + 4, r["y"], hw, tabH, "UPGRADES", "tab", True, "heading", 11, 8, 0.68, radius=10)
        # hero
        hero = self.row(216)
        hx, hy, hw2 = hero["x"], hero["y"], hero["w"]
        self.card(hx + hw2 - 12 - 44, hy + 12, 44, 44, COL["bgChip"], COL["bgInner"], COL["edge"], radius=12, width=1.0)
        self.label(hx + 14, hy + 7, 160, 18, "TREADMILL", COL["cyanSoft"], "heading", 12, "left")
        lvl_text = "MAX" if sp["cost"] is None else f"LV {sp['level']} / {sp['maxLevel']}"
        self.label(hx + 14, hy + 22, hw2 - 80, 26, f"LV {sp['level']} / {sp['maxLevel']}", COL["white"], "heading", 16, "left",
                   fit=(200, 26, 16, 10, 0.68))
        self.card(hx + 14, hy + 54, hw2 - 28, 8, COL["bgChip"], COL["bgInner"], COL["blue"], radius=4, width=1.0)
        if sp["level"] > 0:
            frac = min(1.0, sp["level"] / sp["maxLevel"])
            self.bar(hx + 14, hy + 54, (hw2 - 28) * frac, 8, COL["cyan"], 4)
        tw = hw2 / 2 - 18
        self.stat_tile(hero, "TrainTile", hx + 14, hy + 72, tw, 48, "TRAINING",
                       "+" + fmt_rate(sp["rate"]) + " Speed/s", COL["green"])
        self.stat_tile(hero, "SpeedTile", hx + hw2 / 2 + 4, hy + 72, tw, 48, "YOUR SPEED",
                       fmt_speed(sp["speed"]), COL["cyanSoft"])
        if sp["cost"] is not None:
            next_line = f"Next level: {money(sp['cost'])} coins for +{sp['gain']} Speed. Each level adds Speed at once."
        else:
            next_line = "Treadmill is at max level. Keep training on the deck for Speed."
        self.label(hx + 14, hy + 122, hw2 - 28, 40, next_line, COL["muted"], "body", 12, "left",
                   fit=(286, 40, 12, 12, 0.5), wrap=True)
        if sp["cost"] is not None:
            bfont, bchar = ("bold", 0.52) if FIX else ("heading", 0.68)
            self.button("BuyTreadmillLevel", hx + 14, hy + 168, hw2 - 28, btnH,
                        f"UPGRADE TREADMILL  {money(sp['cost'])}  +{sp['gain']} SPEED", "primary",
                        sp["coins"] >= sp["cost"], bfont, 12, 12, bchar, radius=12)
        else:
            self.button("BuyTreadmillLevel", hx + 14, hy + 168, hw2 - 28, btnH, "TREADMILL MAX LEVEL", "tab",
                        False, "heading", 12, 8, 0.68, radius=12)
        self.anchors.append(168)
        info1 = self.row(46, plain=True)
        info_text = self.d["zeroSpeed"] if sp["speed"] <= 0 else "Every plot has its own treadmill in front of the entrance. Stand on your own deck and fill the train bar to earn Speed."
        self.label(info1["x"] + 4, info1["y"], info1["w"] - 8, 46, info_text, COL["muted"], "body", 12, "left",
                   fit=(296, 46, 10, 8, 0.5), wrap=True)
        info2 = self.row(34, plain=True)
        self.label(info2["x"] + 4, info2["y"], info2["w"] - 8, 34, "Hold E on your plot treadmill to train.", COL["cyanSoft"], "body", 12, "left",
                   fit=(296, 34, 10, 8, 0.5))
        brow = self.row(openH + 8, plain=True)
        self.button("OpenBoard", brow["x"], brow["y"] + 4, brow["w"], openH, "OPEN UPGRADE BOARD", "secondary", True,
                    "heading", 12, 12, 0.68, radius=12)
        offs = self.end_rows()
        self.pages = len(offs)
        self.finish_pages(offs)

    def trails_panel(self, st, sc_key):
        sc = next(x for x in self.d["trails"] if x["key"] == sc_key)
        vw = st["w"]
        name = f"trails_panel_{sc_key}_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self.well = rect(self.panel["x"] + 14, self.panel["y"] + 58, self.panel["w"] - 28, self.panel["h"] - 70)
        self._close_raw = self.close_size(s, 36)
        self.panel_frame("TRAILS", 50)
        self.start_content(self.well)
        btnH = 44.0 if FIX else float(math.ceil(max(40.0, 44.0 / s)))
        r = self.row(48, plain=True, anchor=False)
        self.label(r["x"] + 4, r["y"], r["w"] - 8, 48,
                   "One trail at a time. Shows only while you sprint, slide, dodge or wall run. Slow Mode hides trails.",
                   COL["muted"], "body", 12, "left", fit=(296, 44, 12, 12, 0.5), wrap=True)
        bfont, bchar = ("bold", 0.52) if FIX else ("heading", 0.68)
        for tr in sc["rows"]:
            row = self.row(112)
            rx, ry, rw = row["x"], row["y"], row["w"]
            acc = ZONE_COLORS[(int(tr["id"] != "dust") + int(tr["id"] in ("violet", "solar")) * 2) % 6] if tr.get("colorHex") is None else COL["cyan"]
            try:
                hx = tr["colorHex"].lstrip("#")
                acc = (int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16))
            except Exception:
                pass
            self.card(rx + 14, ry + 14, 84, 72, COL["bgInner"], COL["bgInner"], acc, radius=8, width=1.0)
            self.bar(rx + 14 + 8, ry + 50, 68, 5, acc, 3)
            name_y, name_h, tier_y, price_y, blurb_y, blurb_h = (1, 33, 34, 50, 66, 34) if FIX else (8, 20, 30, 48, 68, 32)
            self.label(rx + 108, ry + name_y, rw - 218, name_h, tr["name"], COL["white"], "heading", 12, "left", fit=(130, name_h, 12, 9, 0.68), wrap=FIX)
            self.label(rx + 108, ry + tier_y, rw - 218, 16, tr["tier"].upper(), acc, "bold", 12, "left", fit=(130, 16, 12, 12, 0.52))
            price_txt = "OWNED" if tr["owned"] else "PRICE " + money(tr["price"])
            self.label(rx + 108, ry + price_y, rw - 218, 16, price_txt, COL["green"] if tr["owned"] else COL["text"], "bold", 12, "left",
                       fit=(130, 16, 12, 12, 0.52))
            self.label(rx + 108, ry + blurb_y, rw - 218, blurb_h, tr["blurb"], COL["muted"], "body", 12, "left", fit=(130, blurb_h, 12, 9, 0.5), wrap=True)
            top_txt, top_style, top_on = ("OWNED", "tab", False) if tr["owned"] else ("BUY " + money(tr["price"]), "primary", tr["affordable"])
            self.button("BuyTrail_" + tr["id"], rx + rw - 8 - 96, ry + 12, 96, btnH, top_txt, top_style, top_on,
                        bfont, 12, 12, bchar, radius=8)
            eq_txt = "EQUIPPED" if tr["equipped"] else "EQUIP"
            self.button("EquipTrail_" + tr["id"], rx + rw - 8 - 96, ry + 62, 96, btnH, eq_txt,
                        "primary" if tr["equipped"] else "secondary", tr["owned"] and not tr["equipped"],
                        bfont, 12, 12, bchar, radius=8)
        offs = self.end_rows()
        self.pages = len(offs)
        self.finish_pages(offs)

    def summons_panel(self, st, sc_key):
        sc = next(x for x in self.d["summons"] if x["key"] == sc_key)
        vw = st["w"]
        name = f"summons_panel_{sc_key}_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self.well = rect(self.panel["x"] + 14, self.panel["y"] + 58, self.panel["w"] - 28, self.panel["h"] - 70)
        self._close_raw = self.close_size(s, 36)
        self.panel_frame("SUMMON", 50)
        self.start_content(self.well)
        btnH = 44.0 if FIX else float(math.ceil(max(40.0, 44.0 / s)))
        r = self.row(48, plain=True, anchor=False)
        self.label(r["x"] + 4, r["y"], r["w"] - 8, 48,
                   "One summon at a time. It pulls one guardian for 20s. Works while you steal. Slow Mode keeps the rig, caps its effects.",
                   COL["muted"], "body", 12, "left", fit=(296, 44, 12, 12, 0.5), wrap=True)
        tags = {"merc": "SHIELD", "gosu": "STAFF", "breaker": "BLADE"}
        for sm in sc["rows"]:
            row = self.row(112)
            rx, ry, rw = row["x"], row["y"], row["w"]
            acc = COL["cyan"]
            try:
                hx = sm["colorHex"].lstrip("#")
                acc = (int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16))
            except Exception:
                pass
            self.card(rx + 14, ry + 14, 84, 72, COL["bgInner"], COL["bgInner"], acc, radius=8, width=1.0)
            self.label(rx + 16, ry + 14 + 72 - 22, 80, 16, tags.get(sm["id"], "SUMMON"), acc, "heading", 12, "left", fit=(80, 16, 12, 9, 0.68))
            name_y, name_h, tier_y, price_y, blurb_y, blurb_h = (1, 33, 34, 50, 66, 34) if FIX else (8, 20, 30, 48, 68, 32)
            self.label(rx + 108, ry + name_y, rw - 218, name_h, sm["name"], COL["white"], "heading", 12, "left", fit=(130, name_h, 12, 9, 0.68), wrap=FIX)
            self.label(rx + 108, ry + tier_y, rw - 218, 16, sm["tier"].upper(), acc, "bold", 12, "left", fit=(130, 16, 12, 12, 0.52))
            price_txt = "OWNED" if sm["owned"] else "PRICE " + money(sm["price"])
            self.label(rx + 108, ry + price_y, rw - 218, 16, price_txt, COL["green"] if sm["owned"] else COL["text"], "bold", 12, "left",
                       fit=(130, 16, 12, 12, 0.52))
            self.label(rx + 108, ry + blurb_y, rw - 218, blurb_h, sm["blurb"], COL["muted"], "body", 12, "left", fit=(130, blurb_h, 12, 9, 0.5), wrap=True)
            top_txt, top_style, top_on = ("OWNED", "tab", False) if sm["owned"] else ("BUY " + money(sm["price"]), "primary", sm["affordable"])
            self.button("BuySummon_" + sm["id"], rx + rw - 8 - 96, ry + 12, 96, btnH, top_txt, top_style, top_on, "bold", 12, 12, 0.52, radius=8)
            call_txt = "CALL" if (sm["callable"] or not sm["owned"]) else sm["statusText"]
            self.button("CallSummon_" + sm["id"], rx + rw - 8 - 96, ry + 62, 96, btnH, call_txt,
                        "primary" if sm["callable"] else "secondary", sm["callable"], "bold", 12, 12, 0.52, radius=8)
        offs = self.end_rows()
        self.pages = len(offs)
        self.finish_pages(offs)

    def daily_panel(self, st):
        vw = st["w"]
        name = f"daily_panel_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self.well = rect(self.panel["x"] + 14, self.panel["y"] + 58, self.panel["w"] - 28, self.panel["h"] - 70)
        self._close_raw = self.close_size(s, 36)
        self.panel_frame("DAILY GOALS", 50)
        self.start_content(self.well)
        btnH = 44.0 if FIX else float(math.ceil(max(44.0, 44.0 / s)))
        row_w = self.row_w
        srow = self.row(92, accent=COL["cyan"])
        sx, sy, sw = srow["x"], srow["y"], srow["w"]
        self.label(sx + 16, sy + 6, sw - 30, 16, "DAILY STREAK", COL["cyanSoft"], "heading", 12, "left")
        self.label(sx + 16, sy + 22, 180, 22, "3 DAYS", COL["white"], "heading", 15, "left")
        self.label(sx + 16, sy + 47, sw - 70, 14, "Next streak bonus: day 7 (+$700)", COL["muted"], "body", 12, "left")
        for i in range(1, 8):
            mx = sx + sw - 16 - (8 - i) * 26
            self.card(mx, sy + 68, 22, 10, COL["cyan"] if i <= 3 else COL["bgInner"], COL["bgInner"], COL["cyan"] if i <= 3 else COL["blue"], radius=4)
        daily = self.d["daily"]
        labels = {
            "hatch": lambda g: f"Hatch {g['target']} units",
            "steal": lambda g: "Steal a pack from " + self.d["zoneNames"][int(str(g.get("zone", "p0"))[1:]) - 1],
            "earn": lambda g: f"Earn {money(g['target'])} from income",
            "treadmill": lambda g: "Run a treadmill level" if g["target"] == 1 else f"Run {g['target']} treadmill levels",
        }
        goals = daily["goalSets"][0]
        for i, g in enumerate(goals):
            rowH = max(84.0, btnH + 22.0)
            row = self.row(rowH, accent=COL["blue"])
            rx, ry, rw = row["x"], row["y"], row["w"]
            gtxt = labels[g["kind"]](g)
            self.label(rx + 16, ry + 6, rw - 140, 18, gtxt, COL["white"], "bold", 13, "left")
            if FIX:
                # 0.63.0: progress stays in the top-right column, the claim button sits bottom-right
                self.label(rx + rw - 12 - 106, ry + 6, 106, 18, "1 / 3", COL["cyanSoft"], "body", 12, "right")
                self.card(rx + 16, ry + 30, rw - 140, 8, COL["bgChip"], COL["bgInner"], COL["blue"], radius=4)
                self.bar(rx + 16, ry + 30, (rw - 140) / 3, 8, COL["cyan"], 4)
                self.label(rx + 16, ry + 45, 170, 16, "Reward: +$200", COL["green"], "body", 12, "left")
                self.button("ClaimDaily_" + str(i + 1), rx + rw - 12 - 106, ry + rowH - 10 - btnH, 106, btnH, "CLAIM",
                            "secondary", False, "heading", 12, 10, 0.68, radius=10)
            else:
                self.label(rx + rw - 130, ry + 6, 88, 18, "1 / 3", COL["cyanSoft"], "body", 12, "right")
                self.card(rx + 16, ry + 30, rw - 140, 8, COL["bgChip"], COL["bgInner"], COL["blue"], radius=4)
                self.bar(rx + 16, ry + 30, (rw - 140) / 3, 8, COL["cyan"], 4)
                self.label(rx + 16, ry + 45, 170, 16, "Reward: +$200", COL["green"], "body", 12, "left")
                self.button("ClaimDaily_" + str(i + 1), rx + rw - 12 - 106, ry + rowH / 2 - btnH / 2, 106, btnH, "CLAIM",
                            "secondary", False, "heading", 12, 10, 0.68, radius=10)
        reset = self.row(40, plain=True, anchor=False)
        self.label(reset["x"] + 4, reset["y"], reset["w"] * 0.55 - 4, 40, "Resets in 5h 30m", COL["muted"], "body", 12, "left")
        self.label(reset["x"] + reset["w"] * 0.55 + 4, reset["y"], reset["w"] * 0.45 - 8, 40, "New goals 00:00 UTC", COL["muted"], "body", 12, "right")
        offs = self.end_rows()
        self.pages = len(offs)
        self.finish_pages(offs)

    def leaderboard_panel(self, st):
        vw = st["w"]
        name = f"leaderboard_panel_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self.well = rect(self.panel["x"] + 14, self.panel["y"] + 58, self.panel["w"] - 28, self.panel["h"] - 70)
        self._close_raw = self.close_size(s, 36)
        self.panel_frame("LEADERBOARD", 50)
        v = self.well
        # info strip (static within the view)
        self.card(v["x"], v["y"], v["w"], 28, COL["bgCard"], COL["glassBottom"], COL["edge"], radius=8)
        self.label(v["x"] + 10, v["y"], v["w"] - 20, 28, "TOP 10 · INCOME PER SECOND", COL["cyanSoft"], "heading", 12, "left", fit=(240, 28, 12, 12, 0.68))
        footerH = 60.0
        listR = rect(v["x"], v["y"] + 34, v["w"], v["h"] - (34 + footerH + 6))
        self.start_content(listR)
        names = [
            ("xX_ManhwaKing_Xx", 1234500), ("ReaderOfTales", 987654), ("SoloStacker", 512340),
            ("PanelPirate", 250000), ("NightOwl", 123450), ("QuietCollector", 45120),
            ("Rookie", 5120), ("NewReader", 1700), ("DustRunner", 570), ("FirstTimer", 170),
        ]
        for i, (nm, inc) in enumerate(names):
            row = self.row(46, anchor=(i < 2))
            rx, ry, rw = row["x"], row["y"], row["w"]
            own = i == 0
            self.label(rx + 8, ry, 36, 46, "#" + str(i + 1), COL["cyan"] if i < 3 else COL["cyanSoft"], "heading", 13 if own else 12, "left")
            self.label(rx + 48, ry, rw - 48 - 94, 46, nm, COL["white"], "bold", 13, "left")
            self.label(rx + rw - 8 - 88, ry, 88, 46, "+" + fmt_rate(inc) + "/s", COL["green"], "bold", 13, "right")
        offs = self.end_rows(ends_only=True)
        # paste the list pages, then the fixed footer on top
        for off in offs:
            canvas = self.img.copy()
            box = (int(round(listR["x"])), int(round(listR["y"] + off)), int(round(listR["x"] + listR["w"])), int(round(listR["y"] + off + listR["h"])))
            crop = self.layer.crop(box)
            canvas.paste(crop, (int(round(listR["x"])), int(round(listR["y"]))), crop)
            d2 = ImageDraw.Draw(canvas)
            fy = v["y"] + v["h"] - footerH
            d2.rounded_rectangle([v["x"], fy, v["x"] + v["w"], fy + footerH], radius=8, fill=rgba(blend(COL["bgCard"], COL["glassBottom"])), outline=rgba(COL["cyan"], 210))
            d2.rectangle([v["x"] + 6, fy + 7, v["x"] + 10, fy + footerH - 7], fill=rgba(COL["cyan"]))
            d2.text((v["x"] + 16, fy + 5 + 7), "YOUR RANK", font=load_font("heading", 12), fill=rgba(COL["cyanSoft"]), anchor="lm")
            d2.text((v["x"] + v["w"] - 10, fy + 5 + 8), "#1", font=load_font("heading", 12), fill=rgba(COL["cyan"]), anchor="rm")
            d2.text((v["x"] + 16, fy + 27 + 8), "xX_ManhwaKing_Xx", font=load_font("bold", 13), fill=rgba(COL["white"]), anchor="lm")
            d2.text((v["x"] + v["w"] - 10, fy + 27 + 8), "+$1.2M/s", font=load_font("bold", 13), fill=rgba(COL["green"]), anchor="rm")
            suffix = "" if len(offs) == 1 else f"_s{int(off)}"
            self.save(f"{name}{suffix}.png", canvas)
        self.draw = self.dr
        self.in_content = False
        self.pages = len(offs)
        self.check_all()

    def pack_panel(self, st):
        vw = st["w"]
        name = f"pack_info_panel_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self.well = rect(self.panel["x"] + 14, self.panel["y"] + 58, self.panel["w"] - 28, self.panel["h"] - 70)
        self._close_raw = self.close_size(s, 36)
        self.panel_frame("PACK INFO", 50)
        self.start_content(self.well)
        rarity_order = self.d["rarityOrder"]
        zone_names = self.d["zoneNames"]
        for pk in self.d["packs"]:
            row = self.row(130, accent=ZONE_COLORS[int(pk["zone"]) - 1])
            rx, ry, rw = row["x"], row["y"], row["w"]
            self.label(rx + 18, ry + 8, rw - 28, 20, f"{pk['name']}  [{pk['id']}]", COL["white"], "heading", 12, "left", fit=(280, 20, 11, 8, 0.68))
            zone_line = f"Zone {pk['zone']}: {zone_names[int(pk['zone']) - 1]}  ·  Pool: {pk['cardCount']} cards"
            self.label(rx + 18, ry + 28, rw - 28, 14, zone_line, COL["cyanSoft"], "body", 12, "left")
            shape_parts = [f"{r} {pk['shape'][r]}" for r in rarity_order if pk["shape"].get(r, 0) > 0]
            shape_txt = f"Cards: {pk['cardCount']}  ·  Shape: " + "  ·  ".join(shape_parts)
            self.label(rx + 18, ry + 48, rw - 28, 34, shape_txt, COL["muted"], "body", 12, "left", wrap=True)
            odds_txt = "Odds: " + "  |  ".join(f"{r} {pk['odds'][r]}%" for r in rarity_order)
            self.label(rx + 18, ry + 84, rw - 28, 38, odds_txt, COL["cyanSoft"], "body", 12, "left", wrap=True)
        offs = self.end_rows()
        self.pages = len(offs)
        self.finish_pages(offs)

    def results_popup(self, st):
        vw = st["w"]
        name = f"hatch_results_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self.well = None
        self._close_raw = self.close_size(s, 42)
        p = self.panel
        self.panel_frame("", 58, with_close=False)
        res = self.d["results"]
        cards = res["cards"]
        # title / sub (raw px in a screen-px panel)
        title = (res["packName"] + " OPENED").upper()
        self.label(p["x"] + 16, p["y"] + 7, p["w"] - 32, 24, title, COL["white"], "heading", 13, "left",
                   fit=(280, 24, 13, 9, 0.68), static=True)
        counts = {}
        for c in cards:
            counts[c["rarity"]] = counts.get(c["rarity"], 0) + 1
        sub = f"{len(cards)} cards  ·  " + "  ·  ".join(f"{r} {counts[r]}" for r in self.d["rarityOrder"] if r in counts)
        self.label(p["x"] + 16, p["y"] + 33, p["w"] - 32, 18, sub, COL["cyanSoft"], "body", 11, "left",
                   fit=(280, 18, 11, 8, 0.52), static=True)
        grid = rect(p["x"] + 14, p["y"] + 66, p["w"] - 28, p["h"] - 124)
        resW_design = st["panelDesignW"]
        used_w = (p["w"]) if FIX else resW_design
        cols = 2 if used_w >= 600 else 1
        gap = 8.0
        cell_w = max(180.0, math.floor((used_w - 36 - 20 - 8 - gap * (cols - 1)) / cols))
        self.start_content(grid)
        cell_h = 96.0
        for i, c in enumerate(cards):
            col, r_i = i % cols, i // cols
            tx = grid["x"] + 8 + col * (cell_w + gap)
            ty = grid["y"] + 8 + r_i * (cell_h + gap)
            tile = rect(tx, ty, cell_w, 78.0)
            rar = RARITY.get(c["rarity"], COL["cyan"])
            self.card(tile["x"], tile["y"], tile["w"], tile["h"], (18, 42, 80), COL["bgChip"], rar, radius=10, width=1.4)
            self.bar(tile["x"] + 5, tile["y"] + 7, 4, 64, rar, 2)
            self.label(tile["x"] + 16, tile["y"] + 7, cell_w - 24, 40, c["name"], COL["white"], "bold", 12, "left",
                       fit=(cell_w - 30, 38, 12, 12, 0.52), wrap=True)
            inc = c["income"]
            inc_txt = f"{inc:g}"
            extra = "  ·  NEW!" if c["isNew"] else f"  ·  Rank {c['rank']}/{self.d.get('maxCardRank', 5)}"
            info = f"{c['rarity']}  ·  {c['genre']}  ·  +{inc_txt}/s{extra}"
            self.label(tile["x"] + 16, tile["y"] + 52, cell_w - 24, 24, info, rar if c["isNew"] else COL["muted"], "body", 12, "left",
                       fit=(cell_w - 30, 24, 12, 12, 0.5), wrap=True)
            # cell must not cross the grid well / panel edge
            if tile["x"] + tile["w"] > grid["x"] + grid["w"] - 4 + 0.5:
                self.issue(f"PANEL EDGE: card '{c['name'][:26]}' cell ends x {tile['x'] + tile['w']:.0f}, grid well ends x {grid['x'] + grid['w'] - 4:.0f} (cell {cell_w:.0f}px, {cols} cols)")
        self.content_h = 8 + math.ceil(len(cards) / cols) * (cell_h + gap) - gap + 8
        self.anchors = [8 + r * (cell_h + gap) for r in range(math.ceil(len(cards) / cols))]
        offs = page_offsets(self.content_h, grid["h"], self.anchors)
        self.pages = len(offs)
        rc = self._close_raw
        self.draw = self.dr
        self.button("ResClose", p["x"] + p["w"] / 2 - 70, p["y"] + p["h"] - 10 - rc, 140, rc, "OK", "primary", True,
                    "heading", 12, 9, 0.68, static=True, radius=12)
        self.finish_pages(offs)

    # ----- world billboards -----
    def board(self, bx, by, bw, bh, rows, panel_radius=8):
        self.board_rect = rect(bx, by, bw, bh)
        self.card(bx, by, bw, bh, COL["bgInner"], COL["bgInner"], COL["edge"], radius=panel_radius, width=1.3)
        mins = []
        for row in rows:
            ly = by + (row["y"] - row["h"] / 2) * bh
            lh = row["h"] * bh
            lx = bx + 0.03 * bw
            lw = 0.94 * bw
            # TextScaled, no size constraint: shrink to fit (report rendered px)
            size = max(4, int(min(lw / max(0.01, len(row["text"]) * 0.6), lh / LINE_H, 48)))
            while size > 4 and not real_ok(row["text"], row["font"], size, lw, lh, False)[0]:
                size -= 1
            self.label(lx, ly, lw, lh, row["text"], row["color"], row["font"], size, "center", static=True, max_px=size)
            mins.append((row["name"], size))
        self.notes.append(f"{self.name}: billboard text px " + ", ".join(f"{n}={s}" for n, s in mins))

    def ring_screen(self, st, sp_key):
        sp = next(x for x in self.d["speed"] if x["key"] == SPEED_ALIAS.get(sp_key, sp_key))
        vw, vh = st["w"], st["h"]
        name = f"ring_{sp_key}_{vw}x{vh}"
        self.begin(name, vw, vh)
        self.mode = "world"
        # floor + speed ring
        hz = int(vh * 0.52)
        self.draw.rectangle([0, hz, vw, vh], fill=rgba((8, 18, 34)))
        self.draw.line([0, hz, vw, hz], fill=rgba((22, 48, 84)), width=1)
        stud = 40.0
        bw, bh = 5.4 * stud, 2.3 * stud
        bx = (vw - bw) / 2
        by = max(TOP_BAR + 6, vh * 0.30 - bh / 2)
        ring_label = sp["ring"]
        self.board(bx, by, bw, bh, [
            {"name": "Title", "y": 0.19, "h": 0.30, "text": ring_label["title"], "font": "heading", "color": COL["text"]},
            {"name": "Info", "y": 0.47, "h": 0.24, "text": ring_label["info"], "font": "semi", "color": COL["cyan"]},
            {"name": "Hint", "y": 0.77, "h": 0.16, "text": ring_label["hint"], "font": "semi", "color": COL["muted"]},
        ])
        ry = hz + (vh - hz) * 0.55
        rx = vw / 2
        rr = min(46.0, (vh - hz) * 0.34)
        self.draw.ellipse([rx - rr, ry - rr * 0.32, rx + rr, ry + rr * 0.32], outline=rgba(COL["cyan"], 230), width=3)
        self.draw.ellipse([rx - rr * 0.7, ry - rr * 0.22, rx + rr * 0.7, ry + rr * 0.22], outline=rgba(COL["blue"], 140), width=1)
        self.pages = 1
        self.save(f"{name}.png", self.img)
        self.check_all()

    def treadmill_prompt(self, st, key, level, info_text, progress=0.0, show_bar=False):
        vw, vh = st["w"], st["h"]
        name = f"treadmill_prompt_{key}_{vw}x{vh}"
        self.begin(name, vw, vh)
        self.mode = "world"
        hz = int(vh * 0.56)
        self.draw.rectangle([0, hz, vw, vh], fill=rgba((8, 18, 34)))
        self.draw.line([0, hz, vw, hz], fill=rgba((22, 48, 84)), width=1)
        stud = 40.0
        bw, bh = 6.2 * stud, 2.3 * stud
        bx = (vw - bw) / 2
        by = max(TOP_BAR + 6, vh * 0.30 - bh / 2)
        rows = [
            {"name": "Title", "y": 0.19, "h": 0.34, "text": f"TREADMILL  LV {level}", "font": "heading", "color": COL["text"]},
            {"name": "Info", "y": 0.47, "h": 0.24, "text": info_text, "font": "semi", "color": COL["cyan"]},
        ]
        self.board(bx, by, bw, bh, rows, panel_radius=10)
        if show_bar:
            bar = rect(bx + 0.06 * bw, by + 0.79 * bh - 0.1 * bh, 0.88 * bw, 0.2 * bh)
            self.card(bar["x"], bar["y"], bar["w"], bar["h"], COL["bgChip"], COL["bgInner"], COL["cyan"], radius=6, width=1.0)
            self.bar(bar["x"], bar["y"], bar["w"] * max(0.0, min(1.0, progress)), bar["h"], COL["white"], 6)
            self.label(bar["x"], bar["y"], bar["w"], bar["h"], f"{int(round(progress * 100))}%", COL["white"], "heading", 12, "center", static=True)
        # deck
        dy = hz + (vh - hz) * 0.42
        self.draw.rounded_rectangle([vw / 2 - 110, dy, vw / 2 + 110, dy + 26], radius=6, fill=rgba((18, 44, 78)), outline=rgba(COL["cyan"], 160))
        self.pages = 1
        self.save(f"{name}.png", self.img)
        self.check_all()


def main():
    lune = os.environ.get("LUNE") or shutil.which("lune")
    if not lune:
        print("lune not found on PATH (set LUNE or add it to PATH)", file=sys.stderr)
        return 2
    proc = subprocess.run([lune, "run", str(ROOT / "dump_v63.luau")], cwd=str(DEVTOOLS), capture_output=True, text=True)
    if proc.returncode != 0:
        print("dump_v63.luau failed:\n" + proc.stderr[:2000], file=sys.stderr)
        return 2
    line = [l for l in proc.stdout.splitlines() if l.strip().startswith("{")][-1]
    data = json.loads(line)
    for k, v in data.get("rarity", {}).items():
        if isinstance(v, list) and len(v) == 3:
            RARITY[k] = tuple(v)
    data["maxCardRank"] = data.get("maxCardRank", 5)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    # clean old renders so the folder always matches this run
    for f in OUT_DIR.glob("*.png"):
        f.unlink()
    r = R(data)

    # 1. top bar with a growing coin count
    for st in r.screens:
        r.topbar_screen(st, "1480", 1480, speed="124", card_inc=94, helper_inc=30)
        r.topbar_screen(st, "999999", 999999, speed="124", card_inc=1240, helper_inc=300)
        r.topbar_screen(st, "1234567", 1234567, speed="124", card_inc=1240, helper_inc=300)

    # 2. Speed ring billboard and its upgrade label
    for st in r.screens:
        for key in ("lv0", "lv2", "lv24", "max", "sixdigit"):
            r.ring_screen(st, key)

    # 3. treadmill prompt
    for st in r.screens:
        r.treadmill_prompt(st, "own", 0, "HOLD E TO TRAIN")
        r.treadmill_prompt(st, "next6", 12, "NEXT $123.5K  +895 SPEED")
        r.treadmill_prompt(st, "training", 3, "TRAINING  +0 SPEED/s", progress=0.64, show_bar=True)

    # 4. Speed (treadmill) panel
    for st in r.screens:
        for key in ("lv0", "lv9", "sixdigit"):
            r.speed_panel(st, key)

    # 5. TRAILS panel: all five prices, 999,999 coins, six-digit cost
    for st in r.screens:
        r.trails_panel(st, "rich")

    # 6. SUMMON panel: three prices, normal balance and owned/active timers
    for st in r.screens:
        r.summons_panel(st, "normal")
        r.summons_panel(st, "owned")

    # 7. DAILY panel
    for st in r.screens:
        r.daily_panel(st)

    # 8. leaderboard rows
    for st in r.screens:
        r.leaderboard_panel(st)

    # 9. PACK INFO panel (HATCH / pack info)
    for st in r.screens:
        r.pack_panel(st)

    # 10. HATCH results popup
    for st in r.screens:
        r.results_popup(st)

    report = []
    report.append(REPORT_TITLE if FIX else f"0.63.0 Cost Label Layout Check (layout {'0.62.0 before'})")
    report.append(f"viewports: 640x360, 844x390, 1080x1920; renders: {len(r.files)}")
    report.append(f"layout faults: {len(r.issues)}")
    for i in r.issues:
        report.append("  FAULT " + i)
    if r.spills:
        report.append(f"label-box squeezes at the 12 px floor (not a visible fault on their own): {len(r.spills)}")
        for s in r.spills:
            report.append("  squeeze " + s)
    if r.notes:
        report.append("notes:")
        for n in r.notes:
            report.append("  " + n)
    (OUT_DIR / "report.txt").write_text("\n".join(report) + "\n", encoding="utf-8")
    print("\n".join(l for l in report if not l.startswith("  squeeze")))
    if r.spills:
        print(f"({len(r.spills)} label-box squeezes listed in report.txt)")
    return 0 if not r.issues else 1


if __name__ == "__main__":
    sys.exit(main())
