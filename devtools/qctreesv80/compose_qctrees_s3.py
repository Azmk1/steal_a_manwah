#!/usr/bin/env python3
"""compose_qctrees_s3.py - stage 3 boards, contact sheet, metrics and promo README for QC Trees V80.

Run from the repo root after render_qctrees_s3.py (and after compose_qctrees.py, which refreshes the
stage 1+2 boards and the reference sheet):
  python3 devtools/qctreesv80/compose_qctrees.py
  python3 devtools/qctreesv80/compose_qctrees_s3.py

Inputs:  promo/qctrees_v80/_raw/{yard,zone_p1..p6}_{before,after}.png (390x844 Blender prototypes)
         devtools/qctreesv80/qctrees_stage3_v80.json, qctrees_v80.json, promo/qctrees_v80/render_metrics.json
Outputs: promo/qctrees_v80/yard.png, yard_before.png, yard_after.png
         promo/qctrees_v80/zone_p1.png .. zone_p6.png (+ _before / _after frames)
         promo/qctrees_v80/contact_sheet.png      refreshed: stage 3 boards + stage 1+2 tree boards
         promo/qctrees_v80/render_metrics.json    stage3 block added
         promo/qctrees_v80/README.md
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import compose_qctrees as C  # noqa: E402  (reuse fonts, palette, helpers)

ROOT = HERE.parents[1]
S3 = json.loads((HERE / "qctrees_stage3_v80.json").read_text(encoding="utf-8"))
S2 = json.loads((HERE / "qctrees_v80.json").read_text(encoding="utf-8"))
RAW = ROOT / "promo" / "qctrees_v80" / "_raw"
OUT = ROOT / "promo" / "qctrees_v80"
W, H = 390, 844
DATE = C.DATE
FONT = C.font


def zone_skin(zid: str) -> dict:
    return next(z for z in S2["zones"] if z["id"] == zid)["skin"]


def zone_title(zid: str) -> dict:
    return next(z for z in S3["zones"] if z["id"] == zid)


def raw_path(kind: str, after: bool) -> Path:
    if kind == "yard":
        return RAW / ("yard_after.png" if after else "yard_before.png")
    return RAW / ("zone_%s_after.png" % kind if after else "zone_%s_before.png" % kind)


def stage3_zone(zid: str) -> dict:
    return {
        "zone": next(z for z in S2["zones"] if z["id"] == zid),
        "s3": zone_title(zid),
        "skin": zone_skin(zid),
    }


def make_frame(kind: str, after: bool, out_path: Path) -> None:
    base = Image.open(raw_path(kind, after)).convert("RGBA").resize((W, H), Image.LANCZOS)
    overlay = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    tag = "AFTER stage 3" if after else "BEFORE stage 3"
    tag_col = C.GREEN if after else C.RED
    if kind == "yard":
        accent = C.CYAN
        title = "YARD"
        sub = "0 palms restored (stage 1 removed 14 anchors)"
        label = "0 new yard parts" if after else "stage 1+2 yard trees (0.82.0)"
    else:
        z = stage3_zone(kind)
        accent = z["skin"]["accent"]
        title = z["zone"]["title"].upper()
        s = z["s3"]["strip"]
        sub = "ZONE %s · strip x %.1f..%.1f · z %.0f..%.0f" % (kind, s["x0"], s["x1"], s["z0"], s["z1"])
        label = ("QCGrass_%s + QCBush_%s + QCRock_%s" % (kind, kind, kind)) if after else "no verge props (bare apron)"
    d.rounded_rectangle((10, 12, 380, 62), radius=10, fill=(8, 16, 30, 205), outline=C.rgba(C.PANEL_EDGE, 230))
    d.rounded_rectangle((18, 20, 126, 48), radius=7, fill=C.rgba(tag_col, 255))
    d.text((72, 34), tag, font=FONT("xbold", 11), fill=C.rgb(C.on(tag_col)), anchor="mm")
    d.text((368, 20), title, font=FONT("bold", 13), fill=C.rgb(C.TEXT), anchor="ra")
    d.text((368, 38), sub, font=FONT("regular", 9), fill=C.rgb(C.MUTED), anchor="ra")
    d.text((368, 52), label, font=FONT("semibold", 8), fill=C.rgb(C.DIM), anchor="ra")
    d.rounded_rectangle((10, 806, 380, 834), radius=9, fill=(8, 16, 30, 195))
    d.text((20, 820), label, font=FONT("semibold", 9), fill=C.rgb(C.SOFT), anchor="lm")
    d.text((370, 820), "Blender prototype · not Studio", font=FONT("regular", 9), fill=C.rgb(C.DIM), anchor="rm")
    Image.alpha_composite(base, overlay).convert("RGB").save(out_path, "PNG", optimize=True)


def make_board(kind: str) -> Path:
    after = Image.open(raw_path(kind, True)).convert("RGBA").resize((W, H), Image.LANCZOS)
    before = Image.open(raw_path(kind, False)).convert("RGBA").resize((W, H), Image.LANCZOS)
    overlay = Image.new("RGBA", after.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    b = S3["budget"]
    if kind == "yard":
        accent = C.CYAN
        chip = "YARD"
        title = "YARD · PALM ANCHORS"
        sub = "14 palm anchors removed by stage 1 · 0 restored"
        line1 = "Frond Palm D = 15 parts · 9 anchors = 135 · stage 3 = 18 (117 short)"
        line2 = "budget: 2,964 -> 2,982 parts · draw calls 2,976 -> 2,994 (ceiling 2,995) · 0 removed"
        chips = ["#6B4128", "#4A2C1B", "#B85A1E", "#E8842A", "#FFC24A", "#6E6478"]
        inset_note = "stage 1+2 yard (0.82.0)"
    else:
        z = stage3_zone(kind)
        s = z["s3"]["strip"]
        skin = z["skin"]
        accent = skin["accent"]
        chip = kind
        title = z["zone"]["title"].upper()
        sub = z["zone"]["manhwa"]
        line1 = "QCGrass_%s lawn strip (%.2f x %.0f) + QCBush_%s shrub + QCRock_%s rock slab" % (
            kind, s["width"], s["length"], kind, kind)
        line2 = "3 parts · 36 tris · 4 Textures · hub_lawn untinted · 18 parts / 216 tris total"
        chips = [skin["leafDark"], skin["leafMid"], skin["leafLight"], skin["blossom"], skin["bark"], skin["stone"]]
        inset_note = "%s strip (stage 3 before)" % kind

    d.rounded_rectangle((10, 10, 380, 134), radius=12, fill=(8, 16, 30, 208), outline=(38, 60, 94, 230), width=1)
    d.rounded_rectangle((10, 130, 380, 134), radius=2, fill=C.rgba(accent, 255))
    d.rounded_rectangle((20, 20, 62, 50), radius=7, fill=C.rgba(accent, 255))
    d.text((41, 35), chip, font=FONT("xbold", 15), fill=C.rgb(C.on(accent)), anchor="mm")
    d.text((72, 17), title, font=FONT("bold", 17), fill=C.rgb(C.TEXT))
    d.text((72, 42), sub, font=FONT("semibold", 10), fill=C.rgb(C.SOFT))
    d.text((368, 20), "AFTER stage 3", font=FONT("xbold", 10), fill=C.rgb(C.GREEN), anchor="ra")
    d.text((368, 36), "QC Trees V80 · 0.82.0", font=FONT("regular", 9), fill=C.rgb(C.DIM), anchor="ra")
    d.text((20, 64), line1, font=FONT("semibold", 10), fill=C.rgb(C.TEXT))
    d.text((20, 80), line2, font=FONT("regular", 9), fill=C.rgb(C.MUTED))
    x = C.hexstrip(d, 20, 100, chips, 14, 3)
    d.text((x + 4, 100), "leaf dark/mid/light · blossom · bark · stone", font=FONT("regular", 8), fill=C.rgb(C.DIM))
    d.text((368, 112), "18 parts · 24 Textures · 216 tris", font=FONT("semibold", 9), fill=C.rgb(C.MUTED), anchor="ra")

    # BEFORE inset
    iw, ih = 128, 277
    ix, iy = 10, 142
    thumb = before.convert("RGB").resize((iw, ih), Image.LANCZOS)
    mask = Image.new("L", (iw, ih), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, iw - 1, ih - 1), radius=10, fill=255)
    overlay.paste(thumb, (ix, iy), mask)
    d.rounded_rectangle((ix, iy, ix + iw - 1, iy + ih - 1), radius=10, outline=C.rgba("#FF6474", 235), width=2)
    d.rounded_rectangle((ix + 4, iy + 4, ix + 66, iy + 20), radius=5, fill=C.rgba("#FF6474", 245))
    d.text((ix + 35, iy + 12), "BEFORE", font=FONT("xbold", 9), fill=C.rgb("#08101E"), anchor="mm")
    d.rounded_rectangle((ix + 4, iy + ih - 22, ix + iw - 4, iy + ih - 4), radius=4, fill=(8, 16, 30, 215))
    d.text((ix + iw / 2, iy + ih - 13), inset_note, font=FONT("semibold", 8), fill=C.rgb(C.SOFT), anchor="mm")

    d.rounded_rectangle((10, 806, 380, 834), radius=9, fill=(8, 16, 30, 195))
    d.text((20, 820), "per-zone verge layer · stage 3", font=FONT("semibold", 9), fill=C.rgb(C.SOFT), anchor="lm")
    d.text((370, 820), "Blender prototype · not Studio", font=FONT("regular", 9), fill=C.rgb(C.DIM), anchor="rm")

    out = Image.alpha_composite(after, overlay).convert("RGB")
    # zone boards are zone_pN.png so the stage 1+2 tree boards p1..p6.png stay in place
    path = OUT / (("zone_%s.png" % kind) if kind.startswith("p") else ("%s.png" % kind))
    out.save(path, "PNG", optimize=True)
    return path


def make_contact_sheet(s3_boards: list[Path], s2_boards: list[Path]) -> Path:
    pad, gap, top = 28, 18, 104
    cols_a, rows_a, cols_b, rows_b = 4, 2, 3, 2
    w = pad * 2 + cols_a * W + (cols_a - 1) * gap
    h_a = 56 + rows_a * H + (rows_a - 1) * gap
    h_b = 56 + rows_b * H + (rows_b - 1) * gap
    h = top + h_a + gap + 34 + h_b + 56
    img = Image.new("RGB", (w, h), C.rgb(C.BG))
    d = ImageDraw.Draw(img)
    d.text((pad, 26), "QC TREES V80 · CONTACT SHEET", font=FONT("xbold", 30), fill=C.rgb(C.TEXT))
    d.text((pad, 66), "Stage 3 (yard + six zone verges, 18 verge parts) and stage 1+2 (six zone trees) · 390 x 844 boards · BEFORE / AFTER · Blender prototypes, not Studio screenshots",
           font=FONT("regular", 13), fill=C.rgb(C.MUTED))

    def put(boards: list[Path], y0: int, cols: int, heading: str, colour: str) -> None:
        d.rounded_rectangle((pad, y0 + 6, pad + 6, y0 + 28), radius=2, fill=C.rgba(colour, 255))
        d.text((pad + 16, y0 + 4), heading, font=FONT("bold", 17), fill=C.rgb(C.TEXT))
        y0 += 40
        for i, path in enumerate(boards):
            r, c = divmod(i, cols)
            x = pad + c * (W + gap)
            y = y0 + r * (H + gap)
            img.paste(Image.open(path).convert("RGB"), (x, y))
            d.rectangle((x - 1, y - 1, x + W, y + H), outline=C.rgba(C.PANEL_EDGE, 255))

    put(s3_boards, top, cols_a, "STAGE 3 · YARD + SIX ZONE VERGES — QCGrass / QCBush / QCRock (18 parts, 0 removed, 0 palms)", C.GREEN)
    put(s2_boards, top + h_a + gap + 34, cols_b, "STAGE 1+2 · SIX ZONE TREES — QCTree_01..06 (236 parts, 251 removed, 6,612 triangles)", C.CYAN)
    d.text((pad, h - 34), "pass 0.82.0 · %s · promo/qctrees_v80/ · stage 3: 18 parts, 216 tris, 24 Textures, 4 pool keys, totals 2,982 / draw calls 2,994 (ceiling 2,995)" % DATE,
           font=FONT("regular", 12), fill=C.rgb(C.DIM))
    path = OUT / "contact_sheet.png"
    img.save(path, "PNG", optimize=True)
    return path


def make_metrics(s3_boards: list[Path], sheet: Path) -> Path:
    path = OUT / "render_metrics.json"
    m = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    b = S3["budget"]
    m["contactSheet"] = {"file": sheet.name, "size": list(Image.open(sheet).size), "bytes": sheet.stat().st_size, "sha256": C.sha256(sheet)}
    m["stage3"] = {
        "date": DATE,
        "renderer": "Blender 4.5.18 LTS, Cycles CPU, 16 samples, OpenImageDenoise, AgX",
        "note": "Blender prototypes built from zone_scene.json (saved parts in each lane band) + qctrees_stage3_v80.json, not Studio screenshots",
        "camera": {
            "zones": {"fovVerticalDeg": 58.0, "position": "(-194.2, 22.4, strip z0 - 8.0)", "target": "(-202.9, 17.4, strip z0 + 11.0)"},
            "yard": {"fovVerticalDeg": 60.0, "position": [-352.0, 23.0, 792.0], "target": [-392.0, 20.0, 700.0]},
            "resolution": [W, H],
        },
        "r15Dummy": {"heightStuds": 5.4572, "parts": 15, "zonePose": "(-196.8, z0 + 24.0, strip), yaw 95", "yardPose": "(-356, 716), yaw 20"},
        "scene": {
            "before": "saved zone parts from zone_scene.json (yard: old Yard.Trees parts from render_dump.json)",
            "after": "same + the 3 stage-3 verge props per zone (yard: stage 1+2 props from qctrees_v80.json; the yard gets no stage-3 parts)",
            "lighting": "atmosv78 zone fog colour, warm key sun, zone accent rim, zone second fill (yard: safe profile)",
        },
        "boards": [{"file": p.name, "size": list(Image.open(p).size), "bytes": p.stat().st_size, "sha256": C.sha256(p)} for p in s3_boards],
        "frames": [{"file": "promo/qctrees_v80/" + p.name, "size": list(Image.open(p).size), "bytes": p.stat().st_size, "sha256": C.sha256(p)}
                   for p in sorted(OUT.glob("zone_p?_before.png")) + sorted(OUT.glob("zone_p?_after.png"))
                   + [OUT / "yard_before.png", OUT / "yard_after.png"]],
        "counts": {"zones": b["zones"], "partsPerZone": b["partsPerZone"], "parts": b["newParts"], "triangles": b["newTriangles"],
                   "textureChildren": b["textureChildren"], "textureKeys": b["uniqueTextureKeys"], "removed": 0,
                   "palmsRestored": 0, "lawns": 6, "bushes": 6, "rocks": 6},
        "budget": b,
    }
    path.write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")
    return path


def make_readme() -> Path:
    text = """# promo/qctrees_v80 — QC Trees & Nature V80 renders

Blender 4.5 prototypes for the QC Trees V80 pass (0.82.0). **Not Roblox Studio screenshots.**

## Stage 3 — yard + six zone verges (`zone_pN*.png`, `yard*.png`)

| File | What |
| --- | --- |
| `yard.png` | 390 × 844 yard board: AFTER full frame, stage 1+2 yard in the BEFORE inset, palm-anchor numbers |
| `yard_before.png`, `yard_after.png` | 390 × 844 labelled frames (0 palm anchors restored; stage 3 adds no yard parts) |
| `zone_p1.png` .. `zone_p6.png` | 390 × 844 zone verge boards: AFTER (lawn strip + shrub + rock slab) with BEFORE inset (bare apron) |
| `zone_pN_before.png`, `zone_pN_after.png` | 390 × 844 labelled frames: saved zone parts only / saved parts + the 3 stage-3 props |
| `contact_sheet.png` | Refreshed: stage 3 boards (yard + 6 zones) and the stage 1+2 zone-tree boards |

Stage 3 content: 18 parts (6 zones × 3) — `QCGrass_pN` lawn strip (`hub_lawn`, untinted), `QCBush_pN` shrub
(`asphalt_road` tinted `leafLight`), `QCRock_pN` rock slab (`slab_apron`, p5 `curb_stone` untinted). 216 triangles,
24 Texture children, 4 terrain_v78 keys, 0 removals, 0 palm anchors restored (Frond Palm D = 15 parts; 9 = 135 parts).

## Stage 1+2 — six zone trees (`p1.png` .. `p6.png`)

| File | What |
| --- | --- |
| `p1.png` .. `p6.png` | 390 × 844 boards, one per zone tree: AFTER 0.82.0 full frame, BEFORE 0.81.0 inset, R15 dummy, zone skin chips. p1 QCTree_01 A, p2 QCTree_02 B, p3 QCTree_03 C, p4 QCTree_04 D, p5 QCTree_05 A, p6 QCTree_06 B |
| `p1_before.png` .. `p6_before.png` | 390 × 844 labelled BEFORE frames (old Tree_18/19/20, Palm_1, Tree_21, Tree_22) |
| `p1_after.png` .. `p6_after.png` | 390 × 844 labelled AFTER frames (tree + zone bush + zone rock) |
| `render_metrics.json` | Camera, dummy pose, sizes, sha256, counts, budget (stage 1+2 and `stage3` block) |
| `_raw/` | Raw Cycles frames (not synced) |

Rebuild from the repo root:

```bash
lune run devtools/qctreesv80/export_render_dump.luau
lune run devtools/qctreesv80/export_zone_scene.luau
blender --background --factory-startup --python devtools/qctreesv80/render_qctrees.py -- --samples 16
blender --background --factory-startup --python devtools/qctreesv80/render_qctrees_s3.py -- --samples 16
python3 devtools/qctreesv80/compose_qctrees.py
python3 devtools/qctreesv80/compose_qctrees_s3.py
```

Reference sheet: `refsheets/qctrees_v80_reference.png` (written by `compose_qctrees.py`).
Plan and audit: `docs/QC_TREES_V80.md`.
"""
    path = OUT / "README.md"
    path.write_text(text, encoding="utf-8")
    return path


def main() -> int:
    s3_boards: list[Path] = []
    for kind in ["yard", "p1", "p2", "p3", "p4", "p5", "p6"]:
        # zone frames are zone_pN_*.png so the stage 1+2 tree frames pN_*.png stay in place
        pre = ("zone_%s" % kind) if kind.startswith("p") else kind
        make_frame(kind, False, OUT / ("%s_before.png" % pre))
        make_frame(kind, True, OUT / ("%s_after.png" % pre))
        s3_boards.append(make_board(kind))
    s2_boards = [OUT / ("p%d.png" % i) for i in range(1, 7)]
    sheet = make_contact_sheet(s3_boards, s2_boards)
    metrics = make_metrics(s3_boards, sheet)
    readme = make_readme()
    for p in s3_boards + [sheet, metrics, readme]:
        print("WROTE", p.relative_to(ROOT), Image.open(p).size if p.suffix == ".png" else "")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
