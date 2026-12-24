#!/usr/bin/env python3
"""look_v64.py -- 0.64.0 Live Look Proof: full look set of the live 0.63.0 HUD.

Renders every player-facing HUD screen at 640x360, 844x390 and 1080x1920 into
promo/look_v64/ using the render_v63 renderer (same live data, fonts, fit rules
and checks), then builds one labelled contact sheet per phone size plus an
index and a README.

Run from devtools/:
    PATH=<lune dir>:$PATH PYTHONPATH=/tmp/pylib python3 layout/look_v64.py
Exit 0 when the set is clean, 1 when the checks find a fault.
"""
from __future__ import annotations

import json
import math
import os
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import render_v63 as base
from look_v64_screens import LookScreens

ROOT = Path(__file__).resolve().parent
DEVTOOLS = ROOT.parent
REPO = DEVTOOLS.parent
OUT_DIR = REPO / "promo" / "look_v64"
FONT_DIR = REPO / "promo" / "trailer" / "fonts"

# Tile order for the contact sheets: (label, filename stem without _WxH, kind)
SCREENS = [
    ("Top bar (coins, Speed, income)", "hud_topbar_1480", "hud"),
    ("Speed ring billboard (LV 2, $320)", "ring_lv2", "hud"),
    ("Treadmill prompt (NEXT $123.5K)", "treadmill_prompt_next6", "hud"),
    ("SPEED panel", "speed_panel_lv2", "panel"),
    ("TRAILS panel", "trails_panel_rich", "panel"),
    ("SUMMON panel", "summons_panel_rich", "panel"),
    ("DAILY GOALS panel", "daily_panel", "panel"),
    ("LEADERBOARD panel", "leaderboard_panel", "panel"),
    ("PACK INFO panel", "pack_info_panel", "panel"),
    ("HATCH results popup", "hatch_results", "panel"),
    ("UNITS grid", "units_panel", "panel"),
    ("UNITS detail page", "units_detail", "panel"),
    ("First-run guide (step 4 of 4)", "firsthelp_guide_step4", "card"),
    ("WELCOME BACK daily gift card", "welcome_back_daily", "card"),
    ("WELCOME BACK returning-player card", "welcome_back_return", "card"),
    ("SETTINGS panel", "settings_panel", "panel"),
]
EXTRA = [
    ("firsthelp_guide_step1", "First-run guide (step 1 of 4)"),
    ("firsthelp_guide_step2", "First-run guide (step 2 of 4)"),
    ("firsthelp_guide_step3", "First-run guide (step 3 of 4)"),
]
SIZES = ["640x360", "844x390", "1080x1920"]


class LookR(LookScreens, base.R):
    pass


def load_data():
    lune = os.environ.get("LUNE") or shutil.which("lune")
    if not lune:
        print("lune not found on PATH (set LUNE or add it to PATH)", file=sys.stderr)
        return None
    proc = subprocess.run([lune, "run", str(ROOT / "dump_v63.luau")], cwd=str(DEVTOOLS), capture_output=True, text=True)
    if proc.returncode != 0:
        print("dump_v63.luau failed:\n" + proc.stderr[:2000], file=sys.stderr)
        return None
    line = [l for l in proc.stdout.splitlines() if l.strip().startswith("{")][-1]
    data = json.loads(line)
    for k, v in data.get("rarity", {}).items():
        if isinstance(v, list) and len(v) == 3:
            base.RARITY[k] = tuple(v)
    data["maxCardRank"] = data.get("maxCardRank", 5)
    return data


def render_all(r):
    for st in r.screens:
        r.topbar_screen(st, "1480", 1480, speed="124", card_inc=94, helper_inc=30)
        r.ring_screen(st, "lv2")
        r.treadmill_prompt(st, "next6", 12, "NEXT $123.5K  +895 SPEED")
        r.speed_panel(st, "lv2")
        r.trails_panel(st, "rich")
        r.summons_panel(st, "rich")
        r.daily_panel(st)
        r.leaderboard_panel(st)
        r.pack_panel(st)
        r.results_popup(st)
        r.units_panel(st)
        r.units_detail(st)
        for step in (1, 2, 3, 4):
            r.firsthelp_screen(st, step)
        r.welcome_back_comeback(st)
        r.welcome_back_return(st)
        r.settings_panel(st)


def pick(name_stem, size):
    """First file for this screen at this size (scroll page _s0 is fine)."""
    exact = OUT_DIR / f"{name_stem}_{size}.png"
    if exact.exists():
        return exact
    cands = sorted(OUT_DIR.glob(f"{name_stem}_{size}_s*.png"))
    return cands[0] if cands else None


def contact_sheet(size, title):
    thumb_w = 380
    cols = 4
    pad = 16
    label_h = 34
    head_h = 76
    f_head = ImageFont.truetype(str(FONT_DIR / "Michroma-Regular.ttf"), 22)
    f_sub = ImageFont.truetype(str(FONT_DIR / "Rajdhani-Medium.ttf"), 16)
    f_lab = ImageFont.truetype(str(FONT_DIR / "Rajdhani-Bold.ttf"), 17)
    tiles = []
    for label, stem, _kind in SCREENS:
        p = pick(stem, size)
        if p is None:
            print(f"missing tile {stem}_{size}", file=sys.stderr)
            continue
        im = Image.open(p).convert("RGB")
        th = int(round(im.height * thumb_w / im.width))
        tiles.append((label, p.name, im.resize((thumb_w, th), Image.LANCZOS)))
    rows = math.ceil(len(tiles) / cols) if tiles else 0
    cell_h = (max(t[2].height for t in tiles) if tiles else 200) + label_h + pad
    sheet_w = pad + cols * (thumb_w + pad)
    sheet_h = head_h + rows * cell_h + pad
    sheet = Image.new("RGB", (sheet_w, sheet_h), (5, 14, 30))
    dr = ImageDraw.Draw(sheet)
    dr.text((pad, 14), "STEAL A MANHWA PACK  -  0.63.0 HUD LOOK SET", font=f_head, fill=(240, 248, 255))
    dr.text((pad, 46), f"{title}  -  {len(tiles)} screens  -  promo/look_v64  -  live build 0.63.0 (Roblox v58)", font=f_sub, fill=(120, 226, 255))
    for i, (label, fname, im) in enumerate(tiles):
        col, row = i % cols, i // cols
        x = pad + col * (thumb_w + pad)
        y = head_h + row * cell_h
        dr.rectangle([x - 1, y - 1, x + thumb_w, y + im.height], outline=(0, 212, 255))
        sheet.paste(im, (x, y))
        dr.text((x, y + im.height + 4), label, font=f_lab, fill=(240, 248, 255))
        dr.text((x, y + im.height + 18), fname, font=f_sub, fill=(142, 172, 208))
    out = OUT_DIR / f"contact_sheet_{size}.png"
    sheet.save(out)
    return out, len(tiles)


def write_index(r, sheets):
    by_name = {}
    for res in r.results:
        by_name.setdefault(res["screen"], []).append(res)
    lines = []
    lines.append("# Look set index - Steal a Manhwa Pack 0.63.0 (Roblox v58)")
    lines.append("")
    lines.append("Rendered by `devtools/layout/dump_v63.luau` + `devtools/layout/look_v64.py` with the real Michroma and Rajdhani fonts and the live 0.63.0 geometry and strings.")
    lines.append("Every screen is saved at 640x360, 844x390 and 1080x1920. Scrolling panels also save each scroll step as `_s<px>`.")
    lines.append("")
    lines.append("## Contact sheets")
    lines.append("")
    for path, n in sheets:
        lines.append(f"- [`{path.name}`]({path.name}) - {n} tiles, labelled")
    lines.append("")
    lines.append("## Tiles on the contact sheets")
    lines.append("")
    lines.append("| # | Tile | Files (one per size) |")
    lines.append("| --- | --- | --- |")
    for i, (label, stem, _kind) in enumerate(SCREENS, 1):
        lines.append(f"| {i} | {label} | `{stem}_640x360*.png`, `{stem}_844x390*.png`, `{stem}_1080x1920*.png` |")
    lines.append("")
    lines.append("Extra files not on the sheets: first-run guide steps 1-3 (`firsthelp_guide_step{1,2,3}_*`).")
    lines.append("")
    lines.append("## Results per screen")
    lines.append("")
    lines.append("| Screen (report key) | Pages 640 / 844 / 1080 | Size | Faults |")
    lines.append("| --- | --- | --- | --- |")
    for res in r.results:
        lines.append(f"| `{res['screen']}` | {res['pages']} | {res['size']} | {res['issues']} |")
    lines.append("")
    (OUT_DIR / "index.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


def write_readme(r, sheets, faults, squeezes, n_files):
    lines = []
    lines.append("# Look set v64 - Steal a Manhwa Pack 0.63.0 (Roblox v58)")
    lines.append("")
    lines.append("Art and docs only: `Place1.rbxl` is unchanged and the live build stays 0.63.0 (Roblox v58).")
    lines.append("The set draws the real 0.63.0 HUD headlessly with the live values from `devtools/layout/dump_v63.luau` and the real Michroma / Rajdhani fonts.")
    lines.append("")
    lines.append(f"- Screens: {len(SCREENS)} on each sheet (+ steps 1-3 of the first-run guide as extra files)")
    lines.append(f"- Sizes: 640x360, 844x390, 1080x1920")
    lines.append(f"- Files: {n_files} PNGs + 3 contact sheets + `index.md` + `report.txt`")
    lines.append(f"- Check result: {'CLEAN (0 faults)' if faults == 0 else str(faults) + ' faults, listed in report.txt'}")
    lines.append("")
    lines.append("## Contact sheets")
    lines.append("")
    for path, n in sheets:
        lines.append(f"- [`{path.name}`]({path.name}) - {n} labelled tiles for that phone size")
    lines.append("")
    lines.append("## What each tile is")
    lines.append("")
    for i, (label, stem, _kind) in enumerate(SCREENS, 1):
        lines.append(f"{i}. **{label}** - `{stem}_<size>.png`")
    lines.append("")
    lines.append("Each tile is a full HUD screen: top bar with $1,480 coins, Speed 124 and income; the Speed ring billboard on the plot; the treadmill prompt; and the SPEED, TRAILS, SUMMON, DAILY GOALS, LEADERBOARD, PACK INFO, UNITS (grid and detail), SETTINGS panels, the HATCH results popup, the first-run guide card and both WELCOME BACK cards.")
    lines.append("")
    lines.append("Sample data: 12,480 coins for panels (999,999 on the TRAILS and SUMMON price check), five saved units with one hidden unit and one duplicate pair, SLOW MODE on, SOUND ON, music 70%, effects 80%, ambience 60%.")
    lines.append("")
    lines.append("## Checks")
    lines.append("")
    lines.append("Each render is checked for text fit (12 px floor), labels under a button, labels or tiles past the scroll well or panel edge, overlapping tap targets, tap targets under 44 px, and cards or panels inside the Roblox top bar (36 px) or the phone home bar (34 px).")
    lines.append("")
    if faults == 0:
        lines.append("The set is clean: 0 layout faults.")
    else:
        lines.append(f"The set is NOT clean: {faults} fault lines in [`report.txt`](report.txt) from five real HUD faults. Place code was not changed (0.64.0 is art and docs only); these are left for the next code stage.")
        lines.append("")
        lines.append("1. **UNITS grid, 640x360 and 844x390** - tiles are sized from the design-width panel (`GuiTheme.unitCellWidth(panelW - 28, cols)`) inside the raw-pixel ScrollingFrame, and `GuiTheme.unitsColumns(virtualW)` picks 4 desktop columns on landscape phones whose virtualW is 800 or more. The 2nd-4th column tiles cross the panel inner edge (up to 111 px at 640x360 and 293 px at 844x390) and their labels are clipped at the grid edge.")
        lines.append("2. **UNITS grid HIDE/SELL and UNITS detail BACK/HIDE, 1080x1920** - those buttons use `GuiLayout.touchTargetSize(30, hudScale)` inside a raw-pixel panel; at hudScale 1.35 the floor comes out at 33 px (tile HIDE 106x33 and 50x33, SELL 50x33, detail BACK 153x33 and HIDE 353x33).")
        lines.append("3. **SETTINGS MuteToggle, 1080x1920** - 132x42 px (`touchTargetSize(42, hudScale)` at hudScale 1.35), 2 px under the 44 px floor.")
        lines.append("4. **UNITS detail page, 640x360 and 844x390** - `updateSelectedPreview` computes `detailH` from the design-height panel while the detail card is raw pixels; the viewer, name and buttons sit below the card and cross the panel edge (up to 132 px for the viewer and 300 px for the buttons).")
        lines.append("5. **WELCOME BACK daily gift card, 640x360 and 844x390** - the line box (16,74,288,42) runs under the CONTINUE button (top at y 92 design px because the button is 74 px tall at hudScale 0.6); the line sits under the button by 19.4 px at 640x360 and 13.4 px at 844x390.")
        lines.append("")
        lines.append("The other 11 screen tiles are clean at all three sizes.")
    if squeezes:
        lines.append("")
        lines.append(f"{squeezes} label-box squeezes at the 12 px floor are listed in `report.txt` (not faults by themselves).")
    lines.append("")
    lines.append("Not verified: no Studio or device playtest. The renderer draws at the viewport size in raw screen pixels; world billboards use a fixed near-camera pixel size.")
    lines.append("")
    (OUT_DIR / "README.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


def main():
    base.OUT_DIR = OUT_DIR
    data = load_data()
    if data is None:
        return 2
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for f in OUT_DIR.glob("*.png"):
        f.unlink()
    r = LookR(data)
    render_all(r)

    report = []
    report.append("0.64.0 Live Look Proof - look set of the live 0.63.0 HUD (Roblox v58)")
    report.append("viewports: 640x360, 844x390, 1080x1920; renders: " + str(len(r.files)))
    report.append("layout faults: " + str(len(r.issues)))
    for i in r.issues:
        report.append("  FAULT " + i)
    if r.spills:
        report.append(f"label-box squeezes at the 12 px floor (not a visible fault on their own): {len(r.spills)}")
        for sp in r.spills:
            report.append("  squeeze " + sp)
    (OUT_DIR / "report.txt").write_text("\n".join(report) + "\n", encoding="utf-8")

    sheets = []
    for size in SIZES:
        title = {"640x360": "Small phone landscape", "844x390": "Phone landscape", "1080x1920": "Tall phone portrait"}[size]
        sheets.append(contact_sheet(size, title))
    write_index(r, sheets)
    write_readme(r, sheets, len(r.issues), len(r.spills), len(r.files))
    print("\n".join(l for l in report if not l.startswith("  squeeze")))
    if r.spills:
        print(f"({len(r.spills)} label-box squeezes listed in report.txt)")
    print("contact sheets: " + ", ".join(p.name for p, _ in sheets))
    return 0 if not r.issues else 1


if __name__ == "__main__":
    sys.exit(main())
