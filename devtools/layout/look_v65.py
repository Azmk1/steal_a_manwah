#!/usr/bin/env python3
"""look_v65.py -- 0.65.0 Units Grid and Welcome Back Faults: re-render of the four fixed screens.

Renders UNITS grid, UNITS detail, SETTINGS and the daily WELCOME BACK card at
640x360, 844x390 and 1080x1920 into promo/look_v65/ using the render_v63 renderer
with the live 0.65.0 geometry (dump_v63.luau), then builds one labelled contact
sheet per phone size plus an index, a README and the report.

Run from devtools/:
    PATH=<lune dir>:$PATH PYTHONPATH=/tmp/pylib python3 layout/look_v65.py
Exit 0 when the set is clean, 1 when the checks find a fault.
"""
from __future__ import annotations

import json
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
OUT_DIR = REPO / "promo" / "look_v65"
FONT_DIR = REPO / "promo" / "trailer" / "fonts"

SCREENS = [
    ("UNITS grid", "units_panel", "panel"),
    ("UNITS detail page", "units_detail", "panel"),
    ("SETTINGS panel", "settings_panel", "panel"),
    ("Daily WELCOME BACK card", "welcome_back_daily", "card"),
]
SIZES = [("640x360", "Small phone landscape"), ("844x390", "Phone landscape"), ("1080x1920", "Tall phone portrait")]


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
        r.units_panel(st)
        r.units_detail(st)
        r.settings_panel(st)
        r.welcome_back_comeback(st)


def contact_sheet(size, title):
    thumb_w = 380
    cols = 4
    pad = 16
    label_h = 40
    head_h = 76
    f_head = ImageFont.truetype(str(FONT_DIR / "Michroma-Regular.ttf"), 22)
    f_sub = ImageFont.truetype(str(FONT_DIR / "Rajdhani-Medium.ttf"), 16)
    f_lab = ImageFont.truetype(str(FONT_DIR / "Rajdhani-Bold.ttf"), 17)
    tiles = []
    for label, stem, _kind in SCREENS:
        p = OUT_DIR / f"{stem}_{size}.png"
        if not p.exists():
            p = OUT_DIR / f"{stem}_{size}_s0.png"
        if not p.exists():
            print(f"missing tile {stem}_{size}", file=sys.stderr)
            continue
        im = Image.open(p).convert("RGB")
        th = int(round(im.height * thumb_w / im.width))
        tiles.append((label, p.name, im.resize((thumb_w, th), Image.LANCZOS)))
    rows = 1
    cell_h = (max(t[2].height for t in tiles) if tiles else 200) + label_h + pad
    sheet_w = pad + cols * (thumb_w + pad)
    sheet_h = head_h + rows * cell_h + pad
    sheet = Image.new("RGB", (sheet_w, sheet_h), (5, 14, 30))
    dr = ImageDraw.Draw(sheet)
    dr.text((pad, 14), "STEAL A MANHWA PACK  -  0.65.0 FIXED SCREENS", font=f_head, fill=(240, 248, 255))
    dr.text((pad, 46), f"{title}  -  {len(tiles)} screens  -  promo/look_v65  -  version 0.65.0 (Roblox v59)", font=f_sub, fill=(120, 226, 255))
    for i, (label, fname, im) in enumerate(tiles):
        col, row = i % cols, i // cols
        x = pad + col * (thumb_w + pad)
        y = head_h + row * cell_h
        dr.rectangle([x - 1, y - 1, x + thumb_w, y + im.height], outline=(0, 212, 255))
        sheet.paste(im, (x, y))
        dr.text((x, y + im.height + 4), label, font=f_lab, fill=(240, 248, 255))
        dr.text((x, y + im.height + 20), fname, font=f_sub, fill=(142, 172, 208))
    out = OUT_DIR / f"contact_sheet_{size}.png"
    sheet.save(out)
    return out, len(tiles)


def write_index(r, sheets):
    lines = [
        "# Look set index - Steal a Manhwa Pack 0.65.0 (Roblox v59)",
        "",
        "Rendered by `devtools/layout/dump_v63.luau` + `devtools/layout/look_v65.py` with the real Michroma and Rajdhani fonts and the live 0.65.0 geometry and strings.",
        "Each of the four fixed screens is saved at 640x360, 844x390 and 1080x1920.",
        "",
        "## Contact sheets",
        "",
    ]
    for path, n in sheets:
        lines.append(f"- [`{path.name}`]({path.name}) - {n} tiles, labelled")
    lines += [
        "",
        "## Tiles on the contact sheets",
        "",
        "| # | Tile | Files (one per size) |",
        "| --- | --- | --- |",
    ]
    for i, (label, stem, _kind) in enumerate(SCREENS, 1):
        lines.append(f"| {i} | {label} | `{stem}_640x360.png`, `{stem}_844x390.png`, `{stem}_1080x1920.png` |")
    lines += [
        "",
        "## Results per screen",
        "",
        "| Screen (report key) | Size | Faults |",
        "| --- | --- | --- |",
    ]
    for res in r.results:
        lines.append(f"| `{res['screen']}` | {res['size']} | {res['issues']} |")
    lines.append("")
    (OUT_DIR / "index.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


def write_readme(r, sheets, faults, squeezes, n_files):
    lines = [
        "# Look set v65 - Steal a Manhwa Pack 0.65.0 (Roblox v59)",
        "",
        "Re-render of the four screens fixed in 0.65.0: UNITS grid, UNITS detail, SETTINGS and the daily WELCOME BACK card.",
        "The set draws the real 0.65.0 HUD headlessly with the live values from `devtools/layout/dump_v63.luau` and the real Michroma / Rajdhani fonts.",
        "",
        "- Screens: 4 (UNITS grid, UNITS detail, SETTINGS, daily WELCOME BACK card)",
        "- Sizes: 640x360, 844x390, 1080x1920",
        f"- Files: {n_files} PNGs + 3 contact sheets + `index.md` + `report.txt`",
        f"- Check result: {'CLEAN (0 faults)' if faults == 0 else str(faults) + ' faults, listed in report.txt'}",
        "",
        "## Contact sheets",
        "",
    ]
    for path, n in sheets:
        lines.append(f"- [`{path.name}`]({path.name}) - {n} labelled tiles for that phone size")
    lines += [
        "",
        "## Checks",
        "",
        "Each render is checked for text fit (12 px floor), labels under a button, labels or tiles past the scroll well or panel edge, overlapping tap targets, tap targets under 44 px, and cards or panels inside the Roblox top bar (36 px) or the phone home bar (34 px).",
        "",
    ]
    if faults == 0:
        lines.append("The set is clean: 0 layout faults on all four screens at all three sizes.")
    else:
        lines.append(f"The set is NOT clean: {faults} fault lines in [`report.txt`](report.txt).")
    if squeezes:
        lines += ["", f"{squeezes} label-box squeezes at the 12 px floor are listed in `report.txt` (not faults by themselves)."]
    lines += [
        "",
        "History: the 0.64.0 proof of the live 0.63.0 HUD stays in `promo/look_v64/`; its report lists the five faults fixed here.",
        "",
        "Not verified: no Studio or device playtest. The renderer draws at the viewport size in raw screen pixels; world billboards use a fixed near-camera pixel size.",
        "",
    ]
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

    report = [
        "0.65.0 Units Grid and Welcome Back Faults - re-render of the four fixed screens (Roblox v59)",
        "screens: units_panel, units_detail, settings_panel, welcome_back_daily",
        "viewports: 640x360, 844x390, 1080x1920; renders: " + str(len(r.files)),
        "layout faults: " + str(len(r.issues)),
    ]
    for i in r.issues:
        report.append("  FAULT " + i)
    if r.spills:
        report.append(f"label-box squeezes at the 12 px floor (not a visible fault on their own): {len(r.spills)}")
        for sp in r.spills:
            report.append("  squeeze " + sp)
    (OUT_DIR / "report.txt").write_text("\n".join(report) + "\n", encoding="utf-8")

    sheets = []
    for size, title in SIZES:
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
