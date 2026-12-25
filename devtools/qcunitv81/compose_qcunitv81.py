#!/usr/bin/env python3
"""compose_qcunitv81.py - add labels to the 54 software renders and write promo/qcunitv81/.

Reads the raw Blender frames from --raw (default /tmp/qcunitv81_raw) and writes:
  promo/qcunitv81/<id>_before.png, <id>_after.png   390x844, labelled SOFTWARE RENDER
  promo/qcunitv81/contact_sheet_stage1.png         15 stage 1 units, before | after
  promo/qcunitv81/contact_sheet_stage2.png         10 stage 2 units, before | after
  promo/qcunitv81/contact_sheet_guardians.png      2 stage 2 guardians, before | after
  promo/qcunitv81/contact_sheet.png                all 27 characters
  promo/qcunitv81/README.md                        file list + labels
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
OUT = REPO / "promo" / "qcunitv81"
W, H = 390, 844
LABEL = "SOFTWARE RENDER - not Roblox Studio"


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def font(size: int, bold: bool = False):
    names = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    ]
    for n in names:
        if Path(n).exists():
            try:
                return ImageFont.truetype(n, size)
            except OSError:
                pass
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


F_BIG = font(14, True)
F_SM = font(11)
F_TINY = font(10)


def caption(img: Image.Image, line1: str, line2: str, tag: str, rarity_hex: str) -> Image.Image:
    img = img.convert("RGB")
    d = ImageDraw.Draw(img, "RGBA")
    bar_h = 62
    d.rectangle([0, 0, W, bar_h], fill=(5, 20, 40, 235))
    accent = hex_to_rgb(rarity_hex)
    d.line([(0, bar_h), (W, bar_h)], fill=accent, width=3)
    tag_col = (255, 212, 71) if tag == "BEFORE" else (0, 212, 255)
    d.text((8, 7), line1[:42], fill=(235, 244, 255), font=F_BIG)
    d.text((8, 26), line2[:50], fill=accent, font=F_SM)
    d.text((8, 41), LABEL, fill=(160, 180, 205), font=F_TINY)
    # tag pill on the right
    tw = d.textlength(tag, font=F_SM) + 14
    d.rounded_rectangle([W - tw - 8, 7, W - 8, 25], radius=6, fill=tag_col)
    d.text((W - tw - 1, 10), tag, fill=(5, 20, 40), font=F_SM)
    return img


def make_sheet(items: list[tuple[str, Image.Image, Image.Image]], cols: int, out_path: Path) -> None:
    tw, th = 195, 422
    gap = 8
    head = 44
    rows = (len(items) + cols - 1) // cols
    sw = cols * (tw * 2 + gap) + gap
    sh = head + rows * (th + gap) + gap
    sheet = Image.new("RGB", (sw, sh), (5, 20, 40))
    d = ImageDraw.Draw(sheet)
    d.text((10, 12), f"Unit Look QC V81 - {LABEL} (390x844 frames, shown at 195x422)", fill=(0, 212, 255), font=F_BIG)
    d.text((10, 28), "Each pair: BEFORE (left) | AFTER (right), character next to a standard R15 dummy", fill=(200, 220, 240), font=F_TINY)
    for i, (_cid, before, after) in enumerate(items):
        r, c = divmod(i, cols)
        x = gap + c * (tw * 2 + gap)
        y = head + gap + r * (th + gap)
        sheet.paste(before.resize((tw, th), Image.LANCZOS), (x, y))
        sheet.paste(after.resize((tw, th), Image.LANCZOS), (x + tw, y))
        d.rectangle([x, y, x + tw * 2, y + th], outline=(30, 70, 110))
    sheet.save(out_path)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", default="/tmp/qcunitv81_raw")
    args = ap.parse_args()
    raw = Path(args.raw)
    OUT.mkdir(parents=True, exist_ok=True)
    data = json.loads((HERE / "qcunit_v81.json").read_text(encoding="utf-8"))
    audit = json.loads((HERE / "audit_v81.json").read_text(encoding="utf-8"))
    rows = {r["id"]: r for r in audit["rows"]}
    metrics_path = HERE / "render_metrics.json"
    metrics = json.loads(metrics_path.read_text(encoding="utf-8")) if metrics_path.exists() else {}

    groups = {"stage1": [], "stage2": [], "stage2-guardian": []}
    report = {}
    for s in data["stage1Units"]:
        cid = s["unit"]
        r = rows[cid]
        pair = []
        for tag in ("before", "after"):
            im = Image.open(raw / f"{cid}_{tag}.png")
            if im.size != (W, H):
                raise SystemExit(f"{cid}_{tag}.png is {im.size}, expected {W}x{H}")
            line1 = f"{cid}  {s['manhwa']}"
            line2 = f"Stage 1 colour + swap  r30 {s['read30Before']}->{s['read30After']}"
            out = caption(im, line1, line2, tag.upper(), r["rarityHex"])
            out.save(OUT / f"{cid}_{tag}.png")
            pair.append(out)
        groups["stage1"].append((cid, pair[0], pair[1]))
        report[cid] = {"before": f"promo/qcunitv81/{cid}_before.png", "after": f"promo/qcunitv81/{cid}_after.png", "size": [W, H]}
    for s in data["stage2Units"]:
        cid = s["unit"]
        r = rows[cid]
        pair = []
        for tag in ("before", "after"):
            im = Image.open(raw / f"{cid}_{tag}.png")
            if im.size != (W, H):
                raise SystemExit(f"{cid}_{tag}.png is {im.size}, expected {W}x{H}")
            line1 = f"{cid}  {s['manhwa']}"
            line2 = f"Stage 2 new meshes  acc tris {s['build']['accessoryTriangles']}/{s['budget']}"
            out = caption(im, line1, line2, tag.upper(), r["rarityHex"])
            out.save(OUT / f"{cid}_{tag}.png")
            pair.append(out)
        groups["stage2"].append((cid, pair[0], pair[1]))
        report[cid] = {"before": f"promo/qcunitv81/{cid}_before.png", "after": f"promo/qcunitv81/{cid}_after.png", "size": [W, H]}
    for s in data["stage2Guardians"]:
        cid = s["guardian"]
        r = rows[cid]
        pair = []
        for tag in ("before", "after"):
            im = Image.open(raw / f"{cid}_{tag}.png")
            if im.size != (W, H):
                raise SystemExit(f"{cid}_{tag}.png is {im.size}, expected {W}x{H}")
            line1 = f"{cid}  {s['name']}  ({s['manhwa']})"
            line2 = f"Stage 2 guardian  acc tris {s['build']['accessoryTriangles']}/{s['budget']}"
            out = caption(im, line1, line2, tag.upper(), s["accent"])
            out.save(OUT / f"{cid}_{tag}.png")
            pair.append(out)
        groups["stage2-guardian"].append((cid, pair[0], pair[1]))
        report[cid] = {"before": f"promo/qcunitv81/{cid}_before.png", "after": f"promo/qcunitv81/{cid}_after.png", "size": [W, H]}

    make_sheet(groups["stage1"], 2, OUT / "contact_sheet_stage1.png")
    make_sheet(groups["stage2"], 2, OUT / "contact_sheet_stage2.png")
    make_sheet(groups["stage2-guardian"], 1, OUT / "contact_sheet_guardians.png")
    all_items = groups["stage1"] + groups["stage2"] + groups["stage2-guardian"]
    make_sheet(all_items, 2, OUT / "contact_sheet.png")

    (HERE / "render_report.json").write_text(json.dumps({"renderer": "Blender 4.5 Cycles CPU, software render", "notStudio": True, "frames": 54, "size": [W, H], "characters": report}, indent=1) + "\n", encoding="utf-8")

    lines = [
        "# Unit Look QC V81 - software renders",
        "",
        "**SOFTWARE RENDER - not Roblox Studio screenshots.** Headless Blender 4.5 Cycles CPU renders",
        "at 390x844 (phone shape), each character next to a standard Roblox R15 dummy. Before and",
        "after frames use the same camera, lights and ground.",
        "",
        "- Before: the current live GLB (`blender/units_v76`, `blender/units_v77`, `guardians/out_v78`).",
        "- After stage 1 (15 units): the same GLB with the V81 `MeshPart.Color` tint multiplied into the",
        "  accessory vertex colours and the V81 material set (SmoothPlastic / Neon).",
        "- After stage 2 (10 units + g6, g4): the new model built under `devtools/qcunitv81/models/`.",
        "- The material change is an approximation in this render (emission is dialled down on Neon parts).",
        "",
        "## Files",
        "",
        f"54 frames (`<id>_before.png`, `<id>_after.png`), 27 characters: 15 stage 1 units, 10 stage 2 units, 2 stage 2 guardians.",
        "",
        "- `contact_sheet_stage1.png` - 15 pairs",
        "- `contact_sheet_stage2.png` - 10 pairs",
        "- `contact_sheet_guardians.png` - 2 pairs",
        "- `contact_sheet.png` - all 27 pairs",
        "",
        "## Characters",
        "",
        "| Id | Name | Stage | Before | After |",
        "| --- | --- | --- | --- | --- |",
    ]
    for s in data["stage1Units"]:
        cid = s["unit"]
        lines.append(f"| {cid} | {s['manhwa']} | 1 | `{cid}_before.png` | `{cid}_after.png` |")
    for s in data["stage2Units"]:
        cid = s["unit"]
        lines.append(f"| {cid} | {s['manhwa']} | 2 | `{cid}_before.png` | `{cid}_after.png` |")
    for s in data["stage2Guardians"]:
        cid = s["guardian"]
        lines.append(f"| {cid} | {s['name']} | 2 (guardian) | `{cid}_before.png` | `{cid}_after.png` |")
    (OUT / "README.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"composed 54 frames + 4 contact sheets in {OUT}")


if __name__ == "__main__":
    main()
