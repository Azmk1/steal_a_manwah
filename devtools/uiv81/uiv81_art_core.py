#!/usr/bin/env python3
"""uiv81_art_core.py - tokens, glass frame builder and 9-slice frame assets for UI panel art V81.

Part of the V81 panel art pass (Steal a Manhwa Pack 0.81.0). Design and image art only.
No Place1.rbxl access, no publish, no 3D parts. Used by devtools/uiv81/make_uiv81_art.py.
Palette (locked): navy glass #051428 -> #0a1932, cyan #00d4ff, blue #1e90ff.
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
ASSET_DIR = REPO / "assets" / "ui_v81"
PROMO = REPO / "promo" / "uip_art_v81"
FONT_DIR = REPO / "promo" / "uitxt_v80" / "fonts"

SS = 2  # design px -> asset/canvas px
W, H = 390, 844
VERSION = "0.81.0"
MAX_ASSET_BYTES = 60 * 1024

# ---------------------------------------------------------------- tokens (mirrored in GuiTheme.ArtTokens)
C = {
    "glassDeep": "#051428",
    "glassMid": "#0a1932",
    "cardTop": "#0e2240",
    "cardBottom": "#07182f",
    "well": "#04101f",
    "line": "#1d3a63",
    "cyan": "#00d4ff",
    "cyanSoft": "#78e2ff",
    "blue": "#1e90ff",
    "blueDeep": "#0c3e8c",
    "purple": "#a855f7",
    "gold": "#ffc95c",
    "green": "#54e6a0",
    "red": "#ff465a",
    "textHi": "#f0f8ff",
    "text": "#dbe9fb",
    "muted": "#9db4d4",
    "dim": "#546e96",
    "disabled": "#8c9cb8",
    "disabledTop": "#18243a",
    "disabledBottom": "#0c1426",
    "white": "#ffffff",
}

TOKENS = {
    "radiusPanel": 16,
    "radiusCard": 12,
    "radiusButton": 10,
    "radiusChip": 8,
    "radiusWell": 12,
    "radiusToggle": 14,
    "borderPanel": 1.5,
    "borderCard": 1.0,
    "borderButton": 1.5,
    "borderHairline": 1.5,
    "borderInnerHighlight": 1.0,
    "glowWidth": 8,
    "glowAlpha": 0.12,
    "topHighlightAlpha": 0.30,
    "spacing": [4, 8, 12, 16, 20, 24],
    "panelPad": 16,
    "rowGap": 8,
    "sectionGap": 16,
    "headerHeight": 60,
    "rowHeight": 68,
    "rowPadX": 12,
    "buttonHeight": 48,
    "tapMin": 44,
    "slicePanel": 16,
    "sliceCard": 12,
    "sliceButton": 10,
    "sliceChip": 8,
    "sliceBar": 6,
    "sliceToggle": 14,
    "iconGrid": 24,
    "iconStroke": 2,
    "iconDisplay": 20,
    "iconTile": 36,
    "accentWidth": 3,
    "typeDisplay": 30,
    "typeTitle": 18,
    "typeBody": 15,
    "typeLabel": 13,
    "typeHint": 13,
    "typeMin": 13,
    "panelX": 12,
    "panelY": 44,
    "panelW": 366,
    "panelH": 696,
}


def hexrgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgba(h: str, a: float = 1.0) -> tuple[int, int, int, int]:
    r, g, b = hexrgb(h)
    return r, g, b, int(max(0, min(255, round(a * 255))))


def mix(a: str, b: str, t: float) -> str:
    ar, ag, ab = hexrgb(a)
    br, bg, bb = hexrgb(b)
    return "#%02x%02x%02x" % (
        round(ar + (br - ar) * t),
        round(ag + (bg - ag) * t),
        round(ab + (bb - ab) * t),
    )


def font(weight: str, size: float) -> ImageFont.FreeTypeFont:
    name = "Montserrat-SemiBold.ttf" if weight == "sb" else "Montserrat-Medium.ttf"
    return ImageFont.truetype(str(FONT_DIR / name), int(round(size * SS)))


def rounded_mask(w: int, h: int, radius: float, corners=None) -> Image.Image:
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    if corners is None:
        d.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=255)
    else:
        d.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=255, corners=corners)
    return m


def vgrad(w: int, h: int, top: str, top_a: float, bottom: str, bottom_a: float) -> Image.Image:
    img = Image.new("RGBA", (w, h))
    for y in range(h):
        t = y / max(1, h - 1)
        c = mix(top, bottom, t)
        a = top_a + (bottom_a - top_a) * t
        img.paste(Image.new("RGBA", (w, 1), rgba(c, a)), (0, y))
    return img


def hgrad(w: int, h: int, left: str, right: str, a: float = 1.0) -> Image.Image:
    img = Image.new("RGBA", (w, h))
    for x in range(w):
        t = x / max(1, w - 1)
        img.paste(Image.new("RGBA", (1, h), rgba(mix(left, right, t), a)), (x, 0))
    return img


def glass(
    w: int,
    h: int,
    radius: float,
    fill_top: str = C["cardTop"],
    fill_bottom: str = C["cardBottom"],
    top_a: float = 1.0,
    bottom_a: float = 1.0,
    border: str = C["cyan"],
    border_a: float = 0.40,
    border_w: float = 1.5,
    hi_a: float = TOKENS["topHighlightAlpha"],
    glow_a: float = TOKENS["glowAlpha"],
    glow_w: float = TOKENS["glowWidth"],
    corners=None,
    shadow_a: float = 0.28,
) -> Image.Image:
    """One rounded glass plate: fill gradient, inner cyan glow, top highlight, hairline border."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    mask = rounded_mask(w, h, radius, corners)
    img.paste(vgrad(w, h, fill_top, top_a, fill_bottom, bottom_a), (0, 0), mask)
    empty = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # Inner cyan glow along the rim.
    if glow_a > 0 and glow_w > 0:
        ring = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        rd = ImageDraw.Draw(ring)
        rd.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, outline=rgba(C["cyan"], glow_a), width=max(2, int(round(glow_w * SS))), corners=corners)
        ring = ring.filter(ImageFilter.GaussianBlur(glow_w * SS * 0.45))
        img.alpha_composite(Image.composite(ring, empty, mask))
    # Bottom inner shadow.
    if shadow_a > 0:
        sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        shd = ImageDraw.Draw(sh)
        shd.rounded_rectangle([1, 1, w - 2, h - 2], radius=max(0, radius - 1), outline=rgba("#000000", shadow_a), width=3, corners=corners)
        sh = sh.filter(ImageFilter.GaussianBlur(SS * 2.2))
        sh = Image.composite(sh, empty, mask)
        img.alpha_composite(sh)
    # Inner top-left highlight.
    if hi_a > 0:
        hi = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        hd = ImageDraw.Draw(hi)
        inset = border_w * SS
        hd.rounded_rectangle([inset, inset, w - 1 - inset, h - 1 - inset], radius=max(0, radius - inset), outline=rgba(C["cyanSoft"], hi_a), width=max(1, int(round(border_w * SS))), corners=corners)
        # Keep only the top half so the highlight reads as light from above.
        fade = Image.new("L", (w, h), 0)
        fd = ImageDraw.Draw(fade)
        for y in range(h):
            fd.line([(0, y), (w, y)], fill=int(255 * max(0.0, 1.0 - y / (h * 0.55))))
        hi.putalpha(Image.composite(hi.getchannel("A"), Image.new("L", (w, h), 0), fade))
        img.alpha_composite(Image.composite(hi, empty, mask))
    # Hairline border.
    if border_a > 0 and border_w > 0:
        bd = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        bdd = ImageDraw.Draw(bd)
        bdd.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, outline=rgba(border, border_a), width=max(1, int(round(border_w * SS))), corners=corners)
        img.alpha_composite(Image.composite(bd, empty, mask))
    return img


# ---------------------------------------------------------------- asset builders (9-slice frames)
ASSET_NOMINAL: dict[str, tuple[int, int, int]] = {}  # name -> (w, h, slice nominal)


def save_asset(img: Image.Image, name: str, nominal: tuple[int, int, int] | None = None) -> None:
    path = ASSET_DIR / (name + ".png")
    img.save(path, "PNG", optimize=True)
    if nominal is not None:
        ASSET_NOMINAL[name] = nominal
    size = path.stat().st_size
    assert size < MAX_ASSET_BYTES, f"{name}.png is {size} bytes (limit {MAX_ASSET_BYTES})"


def a(v: float) -> int:
    return int(round(v * SS))


def build_slices() -> None:
    # Panel frame: 64x64 nominal, slice 16.
    w, h, s = 64 * SS, 64 * SS, TOKENS["slicePanel"]
    img = glass(w, h, a(TOKENS["radiusPanel"]), "#0d2142", "#061630", 0.96, 0.97, C["cyan"], 0.46, TOKENS["borderPanel"], 0.34, 0.14, 9, None, 0.34)
    save_asset(img, "panel_frame", (64, 64, s))

    # Panel header: top corners rounded, bottom square. 64x40 nominal, slice x 16 / y 12.
    w, h = 64 * SS, 40 * SS
    img = glass(w, h, a(TOKENS["radiusPanel"]), "#13325f", "#0a1d3a", 0.96, 0.96, C["cyan"], 0.0, 0.0, 0.0, 0.10, 6, (True, True, False, False), 0.0)
    d = ImageDraw.Draw(img)
    d.line([(a(14), h - a(1.5)), (w - a(14), h - a(1.5))], fill=rgba(C["cyan"], 0.55), width=max(1, a(1.5)))
    save_asset(img, "panel_header", (64, 40, 16))

    # List item: normal / selected / locked. 40x40 nominal, slice 12.
    w, h = 40 * SS, 40 * SS
    save_asset(glass(w, h, a(TOKENS["radiusCard"]), "#0e2240", "#081a36", 0.94, 0.94, C["cyan"], 0.20, TOKENS["borderCard"], 0.22, 0.07, 5, None, 0.25), "list_item", (40, 40, 12))
    save_asset(glass(w, h, a(TOKENS["radiusCard"]), "#17416f", "#0b2a56", 0.97, 0.97, C["cyan"], 0.88, 1.5, 0.42, 0.20, 7, None, 0.28), "list_item_selected", (40, 40, 12))
    save_asset(glass(w, h, a(TOKENS["radiusCard"]), "#111d31", "#0a1424", 0.92, 0.94, C["dim"], 0.32, TOKENS["borderCard"], 0.12, 0.0, 0, None, 0.2), "list_item_locked", (40, 40, 12))

    # Buttons. 40x40 nominal, slice 10.
    w, h = 40 * SS, 40 * SS
    save_asset(glass(w, h, a(TOKENS["radiusButton"]), "#1a62c4", "#0d4aa2", 1.0, 1.0, C["cyanSoft"], 0.62, 1.5, 0.30, 0.14, 6, None, 0.30), "button_primary", (40, 40, 10))
    save_asset(glass(w, h, a(TOKENS["radiusButton"]), "#0d4aa2", "#0a3a80", 1.0, 1.0, C["cyan"], 0.55, 1.5, 0.12, 0.10, 5, None, 0.36), "button_primary_pressed", (40, 40, 10))
    save_asset(glass(w, h, a(TOKENS["radiusButton"]), "#0f2646", "#07182f", 0.96, 0.96, C["cyan"], 0.46, 1.5, 0.22, 0.10, 6, None, 0.26), "button_secondary", (40, 40, 10))
    save_asset(glass(w, h, a(TOKENS["radiusButton"]), "#18406f", "#0a2748", 0.98, 0.98, C["cyan"], 0.85, 1.5, 0.24, 0.16, 6, None, 0.3), "button_secondary_pressed", (40, 40, 10))
    save_asset(glass(w, h, a(TOKENS["radiusButton"]), C["disabledTop"], C["disabledBottom"], 0.95, 0.95, C["dim"], 0.30, 1.0, 0.08, 0.0, 0, None, 0.18), "button_disabled", (40, 40, 10))

    # Tabs. 40x36 nominal, slice 10/10.
    w, h = 40 * SS, 36 * SS
    save_asset(glass(w, h, a(TOKENS["radiusButton"]), "#0a1830", "#061226", 0.94, 0.94, C["blue"], 0.34, 1.0, 0.12, 0.0, 0, None, 0.2), "tab_normal", (40, 36, 10))
    save_asset(glass(w, h, a(TOKENS["radiusButton"]), "#17416f", "#0b2a56", 0.98, 0.98, C["cyan"], 0.86, 1.5, 0.34, 0.18, 6, None, 0.26), "tab_active", (40, 36, 10))

    # Inner well (stat boxes and scroll wells). 32x32 nominal, slice 10.
    w, h = 32 * SS, 32 * SS
    save_asset(glass(w, h, a(TOKENS["radiusWell"]), C["well"], "#061529", 0.90, 0.92, C["line"], 0.9, 1.0, 0.10, 0.0, 0, None, 0.30), "inset_well", (32, 32, 10))
    save_asset(glass(w, h, a(TOKENS["radiusWell"]), "#07162b", "#061226", 0.82, 0.86, C["blue"], 0.34, 1.0, 0.10, 0.08, 7, None, 0.18), "empty_well", (32, 32, 10))

    # Chip / tag. 24x24 nominal, slice 8.
    w, h = 24 * SS, 24 * SS
    save_asset(glass(w, h, a(TOKENS["radiusChip"]), "#0e2c50", "#0a2140", 0.96, 0.96, C["cyan"], 0.42, 1.0, 0.16, 0.0, 0, None, 0.14), "chip", (24, 24, 8))

    # Progress bar track + fill. 24x12 nominal, slice 6.
    w, h = 24 * SS, 12 * SS
    save_asset(glass(w, h, 6 * SS, C["well"], C["well"], 0.95, 0.95, C["line"], 0.9, 1.0, 0.06, 0.0, 0, None, 0.2), "bar_track", (24, 12, 6))
    fill = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    grad = hgrad(w, h, C["cyan"], C["blue"], 1.0)
    fill.paste(grad, (0, 0), rounded_mask(w, h, 6 * SS))
    fd = ImageDraw.Draw(fill)
    fd.rounded_rectangle([0, 0, w - 1, h - 1], radius=6 * SS, outline=rgba(C["cyanSoft"], 0.5), width=1)
    save_asset(fill, "bar_fill", (24, 12, 6))

    # Toggles. 48x28 nominal, slice 14.
    w, h = 48 * SS, 28 * SS
    r = TOKENS["radiusToggle"] * SS
    off = glass(w, h, r, "#0b1930", "#081426", 0.96, 0.96, C["dim"], 0.55, 1.0, 0.10, 0.0, 0, None, 0.24)
    od = ImageDraw.Draw(off)
    od.ellipse([a(4), a(4), a(24), a(24)], fill=rgba(C["disabled"], 1.0), outline=rgba(C["dim"], 0.9), width=a(1))
    save_asset(off, "toggle_off", (48, 28, 14))
    on = glass(w, h, r, "#1a62c4", "#0c3e8c", 1.0, 1.0, C["cyan"], 0.80, 1.5, 0.26, 0.16, 6, None, 0.28)
    ond = ImageDraw.Draw(on)
    ond.ellipse([a(24), a(4), a(44), a(24)], fill=rgba(C["textHi"], 1.0), outline=rgba(C["cyanSoft"], 0.9), width=a(1))
    save_asset(on, "toggle_on", (48, 28, 14))

    # Accent bar (selected row marker). 12x24 nominal, slice 4.
    w, h = 12 * SS, 24 * SS
    bar = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    g = vgrad(w, h, C["cyan"], 1.0, C["blue"], 1.0)
    bar.paste(g, (0, 0), rounded_mask(w, h, 4 * SS))
    save_asset(bar, "accent_bar", (12, 24, 4))

    # Scrollbar thumb. 12x24 nominal, slice 6.
    w, h = 12 * SS, 24 * SS
    sb = glass(w, h, 6 * SS, C["cyan"], C["blue"], 0.55, 0.45, C["cyan"], 0.30, 1.0, 0.18, 0.0, 0, None, 0.0)
    save_asset(sb, "scrollbar_thumb", (12, 24, 6))


