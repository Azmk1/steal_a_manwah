#!/usr/bin/env python3
"""make_uiv81_art.py - UI panel art pass V81 for Steal a Manhwa Pack (0.81.0).

DESIGN AND IMAGE ART ONLY. Does not read or write Place1.rbxl and does not publish.
No 3D parts. Zero Roblox instances created here.

What it does:
  1. Draws the 9-slice PNG frames and the icon set into assets/ui_v81/ (each under 60 KB).
  2. Renders six 390x844 panels from those asset files (real 9-slice compositing, not
     hand-drawn screens): Units, Shop and packs, Rebirth, Settings, Daily goals, Leaderboard.
     Every panel shows a header, a scroll list item, a selected state, a locked state and an
     empty state. Manhwa titles are plain text only.
  3. Renders the reference sheet (all panels, palette, numbers, icon style) and contact sheet
     into promo/uip_art_v81/, plus render_report.txt.

Modules: uiv81_art_core.py (tokens, glass frames), uiv81_art_icons.py (icon set),
uiv81_art_painter.py (9-slice compositing + Panel), uiv81_art_panels.py (six panels).

Run from repo root:  python3 devtools/uiv81/make_uiv81_art.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from uiv81_art_core import (  # noqa: E402
    ASSET_DIR,
    C,
    FONT_DIR,
    MAX_ASSET_BYTES,
    PROMO,
    SS,
    TOKENS,
    VERSION,
    build_slices,
    rgba,
    vgrad,
)
from uiv81_art_icons import ICON_NAMES, build_icons  # noqa: E402
from uiv81_art_painter import asset, blit9, tint  # noqa: E402
from uiv81_art_panels import PANEL_FILES, PANELS  # noqa: E402

# ---------------------------------------------------------------- reference sheet + contact sheet
def paste_icon(sheet: Image.Image, name: str, cx: int, cy: int, size: int, color=C["cyanSoft"]) -> None:
    ico = tint(asset(name), color).resize((size, size), Image.LANCZOS)
    sheet.alpha_composite(ico, (int(cx - size / 2), int(cy - size / 2)))


def build_reference_sheet(rendered: list[tuple[str, Image.Image]]) -> Image.Image:
    SW, SH = 1680, 1470
    sheet = Image.new("RGBA", (SW, SH), rgba("#040e1e", 1.0))
    sheet.alpha_composite(vgrad(SW, SH, "#071a36", 1.0, "#030b18", 1.0))
    d = ImageDraw.Draw(sheet)

    def f(weight, size):
        name = "Montserrat-SemiBold.ttf" if weight == "sb" else "Montserrat-Medium.ttf"
        return ImageFont.truetype(str(FONT_DIR / name), size)

    d.text((40, 30), "Steal a Manhwa Pack · UI panel art V81", font=f("sb", 34), fill=rgba(C["textHi"], 1))
    d.text((40, 76), "Reference sheet · version " + VERSION + " · navy glass palette · 390 × 844 design canvas · zero 3D parts · titles are plain text only", font=f("md", 16), fill=rgba(C["muted"], 1))

    # Six panels across.
    tw, th = 244, 528
    px0, py0, pgap = 40, 116, 16
    for i, (key, img) in enumerate(rendered):
        x = px0 + i * (tw + pgap)
        thumb = img.resize((tw, th), Image.LANCZOS)
        sheet.alpha_composite(thumb, (x, py0))
        d.rounded_rectangle([x - 1, py0 - 1, x + tw, py0 + th], radius=4, outline=rgba(C["cyan"], 0.35), width=1)
        d.text((x + 2, py0 + th + 8), key.upper(), font=f("sb", 14), fill=rgba(C["cyanSoft"], 1))

    # Palette row.
    py = py0 + th + 46
    d.text((40, py), "PALETTE", font=f("sb", 15), fill=rgba(C["cyanSoft"], 1))
    swatches = [
        ("glassDeep", "#051428", "panel deep / canvas"),
        ("glassMid", "#0a1932", "panel top / card"),
        ("cardTop", "#0e2240", "row fill"),
        ("well", "#04101f", "wells, tracks"),
        ("cyan", "#00d4ff", "edges, selection, icons"),
        ("cyanSoft", "#78e2ff", "top highlight, labels"),
        ("blue", "#1e90ff", "primary fill, pressure"),
        ("purple", "#a855f7", "rare accent only"),
        ("gold", "#ffc95c", "legendary accent only"),
        ("green", "#54e6a0", "income values only"),
        ("red", "#ff465a", "danger only"),
        ("muted", "#9db4d4", "hints, sub-labels"),
    ]
    for i, (name, hexv, role) in enumerate(swatches):
        col, row = i % 6, i // 6
        sx = 40 + col * 268
        sy = py + 26 + row * 74
        d.rounded_rectangle([sx, sy, sx + 44, sy + 44], radius=8, fill=rgba(hexv, 1.0), outline=rgba(C["cyan"], 0.35), width=1)
        d.text((sx + 54, sy + 2), name + "  " + hexv, font=f("sb", 14), fill=rgba(C["textHi"], 1))
        d.text((sx + 54, sy + 22), role, font=f("md", 13), fill=rgba(C["muted"], 1))

    # Hard numbers.
    ny = py + 26 + 2 * 74 + 14
    d.text((40, ny), "HARD NUMBERS", font=f("sb", 15), fill=rgba(C["cyanSoft"], 1))
    left = [
        ("Corner radius", "panel 16 · card / row / well 12 · button / tab 10 · chip 8 · toggle 14 px"),
        ("Border weight", "panel 1.5 px cyan 46% · selected 1.5 px cyan 88% · card 1 px cyan 20% · locked 1 px slate 32%"),
        ("Inner glow", "cyan 12% · 8 px blur inward · top highlight 1 px cyanSoft 30% fading to 55% height · bottom shadow 28%"),
        ("Spacing scale", "4 · 8 · 12 · 16 · 20 · 24 px (base 4). panel pad 16 · row gap 8 · section gap 16 · row height 68"),
        ("Tap targets", "44 px minimum (close, tabs, rows) · 48 px buttons with cost or confirm (Open, Claim, Rebirth)"),
        ("Header", "60 px tall · icon tile 36 px · title 18 px SemiBold · subtitle 13 px Medium · close 44 px"),
        ("Type scale (px)", "Display 30 · Title 18 · Body 15 · Label 13 SemiBold · Hint 13 Medium · floor 13"),
        ("Icon style", "24 px grid · 2 px stroke · round caps and joins · white PNG tinted cyanSoft, 20 px in rows, 18 px in buttons"),
    ]
    for i, (k, v) in enumerate(left):
        yy = ny + 28 + i * 34
        d.text((40, yy), k, font=f("sb", 14), fill=rgba(C["textHi"], 1))
        d.text((196, yy), v, font=f("md", 13), fill=rgba(C["muted"], 1))

    # Icon set strip.
    iy = ny + 28 + len(left) * 34 + 8
    d.text((40, iy), "ICON SET  (all in assets/ui_v81, 24 px grid, 2 px stroke)", font=f("sb", 15), fill=rgba(C["cyanSoft"], 1))
    for i, name in enumerate(ICON_NAMES):
        ix = 40 + i * 62
        d.rounded_rectangle([ix, iy + 26, ix + 44, iy + 70], radius=10, fill=rgba("#0b1d3a", 1.0), outline=rgba(C["cyan"], 0.30), width=1)
        paste_icon(sheet, name, ix + 22, iy + 48, 26, C["cyanSoft"])
        d.text((ix + 22, iy + 78), name, font=f("md", 11), fill=rgba(C["muted"], 1), anchor="ma")

    # Do and don't column on the right of the numbers block.
    dx = 1170
    d.text((dx, ny), "DO", font=f("sb", 15), fill=rgba(C["green"], 1))
    dos = [
        "Use 9-slice PNG frames from assets/ui_v81.",
        "Keep cyan for edges, selection and icons.",
        "Use blue only for primary buttons and fills.",
        "Show manhwa titles as plain text only.",
        "Keep every label at 13 px or more.",
    ]
    for i, s in enumerate(dos):
        d.text((dx, ny + 28 + i * 24), "· " + s, font=f("md", 13), fill=rgba(C["text"], 1))
    d.text((dx, ny + 160), "DON'T", font=f("sb", 15), fill=rgba(C["red"], 1))
    donts = [
        "No cover art, logos or character likeness.",
        "No paid packs, no PvP, no 3D parts.",
        "No white text on raw #1e90ff (3.2:1).",
        "No square 0-radius boxes or thick borders.",
        "No text under 13 px on the 390 canvas.",
    ]
    for i, s in enumerate(donts):
        d.text((dx, ny + 188 + i * 24), "· " + s, font=f("md", 13), fill=rgba(C["text"], 1))

    # 9-slice frames strip.
    fy = SH - 150
    d.text((40, fy), "9-SLICE FRAMES  (assets/ui_v81, 2x, slice margins in px: panel 16 · card 12 · button 10 · chip 8)", font=f("sb", 15), fill=rgba(C["cyanSoft"], 1))
    frames = ["panel_frame", "panel_header", "list_item", "list_item_selected", "list_item_locked", "button_primary", "button_secondary", "tab_active", "inset_well", "empty_well", "chip", "toggle_on", "toggle_off", "bar_fill"]
    fx = 40
    for name in frames:
        fw = 96 if name.startswith("panel") else 70
        blit9(sheet, name, fx / SS + 1, (fy + 34) / SS, fw / SS, 48 / SS)
        short = name.replace("list_item_", "item_").replace("button_", "btn_").replace("panel_", "panel_")
        d.text((fx, fy + 88), short, font=f("md", 11), fill=rgba(C["muted"], 1))
        fx += 118
    d.text((SW - 40, SH - 24), "Steal a Manhwa Pack · V81 panel art reference · generated by devtools/uiv81/make_uiv81_art.py", font=f("md", 12), fill=rgba(C["dim"], 1), anchor="ra")
    return sheet


def build_contact_sheet(rendered: list[tuple[str, Image.Image]]) -> Image.Image:
    cols, cw, ch, pad, cap = 3, 390, 844, 24, 40
    rows = (len(rendered) + cols - 1) // cols
    sw = cols * cw + (cols + 1) * pad
    sh = rows * (ch + cap) + (rows + 1) * pad
    sheet = Image.new("RGBA", (sw, sh), rgba("#040e1e", 1.0))
    d = ImageDraw.Draw(sheet)
    f = ImageFont.truetype(str(FONT_DIR / "Montserrat-SemiBold.ttf"), 18)
    titles = {
        "units": "Units",
        "shop": "Shop and packs",
        "rebirth": "Rebirth",
        "settings": "Settings",
        "daily": "Daily goals",
        "leaderboard": "Leaderboard",
    }
    for i, (key, img) in enumerate(rendered):
        col, row = i % cols, i // cols
        x = pad + col * (cw + pad)
        y = pad + row * (ch + cap + pad)
        sheet.alpha_composite(img, (x, y))
        d.rounded_rectangle([x - 1, y - 1, x + cw, y + ch], radius=4, outline=rgba(C["cyan"], 0.35), width=1)
        d.text((x + 4, y + ch + 10), "%02d  %s · 390 × 844 · V81" % (i + 1, titles[key]), font=f, fill=rgba(C["textHi"], 1))
    return sheet


# ---------------------------------------------------------------- main
def main() -> int:
    ASSET_DIR.mkdir(parents=True, exist_ok=True)
    PROMO.mkdir(parents=True, exist_ok=True)
    build_slices()
    build_icons()

    rendered: list[tuple[str, Image.Image]] = []
    report: list[str] = []
    fails = 0
    min_text = 999
    total_texts = 0
    total_images = 0
    panel_objs: list[Panel] = []
    for fn, (key, filename) in zip(PANELS, PANEL_FILES):
        p = fn()
        panel_objs.append(p)
        img = p.finish()
        img.convert("RGB").save(PROMO / filename, "PNG", optimize=True)
        rendered.append((key, img))
        # Gate: text floor, image ratios, tap targets.
        small = [t for t in p.texts if t["size"] < TOKENS["typeMin"]]
        bad_ratio = []
        for im in p.images:
            if im["kind"] == "icon":
                if not (abs(im["ratio"] - im["w"] / im["h"]) < 1e-6 and im["ratio"] > 0):
                    bad_ratio.append(im)
            else:
                if im["w"] <= 0 or im["h"] <= 0:
                    bad_ratio.append(im)
        small_tap = [b for b in p.buttons if b["w"] < 44 or b["h"] < 44]
        m = min((t["size"] for t in p.texts), default=0)
        min_text = min(min_text, m)
        total_texts += len(p.texts)
        total_images += len(p.images)
        fails += len(small) + len(bad_ratio) + len(small_tap)
        # Required states per panel.
        names = [im["name"] for im in p.images]
        states = {
            "header": "panel_header" in names,
            "list_item": "list_item" in names,
            "selected": "list_item_selected" in names,
            "locked": "list_item_locked" in names,
            "empty": "empty_well" in names,
        }
        missing = [k for k, ok in states.items() if not ok]
        fails += len(missing)
        report.append(
            "[%s] texts=%d min_px=%d images=%d buttons=%d states=%s missing=%s"
            % (key, len(p.texts), m, len(p.images), len(p.buttons), ",".join(k for k, ok in states.items() if ok), ",".join(missing) or "none")
        )
        report.append("  sizes: " + ", ".join(sorted({str(t["size"]) for t in p.texts})))

    # Image-use manifest: every image the panels draw, with its ratio (mirrored in GuiTheme.Art.Uses).
    uses: dict[str, dict] = {}
    for (key, _filename), p_obj in zip(PANEL_FILES, panel_objs):
        for im in p_obj.images:
            k = "%s|%s|%s" % (im["name"], im["kind"], im["w"])
            if k not in uses:
                uses[k] = {"panel": key, "name": im["name"], "kind": im["kind"], "w": im["w"], "h": im["h"], "ratio": im["ratio"]}
    manifest = sorted(uses.values(), key=lambda u: (u["kind"], u["name"], u["w"]))
    import json
    (PROMO / "image_uses.json").write_text(json.dumps(manifest, indent=1) + "\n", encoding="utf-8")
    report.append("IMAGE USES: %d unique (name, kind, width) pairs; icons 1:1 ratio; 9-slices stretched" % len(manifest))

    # Reference sheet and contact sheet.
    ref = build_reference_sheet(rendered)
    ref.convert("RGB").save(PROMO / "00_reference_sheet.png", "PNG", optimize=True)
    contact = build_contact_sheet(rendered)
    contact.convert("RGB").save(PROMO / "contact_sheet_390x844.png", "PNG", optimize=True)

    # Asset sizes.
    asset_files = sorted(ASSET_DIR.glob("*.png"))
    sizes = [(f.name, f.stat().st_size) for f in asset_files]
    over = [s for s in sizes if s[1] >= MAX_ASSET_BYTES]
    fails += len(over)
    report.append("")
    report.append("ASSETS: %d files, largest %s (%d bytes), limit %d bytes" % (len(sizes), max(sizes, key=lambda s: s[1])[0], max(s[1] for s in sizes), MAX_ASSET_BYTES))
    for name, size in sizes:
        report.append("  %-28s %6d bytes" % (name, size))
    report.append("")
    report.append("PANELS: 6 at 390x844, texts=%d, images=%d, min_text_px=%d, failures=%d" % (total_texts, total_images, min_text, fails))
    (PROMO / "render_report.txt").write_text("\n".join(report) + "\n", encoding="utf-8")
    print("assets:", len(sizes), "largest:", max(sizes, key=lambda s: s[1]))
    print("panels:", len(rendered), "texts:", total_texts, "min_text_px:", min_text, "failures:", fails)
    return 1 if fails else 0


if __name__ == "__main__":
    raise SystemExit(main())
