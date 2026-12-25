#!/usr/bin/env python3
"""compose_helpers_s2.py - labels, reference sheets, promo README and render report (stage 2).

Copies the 18 raw frames (3 helpers x before/after x front/side/three_quarter) into
promo/qchelpers_v81/s2/ with captions, writes one before/after reference sheet per helper
(<helper>_refsheet_s2.png), contact_sheet_s2.png, README.md and render_report_s2.json
(devtools/qchelpersv81/s2/render_report_s2.json). SOFTWARE RENDER - not Roblox Studio.

Run from the repo root:
  python3 devtools/qchelpersv81/s2/compose_helpers_s2.py --raw ../logs/s2_raw
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent.parent
PROMO = REPO / "promo" / "qchelpers_v81" / "s2"
HELPERS = [("helper_intern", "Intern"), ("helper_editor", "Editor"), ("helper_producer", "Producer")]
VIEWS = [("front", "FRONT"), ("side", "SIDE"), ("three_quarter", "3/4")]
TAGS = [("before", "BEFORE (live chibi helper)"), ("after", "AFTER (R15 body + accessories)")]


def font(size):
    for p in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ):
        if Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def caption(img, title, sub):
    draw = ImageDraw.Draw(img)
    w = img.width
    draw.rectangle([0, 0, w, 58], fill=(5, 20, 40))
    draw.text((10, 8), title, fill=(0, 212, 255), font=font(20))
    draw.text((10, 34), sub, fill=(220, 235, 250), font=font(14))
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", required=True)
    ap.add_argument("--samples", type=int, default=8)
    args = ap.parse_args()
    raw = Path(args.raw).resolve()
    PROMO.mkdir(parents=True, exist_ok=True)
    report = {
        "pass": "QC Helpers V81 Stage 2",
        "notStudio": True,
        "engine": f"Blender 4.5 Cycles CPU, orthographic camera, {args.samples} samples",
        "frameSize": [800, 800],
        "cameraDistance": 14.0,
        "sameCameraForBeforeAfter": True,
        "views": ["front", "side", "three_quarter"],
        "dummy": "standard Roblox R15 rig (procedure boxes, neutral grey)",
        "note": "after frames are the built stage 2 .blend (standard R15 body + welded accessories) in rest pose; before frames are box proxies built from the live chibi rig rows and propkit spec colours",
        "helpers": {},
    }
    for hid, name in HELPERS:
        entry = {"name": name, "size": [800, 800], "views": {}, "frames": [], "refsheet": f"{hid}_refsheet_s2.png"}
        for tag, tag_label in TAGS:
            for view, view_label in VIEWS:
                src = raw / f"{hid}_{tag}_{view}.png"
                if not src.exists():
                    raise SystemExit(f"missing raw frame {src}")
                img = Image.open(src).convert("RGB")
                img = caption(
                    img,
                    f"{name.upper()} - {tag_label}",
                    f"{view_label} view  |  helper + standard R15 dummy  |  camera 14 studs  |  SOFTWARE RENDER, not Studio",
                )
                dst = PROMO / f"{hid}_{tag}_{view}.png"
                img.save(dst)
                entry["frames"].append(dst.name)
                entry["views"].setdefault(view, {})[tag] = dst.name
        # reference sheet for one helper: 2 rows (before, after) x 3 views (front, side, 3/4)
        cell_w, cell_h = 400, 400
        sheet = Image.new("RGB", (cell_w * 3, cell_h * 2), (5, 20, 40))
        for r, (tag, _label) in enumerate(TAGS):
            for c, (view, _vlabel) in enumerate(VIEWS):
                img = Image.open(PROMO / f"{hid}_{tag}_{view}.png").convert("RGB").resize((cell_w, cell_h))
                sheet.paste(img, (c * cell_w, r * cell_h))
        sheet.save(PROMO / f"{hid}_refsheet_s2.png")
        report["helpers"][hid] = entry

    # contact sheet: 3 helper rows x 6 columns (before front/side/3q, after front/side/3q)
    cw, ch = 300, 300
    contact = Image.new("RGB", (cw * 6, ch * 3), (5, 20, 40))
    for r, (hid, _name) in enumerate(HELPERS):
        for i, (tag, _l) in enumerate(TAGS):
            for j, (view, _v) in enumerate(VIEWS):
                img = Image.open(PROMO / f"{hid}_{tag}_{view}.png").convert("RGB").resize((cw, ch))
                contact.paste(img, ((i * 3 + j) * cw, r * ch))
    contact.save(PROMO / "contact_sheet_s2.png")

    (HERE / "render_report_s2.json").write_text(json.dumps(report, indent=1) + "\n", encoding="utf-8")
    (PROMO / "README.md").write_text(
        "# Helper QC V81 stage 2 renders (SOFTWARE RENDER, not Studio)\n\n"
        "Blender 4.5 Cycles CPU, 800x800, orthographic camera, same camera for before and after.\n"
        "Every frame shows one helper next to a standard R15 dummy (neutral grey boxes).\n\n"
        "- `before`: the live chibi helper rig rows (`devtools/qchelpersv81/render_scene.json`), "
        "box proxies with the propkit spec colours.\n"
        "- `after`: the built stage 2 model (`devtools/qchelpersv81/s2/models/<helper>/<helper>.blend`), "
        "standard R15 body (192 tris) plus welded accessories only, in rest pose.\n"
        "- Views: front, side, 3/4 (`<helper>_<before|after>_<view>.png`, 18 frames).\n"
        "- Reference sheets: `<helper>_refsheet_s2.png` (before/after x 3 views).\n"
        "- Contact sheet: `contact_sheet_s2.png`.\n\n"
        "These are not Roblox Studio screenshots and not the uploaded mesh in motion.\n",
        encoding="utf-8",
    )
    print(f"COMPOSE S2 OK frames={sum(len(e['frames']) for e in report['helpers'].values())} helpers={len(HELPERS)}")


if __name__ == "__main__":
    main()
