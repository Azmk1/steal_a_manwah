#!/usr/bin/env python3
"""uiv81_art_panels.py - the six V81 panels at 390x844 (Units, Shop and packs, Rebirth,
Settings, Daily goals, Leaderboard). Each panel has a header, a scroll list item, a selected
state, a locked state and an empty state. Manhwa titles are plain text only.
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from uiv81_art_core import C, TOKENS, VERSION  # noqa: E402
from uiv81_art_painter import Panel, add_empty, add_row  # noqa: E402

# ---------------------------------------------------------------- the six panels
def panel_bottom() -> float:
    return TOKENS["panelY"] + TOKENS["panelH"] - TOKENS["panelPad"] - TOKENS["buttonHeight"]


def empty_height(y: float, cap: float) -> float:
    return max(84.0, min(cap, panel_bottom() - 12 - y))


def panel_units() -> Panel:
    p = Panel("units", "Units")
    y = p.chrome("units", "Units", "5 cards · 1 hidden")
    y = p.section(y, "YOUR UNITS", "+$94/s", C["green"])
    y = add_row(p, y, "selected", "star", "Solo Leveling", "Mythic · Rank 3/5 · +$180/s", chip="Shown")
    y = add_row(p, y, "normal", "eye", "What's Wrong with Secretary Kim?", "Epic · Rank 2/5 · +$21/s · Hidden")
    y = add_row(p, y, "locked", "lock", "Locked slot", "Reach Zone 3 · Needs 200 Speed", locked_icon=True)
    y += TOKENS["sectionGap"]
    y = p.section(y, "EMPTY STATE")
    y = add_empty(p, y, "units", "No units yet", "Go to a zone, hold Pull on a pack, then tap your plot.", h=empty_height(y, 320))
    bx = TOKENS["panelX"] + TOKENS["panelPad"]
    bw = (TOKENS["panelW"] - TOKENS["panelPad"] * 2 - 8) / 2
    by = panel_bottom()
    p.button("button_secondary", bx, by, bw, TOKENS["buttonHeight"], "Show", icon="eye")
    p.button("button_secondary", bx + bw + 8, by, bw, TOKENS["buttonHeight"], "Sell · $450", icon="coin")
    return p


def panel_shop() -> Panel:
    p = Panel("shop", "Shop and packs")
    y = p.chrome("shop", "Shop and packs", "Coins $12,480 · Free packs only")
    x = TOKENS["panelX"] + TOKENS["panelPad"]
    w = TOKENS["panelW"] - TOKENS["panelPad"] * 2 - 6
    tab_w = (w - 16) / 3
    for i, (label, active) in enumerate((("Packs", True), ("Trails", False), ("Assistants", False))):
        tx = x + i * (tab_w + 8)
        p.frame("tab_active" if active else "tab_normal", tx, y, tab_w, 40)
        p.text(tx + tab_w / 2, y + 20, label, 13, "sb", C["textHi"] if active else C["muted"], anchor="mm", role="label")
    y += 40 + 14
    y = p.section(y, "FREE PACKS", "Restock 4m 12s")
    y = add_row(p, y, "selected", "pack", "Newsstand pack", "Zone 1 · Free · 5 cards", chip="Open")
    y = add_row(p, y, "normal", "pack", "Bookstore pack", "Zone 2 · Free · 5 cards")
    y = add_row(p, y, "locked", "lock", "Print Run pack", "Zone 3 · Needs 200 Speed", locked_icon=True)
    y += TOKENS["sectionGap"]
    y = p.section(y, "EMPTY STATE")
    y = add_empty(p, y, "pack", "No packs here", "Every pack is free. Take one from a zone stand and carry it to the Safe Zone.", h=empty_height(y, 320))
    p.button("button_primary", x, panel_bottom(), w, TOKENS["buttonHeight"], "Open Newsstand pack", icon="pack")
    return p


def panel_rebirth() -> Panel:
    p = Panel("rebirth", "Rebirth")
    y = p.chrome("rebirth", "Rebirth", "Rebirth 3 · Income ×1.25")
    x = TOKENS["panelX"] + TOKENS["panelPad"]
    w = TOKENS["panelW"] - TOKENS["panelPad"] * 2 - 6
    # Stat well.
    p.frame("inset_well", x, y, w, 96)
    p.text(x + 14, y + 12, "YOUR SPEED", 13, "sb", C["cyanSoft"], role="label")
    p.text(x + 14, y + 32, "1,250", 30, "sb", C["textHi"], role="display")
    p.text(x + w - 14, y + 48, "Speed needed 1,000", 13, "md", C["muted"], anchor="ra", role="hint")
    p.frame("bar_track", x + 14, y + 76, w - 28, 8)
    p.frame("bar_fill", x + 14, y + 76, w - 28, 8)
    y += 96 + TOKENS["sectionGap"]
    y = p.section(y, "REBIRTH CHECK", "Ready", C["green"])
    y = add_row(p, y, "selected", "check", "Ready to rebirth", "Speed 1,250 · need 1,000 · ×1.25", chip="Ready")
    y = add_row(p, y, "normal", "rebirth", "Keeps cards, units, treadmill", "Resets Speed, coins and upgrades")
    y = add_row(p, y, "locked", "lock", "Next rebirth ×1.5", "Needs 2,500 Speed", locked_icon=True)
    y += TOKENS["sectionGap"]
    y = p.section(y, "EMPTY STATE")
    y = add_empty(p, y, "rebirth", "No rebirths yet", "Reach 1,000 Speed, then rebirth to raise your income multiplier.", h=empty_height(y, 320))
    p.button("button_primary", x, panel_bottom(), w, TOKENS["buttonHeight"], "Rebirth now (×1.25)", icon="rebirth")
    return p


def panel_settings() -> Panel:
    p = Panel("settings", "Settings")
    y = p.chrome("settings", "Settings", "Version " + VERSION)
    y = p.section(y, "AUDIO", "Music 70%")
    y = add_row(p, y, "selected", "music", "Music", "Calm in the base and on plots · 70%", chip="70%", pitch=56)
    y = add_row(p, y, "normal", "effects", "Effects", "Pulls, hatches and UI sounds · 80%", pitch=56)
    y = add_row(p, y, "normal", "ambience", "Ambience", "Zone lanes and wind · 60%", pitch=56)
    y += 8
    y = p.section(y, "PERFORMANCE")
    x = TOKENS["panelX"] + TOKENS["panelPad"]
    w = TOKENS["panelW"] - TOKENS["panelPad"] * 2 - 6
    for label, sub, on, state in (
        ("Slow mode", "Less graphics, same speed.", True, "normal"),
        ("FPS meter", "Show frame rate and mode.", False, "normal"),
        ("More options", "Locked · Comes later", False, "locked"),
    ):
        p.frame("list_item" if state == "normal" else "list_item_locked", x, y, w, 48)
        p.text(x + 14, y + 6, label, 15, "sb", C["textHi"] if state == "normal" else C["disabled"], max_w=w - 90, role="body")
        p.text(x + 14, y + 26, sub, 13, "md", C["muted"] if state == "normal" else C["disabled"], max_w=w - 90, role="hint")
        if state == "locked":
            p.icon("lock", x + w - 26, y + 24, 18, C["disabled"])
        else:
            p.frame("toggle_on" if on else "toggle_off", x + w - 60, y + 10, 48, 28)
        y += 56
    y += TOKENS["sectionGap"]
    y = p.section(y, "EMPTY STATE")
    y = add_empty(p, y, "settings", "Nothing else to set", "Each zone lane keeps its own music loop.", h=empty_height(y, 120))
    p.button("button_secondary", x, panel_bottom(), w, TOKENS["buttonHeight"], "Show help again", icon="info")
    return p


def panel_daily() -> Panel:
    p = Panel("daily", "Daily goals")
    y = p.chrome("daily", "Daily goals", "Daily streak 4 days")
    y = p.section(y, "TODAY", "New goals every day")
    y = add_row(p, y, "selected", "check", "Open 3 free packs", "Progress 3/3 · Reward +$500", chip="Claim")
    y = add_row(p, y, "normal", "units", "Hatch 2 units", "Progress 1/2 · Reward +$250")
    y = add_row(p, y, "locked", "lock", "Reach 2,000 Speed", "Needs 2,000 Speed · Reward +$1,000", locked_icon=True)
    y += TOKENS["sectionGap"]
    y = p.section(y, "EMPTY STATE")
    y = add_empty(p, y, "check", "All done for today", "New goals every day. Come back tomorrow for 3 fresh goals.", h=empty_height(y, 320))
    x = TOKENS["panelX"] + TOKENS["panelPad"]
    w = TOKENS["panelW"] - TOKENS["panelPad"] * 2 - 6
    p.button("button_primary", x, panel_bottom(), w, TOKENS["buttonHeight"], "Claim +$500", icon="coin")
    return p


def panel_leaderboard() -> Panel:
    p = Panel("leaderboard", "Leaderboard")
    y = p.chrome("ranks", "Leaderboard", "Top 10 · Income per second")
    y = p.section(y, "TOP 10", "You: #1")
    x = TOKENS["panelX"] + TOKENS["panelPad"]
    w = TOKENS["panelW"] - TOKENS["panelPad"] * 2 - 6
    # Ranked rows use the same list item assets; the selected row is the player's own rank.
    y = add_row(p, y, "selected", "ranks", "1  AzmK (You)", "Rebirth 3 · +$940/s", chip="You")
    y = add_row(p, y, "normal", "ranks", "2  Kim_SF", "Rebirth 2 · +$712/s")
    y = add_row(p, y, "normal", "ranks", "3  Minjun", "Rebirth 2 · +$655/s")
    y = add_row(p, y, "locked", "lock", "Top 10 only", "Reach +$500/s to enter the board", locked_icon=True)
    y += 8
    y = p.section(y, "EMPTY STATE")
    y = add_empty(p, y, "ranks", "No scores yet", "Earn income per second to appear on the board.", h=empty_height(y, 320))
    p.button("button_secondary", x, panel_bottom(), w, TOKENS["buttonHeight"], "Refresh", icon="rebirth")
    return p


PANELS = [panel_units, panel_shop, panel_rebirth, panel_settings, panel_daily, panel_leaderboard]
PANEL_FILES = [
    ("units", "01_units_390x844.png"),
    ("shop", "02_shop_and_packs_390x844.png"),
    ("rebirth", "03_rebirth_390x844.png"),
    ("settings", "04_settings_390x844.png"),
    ("daily", "05_daily_goals_390x844.png"),
    ("leaderboard", "06_leaderboard_390x844.png"),
]


