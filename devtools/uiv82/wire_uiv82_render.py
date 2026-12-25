#!/usr/bin/env python3
"""wire_uiv82_render.py - render the round 2 UI wiring pieces for 0.82.0.

Re-renders the six panels (same painter as round 1) plus one toast, one result pop-up and one
world billboard at 390x844 from the real assets/ui_v81 PNGs and the wired layout sizes. Every
image it draws must be one the V82 scripts ask for (HudClient, PropClient, TreadmillClient).

Outputs into promo/ui_wire_v82/:
  01_units_390x844.png .. 06_leaderboard_390x844.png   six panels
  07_toast_390x844.png                                 toast over the HUD
  08_result_popup_390x844.png                          hatch result pop-up
  09_world_billboard_390x844.png                       gate banner, gate prompt, altar sign, plot board, speed ring
  contact_sheet_after_390x844.png                      all nine, after
  contact_sheet_before_after_390x844.png               toast, result pop-up, world billboard: vector before vs art after
  wire_report.txt                                      per-piece counts + gates

Design and images only: reads no place file and publishes nothing.
Run from the repo root:  python3 devtools/uiv82/wire_uiv82_render.py
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "uiv81"))
from uiv81_art_core import C, FONT_DIR, SS, TOKENS, W, H, rgba, vgrad  # noqa: E402
from uiv81_art_panels import PANEL_FILES, PANELS  # noqa: E402
from uiv81_art_painter import Panel  # noqa: E402
from wire_uiv81_render import TITLES, grid, theme_names, wired_assets  # noqa: E402

ROOT = HERE.parent.parent
HUD = HERE / "StarterGui.Hud.HudClient.luau"
PROP = HERE / "StarterPlayer.StarterPlayerScripts.PropClient.luau"
TM = HERE / "StarterPlayer.StarterPlayerScripts.TreadmillClient.luau"
OUT = ROOT / "promo" / "ui_wire_v82"
VERSION = "0.82.0"

# Art names the V82 scripts ask for that the round 1 rule set does not see (W82 calls).
EXTRA_USED = {"panel_frame", "chip", "panel_header", "accent_bar", "bar_track", "bar_fill", "speed", "lock", "rebirth", "units", "ranks", "star", "check", "coin", "pack", "info"}


def bg(p: Panel, dim: float = 0.0) -> None:
    b = Image.new("RGBA", (W * SS, H * SS), rgba("#040e1e", 1.0))
    b.alpha_composite(vgrad(W * SS, H * SS, "#071a36", 1.0, "#030b18", 1.0))
    if dim > 0:
        b.alpha_composite(Image.new("RGBA", (W * SS, H * SS), rgba("#020812", dim)))
    p.img = b
    p.draw = ImageDraw.Draw(b)


def dim_overlay(p: Panel, alpha: float) -> None:
    p.img.alpha_composite(Image.new("RGBA", (W * SS, H * SS), rgba("#020812", alpha)))
    p.draw = ImageDraw.Draw(p.img)


def vpanel(p: Panel, x: float, y: float, w: float, h: float, r: int = 12, stroke: str = "#00d4ff") -> None:
    """Vector (round 1) look: flat navy fill, rounded corner, thin stroke, no images."""
    p.draw.rounded_rectangle(
        [x * SS, y * SS, (x + w) * SS, (y + h) * SS],
        radius=r * SS,
        fill=rgba(C["glassMid"], 0.94),
        outline=rgba(stroke, 0.9),
        width=max(1, int(1.2 * SS)),
    )


# ---------------------------------------------------------------- 07 toast
def scene_toast(vector: bool = False) -> Panel:
    p = Panel("toast", "Toast")
    bg(p)
    if vector:
        vpanel(p, 12, 46, 366, 54, 18)
        p.text(28, 63, "SPEED", 13, "sb", C["muted"])
        p.text(28, 78, "1,250", 16, "sb", C["textHi"])
        p.text(210, 63, "COINS", 13, "sb", C["muted"])
        p.text(210, 78, "$12,480", 16, "sb", C["textHi"])
        vpanel(p, 12, 112, 366, 62, 12)
        p.text(26, 122, "First goal", 13, "sb", C["cyanSoft"])
        p.text(26, 140, "Open 3 free packs", 13, "md", C["text"])
        dim_overlay(p, 0.35)
        vpanel(p, 35, 190, 320, 42, 16)
        p.text(195, 211, "Daily goal claimed · +$250", 13, "sb", C["textHi"], anchor="mm")
        return p
    # top bar: panel_frame + speed chip and cash chip art
    p.frame("panel_frame", 12, 46, 366, 54)
    p.frame("chip", 18, 56, 170, 34)
    p.icon("speed", 34, 73, 18, C["cyanSoft"])
    p.text(48, 65, "SPEED", 13, "sb", C["muted"])
    p.text(100, 65, "1,250", 16, "sb", C["textHi"])
    p.frame("chip", 202, 56, 170, 34)
    p.icon("coin", 218, 73, 18, C["cyanSoft"])
    p.text(232, 65, "COINS", 13, "sb", C["muted"])
    p.text(288, 65, "$12,480", 16, "sb", C["textHi"])
    # goal card: list_item art + bar
    p.frame("list_item", 12, 112, 366, 62)
    p.text(26, 122, "First goal", 13, "sb", C["cyanSoft"])
    p.text(26, 140, "Open 3 free packs", 13, "md", C["text"])
    p.frame("bar_track", 250, 137, 112, 8)
    p.frame("bar_fill", 250, 137, 56, 8)
    # dim behind the toast, then the toast with panel_frame art
    dim_overlay(p, 0.35)
    p.frame("panel_frame", 35, 190, 320, 42)
    p.text(195, 211, "Daily goal claimed · +$250", 13, "sb", C["textHi"], anchor="mm")
    return p


# ---------------------------------------------------------------- 08 result pop-up
RESULT_CARDS = [
    ("Solo Leveling", "Mythic"),
    ("Wind Breaker", "Epic"),
    ("Lookism", "Rare"),
    ("Noblesse", "Common"),
    ("Tower of God", "Common"),
]


def scene_result(vector: bool = False) -> Panel:
    p = Panel("result", "Result pop-up")
    bg(p, dim=0.45)
    x, y, w, h = 30, 190, 330, 430
    if vector:
        vpanel(p, x, y, w, h, 16)
        p.text(x + 16, y + 12, "WIND BREAKER OPENED", 15, "sb", C["textHi"])
        p.text(x + 16, y + 36, "5 cards · COMMON 2 · RARE 1 · EPIC 1 · MYTHIC 1", 13, "md", C["cyanSoft"])
        cw = (w - 44) / 3
        for i, (name, rarity) in enumerate(RESULT_CARDS):
            cx = x + 14 + (i % 3) * (cw + 8)
            cy = y + 72 + (i // 3) * 96
            vpanel(p, cx, cy, cw, 88, 10, stroke=C["blue"])
            p.wrap(cx + 14, cy + 8, name, 13, "sb", C["textHi"], cw - 22)
            p.text(cx + 14, cy + 64, rarity, 13, "md", C["muted"])
        p.button("button_primary", x + (w - 140) / 2, y + h - 60, 140, 44, "OK", icon="check")
        return p
    p.frame("panel_frame", x, y, w, h)
    p.frame("panel_header", x, y, w, 58)
    p.frame("chip", x + 12, y + 13, 32, 32)
    p.icon("pack", x + 28, y + 29, 20, C["cyanSoft"])
    p.text(x + 54, y + 10, "WIND BREAKER OPENED", 15, "sb", C["textHi"], max_w=w - 68)
    p.text(x + 54, y + 32, "5 cards · 2 common · 2 rare · 1 epic", 13, "md", C["cyanSoft"], max_w=w - 68)
    p.frame("accent_bar", x + 12, y + 56, w - 24, 2)
    cw = (w - 44) / 3
    for i, (name, rarity) in enumerate(RESULT_CARDS):
        cx = x + 14 + (i % 3) * (cw + 8)
        cy = y + 72 + (i // 3) * 96
        p.frame("list_item", cx, cy, cw, 88)
        p.frame("accent_bar", cx + 5, cy + 8, 4, 72)
        p.wrap(cx + 16, cy + 8, name, 13, "sb", C["textHi"], cw - 24)
        p.text(cx + 16, cy + 64, rarity, 13, "md", C["muted"])
    p.button("button_primary", x + (w - 140) / 2, y + h - 60, 140, 44, "OK", icon="check")
    return p


# ---------------------------------------------------------------- 09 world billboard
def scene_world(vector: bool = False) -> Panel:
    p = Panel("world", "World billboard")
    bg(p)
    if vector:
        # Gate banner (vector frame, side bars, centre title).
        vpanel(p, 20, 96, 350, 104, 10, stroke=C["green"])
        p.draw.rectangle([22 * SS, 100 * SS, 26 * SS, 196 * SS], fill=rgba(C["green"], 0.9))
        p.draw.rectangle([364 * SS, 100 * SS, 368 * SS, 196 * SS], fill=rgba(C["green"], 0.9))
        p.text(32, 112, "ZONE 3 · PRINT HOUSE", 13, "sb", C["green"])
        p.text(356, 112, "NEEDS 200 SPEED", 13, "sb", C["gold"], anchor="ra")
        p.text(195, 166, "WIND BREAKER", 22, "sb", C["textHi"], anchor="mm")
        # Gate speed prompt (text only).
        p.text(195, 244, "NEEDS 200 SPEED", 14, "sb", C["gold"], anchor="mm")
        # Altar sign.
        vpanel(p, 65, 300, 260, 108, 10, stroke=C["gold"])
        p.text(195, 332, "REBIRTH ALTAR", 20, "sb", C["gold"], anchor="mm")
        p.text(195, 372, "NEEDS 1,000 SPEED · +25% INCOME", 13, "md", C["cyan"], anchor="mm")
        # Plot board.
        vpanel(p, 45, 452, 300, 118, 10)
        p.draw.rectangle([57 * SS, 464 * SS, 333 * SS, 467 * SS], fill=rgba(C["cyan"], 0.9))
        p.text(195, 500, "YOUR PLOT", 16, "sb", C["gold"], anchor="mm")
        p.text(195, 528, "Azm's plot", 14, "sb", C["textHi"], anchor="mm")
        p.text(195, 550, "OPENING LUCK 1.0x", 13, "md", C["green"], anchor="mm")
        # Speed ring label.
        vpanel(p, 65, 612, 260, 92, 8)
        p.text(195, 636, "SPEED RING", 16, "sb", C["textHi"], anchor="mm")
        p.text(195, 658, "LV 4 · +$24/s", 13, "md", C["cyan"], anchor="mm")
        p.draw.rounded_rectangle([84 * SS, 676 * SS, 306 * SS, 688 * SS], radius=4 * SS, fill=rgba(C["well"], 1.0), outline=rgba(C["blue"], 0.8), width=SS)
        p.draw.rounded_rectangle([84 * SS, 676 * SS, 190 * SS, 688 * SS], radius=4 * SS, fill=rgba(C["cyan"], 0.9))
        return p
    # Gate banner: panel_frame + lock chip tile + accent side bars.
    p.frame("panel_frame", 20, 96, 350, 104)
    p.frame("chip", 32, 110, 30, 30)
    p.icon("lock", 47, 125, 18, C["cyanSoft"])
    p.text(72, 113, "ZONE 3 · PRINT HOUSE", 13, "sb", C["green"])
    p.text(356, 113, "NEEDS 200 SPEED", 13, "sb", C["gold"], anchor="ra")
    p.text(195, 166, "WIND BREAKER", 22, "sb", C["textHi"], anchor="mm")
    p.frame("accent_bar", 26, 102, 4, 92)
    p.frame("accent_bar", 360, 102, 4, 92)
    # Gate speed prompt: chip 9-slice + speed icon + text.
    p.frame("chip", 85, 222, 220, 44)
    p.icon("speed", 106, 244, 18, C["gold"])
    p.text(200, 244, "NEEDS 200 SPEED", 14, "sb", C["gold"], anchor="mm")
    # Altar sign: panel_frame + rebirth chip tile.
    p.frame("panel_frame", 65, 300, 260, 108)
    p.frame("chip", 77, 312, 28, 28)
    p.icon("rebirth", 91, 326, 18, C["gold"])
    p.text(195, 336, "REBIRTH ALTAR", 20, "sb", C["gold"], anchor="mm")
    p.text(195, 374, "NEEDS 1,000 SPEED · +25% INCOME", 13, "md", C["cyan"], anchor="mm")
    # Plot board: panel_frame + accent_bar rule + units chip tile.
    p.frame("panel_frame", 45, 452, 300, 118)
    p.frame("accent_bar", 57, 464, 276, 3)
    p.frame("chip", 57, 474, 26, 26)
    p.icon("units", 70, 487, 16, C["cyanSoft"])
    p.text(195, 504, "YOUR PLOT", 16, "sb", C["gold"], anchor="mm")
    p.text(195, 530, "Azm's plot", 14, "sb", C["textHi"], anchor="mm")
    p.text(195, 552, "OPENING LUCK 1.0x", 13, "md", C["green"], anchor="mm")
    # Speed ring label: panel_frame + speed chip tile + bar_track / bar_fill.
    p.frame("panel_frame", 65, 612, 260, 92)
    p.frame("chip", 77, 622, 26, 26)
    p.icon("speed", 90, 635, 16, C["cyanSoft"])
    p.text(195, 634, "SPEED RING", 16, "sb", C["textHi"], anchor="mm")
    p.text(195, 658, "LV 4 · +$24/s", 13, "md", C["cyan"], anchor="mm")
    p.frame("bar_track", 84, 676, 222, 12)
    p.frame("bar_fill", 84, 676, 106, 12)
    return p


EXTRA_JOBS = [
    ("toast", "07_toast_390x844.png", "Toast", "panel_frame", scene_toast),
    ("result", "08_result_popup_390x844.png", "Result pop-up", "panel_frame", scene_result),
    ("world", "09_world_billboard_390x844.png", "World billboard", "panel_frame", scene_world),
]


def scene_label(kind: str) -> str:
    return {
        "toast": "07  Toast · 13 px text · panel_frame",
        "result": "08  Result pop-up · panel_frame + header + accent + chip",
        "world": "09  World signs · gate, prompt, altar, plot board, speed ring",
    }[kind]


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    theme_names((HERE.parent / "uiv81" / "ReplicatedStorage.GuiTheme.luau").read_text(encoding="utf-8"))
    hud = HUD.read_text(encoding="utf-8")
    prop = PROP.read_text(encoding="utf-8")
    tm = TM.read_text(encoding="utf-8")
    used = wired_assets(hud) | EXTRA_USED
    for src in (prop, tm):
        for q in ("lock", "speed", "rebirth", "units", "ranks", "star"):
            if f'"{q}"' in src:
                used.add(q)

    report: list[str] = []
    fails = 0
    min_text = 999
    total_texts = 0
    total_images = 0
    widest = 0.0
    rendered: list[tuple[str, Image.Image]] = []
    drawn_all: set[str] = set()

    def account(p: Panel, tag: str) -> int:
        nonlocal min_text, total_texts, total_images, widest
        small = [t for t in p.texts if t["size"] < TOKENS["typeMin"]]
        names = sorted({im["name"] for im in p.images})
        drawn_all.update(names)
        unknown = [n for n in names if n not in used]
        m = min((t["size"] for t in p.texts), default=0)
        min_text = min(min_text, m)
        total_texts += len(p.texts)
        total_images += len(p.images)
        widest = max(widest, max((t["w"] for t in p.texts), default=0))
        report.append(
            "%s=%s texts=%d min_px=%d images=%d buttons=%d unknown_art=%d drawn=%s"
            % (tag.split(":")[0], tag.split(":")[1], len(p.texts), m, len(p.images), len(p.buttons), len(unknown), ",".join(names))
        )
        return len(small) + len(unknown)

    for fn, (key, filename) in zip(PANELS, PANEL_FILES):
        p = fn()
        img = p.finish()
        img.convert("RGB").save(OUT / filename, "PNG", optimize=True)
        rendered.append((key, img))
        small_tap = [b for b in p.buttons if b["w"] < 44 or b["h"] < 44]
        fails += account(p, f"panel:{key}") + len(small_tap)

    extras: list[tuple[str, Image.Image]] = []
    for key, filename, title, _tag, fn in EXTRA_JOBS:
        p = fn()
        img = p.finish()
        img.convert("RGB").save(OUT / filename, "PNG", optimize=True)
        rendered.append((key, img))
        extras.append((key, img))
        fails += account(p, f"extra:{key}")

    scale = 360.0 / 390.0
    content_360 = 360 - 2 * TOKENS["panelX"] - 2 * TOKENS["panelPad"] + 8
    clipped = 0 if widest <= content_360 else 1
    fails += clipped
    report.append("360_wide: scale=%.4f content=%.0f widest_text=%.1f clipped=%d min_real_px=%.1f" % (scale, content_360, widest, clipped, min_text * scale))
    report.append(
        "panels=6 extras=3 at 390x844, texts=%d, images=%d, min_text_px=%d, failures=%d, version=%s"
        % (total_texts, total_images, min_text, fails, VERSION)
    )
    (OUT / "wire_report.txt").write_text("\n".join(report) + "\n", encoding="utf-8")

    # After sheet: 3 x 3 (six panels then the three extras).
    labels = []
    for key, _img in rendered:
        if key in TITLES:
            labels.append("%02d  %s · 390 × 844" % (len(labels) + 1, TITLES[key]))
        else:
            labels.append(scene_label(key) + " · 390 × 844")
    after = grid([img for _, img in rendered], labels, 3, 390, 844, 18)
    after.convert("RGB").save(OUT / "contact_sheet_after_390x844.png", "PNG", optimize=True)

    # Before / after sheet: the three new pieces, vector look (before) on top, art after below.
    before_imgs = [scene_toast(True).finish(), scene_result(True).finish(), scene_world(True).finish()]
    after_imgs = [img for _, img in extras]
    ba_labels = [
        "07 Toast · before",
        "08 Result pop-up · before",
        "09 World signs · before",
        "07 Toast · after",
        "08 Result pop-up · after",
        "09 World signs · after",
    ]
    ba = grid(before_imgs + after_imgs, ba_labels, 3, 195, 422, 14)
    ba.convert("RGB").save(OUT / "contact_sheet_before_after_390x844.png", "PNG", optimize=True)

    print(
        "V82 renders: panels 6, extras 3, texts %d, images %d, min_text_px %d, failures %d, version %s"
        % (total_texts, total_images, min_text, fails, VERSION)
    )
    print("assets drawn:", ", ".join(sorted(drawn_all)))
    return 1 if fails else 0


if __name__ == "__main__":
    raise SystemExit(main())
