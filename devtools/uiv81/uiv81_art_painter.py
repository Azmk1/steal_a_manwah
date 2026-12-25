#!/usr/bin/env python3
"""uiv81_art_painter.py - real 9-slice compositing and the Panel painter with text tracking.

Part of the V81 panel art pass. Every frame and icon drawn on a panel comes from the saved PNG
files in assets/ui_v81/ (see blit9 / blit_icon), never from hand-drawn shapes.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from uiv81_art_core import ASSET_DIR, ASSET_NOMINAL, C, FONT_DIR, H, SS, TOKENS, W, font, hexrgb, rgba, vgrad  # noqa: E402

# ---------------------------------------------------------------- asset loading + real 9-slice compositing
_cache: dict[str, Image.Image] = {}


def asset(name: str) -> Image.Image:
    if name not in _cache:
        _cache[name] = Image.open(ASSET_DIR / (name + ".png")).convert("RGBA")
    return _cache[name]


def tint(img: Image.Image, color: str, alpha: float = 1.0) -> Image.Image:
    """Recolour a white icon by multiplying RGB (like Roblox ImageColor3)."""
    r, g, b = hexrgb(color)
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            pr, pg, pb, pa = px[x, y]
            if pa:
                px[x, y] = (int(pr * r / 255), int(pg * g / 255), int(pb * b / 255), int(pa * alpha))
    return out


def blit9(canvas: Image.Image, name: str, x: float, y: float, w: float, h: float) -> None:
    """Paste a 9-slice asset at design coords (x, y, w, h). Assets are drawn at SS scale, so
    every canvas pixel here maps 1:1 to one asset pixel: corners stay crisp."""
    src = asset(name)
    sw, sh = src.size
    s_nom = ASSET_NOMINAL[name][2]
    s = s_nom * SS
    cx, cy, cw, ch = int(round(x * SS)), int(round(y * SS)), int(round(w * SS)), int(round(h * SS))
    if cw <= 0 or ch <= 0:
        return
    sx, sy = min(s, sw // 2), min(s, sh // 2)
    # Source columns / rows.
    xs = [(0, sx), (sx, sw - sx), (sw - sx, sw)]
    ys = [(0, sy), (sy, sh - sy), (sh - sy, sh)]
    dxs = [(cx, cx + sx), (cx + sx, cx + cw - sx), (cx + cw - sx, cx + cw)]
    dys = [(cy, cy + sy), (cy + sy, cy + ch - sy), (cy + ch - sy, cy + ch)]
    if cw < 2 * sx:
        # Very small target: shrink corners proportionally.
        edge_x = max(1, cw // 2)
        dxs = [(cx, cx + edge_x), (cx + edge_x, cx + cw - edge_x), (cx + cw - edge_x, cx + cw)]
    if ch < 2 * sy:
        edge_y = max(1, ch // 2)
        dys = [(cy, cy + edge_y), (cy + edge_y, cy + ch - edge_y), (cy + ch - edge_y, cy + ch)]
    for iy in range(3):
        for ix in range(3):
            sbox = (xs[ix][0], ys[iy][0], xs[ix][1], ys[iy][1])
            dbox = (dxs[ix][0], dys[iy][0], dxs[ix][1], dys[iy][1])
            dw, dh = dbox[2] - dbox[0], dbox[3] - dbox[1]
            if dw <= 0 or dh <= 0:
                continue
            part = src.crop(sbox)
            if part.size != (dw, dh):
                part = part.resize((dw, dh), Image.BILINEAR)
            canvas.alpha_composite(part, (dbox[0], dbox[1]))


def blit_icon(canvas: Image.Image, name: str, cx: float, cy: float, size: float = 20, color: str = C["cyanSoft"], alpha: float = 1.0) -> None:
    """Centre an icon on (cx, cy) at `size` design px."""
    src = tint(asset(name), color, alpha)
    px = int(round(size * SS))
    src = src.resize((px, px), Image.LANCZOS)
    canvas.alpha_composite(src, (int(round(cx * SS - px / 2)), int(round(cy * SS - px / 2))))


# ---------------------------------------------------------------- panel painter with text tracking
class Panel:
    def __init__(self, key: str, title: str):
        self.key = key
        self.title = title
        self.img = Image.new("RGBA", (W * SS, H * SS), rgba("#040e1e", 1.0))
        self.draw = ImageDraw.Draw(self.img)
        self.texts: list[dict] = []
        self.images: list[dict] = []
        self.buttons: list[dict] = []

    # -- text -------------------------------------------------------
    def text(self, x, y, s, size=13, weight="md", color=C["text"], alpha=1.0, anchor="la", max_w=None, role=None) -> float:
        """Draw one line. Returns its design-px width. Records role/size for the report."""
        assert size >= TOKENS["typeMin"], f"text under 13 px: {s!r} at {size}"
        f = font(weight, size)
        wpx = f.getlength(s) / SS
        if max_w is not None:
            assert wpx <= max_w + 0.6, f"text overflows box ({wpx:.1f} > {max_w:.1f}): {s!r}"
        self.draw.text((int(round(x * SS)), int(round(y * SS))), s, font=f, fill=rgba(color, alpha), anchor=anchor)
        self.texts.append({"role": role or ("title" if size == 18 else "body" if size == 15 else "label"), "size": size, "text": s, "w": round(wpx, 1)})
        return wpx

    def wrap_lines(self, s, size, weight, max_w, max_lines=2) -> list[str]:
        f = font(weight, size)
        words = s.split(" ")
        lines, cur = [], ""
        for wd in words:
            trial = (cur + " " + wd).strip()
            if f.getlength(trial) / SS <= max_w or not cur:
                cur = trial
            else:
                lines.append(cur)
                cur = wd
        if cur:
            lines.append(cur)
        assert len(lines) <= max_lines, f"text needs {len(lines)} lines (max {max_lines}): {s!r}"
        return lines

    def wrap(self, x, y, s, size, weight, color, max_w, line_h=1.34, alpha=1.0) -> float:
        f = font(weight, size)
        words = s.split(" ")
        lines, cur = [], ""
        for wd in words:
            trial = (cur + " " + wd).strip()
            if f.getlength(trial) / SS <= max_w or not cur:
                cur = trial
            else:
                lines.append(cur)
                cur = wd
        if cur:
            lines.append(cur)
        yy = y
        for ln in lines:
            self.text(x, yy, ln, size, weight, color, alpha, max_w=max_w)
            yy += size * line_h
        return yy

    # -- art --------------------------------------------------------
    def frame(self, name, x, y, w, h, sliced=True) -> None:
        blit9(self.img, name, x, y, w, h)
        if sliced:
            self.images.append({"name": name, "kind": "9slice", "w": w, "h": h, "ratio": None})
        self.draw = ImageDraw.Draw(self.img)

    def icon(self, name, cx, cy, size=20, color=C["cyanSoft"], alpha=1.0) -> None:
        blit_icon(self.img, name, cx, cy, size, color, alpha)
        self.images.append({"name": name, "kind": "icon", "w": size, "h": size, "ratio": 1.0})
        self.draw = ImageDraw.Draw(self.img)

    def button(self, kind, x, y, w, h, label, icon=None, size=15, color=None, icon_color=None) -> None:
        blit9(self.img, kind, x, y, w, h)
        self.images.append({"name": kind, "kind": "9slice", "w": w, "h": h, "ratio": None})
        self.draw = ImageDraw.Draw(self.img)
        self.buttons.append({"kind": kind, "label": label, "w": w, "h": h})
        tc = color or (C["white"] if kind.startswith("button_primary") else C["textHi"] if "secondary" in kind else C["disabled"])
        if icon:
            tw = self.draw.textlength(label, font=font("sb", size)) / SS
            total = 20 + 8 + tw
            ix = x + (w - total) / 2 + 10
            self.icon(icon, ix, y + h / 2, 18, icon_color or tc)
            self.text(ix + 18, y + h / 2, label, size, "sb", tc, anchor="lm", role="label")
        else:
            self.text(x + w / 2, y + h / 2, label, size, "sb", tc, anchor="mm", role="label")

    def finish(self) -> Image.Image:
        return self.img.resize((W, H), Image.LANCZOS)

    # -- shared panel chrome ---------------------------------------
    def chrome(self, icon_name: str, title: str, subtitle: str) -> float:
        """Backdrop + panel frame + header band + close button. Returns content top y."""
        # Backdrop: deep navy with a soft vignette and a faint diagonal sheen.
        bg = Image.new("RGBA", (W * SS, H * SS), rgba("#040e1e", 1.0))
        top = vgrad(W * SS, H * SS, "#071a36", 1.0, "#030b18", 1.0)
        bg.alpha_composite(top)
        glow = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.ellipse([-120 * SS, -160 * SS, 300 * SS, 260 * SS], fill=rgba(C["blue"], 0.10))
        gd.ellipse([180 * SS, 420 * SS, 520 * SS, 900 * SS], fill=rgba(C["cyan"], 0.06))
        glow = glow.filter(ImageFilter.GaussianBlur(60 * SS))
        bg.alpha_composite(glow)
        self.img = bg
        self.draw = ImageDraw.Draw(self.img)
        x, y, w, h = TOKENS["panelX"], TOKENS["panelY"], TOKENS["panelW"], TOKENS["panelH"]
        # Soft outer bloom behind the panel.
        bloom = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
        bd = ImageDraw.Draw(bloom)
        bd.rounded_rectangle([(x - 2) * SS, (y - 2) * SS, (x + w + 2) * SS, (y + h + 2) * SS], radius=(TOKENS["radiusPanel"] + 2) * SS, outline=rgba(C["cyan"], 0.20), width=6 * SS)
        bloom = bloom.filter(ImageFilter.GaussianBlur(5 * SS))
        self.img.alpha_composite(bloom)
        self.frame("panel_frame", x, y, w, h)
        self.frame("panel_header", x, y, w, TOKENS["headerHeight"])
        # Header icon tile.
        tile = TOKENS["iconTile"]
        tx, ty = x + TOKENS["panelPad"], y + (TOKENS["headerHeight"] - tile) / 2
        self.frame("chip", tx, ty, tile, tile)
        self.icon(icon_name, tx + tile / 2, ty + tile / 2, 20, C["cyanSoft"])
        self.text(tx + tile + 10, y + 18, title, 18, "sb", C["textHi"], role="title")
        self.text(tx + tile + 10, y + 39, subtitle, 13, "md", C["muted"], role="hint")
        # Close button (44 x 44 tap target).
        cx, cy = x + w - TOKENS["panelPad"] - 44, y + (TOKENS["headerHeight"] - 44) / 2
        self.frame("button_secondary", cx, cy, 44, 44)
        self.icon("close", cx + 22, cy + 22, 18, C["textHi"])
        # Scrollbar hint on the panel's right edge.
        self.frame("scrollbar_thumb", x + w - 8, y + TOKENS["headerHeight"] + 16, 4, 84)
        return y + TOKENS["headerHeight"] + 14

    def section(self, y: float, title: str, right: str | None = None, right_color=C["muted"]) -> float:
        x = TOKENS["panelX"] + TOKENS["panelPad"]
        self.text(x, y, title, 13, "sb", C["cyanSoft"], role="label")
        if right:
            self.text(TOKENS["panelX"] + TOKENS["panelW"] - TOKENS["panelPad"], y, right, 13, "md", right_color, anchor="ra", role="hint")
        return y + 22


def add_row(p: Panel, y: float, state: str, icon_name: str, title: str, sub: str, right: str | None = None, right_color=C["cyanSoft"], chip: str | None = None, locked_icon: bool = False, pitch: float = 68) -> float:
    """One scroll-list row: normal, selected or locked. Default pitch 68 (60 tall row + 8 gap)."""
    x = TOKENS["panelX"] + TOKENS["panelPad"]
    w = TOKENS["panelW"] - TOKENS["panelPad"] * 2 - 6
    h = pitch - 8
    asset_name = {"normal": "list_item", "selected": "list_item_selected", "locked": "list_item_locked"}[state]
    p.frame(asset_name, x, y, w, h)
    if state == "selected":
        p.frame("accent_bar", x + 4, y + 8, 4, h - 16)
    muted = state == "locked"
    # Icon tile.
    tsize = 36
    tx, ty = x + 12, y + (h - tsize) / 2
    if state == "selected":
        p.frame("button_primary_pressed", tx, ty, tsize, tsize)
        p.icon(icon_name, tx + tsize / 2, ty + tsize / 2, 20, C["cyanSoft"])
    else:
        p.frame("chip", tx, ty, tsize, tsize)
        p.icon(icon_name, tx + tsize / 2, ty + tsize / 2, 20, C["dim"] if muted else C["cyanSoft"], 0.9 if muted else 1.0)
    text_x = tx + tsize + 10
    title_c = C["disabled"] if muted else (C["white"] if state == "selected" else C["textHi"])
    sub_c = C["disabled"] if muted else C["muted"]
    rw = 0
    if chip:
        chip_w = p.draw.textlength(chip, font=font("sb", 13)) / SS + 16
        p.frame("chip", x + w - 12 - chip_w, y + 8, chip_w, 22)
        p.text(x + w - 12 - chip_w / 2, y + 19, chip, 13, "sb", C["cyanSoft"], anchor="mm", role="label")
        rw = chip_w + 12
    elif right:
        rw = p.draw.textlength(right, font=font("sb", 13)) / SS + 22
        p.text(x + w - 12, y + h / 2, right, 13, "sb", right_color, anchor="rm", role="label")
    if locked_icon:
        p.icon("lock", x + w - 22, y + h / 2, 18, C["disabled"])
        rw = max(rw, 30)
    elif state != "locked" and not chip and right is None:
        p.icon("chevron", x + w - 20, y + h / 2, 16, C["dim"])
        rw = max(rw, 28)
    max_w = w - (text_x - x) - rw - 12
    lines = p.wrap_lines(title, 15, "sb", max_w, max_lines=2)
    if len(lines) == 1:
        p.text(text_x, y + h / 2 - 16, lines[0], 15, "sb", title_c, max_w=max_w, role="body")
        p.text(text_x, y + h / 2 + 4, sub, 13, "md", sub_c, max_w=w - (text_x - x) - 8, role="hint")
    elif h >= 60:
        p.text(text_x, y + 8, lines[0], 15, "sb", title_c, max_w=max_w, role="body")
        p.text(text_x, y + 25, lines[1], 15, "sb", title_c, max_w=max_w, role="body")
        p.text(text_x, y + 43, sub, 13, "md", sub_c, max_w=w - (text_x - x) - 8, role="hint")
    else:
        p.text(text_x, y + 4, lines[0], 15, "sb", title_c, max_w=max_w, role="body")
        p.text(text_x, y + 20, lines[1], 15, "sb", title_c, max_w=max_w, role="body")
        p.text(text_x, y + 37, sub, 13, "md", sub_c, max_w=w - (text_x - x) - 8, role="hint")
    return y + pitch


def add_empty(p: Panel, y: float, icon_name: str, title: str, hint: str, h: float = 118, tag: str = "Empty state") -> float:
    """Empty-state well: dashed-look navy well with an icon, a title and a wrapped hint."""
    x = TOKENS["panelX"] + TOKENS["panelPad"]
    w = TOKENS["panelW"] - TOKENS["panelPad"] * 2 - 6
    p.frame("empty_well", x, y, w, h)
    # Tiny "Empty state" state tag (design annotation, 13 px).
    tw = p.draw.textlength(tag, font=font("sb", 13)) / SS + 16
    p.frame("chip", x + w - tw - 10, y + 10, tw, 22)
    p.text(x + w - tw / 2 - 10, y + 21, tag, 13, "sb", C["cyanSoft"], anchor="mm", role="label")
    tile = 40
    tx, ty = x + 16, y + (h - tile) / 2
    p.frame("chip", tx, ty, tile, tile)
    p.icon(icon_name, tx + tile / 2, ty + tile / 2, 22, C["cyanSoft"])
    tx2 = tx + tile + 12
    p.text(tx2, y + h / 2 - 30, title, 15, "sb", C["textHi"], max_w=w - 150, role="body")
    p.wrap(tx2, y + h / 2 - 12, hint, 13, "md", C["muted"], max_w=w - 150)
    return y + h


