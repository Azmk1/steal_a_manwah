#!/usr/bin/env python3
"""screens_v80.py - the 11 UI text V80 mockup screens (390x844 design canvas, Montserrat).

All copy shown here is the proposed V80 wording. Sample values are fixed demo data
(coins $12,480, +$94/s, Speed 1,250, 5 cards) and are not changed by the apply script.
"""
from __future__ import annotations

from PIL import Image, ImageDraw

from core_v80 import (
    C, ROLES, W, H, SS, S, Screen, rgba, mix, fmt_num, fmt_money, fmt_rate, fmt_mult, fmt_pct,
)

RARITY_TAG = {"Common": "#a9bdd8", "Rare": "#6fb8ff", "Epic": "#cfa8ff", "Legendary": "#ffc95c", "Mythic": "#ff8a97"}
RARITY_ACC = {"Common": "#8fa3bf", "Rare": "#1e90ff", "Epic": "#a855f7", "Legendary": "#ffb627", "Mythic": "#ff465a"}
GREEN = C["green"]


# ============================================================ shared HUD blocks
def hud_top(sc: Screen, speed="1,250", speed_hint="Zone 6 open", coins="$12,480", rate="+$94/s",
            helper="1 assistant", mult="×1.25"):
    x, y, w, h = 12, 44, 366, 84
    sc.glass(x, y, w, h, radius=7, top=C["bg2"], bottom=C["bg1"], edge=C["cyan"], edge_a=0.30, width=1.2)
    # coins block
    sc.text(26, 53, 80, 18, "Coins", role="label", color=C["muted"], upper=True)
    if mult:
        sc.tag(80, 52, mult, C["cyanSoft"], text_color=C["cyanSoft"], h=21, pad=7, style="outline", upper=False)
    sc.text(26, 72, 122, 24, coins, role="title", color=C["white"])
    sc.text(26, 99, 124, 18, f"{rate} · {helper}", role="hint", color=GREEN)
    # divider
    sc.line(152, 54, 152, 118, rgba(C["cyan"], 0.16), 1.0)
    # speed block
    sc.text(160, 53, 78, 18, "Speed", role="label", color=C["muted"], upper=True)
    sc.text(160, 72, 100, 24, speed, role="title", color=C["white"])
    sc.text(160, 99, 100, 18, speed_hint, role="hint", color=C["muted"])
    # plus (add speed) and settings (sliders icon, no glyph emoji)
    sc.button("SpeedPlus", 264, 62, 48, 48, "+", style="secondary", state="normal")
    sc.button("Settings", 316, 62, 48, 48, "", style="secondary")
    sc.sliders_icon(316, 62, 48)


ACTIONS = [
    ("Packs", "FREE", "secondary"), ("Units", "5", "secondary"), ("Daily", "2", "secondary"), ("Ranks", None, "secondary"),
    ("Bag", "1", "secondary"), ("Shop", None, "secondary"), ("Card list", "12", "secondary"), ("Rebirth", "!", "purple"),
]


def hud_grid(sc: Screen):
    for i, (label, badge, style) in enumerate(ACTIONS):
        col, row = i % 4, i // 4
        bx, by = 12 + col * 93, 140 + row * 60
        sc.button(label, bx, by, 87, 54, label, style=style, badge=badge)


UTIL = ["Trails", "Summon", "Assistants", "Upgrades"]


def hud_util(sc: Screen):
    for i, label in enumerate(UTIL):
        sc.button(label, 12 + i * 93, 262, 87, 46, label, style="ghost")


def hud_goal(sc: Screen):
    x, y, w, h = 12, 320, 366, 104
    sc.glass(x, y, w, h, radius=7, top=C["row1"], bottom=C["row2"], edge=C["cyan"], edge_a=0.34, width=1.2)
    sc._vgrad(x + 1, y + 10, 3, h - 20, C["cyan"], C["cyan"], radius=1.5, alpha=0.95)
    sc.text(28, 330, 120, 18, "Next goal", role="label", color=C["cyanSoft"], upper=True)
    sc.text(28, 348, 290, 24, "Reach 200 Speed", role="title", color=C["white"])
    sc.text(28, 374, 300, 18, "124 / 200 · Opens Zone 3", role="hint", color=C["text"])
    sc.bar(28, 398, 280, 8, 0.62, color=C["cyan"])
    sc.text(316, 392, 48, 18, "62%", role="label", color=C["white"], align="right")


def hud_toast(sc: Screen, text: str):
    x, y, w, h = 12, 442, 366, 44
    sc.glass(x, y, w, h, radius=6, top=mix(C["row1"], C["cyan"], 0.14), bottom=C["row2"], edge=C["cyan"],
             edge_a=0.55, width=1.2)
    sc.text(x + 16, y + 4, w - 32, h - 8, text, role="body", color=C["white"], valign="middle")


def hud_bottom(sc: Screen, pull_style="secondary", train_style="primary", pull_state="normal", train_state="normal",
               pull_sub="Hold", train_sub="Hold"):
    sc.button("Train", 174, 556, 92, 92, "Train", role="title", style=train_style, state=train_state, sub=train_sub)
    sc.button("Pull", 274, 556, 92, 92, "Pull", role="title", style=pull_style, state=pull_state, sub=pull_sub)
    for i, label in enumerate(("Sprint", "Slide", "Dodge")):
        sc.button(label, 176 + i * 74, 676, 68, 68, label, style="ghost")
    # jump circle (drawn only; the real one is a raw touch button)
    sc.rrect(304, 750, 70, 70, 35, fill=rgba("#0c2a4e", 0.9), outline=rgba(C["cyan"], 0.45), width=1.6)
    sc.rrect(318, 764, 42, 42, 21, fill=rgba("#123a66", 0.9), outline=rgba(C["cyanSoft"], 0.5), width=1.0)


def rarity_tag(sc: Screen, x: int, y: int, rarity: str, muted=False, h=20):
    col = RARITY_TAG.get(rarity, C["muted"])
    if muted:
        col = C["muted"]
    return sc.tag(x, y, rarity, col, text_color=col, h=h, pad=7, style="outline")


# ============================================================ 01 HUD with goal card
def s01_hud():
    sc = Screen("01_hud_goal", bg_kind="world", world="street")
    sc.silhouette(92, 610, 176)
    hud_top(sc)
    hud_grid(sc)
    hud_util(sc)
    hud_goal(sc)
    hud_toast(sc, "Zone 2 open · Bookstore Row")
    hud_bottom(sc)
    return sc


# ============================================================ 02 pull prompt
def s02_pull_prompt():
    sc = Screen("02_pull_prompt", bg_kind="world", world="lane")
    d = sc.d
    # zone chip
    sc.tag(16, 52, "Zone 2 · Bookstore Row", C["cyan"], text_color=C["cyanSoft"], h=28, pad=10, upper=False)
    sc.tag(300, 52, "Bag 1", C["cyan"], text_color=C["text"], h=28, pad=10, upper=False)
    # pack pedestal
    sc._vgrad(163, 148, 84, 104, "#1d4f8e", "#0c2a52", radius=8)
    sc.rrect(163, 148, 84, 104, 8, outline=rgba(C["cyanSoft"], 0.75), width=1.6)
    sc._vgrad(163, 148, 84, 16, "#00d4ff", "#00d4ff", radius=6, alpha=0.75)
    sc.rrect(193, 170, 24, 56, 3, fill=rgba(C["bg1"], 0.75), outline=rgba(C["cyanSoft"], 0.55), width=1.2)
    sc.text(110, 260, 190, 24, "Bookstore pack", role="title", color=C["white"], align="center")
    sc.text(110, 288, 190, 18, "Zone 2 · 5 cards", role="hint", color=C["muted"], align="center")
    # steal ring (HOLD + Pull)
    cx, cy, r = 195, 420, 62
    sc.glow(cx - r, cy - r, 2 * r, 2 * r, C["cyan"], radius=r, spread=5, alpha=0.24, blur=8)
    sc.rrect(cx - r, cy - r, 2 * r, 2 * r, r, fill=rgba(C["bg1"], 0.90), outline=rgba(C["cyan"], 0.35), width=2.0)
    lay = Image.new("RGBA", sc.img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    ld.arc([S(cx - r), S(cy - r), S(cx + r), S(cy + r)], start=-90, end=162, fill=rgba(C["cyan"], 0.95), width=S(5))
    ld.arc([S(cx - r + 9), S(cy - r + 9), S(cx + r - 9), S(cy + r - 9)], start=0, end=360,
           fill=rgba(C["cyanSoft"], 0.18), width=S(1.5))
    sc.img.alpha_composite(lay)
    sc.d = ImageDraw.Draw(sc.img)
    sc.text(cx - 40, cy - 26, 80, 18, "Hold", role="label", color=C["cyanSoft"], align="center", upper=True)
    sc.text(cx - 44, cy - 4, 88, 26, "Pull", role="title", color=C["white"], align="center")
    # prompt hint pill
    sc.glass(35, 506, 320, 44, radius=22, top=C["row1"], bottom=C["row2"], edge=C["cyan"], edge_a=0.42, width=1.2,
             glow=False, sheen=False)
    sc.text(47, 510, 296, 36, "Hold Pull to steal this pack.", role="body", color=C["white"], align="center", valign="middle")
    sc.text(35, 558, 320, 20, "Leave the zone to keep it.", role="hint", color=C["muted"], align="center")
    hud_bottom(sc, pull_style="primary", pull_state="active", train_state="disabled", pull_sub="Holding")
    return sc


# ============================================================ 03 hatch reveal with pack popup
REVEAL = [
    ("Solo Leveling", "Mythic", "+$180/s", "NEW"),
    ("Lookism", "Epic", "+$36/s", None),
    ("Wind Breaker", "Rare", "+$12/s", "Copy ×2"),
    ("The Sound of Your Heart", "Common", "+$4/s", "Copy ×2"),
    ("What's Wrong with Secretary Kim?", "Epic", "+$21/s", None),
]


def s03_hatch_reveal():
    sc = Screen("03_hatch_reveal", bg_kind="world", world="plot")
    # hatch timer billboard
    bx, by, bw, bh = 105, 118, 180, 68
    sc.glass(bx, by, bw, bh, radius=7, top=C["bg2"], bottom=C["bg1"], edge=C["cyan"], edge_a=0.45, width=1.2)
    sc.text(bx + 10, by + 7, bw - 20, 20, "Hatching · 12s", role="label", color=C["white"], align="center")
    sc.bar(bx + 14, by + 34, bw - 28, 8, 0.42, color=C["cyan"])
    sc.text(bx + 10, by + 46, bw - 20, 18, "30 seconds", role="hint", color=C["muted"], align="center")
    # dim
    sc.dim(150)
    # pack results popup
    px, py, pw, ph = 12, 232, 366, 478
    sc.glass(px, py, pw, ph, radius=8, top=C["bg2"], bottom=C["bg1"], edge=C["cyan"], edge_a=0.42, width=1.5, ticks=True)
    sc.text(px + 18, py + 12, 240, 24, "Bookstore pack opened", role="title", color=C["white"])
    sc.text(px + 18, py + 36, 240, 18, "5 cards · +$94/s", role="hint", color=C["muted"])
    sc.close_button(px + pw - 12 - 48, py + 6)
    sc.line(px + 16, py + 62, px + pw - 16, py + 62, rgba(C["cyan"], 0.22), 1.0)
    ry = py + 72
    for name, rarity, income, badge in REVEAL:
        rx, rw, rh = px + 12, pw - 24, 52
        sc.row(rx, ry, rw, rh, accent=RARITY_ACC[rarity])
        sc.text(rx + 12, ry + 4, 162, rh - 8, name, role="label", color=C["white"], valign="middle", max_lines=2)
        sc.text(rx + 178, ry + 4, 66, rh - 8, income, role="label", color=GREEN, align="right", valign="middle")
        if badge == "NEW":
            sc.tag(rx + rw - 54, ry + 15, "New", C["cyan"], text_color=C["ink"], h=22, pad=9, style="fill", upper=False)
        elif badge:
            sc.text(rx + rw - 78, ry + 4, 70, rh - 8, badge, role="hint", color=C["muted"], align="right", valign="middle")
        else:
            rarity_tag(sc, rx + rw - 74, ry + 16, rarity, h=20)
        ry += rh + 4
    sc.line(px + 16, ry + 2, px + pw - 16, ry + 2, rgba(C["cyan"], 0.22), 1.0)
    sc.text(px + 20, ry + 10, 150, 20, "Total income", role="hint", color=C["muted"])
    sc.text(px + 20, ry + 30, 200, 24, "+$94/s", role="title", color=GREEN)
    sc.text(px + 190, ry + 22, 158, 20, "Solo Leveling is new", role="hint", color=C["text"], align="right")
    sc.button("Continue", px + 14, py + ph - 60, pw - 28, 48, "Continue", style="primary")
    return sc


# ============================================================ 04 units page + card
UNIT_TILES = [
    ("Solo Leveling", "Mythic", "Hidden", None, True),
    ("What's Wrong with Secretary Kim?", "Epic", "+$21/s", None, False),
    ("Why Raeliana Ended Up at the Duke's Mansion", "Rare", "+$12/s", "×2", False),
    ("The Sound of Your Heart", "Common", "+$4/s", "×2", False),
]


def s04_units():
    sc = Screen("04_units_page", bg_kind="backdrop")
    x0, y0, cw, cb = sc.panel("Units", "5 / 200")
    # summary line
    sc.text(x0, y0 - 2, 170, 20, "4 shown · 1 hidden", role="hint", color=C["muted"])
    sc.text(x0 + 170, y0 - 2, cw - 170, 20, "+$94/s", role="label", color=GREEN, align="right")
    gy = y0 + 26
    tw, th, gap = 163, 126, 8
    for i, (name, rarity, value, copies, hidden) in enumerate(UNIT_TILES):
        tx = x0 + (i % 2) * (tw + gap)
        ty = gy + (i // 2) * (th + gap)
        sc.row(tx, ty, tw, th, accent=RARITY_ACC[rarity])
        sc.text(tx + 11, ty + 7, tw - 22, 54, name, role="label", color=(C["muted"] if hidden else C["white"]),
                max_lines=3)
        rarity_tag(sc, tx + 11, ty + 66, rarity, muted=hidden, h=20)
        sc.text(tx + 11, ty + 94, tw - 22, 20, value, role="label", color=(C["muted"] if hidden else GREEN))
        if copies:
            sc.text(tx + tw - 47, ty + 94, 36, 20, copies, role="hint", color=C["muted"], align="right")
    # selected card detail
    dx, dy, dw, dh = x0, gy + 2 * th + gap + 12, cw, cb - (gy + 2 * th + gap + 12)
    sc.glass(dx, dy, dw, dh, radius=7, top=C["row1"], bottom=C["row2"], edge=C["cyan"], edge_a=0.28, width=1.2, glow=False)
    sc.text(dx + 14, dy + 12, 220, 24, "Solo Leveling", role="title", color=C["white"])
    sc.tag(dx + dw - 82, dy + 13, "Mythic", RARITY_TAG["Mythic"], text_color=RARITY_TAG["Mythic"], h=22, pad=8)
    sc.text(dx + 14, dy + 38, 260, 18, "Hidden · still earns coins", role="hint", color=C["muted"])
    sc.divider(dx + 14, dy + 64, dw - 28)
    sc.stat(dx + 14, dy + 74, 92, "Rank", "3 / 5")
    sc.stat(dx + 112, dy + 74, 104, "Income", "+$180/s", value_color=C["muted"])
    sc.stat(dx + 222, dy + 74, 96, "Sell value", "$450")
    sc.divider(dx + 14, dy + 138, dw - 28)
    sc.text(dx + 14, dy + 148, dw - 28, 66,
            "Hidden cards still earn coins. They are only hidden from view. Tap Show to display this card on your plot again.",
            role="body", color=C["text"])
    sc.button("Show", dx + 14, dy + dh - 62, 150, 48, "Show", style="primary")
    sc.button("Sell", dx + 170, dy + dh - 62, dw - 184, 48, "Sell · $450", style="secondary")
    return sc


# ============================================================ 05 speed gate
def s05_speed_gate():
    sc = Screen("05_speed_gate", bg_kind="world", world="gate")
    d = sc.d
    # gate pillars and lintel
    for gx in (24, 320):
        sc._vgrad(gx, 300, 46, 330, "#12335e", "#081a33", radius=4)
        sc.rrect(gx, 300, 46, 330, 4, outline=rgba(C["cyan"], 0.28), width=1.2)
        sc.line(gx + 8, 318, gx + 8, 616, rgba(C["cyanSoft"], 0.35), 2.0)
    sc._vgrad(24, 286, 342, 26, "#143a68", "#0a2142", radius=4)
    sc.line(24, 286, 366, 286, rgba(C["cyan"], 0.45), 1.5)
    # speed chip
    sc.tag(16, 56, "Speed 124 / 200", C["cyan"], text_color=C["cyanSoft"], h=28, pad=10, upper=False)
    # gate sign
    bx, by, bw, bh = 45, 128, 300, 142
    sc.glass(bx, by, bw, bh, radius=8, top=C["bg2"], bottom=C["bg1"], edge=C["cyan"], edge_a=0.5, width=1.5, ticks=True)
    sc.text(bx + 14, by + 14, bw - 28, 18, "Zone 3 · Print House", role="label", color=C["cyanSoft"], align="center", upper=True)
    sc.text(bx + 14, by + 38, bw - 28, 40, "Wind Breaker", role="display", color=C["white"], align="center")
    tw = sc.tag(bx + (bw - 168) / 2, by + 94, "Needs 200 Speed", C["gold"], text_color=C["gold"], h=28, pad=12)
    # player at the barrier
    sc.silhouette(96, 640, 150)
    # hint card
    cx, cy, cw, ch = 12, 560, 366, 168
    sc.glass(cx, cy, cw, ch, radius=8, top=C["bg2"], bottom=C["bg1"], edge=C["cyan"], edge_a=0.36, width=1.4)
    sc.text(cx + 18, cy + 14, cw - 36, 24, "Zone 3 is locked", role="title", color=C["white"])
    sc.text(cx + 18, cy + 44, cw - 36, 40, "You need 200 Speed. You have 124.", role="body", color=C["text"])
    sc.text(cx + 18, cy + 86, cw - 36, 20, "Train at your treadmill to add Speed.", role="hint", color=C["muted"])
    sc.button("Got it", cx + cw - 18 - 124, cy + ch - 60, 124, 48, "Got it", style="secondary")
    return sc


# ============================================================ 06 rebirth (+ confirm dialog)
def s06_rebirth():
    sc = Screen("06_rebirth", bg_kind="backdrop")
    x0, y0, cw, cb = sc.panel("Rebirth", "Rebirths 0")
    sc.stat(x0, y0, 96, "Speed", "1,250")
    sc.stat(x0 + 100, y0, 118, "Multiplier", "×1.25", value_color=C["cyanSoft"])
    sc.stat(x0 + 222, y0, 96, "To rebirth", "Ready", value_color=GREEN)
    sc.divider(x0, y0 + 56, cw)
    sc.glass(x0, y0 + 70, cw, 176, radius=7, top=C["row1"], bottom=C["row2"], edge=C["cyan"], edge_a=0.24, width=1.2, glow=False)
    sc.text(x0 + 16, y0 + 82, cw - 32, 24, "What changes", role="title", color=C["white"])
    sc.tag(x0 + 16, y0 + 116, "Keeps", GREEN, text_color=GREEN, h=22, pad=8)
    sc.text(x0 + 88, y0 + 116, cw - 104, 22, "Cards, trails, studio assistants", role="body", color=C["text"], valign="middle")
    sc.tag(x0 + 16, y0 + 152, "Resets", C["redText"], text_color=C["redText"], h=22, pad=8)
    sc.text(x0 + 88, y0 + 152, cw - 104, 22, "Speed, coins, upgrades", role="body", color=C["text"], valign="middle")
    sc.text(x0 + 16, y0 + 188, cw - 32, 44, "Your rebirth multiplier raises all coin income. Rebirth again at the next Speed goal.",
            role="hint", color=C["muted"])
    sc.button("Rebirth", x0, y0 + 280, cw, 56, "Rebirth · ×1.25", style="purple", state="disabled")
    sc.text(x0, y0 + 346, cw, 20, "Rebirth is ready.", role="hint", color=GREEN, align="center")
    # dim + confirm dialog
    sc.dim(150)
    dx, dy, dw, dh = 36, 268, 318, 292
    sc.glass(dx, dy, dw, dh, radius=8, top=C["bg2"], bottom=C["bg1"], edge=C["purple"], edge_a=0.6, width=1.6, ticks=True)
    sc.text(dx + 20, dy + 18, dw - 40, 24, "Rebirth now?", role="title", color=C["white"])
    sc.text(dx + 20, dy + 50, dw - 40, 44, "Speed and coins reset to 0.", role="body", color=C["text"])
    sc.text(dx + 20, dy + 96, dw - 40, 44, "You keep your cards, trails and studio assistants.", role="hint", color=C["muted"])
    sc.divider(dx + 20, dy + 150, dw - 40)
    sc.text(dx + 20, dy + 160, dw - 40, 20, "Next coin multiplier", role="hint", color=C["muted"])
    sc.text(dx + 20, dy + 180, dw - 40, 26, "×1.25", role="title", color=C["cyanSoft"])
    sc.button("Cancel", dx + 18, dy + dh - 66, 130, 48, "Cancel", style="secondary")
    sc.button("RebirthConfirm", dx + 156, dy + dh - 66, dw - 174, 48, "Rebirth now", style="purple")
    return sc


# ============================================================ 07 treadmill / speed
UPGRADES = [("Treadmill", "Lv 5", "$1.2K", "normal"), ("Grip", "Lv 2", "$4.8K", "normal"),
            ("Luck", "Lv 1", "$9.5K", "normal"), ("Shelf", "Lv 4", "$12K", "normal")]


def s07_treadmill():
    sc = Screen("07_treadmill", bg_kind="backdrop")
    x0, y0, cw, cb = sc.panel("Treadmill", "Speed 1,250")
    # hero card
    sc.glass(x0, y0, cw, 128, radius=7, top=C["row1"], bottom=C["row2"], edge=C["cyan"], edge_a=0.30, width=1.2, glow=False)
    sc.text(x0 + 16, y0 + 12, 120, 18, "Speed", role="label", color=C["cyanSoft"], upper=True)
    sc.text(x0 + 16, y0 + 30, 180, 40, "1,250", role="display", color=C["white"])
    sc.text(x0 + 16, y0 + 74, cw - 32, 18, "Rebirth needs 1,000 · Ready", role="hint", color=GREEN)
    sc.bar(x0 + 16, y0 + 104, cw - 32, 8, 1.0, color=C["green"])
    # add speed card
    sc.text(x0, y0 + 148, cw, 24, "Add Speed", role="title", color=C["white"])
    sc.text(x0, y0 + 176, cw, 20, "Hold for 3 seconds to finish a session.", role="body", color=C["text"])
    sc.button("HoldTrain", x0, y0 + 204, cw, 56, "Hold Train", style="primary", sub="Adds +25 Speed")
    # upgrades
    sc.text(x0, y0 + 280, 140, 18, "Upgrades", role="label", color=C["cyanSoft"], upper=True)
    sc.text(x0 + 140, y0 + 280, cw - 140, 18, "Coins $12,480", role="hint", color=C["muted"], align="right")
    uy = y0 + 306
    for name, lv, cost, _ in UPGRADES:
        sc.row(x0, uy, cw, 56)
        sc.text(x0 + 14, uy + 6, 130, 20, name, role="label", color=C["white"])
        sc.text(x0 + 14, uy + 28, 130, 20, f"{lv} · +25 Speed" if name == "Treadmill" else lv,
                role="hint", color=C["muted"])
        sc.button("Buy" + name, x0 + cw - 128, uy + 4, 122, 48, f"Buy · {cost}", style="secondary")
        uy += 62
    return sc


# ============================================================ 08 shop (free packs)
SHOP_PACKS = [
    ("Newsstand pack", "Zone 1 · Free · 5 cards", "Open", "primary", "normal"),
    ("Bookstore pack", "Zone 2 · Free · 5 cards", "Open", "primary", "normal"),
    ("Print Run pack", "Zone 3 · Needs 200 Speed", "Locked", "secondary", "disabled"),
]


def s08_shop():
    sc = Screen("08_shop", bg_kind="backdrop")
    x0, y0, cw, cb = sc.panel("Shop", "Coins $12,480")
    # tabs
    tabs = ["Packs", "Trails", "Assistants"]
    for i, t in enumerate(tabs):
        sc.button("Tab" + t, x0 + i * 113, y0, 108, 44, t, style=("primary" if i == 0 else "secondary"),
                  state=("active" if i == 0 else "normal"), role="label")
    # heading
    sc.text(x0, y0 + 60, 160, 24, "Free packs", role="title", color=C["white"])
    sc.text(x0 + 160, y0 + 62, cw - 160, 20, "Restock in 4m 12s", role="hint", color=C["muted"], align="right")
    py = y0 + 94
    for name, hint, btn, style, state in SHOP_PACKS:
        sc.row(x0, py, cw, 88, accent=(C["cyan"] if state != "disabled" else None))
        sc.text(x0 + 14, py + 12, cw - 128, 24, name, role="title", color=(C["muted"] if state == "disabled" else C["white"]))
        sc.text(x0 + 14, py + 40, cw - 128, 20, hint, role="hint", color=C["muted"])
        sc.text(x0 + 14, py + 60, cw - 128, 18, "Chance per card", role="hint", color=C["cyanSoft"])
        sc.button("Open" + name, x0 + cw - 110, py + 20, 104, 48, btn, style=style, state=state)
        py += 96
    # restock card
    cy = py + 6
    sc.glass(x0, cy, cw, 104, radius=7, top=C["row1"], bottom=C["row2"], edge=C["cyan"], edge_a=0.28, width=1.2, glow=False)
    sc.text(x0 + 14, cy + 12, 160, 18, "Next free pack", role="label", color=C["cyanSoft"], upper=True)
    sc.text(x0 + 14, cy + 32, 180, 28, "4m 12s", role="title", color=C["white"])
    sc.text(x0 + 14, cy + 64, cw - 28, 20, "Every pack is free. No paid packs.", role="hint", color=C["muted"])
    sc.bar(x0 + 170, cy + 44, 146, 8, 0.58, color=C["cyan"])
    return sc


# ============================================================ 09 settings
def s09_settings():
    sc = Screen("09_settings", bg_kind="backdrop")
    x0, y0, cw, cb = sc.panel("Settings", "Version 0.79.0")
    sc.text(x0, y0 - 2, 120, 18, "Audio", role="label", color=C["cyanSoft"], upper=True)
    sliders = [("Music", "70%", 0.70), ("Effects", "80%", 0.80), ("Ambience", "60%", 0.60)]
    sy = y0 + 24
    for name, val, ratio in sliders:
        sc.row(x0, sy, cw, 54)
        sc.text(x0 + 14, sy + 6, 160, 20, name, role="label", color=C["white"])
        sc.text(x0 + cw - 70, sy + 6, 56, 20, val, role="hint", color=C["muted"], align="right")
        sc.bar(x0 + 14, sy + 34, cw - 28, 8, ratio, color=C["cyan"])
        kx = x0 + 14 + (cw - 28) * ratio
        sc.d.ellipse([S(kx - 9), S(sy + 29), S(kx + 9), S(sy + 47)], fill=rgba(C["white"], 0.96),
                     outline=rgba(C["blueFill"], 1), width=S(2))
        sy += 60
    # performance
    sc.text(x0, sy + 12, 180, 18, "Performance", role="label", color=C["cyanSoft"], upper=True)
    ty = sy + 38
    toggles = [("Slow mode", "Less graphics, same speed.", True), ("FPS meter", "Show frame rate and mode.", False)]
    for name, hint, on in toggles:
        sc.row(x0, ty, cw, 64)
        sc.text(x0 + 14, ty + 11, cw - 86, 22, name, role="label", color=C["white"])
        sc.text(x0 + 14, ty + 35, cw - 86, 20, hint, role="hint", color=C["muted"])
        sc.toggle(x0 + cw - 14 - 52, ty + 17, on)
        ty += 70
    # help
    sc.text(x0, ty + 12, 100, 18, "Help", role="label", color=C["cyanSoft"], upper=True)
    sc.button("ShowHelp", x0, ty + 38, 190, 48, "Show help again", style="secondary")
    sc.text(x0, ty + 98, cw, 40, "Settings save to your account.", role="hint", color=C["muted"])
    return sc


# ============================================================ 10 tutorial / first steps
STEPS = [
    ("Walk to a zone.", "done"),
    ("Hold Pull on a pack.", "now"),
    ("Carry it to your plot.", "todo"),
    ("Tap your plot, then wait 30s.", "todo"),
]


def s10_tutorial():
    sc = Screen("10_tutorial", bg_kind="backdrop")
    x0, y0, cw, cb = sc.panel("First steps", "Step 2 of 4")
    sc.text(x0, y0 - 2, cw, 22, "Four small steps to your first unit.", role="body", color=C["text"])
    sy = y0 + 32
    for i, (text, state) in enumerate(STEPS):
        rh = 70
        accent = C["cyan"] if state == "now" else (GREEN if state == "done" else None)
        sc.row(x0, sy, cw, rh, accent=accent)
        if state == "done":
            cx, cy = x0 + 14 + 15, sy + rh / 2
            sc.d.ellipse([S(cx - 15), S(cy - 15), S(cx + 15), S(cy + 15)], fill=rgba(GREEN, 0.16),
                         outline=rgba(GREEN, 0.7), width=S(1.5))
            sc.d.line([S(cx - 6), S(cy), S(cx - 1), S(cy + 6)], fill=rgba(GREEN, 1), width=S(2.2))
            sc.d.line([S(cx - 1), S(cy + 6), S(cx + 8), S(cy - 6)], fill=rgba(GREEN, 1), width=S(2.2))
        else:
            cx, cy = x0 + 14 + 15, sy + rh / 2
            on = state == "now"
            sc.d.ellipse([S(cx - 15), S(cy - 15), S(cx + 15), S(cy + 15)],
                         fill=rgba(C["blueFill"] if on else C["bg1"], 0.9),
                         outline=rgba(C["cyanSoft"] if on else C["dim"], 0.8 if on else 0.5), width=S(1.5))
            sc.text(cx - 15, cy - 15, 30, 30, str(i + 1), role="label",
                    color=("#ffffff" if on else C["muted"]), align="center", valign="middle")
        sc.text(x0 + 56, sy + 8, cw - 56 - (70 if state == "now" else 20), rh - 16, text, role="label",
                color=(C["white"] if state != "done" else C["muted"]), valign="middle", max_lines=2)
        if state == "now":
            sc.tag(x0 + cw - 62, sy + 24, "Now", C["cyan"], text_color=C["ink"], h=22, pad=8, style="fill")
        sy += rh + 8
    # tip card
    sc.glass(x0, sy + 6, cw, 104, radius=7, top=C["row1"], bottom=C["row2"], edge=C["cyan"], edge_a=0.28, width=1.2, glow=False)
    sc.text(x0 + 14, sy + 16, 160, 22, "Steal tips", role="label", color=C["cyanSoft"], upper=True)
    sc.text(x0 + 14, sy + 36, cw - 28, 24, "Leave the zone to keep the pack.", role="body", color=C["text"])
    sc.text(x0 + 14, sy + 60, cw - 28, 34, "A guardian chases you. Run home to your plot.", role="hint", color=C["muted"], max_lines=2)
    sc.button("Skip", x0, sy + 130, 140, 48, "Skip guide", style="secondary")
    sc.text(x0 + 152, sy + 132, cw - 152, 44, "The guide moves on when you finish a step.", role="hint",
            color=C["muted"], valign="middle")
    return sc


# ============================================================ 11 studio assistants
ASSISTANTS = [
    ("Intern", "Adds +$1/s", "Hired", "Call", "secondary", "normal"),
    ("Editor", "Adds +$10/s", None, "Hire · $15K", "primary", "normal"),
    ("Producer", "Adds +$30/s", None, "Hire · $280K", "secondary", "disabled"),
]


def s11_assistants():
    sc = Screen("11_studio_assistants", bg_kind="backdrop")
    x0, y0, cw, cb = sc.panel("Studio assistants", "Coins $20,000")
    sc.text(x0, y0 - 2, cw, 22, "Each assistant adds coins every second.", role="body", color=C["text"])
    ay = y0 + 32
    for name, hint, tag, btn, style, state in ASSISTANTS:
        sc.row(x0, ay, cw, 96, accent=(GREEN if tag else None))
        sc.text(x0 + 14, ay + 12, 160, 24, name, role="title", color=(C["muted"] if state == "disabled" else C["white"]))
        sc.text(x0 + 14, ay + 42, 170, 20, hint, role="hint", color=C["muted"])
        if tag:
            sc.tag(x0 + 14, ay + 66, tag, GREEN, text_color=GREEN, h=22, pad=8)
            tw = 96
        else:
            tw = 124
        sc.button("Hire" + name, x0 + cw - 14 - 128, ay + 24, 128, 48, btn, style=style, state=state)
        ay += 104
    sc.glass(x0, ay + 14, cw, 118, radius=7, top=C["row1"], bottom=C["row2"], edge=C["cyan"], edge_a=0.28, width=1.2, glow=False)
    sc.text(x0 + 14, ay + 24, cw - 28, 26, "How assistants work", role="title", color=C["white"])
    sc.text(x0 + 14, ay + 54, cw - 28, 64,
            "You can own one assistant at a time. Hiring the next one costs coins and adds more coins per second.",
            role="body", color=C["text"], max_lines=3)
    return sc


SCREEN_FUNCS = [s01_hud, s02_pull_prompt, s03_hatch_reveal, s04_units, s05_speed_gate, s06_rebirth,
                s07_treadmill, s08_shop, s09_settings, s10_tutorial, s11_assistants]
