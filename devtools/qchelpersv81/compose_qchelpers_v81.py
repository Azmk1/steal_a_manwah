#!/usr/bin/env python3
"""compose_qchelpers_v81.py - labels, contact sheet, promo README and render report.

Copies the 12 raw frames from /tmp/qchelpers_raw into promo/qchelpers_v81/ with captions
(helper, BEFORE/AFTER, FRONT/SIDE, same camera distance) and writes contact_sheet.png,
README.md and render_report.json. SOFTWARE RENDER - not Roblox Studio.

Run from the repo root after render_qchelpers_v81.py:
  python3 devtools/qchelpersv81/compose_qchelpers_v81.py
"""
import json
import shutil
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
RAW = Path("/tmp/qchelpers_raw")
PROMO = REPO / "promo" / "qchelpers_v81"
HELPERS = [
    ("helper_intern", "Intern"),
    ("helper_editor", "Editor"),
    ("helper_producer", "Producer"),
]
VIEWS = [("front", "FRONT"), ("side", "SIDE")]
TAGS = [("before", "BEFORE (live rig)"), ("after", "AFTER (R15 target)")]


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
    PROMO.mkdir(parents=True, exist_ok=True)
    render_report = {
        "pass": "QC Helpers V81",
        "notStudio": True,
        "engine": "Blender 4.5 Cycles CPU, orthographic camera, 6 samples",
        "frameSize": [800, 800],
        "cameraDistance": 14.0,
        "sameCameraForBeforeAfter": True,
        "dummy": "standard Roblox R15 rig (procedure boxes, neutral grey)",
        "helpers": {},
    }
    for hid, name in HELPERS:
        entry = {"name": name, "size": [800, 800], "views": {}, "frames": []}
        for view, view_label in VIEWS:
            for tag, tag_label in TAGS:
                src = RAW / f"{hid}_{tag}_{view}.png"
                if not src.exists():
                    raise SystemExit(f"missing raw frame {src}")
                img = Image.open(src).convert("RGB")
                img = caption(img, f"{name.upper()} - {tag_label}", f"{view_label} view  |  helper + standard R15 dummy  |  camera 14 studs  |  SOFTWARE RENDER, not Studio")
                dst = PROMO / f"{hid}_{tag}_{view}.png"
                img.save(dst)
                entry["frames"].append(dst.name)
                entry["views"].setdefault(view, {})[tag] = dst.name
        render_report["helpers"][hid] = entry
        # reference sheet (existing propkit preview)
        ref = REPO / "previews" / f"{hid}.png"
        if ref.exists():
            shutil.copyfile(ref, PROMO / f"ref_{hid}.png")

    # contact sheet: 3 helper rows x 4 columns (before front, before side, after front, after side)
    cell_w, cell_h = 320, 400
    pad = 12
    header_h = 46
    sheet = Image.new("RGB", (cell_w * 4 + pad * 5, header_h + (cell_h + pad) * 3 + pad), (11, 19, 32))
    draw = ImageDraw.Draw(sheet)
    draw.text((pad, 10), "QC HELPERS V81 - BEFORE vs AFTER next to standard R15 (front + side, same camera) - SOFTWARE RENDER", fill=(0, 212, 255), font=font(18))
    for row_idx, (hid, name) in enumerate(HELPERS):
        y = header_h + pad + row_idx * (cell_h + pad)
        col = 0
        for tag, tag_label in TAGS:
            for view, view_label in VIEWS:
                img = Image.open(PROMO / f"{hid}_{tag}_{view}.png").convert("RGB").resize((cell_w, cell_h))
                x = pad + col * (cell_w + pad)
                sheet.paste(img, (x, y))
                col += 1
    sheet.save(PROMO / "contact_sheet.png")
    render_report["contactSheet"] = "contact_sheet.png"
    render_report["frames"] = 12
    (HERE / "render_report.json").write_text(json.dumps(render_report, indent=2) + "\n", encoding="utf-8")

    readme = [
        "# QC Helpers V81 - software renders",
        "",
        "**SOFTWARE RENDER - not Roblox Studio screenshots.** Headless Blender 4.5 Cycles CPU frames at",
        "800x800, each showing one helper next to a standard Roblox R15 dummy at the same camera distance",
        "(14 studs, orthographic), from the front and from the side. Before and after use the same camera,",
        "lights and ground.",
        "",
        "- Before: live rig rows from `Place1.rbxl` (`devtools/qchelpersv81/render_scene.json`).",
        "- After: R15 target rows from `QcHelpersV81.luau` (standard R15 body rows and pivots, head x1.05 / x1.08 / x1.06 on the R15 head bottom line).",
        "- Drawn as box proxies from the real rig rows and propkit spec colours; not the uploaded mesh.",
        "- `ref_helper_*.png` are the existing propkit reference sheets (`previews/helper_*.png`), used first.",
        "",
        "## Frames (12)",
        "",
        "| Helper | Before front | Before side | After front | After side |",
        "| --- | --- | --- | --- | --- |",
    ]
    for hid, name in HELPERS:
        readme.append(f"| {name} | `{hid}_before_front.png` | `{hid}_before_side.png` | `{hid}_after_front.png` | `{hid}_after_side.png` |")
    readme.append("")
    readme.append("`contact_sheet.png` puts all 12 frames together. Facts: `devtools/qchelpersv81/render_report.json`.")
    (PROMO / "README.md").write_text("\n".join(readme) + "\n", encoding="utf-8")
    print("composed", len(list(PROMO.glob('*.png'))), "promo png files")


if __name__ == "__main__":
    main()
