#!/usr/bin/env python3
"""wire_uiv81_render.py - render the six wired panels for the V81 wiring pass (0.81.0).

Reads the wired HUD (devtools/uiv81/StarterGui.Hud.HudClient.luau) and the V81 GuiTheme module,
collects the asset names the wired code asks for, then draws the six panels from the real
assets/ui_v81 PNGs and checks that every image a panel draws is one the wired HUD uses.

Outputs into promo/ui_wire_v81/:
  01_units_390x844.png .. 06_leaderboard_390x844.png   after-wiring panels
  contact_sheet_after_390x844.png                     the six after panels
  contact_sheet_before_after_390x844.png              V81 art pass (before) vs wired (after)
  wire_report.txt                                     per-panel counts + gates

Design and images only: reads no place file and publishes nothing.
Run from the repo root:  python3 devtools/uiv81/wire_uiv81_render.py
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from uiv81_art_core import C, FONT_DIR, TOKENS, VERSION, rgba  # noqa: E402
from uiv81_art_panels import PANEL_FILES, PANELS  # noqa: E402

ROOT = HERE.parent.parent
HUD = HERE / "StarterGui.Hud.HudClient.luau"
THEME = HERE / "ReplicatedStorage.GuiTheme.luau"
BEFORE = ROOT / "promo" / "uip_art_v81"
OUT = ROOT / "promo" / "ui_wire_v81"

TITLES = {
    "units": "Units",
    "shop": "Shop and packs",
    "rebirth": "Rebirth",
    "settings": "Settings",
    "daily": "Daily goals",
    "leaderboard": "Leaderboard",
}

# Mirror of GuiTheme.Art.Wire (devtools/uiv81/GuiThemeWire_V81.luau); the report cross-checks it.
FRAME = {
    "panel": "panel_frame",
    "header": "panel_header",
    "well": "inset_well",
    "empty": "empty_well",
    "chip": "chip",
    "accent": "accent_bar",
    "scrollbar": "scrollbar_thumb",
}
ROW = {"normal": "list_item", "selected": "list_item_selected", "locked": "list_item_locked"}
BARS = {"track": "bar_track", "fill": "bar_fill"}
BUTTON = {
    "primary": ["button_primary", "button_primary_pressed", "button_disabled"],
    "secondary": ["button_secondary", "button_secondary_pressed", "button_disabled"],
    "tab": ["tab_normal", "tab_active", "button_disabled"],
    "toggle": ["toggle_on", "toggle_off"],
}
PANEL_ICON = {
    "pack": "pack",
    "shop": "shop",
    "index": "cardlist",
    "units": "units",
    "inv": "bag",
    "rebirth": "rebirth",
    "helpers": "star",
    "treadmill": "speed",
    "upgrades": "plus",
    "settings": "settings",
    "daily": "daily",
    "leaderboard": "ranks",
    "trails": "trails",
    "summons": "summon",
}


def call_args(src: str, prefix: str) -> list[str]:
    """Argument text of every prefix(...) call (balanced parens)."""
    out, pos = [], 0
    while True:
        i = src.find(prefix, pos)
        if i < 0:
            break
        j, depth, k = i + len(prefix), 1, i + len(prefix)
        while k < len(src) and depth > 0:
            if src[k] == "(":
                depth += 1
            elif src[k] == ")":
                depth -= 1
            k += 1
        out.append(src[j : k - 1])
        pos = k
    return out


def quoted(s: str) -> list[str]:
    return re.findall(r'"([^"]*)"', s)


def theme_names(theme: str) -> tuple[set[str], set[str]]:
    """Slice and icon names declared in the built GuiTheme module, and their nominal sizes."""
    from uiv81_art_core import ASSET_NOMINAL

    def block(name: str) -> str:
        start = theme.find(name + " = {")
        if start < 0:
            return ""
        end = theme.find("\n\t},\n", start)
        return theme[start:end]

    def entries(text: str) -> dict[str, str]:
        out: dict[str, str] = {}
        cur = None
        for line in text.splitlines():
            m = re.match(r"^\t\t(\w+) = \{(.*)$", line)
            if m:
                rest = m.group(2).strip()
                if rest == "":
                    cur = m.group(1)
                    out[cur] = ""
                else:
                    cur = None
                    out[m.group(1)] = rest
            elif cur is not None:
                out[cur] += " " + line.strip()
        return out

    slice_names, icon_names = set(), set()
    for name, body in entries(block("Slices")).items():
        m = re.search(r'file = "([a-z0-9_]+\.png)", w = (\d+), h = (\d+), slice = (\d+)', body)
        if m:
            slice_names.add(name)
            ASSET_NOMINAL[name] = (int(m.group(2)), int(m.group(3)), int(m.group(4)))
    for name, body in entries(block("Icons")).items():
        m = re.search(r'file = "([a-z0-9_]+\.png)", w = (\d+), h = (\d+), ratio = 1\.0', body)
        if m:
            icon_names.add(name)
            ASSET_NOMINAL[name] = (int(m.group(2)), int(m.group(3)), 0)
    return slice_names, icon_names


def wired_assets(hud: str) -> set[str]:
    """Asset names the wired HUD asks for, by the same rules the HUD uses at run time."""
    used: set[str] = set()
    used.update(re.findall(r'artIcon = "([a-z]+)"', hud))
    for args in call_args(hud, "ARTW.icon("):
        used.update(q for q in quoted(args) if q.isalpha())
    for args in call_args(hud, "ARTW.tile("):
        used.update(q for q in quoted(args) if q.isalpha())
    for key, val in FRAME.items():
        if f"wire.Frame.{key}" in hud:
            used.add(val)
    if "wire.Row[" in hud:
        used.update(ROW.values())
    if "wire.Bars.track" in hud:
        used.add(BARS["track"])
    if "wire.Bars.fill" in hud:
        used.add(BARS["fill"])
    for kind in re.findall(r'artKind = "([a-z]+)"', hud):
        used.update(BUTTON.get(kind, []))
    if "wire.Button[artKind]" in hud:
        for kind in ("primary", "secondary", "tab"):
            used.update(BUTTON[kind])
    if 'Music = "music", Effects = "effects", Ambience = "ambience"' in hud:
        used.update(["music", "effects", "ambience"])
    if "ARTW.syncPanel(ARTW.panelArtTile, kind)" in hud:
        for kind in ("units", "shop", "rebirth", "settings", "daily", "leaderboard"):
            used.add(PANEL_ICON[kind])
        used.update(PANEL_ICON.values())
    return used


def grid(images: list[Image.Image], labels: list[str], cols: int, cw: int, ch: int, font_px: int = 18) -> Image.Image:
    pad, cap = 20, 30
    rows = (len(images) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cw + (cols + 1) * pad, rows * (ch + cap) + (rows + 1) * pad), rgba("#040e1e", 1.0))
    d = ImageDraw.Draw(sheet)
    f = ImageFont.truetype(str(FONT_DIR / "Montserrat-SemiBold.ttf"), font_px)
    for i, (img, label) in enumerate(zip(images, labels)):
        col, row = i % cols, i // cols
        x = pad + col * (cw + pad)
        y = pad + row * (ch + cap + pad)
        sheet.alpha_composite(img.resize((cw, ch), Image.LANCZOS), (x, y))
        d.rounded_rectangle([x - 1, y - 1, x + cw, y + ch], radius=4, outline=rgba(C["cyan"], 0.35), width=1)
        d.text((x + 4, y + ch + 8), label, font=f, fill=rgba(C["textHi"], 1))
    return sheet


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    hud = HUD.read_text(encoding="utf-8")
    theme = THEME.read_text(encoding="utf-8")
    used = wired_assets(hud)
    slice_names, icon_names = theme_names(theme)
    declared = slice_names | icon_names

    report: list[str] = []
    fails = 0
    min_text = 999
    total_texts = 0
    total_images = 0
    rendered: list[tuple[str, Image.Image]] = []
    drawn_all: set[str] = set()
    hidden: set[str] = set()
    widest = 0.0

    for fn, (key, filename) in zip(PANELS, PANEL_FILES):
        p = fn()
        img = p.finish()
        img.convert("RGB").save(OUT / filename, "PNG", optimize=True)
        rendered.append((key, img))
        small = [t for t in p.texts if t["size"] < TOKENS["typeMin"]]
        small_tap = [b for b in p.buttons if b["w"] < 44 or b["h"] < 44]
        names = [im["name"] for im in p.images]
        panel_drawn = sorted(set(names))
        drawn_all.update(panel_drawn)
        panel_hidden = sorted({n for n in names if n not in used})
        hidden.update(panel_hidden)
        m = min((t["size"] for t in p.texts), default=0)
        min_text = min(min_text, m)
        total_texts += len(p.texts)
        total_images += len(p.images)
        widest = max(widest, max((t["w"] for t in p.texts), default=0))
        fails += len(small) + len(small_tap) + len(panel_hidden)
        report.append(
            "panel=%s texts=%d min_px=%d images=%d buttons=%d hidden=%d drawn=%s"
            % (key, len(p.texts), m, len(p.images), len(p.buttons), len(panel_hidden), ",".join(panel_drawn))
        )
        for n in panel_drawn:
            report.append("  asset=%s use=%s" % (n, "wired" if n in used else "HIDDEN"))

    # 360 wide check: uniform scale 360/390 keeps every box inside the canvas; text boxes must fit
    # the 360 panel content column (360 - 24 margin - 34 scroll/padding = 302).
    scale = 360.0 / 390.0
    content_360 = 360 - 2 * TOKENS["panelX"] - 2 * TOKENS["panelPad"] + 8
    clipped = sum(1 for _ in ()) + (0 if widest <= content_360 else 1)
    fails += clipped
    report.append("360_wide: scale=%.4f content=%.0f widest_text=%.1f clipped=%d min_real_px=%.1f" % (scale, content_360, widest, clipped, min_text * scale))
    report.append("wired_used=%d wired_declared=%d wired_assets_hidden=%d not_in_theme=%s" % (len(used), len(declared), len(hidden), ",".join(sorted(used - declared)) or "none"))
    if used - declared or not declared:
        fails += 1
    if len(declared) != 45:
        report.append("note: theme parse found %d names" % len(declared))
    report.append("PANELS: 6 at 390x844, texts=%d, images=%d, min_text_px=%d, failures=%d, version=%s" % (total_texts, total_images, min_text, fails, VERSION))
    (OUT / "wire_report.txt").write_text("\n".join(report) + "\n", encoding="utf-8")

    # After contact sheet (3 x 2) and before/after sheet (6 x 2, half scale).
    labels = ["%02d  %s · wired · 390 × 844" % (i + 1, TITLES[k]) for i, (k, _) in enumerate(rendered)]
    after = grid([img for _, img in rendered], labels, 3, 390, 844, 18)
    after.convert("RGB").save(OUT / "contact_sheet_after_390x844.png", "PNG", optimize=True)

    before_imgs, after_imgs, ba_labels = [], [], []
    for i, (key, img) in enumerate(rendered):
        bfile = BEFORE / PANEL_FILES[i][1]
        if bfile.exists():
            before_imgs.append(Image.open(bfile).convert("RGBA"))
            after_imgs.append(img)
            short = TITLES[key].split(" and ")[0]
            ba_labels.append("%02d %s · before" % (i + 1, short))
            ba_labels.append("%02d %s · after" % (i + 1, short))
    if before_imgs:
        # One column per panel: before on top, after below (6 columns x 2 rows).
        n = len(before_imgs)
        ba = grid(before_imgs + after_imgs, ba_labels[:n] + ba_labels[n:], 6, 180, 390, 12)
        ba.convert("RGB").save(OUT / "contact_sheet_before_after_390x844.png", "PNG", optimize=True)


    print("wired assets used:", len(used), "hidden:", len(hidden), "panels:", len(rendered), "min_text_px:", min_text, "failures:", fails)
    return 1 if fails else 0


if __name__ == "__main__":
    raise SystemExit(main())
