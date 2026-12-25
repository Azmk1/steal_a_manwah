#!/usr/bin/env python3
"""compose_qctrees.py - final boards, contact sheet, metrics and reference sheet for QC Trees V80.

Run from the repo root after render_qctrees.py (Blender):
  python3 devtools/qctreesv80/compose_qctrees.py

Inputs:  promo/qctrees_v80/_raw/before_p{1..6}.png, after_p{1..6}.png (390x844 Blender prototypes)
         devtools/qctreesv80/qctrees_v80.json, devtools/qctreesv80/audit_v80.json
Outputs: promo/qctrees_v80/p{1..6}.png              390x844 board (AFTER + BEFORE inset + labels)
         promo/qctrees_v80/p{1..6}_before.png       390x844 labelled BEFORE frame
         promo/qctrees_v80/p{1..6}_after.png        390x844 labelled AFTER frame
         promo/qctrees_v80/contact_sheet.png        six boards on one page
         promo/qctrees_v80/render_metrics.json      camera, dummy, sizes, sha256, counts
         promo/qctrees_v80/README.md
         refsheets/qctrees_v80_reference.png        7-block reference sheet
"""

import hashlib
import json
from datetime import date
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SPEC = json.loads((HERE / "qctrees_v80.json").read_text(encoding="utf-8"))
AUDIT = json.loads((HERE / "audit_v80.json").read_text(encoding="utf-8"))
RAW = ROOT / "promo" / "qctrees_v80" / "_raw"
OUT = ROOT / "promo" / "qctrees_v80"
REF_OUT = ROOT / "refsheets" / "qctrees_v80_reference.png"
FONT_DIR = ROOT / "refsheets" / "fonts"
DATE = "2026-12-25"

W, H = 390, 844
BG = "#0A1120"
PANEL = "#111C30"
PANEL_EDGE = "#263C5E"
TEXT = "#F2F6FC"
SOFT = "#D5E2F4"
MUTED = "#9DB1CC"
DIM = "#7189A9"
CYAN = "#35D6FF"
GREEN = "#5AD98C"
RED = "#FF6474"
AMBER = "#FFB648"

_FONTS = {"regular": "Poppins-Regular.ttf", "semibold": "Poppins-SemiBold.ttf",
          "bold": "Poppins-Bold.ttf", "xbold": "Poppins-ExtraBold.ttf"}
_cache: dict[tuple[str, int], ImageFont.FreeTypeFont] = {}


def font(weight: str, size: int) -> ImageFont.FreeTypeFont:
    key = (weight, size)
    if key not in _cache:
        _cache[key] = ImageFont.truetype(str(FONT_DIR / _FONTS[weight]), size)
    return _cache[key]


def rgb(value: str) -> tuple[int, int, int]:
    h = value.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgba(value: str, alpha: int = 255) -> tuple[int, int, int, int]:
    return rgb(value) + (alpha,)


def on(hexcolour: str) -> str:
    r, g, b = rgb(hexcolour)
    return "#08101E" if (0.2126 * r + 0.7152 * g + 0.0722 * b) > 140 else "#FFFFFF"


def wrap(draw: ImageDraw.ImageDraw, text: str, fnt: ImageFont.FreeTypeFont, width: float) -> list[str]:
    words = text.split()
    lines: list[str] = []
    cur = ""
    for w in words:
        trial = (cur + " " + w).strip()
        if draw.textlength(trial, font=fnt) <= width or not cur:
            cur = trial
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def paragraph(draw: ImageDraw.ImageDraw, x: float, y: float, text: str, fnt: ImageFont.FreeTypeFont,
              width: float, fill: str = SOFT, lh: float | None = None) -> float:
    lh = lh or fnt.size * 1.42
    for line in wrap(draw, text, fnt, width):
        draw.text((x, y), line, font=fnt, fill=rgb(fill))
        y += lh
    return y


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def hexstrip(d: ImageDraw.ImageDraw, x: float, y: float, colours: list[str], size: int = 14, gap: int = 3, label: bool = False) -> float:
    for c in colours:
        d.rectangle((x, y, x + size, y + size), fill=rgba(c, 255), outline=(255, 255, 255, 40))
        if label:
            d.text((x + size / 2, y + size + 8), c.upper(), font=font("regular", 7), fill=rgb(DIM), anchor="mm")
        x += size + gap
    return x


def section(d: ImageDraw.ImageDraw, y: float, num: str, title: str, width: int) -> float:
    d.rounded_rectangle((24, y, 52, y + 26), radius=6, fill=rgba(CYAN, 255))
    d.text((38, y + 13), num, font=font("xbold", 13), fill=rgb("#08101E"), anchor="mm")
    d.text((64, y + 12), title, font=font("bold", 19), fill=rgb(TEXT), anchor="lm")
    d.line((24, y + 34, width - 24, y + 34), fill=rgba(PANEL_EDGE, 255), width=1)
    return y + 46


def panel(d: ImageDraw.ImageDraw, x: float, y: float, w: float, h: float, edge: str = PANEL_EDGE, fill: str = PANEL, radius: int = 12) -> None:
    d.rounded_rectangle((x, y, x + w, y + h), radius=radius, fill=rgba(fill, 240), outline=rgba(edge, 255), width=1)


# ============================================================================ zone boards
def zone_entries():
    out = []
    for i in range(1, 7):
        zid = "p%d" % i
        prop = next(p for p in SPEC["props"] if p["name"] == "QCTree_%02d" % i)
        zone = next(z for z in SPEC["zones"] if z["id"] == zid)
        bush = next(p for p in SPEC["props"] if p["kind"] == "bush" and p["skin"] == zid)
        rock = next(p for p in SPEC["props"] if p["kind"] == "rock" and p["skin"] == zid)
        out.append({"zone": zone, "prop": prop, "bush": bush, "rock": rock})
    return out


def make_frame(zone: dict, prop: dict, after: bool, out_path: Path) -> None:
    base = Image.open(RAW / (("after_%s.png" if after else "before_%s.png") % zone["id"])).convert("RGBA")
    if base.size != (W, H):
        base = base.resize((W, H), Image.LANCZOS)
    overlay = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    accent = zone["skin"]["accent"]
    tag = "AFTER 0.82.0" if after else "BEFORE 0.81.0"
    tag_col = GREEN if after else RED
    label = f"{prop['name']} · {prop['variantName']}" if after else f"{prop['anchor']} · old stock {('palm' if prop['anchor'].startswith('Palm') else 'tree')}"
    d.rounded_rectangle((10, 12, 380, 56), radius=10, fill=(8, 16, 30, 200), outline=rgba(PANEL_EDGE, 230))
    d.rounded_rectangle((18, 20, 106, 48), radius=7, fill=rgba(tag_col, 255))
    d.text((62, 34), tag, font=font("xbold", 12), fill=rgb(on(tag_col)), anchor="mm")
    d.text((116, 20), zone["title"].upper(), font=font("bold", 14), fill=rgb(TEXT))
    d.text((116, 38), label, font=font("regular", 10), fill=rgb(MUTED))
    d.rounded_rectangle((10, 800, 380, 834), radius=9, fill=(8, 16, 30, 190))
    d.text((20, 817), f"{zone['id']} · {zone['manhwa']}", font=font("semibold", 10), fill=rgb(SOFT), anchor="lm")
    d.text((370, 817), "R15 dummy 5.46 st · prototype render", font=font("regular", 9), fill=rgb(DIM), anchor="rm")
    print_text = (base, overlay)
    Image.alpha_composite(*print_text).convert("RGB").save(out_path, "PNG", optimize=True)


def make_board(entry: dict) -> Path:
    zone, prop, bush, rock = entry["zone"], entry["prop"], entry["bush"], entry["rock"]
    skin = zone["skin"]
    zid = zone["id"]
    after = Image.open(RAW / f"after_{zid}.png").convert("RGBA")
    if after.size != (W, H):
        after = after.resize((W, H), Image.LANCZOS)
    before = Image.open(RAW / f"before_{zid}.png").convert("RGBA")
    overlay = Image.new("RGBA", after.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    accent = skin["accent"]

    # top panel
    d.rounded_rectangle((10, 10, 380, 132), radius=12, fill=(8, 16, 30, 205), outline=(38, 60, 94, 230), width=1)
    d.rounded_rectangle((10, 128, 380, 132), radius=2, fill=rgba(accent, 255))
    d.rounded_rectangle((20, 20, 62, 50), radius=7, fill=rgba(accent, 255))
    d.text((41, 35), zid, font=font("xbold", 16), fill=rgb(on(accent)), anchor="mm")
    d.text((72, 17), zone["title"].upper(), font=font("bold", 19), fill=rgb(TEXT))
    d.text((72, 44), zone["manhwa"], font=font("semibold", 12), fill=rgb(SOFT))
    d.text((368, 20), "AFTER 0.82.0", font=font("xbold", 10), fill=rgb(GREEN), anchor="ra")
    d.text((368, 36), "QC Trees V80", font=font("regular", 9), fill=rgb(DIM), anchor="ra")
    # tree line
    d.text((20, 64), f"{prop['name']} · variant {prop['variant']} {prop['variantName']}", font=font("bold", 12), fill=rgb(TEXT))
    d.text((20, 82), f"{prop['height']:.2f} st = {prop['heightRatio']:.2f} × R15 · {prop['parts']} parts · {prop['triangles']} tris", font=font("regular", 10), fill=rgb(MUTED))
    # skin chips
    x = hexstrip(d, 20, 104, [skin["leafDark"], skin["leafMid"], skin["leafLight"], skin["blossom"], skin["bark"], skin["stone"]], 14, 3)
    d.text((x + 4, 104), "leaf dark/mid/light · blossom · bark · stone", font=font("regular", 8), fill=rgb(DIM))
    d.text((368, 65), "R15 dummy 5.46 st", font=font("semibold", 9), fill=rgb(MUTED), anchor="ra")
    d.text((368, 150), f"{prop['anchor']} → {prop['name']}", font=font("semibold", 8), fill=rgb(DIM), anchor="ra")

    # BEFORE inset (picture-in-picture, top left under the panel)
    iw, ih = 128, 277
    ix, iy = 10, 140
    thumb = before.convert("RGB").resize((iw, ih), Image.LANCZOS)
    mask = Image.new("L", (iw, ih), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, iw - 1, ih - 1), radius=10, fill=255)
    overlay.paste(thumb, (ix, iy), mask)
    d.rounded_rectangle((ix, iy, ix + iw - 1, iy + ih - 1), radius=10, outline=rgba("#FF6474", 235), width=2)
    d.rounded_rectangle((ix + 4, iy + 4, ix + 66, iy + 20), radius=5, fill=rgba("#FF6474", 245))
    d.text((ix + 35, iy + 12), "BEFORE", font=font("xbold", 9), fill=rgb("#08101E"), anchor="mm")
    d.rounded_rectangle((ix + 4, iy + ih - 22, ix + iw - 4, iy + ih - 4), radius=4, fill=(8, 16, 30, 215))
    d.text((ix + iw / 2, iy + ih - 13), f"{prop['anchor']} (0.81.0)", font=font("semibold", 8), fill=rgb(SOFT), anchor="mm")

    # bottom caption
    d.rounded_rectangle((10, 806, 380, 834), radius=9, fill=(8, 16, 30, 190))
    d.text((20, 820), f"tree + {bush['name']} ({bush['variant']}) + {rock['name']} ({rock['variant']})", font=font("semibold", 9), fill=rgb(SOFT), anchor="lm")
    d.text((370, 820), "Blender prototype · not Studio", font=font("regular", 9), fill=rgb(DIM), anchor="rm")

    out = Image.alpha_composite(after, overlay).convert("RGB")
    path = OUT / f"{zid}.png"
    out.save(path, "PNG", optimize=True)
    return path


def make_contact_sheet(boards: list[Path]) -> Path:
    cols, rows = 3, 2
    gap, pad, top = 18, 28, 104
    w = pad * 2 + cols * W + (cols - 1) * gap
    h = top + rows * H + (rows - 1) * gap + 56
    img = Image.new("RGB", (w, h), rgb(BG))
    d = ImageDraw.Draw(img)
    d.text((pad, 26), "QC TREES V80 · CONTACT SHEET", font=font("xbold", 30), fill=rgb(TEXT))
    d.text((pad, 66), "Six zone trees at 390 × 844 with an R15 dummy (5.46 studs) beside each · BEFORE 0.81.0 inset / AFTER 0.82.0 · Blender prototypes, not Studio screenshots",
           font=font("regular", 13), fill=rgb(MUTED))
    for i, path in enumerate(boards):
        r, c = divmod(i, cols)
        x = pad + c * (W + gap)
        y = top + r * (H + gap)
        img.paste(Image.open(path).convert("RGB"), (x, y))
        d.rectangle((x - 1, y - 1, x + W, y + H), outline=rgba(PANEL_EDGE, 255))
    d.text((pad, h - 34), f"pass 0.82.0 · {DATE} · promo/qctrees_v80/ · tree parts 236 · 6,612 triangles (old 251 / 49,716)",
           font=font("regular", 12), fill=rgb(DIM))
    path = OUT / "contact_sheet.png"
    img.save(path, "PNG", optimize=True)
    return path


# ============================================================================ reference sheet
def make_reference_sheet(entries: list) -> Path:
    WIDTH = 1600
    M = 48
    img = Image.new("RGB", (WIDTH, 3400), rgb(BG))
    d = ImageDraw.Draw(img)
    y = 40

    # header
    d.text((M, y), "QC TREES & NATURE V80 — REFERENCE SHEET", font=font("xbold", 40), fill=rgb(TEXT))
    y += 52
    d.text((M, y), "Steal a Manhwa Pack · pass 0.82.0 · stages 1+2+3 built (stage 3 = 18-part zone verge layer) · " + DATE + " · design and tooling only (Place1.rbxl not edited, publish.mjs not run)",
           font=font("regular", 16), fill=rgb(MUTED))
    y += 34
    d.line((M, y, WIDTH - M, y), fill=rgba(CYAN, 255), width=2)
    y += 24

    # 1. audit
    y = section(d, y, "1", "Audit: what was there (0.81.0 / live 0.82.0, Yard.Trees)", WIDTH)
    cols = [("Family", 210), ("Count", 90), ("Parts", 90), ("Triangles", 120), ("Height (st)", 170), ("H / R15", 120), ("Read against R15", 620)]
    rows = [
        ("Palm  Palm_1..17", "17", "187", "25,092", "12.07–17.07", "2.21–3.13", "1.8-wide straight cylinder, box crown, 6 flat slabs, 3 nut balls (432 tris each)"),
        ("Broadleaf  Tree_18..26", "9", "36", "12,528", "17.67–22.32", "3.24–4.09", "one straight cylinder + 3 solid spheres (8.0–14.9 studs wide) = 1,392 tris each"),
        ("Bush  Bush_27..40", "14", "28", "12,096", "2.20–2.80", "0.40–0.51", "two spheres, 864 tris each; below the R15 waist"),
        ("Rock / grass patch", "0", "0", "0", "—", "—", "none exist anywhere in the Workspace (keyword sweep 0)"),
        ("Planter  planter_p1..p6 (mesh)", "14 placed", "84", "7,448", "2.57", "0.47", "hip-high flower box; the only planted prop in the zones; not touched"),
    ]
    x0 = M
    for name, wdt in cols:
        d.text((x0, y), name.upper(), font=font("bold", 12), fill=rgb(CYAN))
        x0 += wdt
    y += 22
    for r in rows:
        x0 = M
        for (name, wdt), val in zip(cols, r):
            col = TEXT if val != "0" else RED
            d.text((x0, y), val, font=font("semibold" if name == "Family" else "regular", 13), fill=rgb(col if name != "Family" else TEXT))
            x0 += wdt
        y += 30
        d.line((M, y - 8, WIDTH - M, y - 8), fill=rgba(PANEL_EDGE, 255), width=1)
    y += 6
    panel(d, M, y, WIDTH - 2 * M, 86, edge="#FF6474")
    d.text((M + 20, y + 14), "Do they look like cheap default Roblox models?  YES.", font=font("xbold", 22), fill=rgb("#FF8894"))
    paragraph(d, M + 20, y + 46, "Plain Part Ball / Cylinder / Block, SmoothPlastic, 5 flat greens and 2 browns, no textures, no taper, no branches: 40 props burn 49,716 triangles on stock primitives. No trees in the six zones, no rocks, no grass.",
              font("regular", 13), WIDTH - 2 * M - 40, SOFT, 19)
    y += 110

    # 2. built set
    y = section(d, y, "2", "Built set — 4 tree variants, 3 bushes, 2 rocks (parts only, 0 Ball parts)", WIDTH)
    tw, th, tgap = 200, 433, 22
    for i, e in enumerate(entries):
        raw = Image.open(RAW / f"after_{e['zone']['id']}.png").convert("RGB")
        crop = raw.crop((0, 110, W, 720)).resize((tw, th), Image.LANCZOS)
        x = M + i * (tw + tgap)
        img.paste(crop, (x, y))
        d.rectangle((x, y, x + tw - 1, y + th - 1), outline=rgba(PANEL_EDGE, 255))
        p = e["prop"]
        d.text((x + 8, y + th + 8), f"{e['zone']['id']} · {p['variant']} {p['variantName']}", font=font("bold", 14), fill=rgb(TEXT))
        d.text((x + 8, y + th + 28), f"{p['height']:.2f} st · {p['heightRatio']:.2f}× R15 · {p['parts']}p / {p['triangles']}t", font=font("regular", 11), fill=rgb(MUTED))
    y += th + 58
    vw, vh, vgap = 362, 92, 14
    for i, v in enumerate(SPEC["variants"]):
        row, col = divmod(i, 4)
        vx = M + col * (vw + vgap)
        vy = y + row * (vh + 10)
        panel(d, vx, vy, vw, vh)
        shapes = " + ".join(f"{n} {c}" for n, c in v["shapes"].items())
        d.text((vx + 14, vy + 8), f"{v['id']}  {v['name']}  ({v['kind']})", font=font("bold", 14), fill=rgb(TEXT))
        d.text((vx + 14, vy + 29), f"{v['parts']} parts · {v['triangles']} tris · {shapes} · {v['texturedParts']} textured", font=font("regular", 10), fill=rgb(MUTED))
        paragraph(d, vx + 14, vy + 46, v["look"], font("regular", 11), vw - 28, SOFT, 15)
    y += 3 * (vh + 10) + 8

    # 3. zone skins
    y = section(d, y, "3", "Zone skins — leaf tones, accent, blossom, bark, stone, textures (terrain_v78 pool only)", WIDTH)
    d.text((M, y), "ZONE", font=font("bold", 12), fill=rgb(CYAN))
    d.text((M + 190, y), "LEAF DARK / MID / LIGHT", font=font("bold", 12), fill=rgb(CYAN))
    d.text((M + 420, y), "ACCENT", font=font("bold", 12), fill=rgb(CYAN))
    d.text((M + 520, y), "BLOSSOM", font=font("bold", 12), fill=rgb(CYAN))
    d.text((M + 620, y), "BARK / DARK", font=font("bold", 12), fill=rgb(CYAN))
    d.text((M + 760, y), "STONE", font=font("bold", 12), fill=rgb(CYAN))
    d.text((M + 870, y), "TEXTURES (leaf · accent · bark/stone)", font=font("bold", 12), fill=rgb(CYAN))
    y += 24
    for z in SPEC["zones"]:
        s = z["skin"]
        d.rounded_rectangle((M, y, M + 46, y + 26), radius=6, fill=rgba(z["skin"]["accent"], 255))
        d.text((M + 23, y + 13), z["id"], font=font("xbold", 13), fill=rgb(on(z["skin"]["accent"])), anchor="mm")
        d.text((M + 56, y + 4), z["title"], font=font("bold", 13), fill=rgb(TEXT))
        d.text((M + 56, y + 20), z["manhwa"], font=font("regular", 10), fill=rgb(DIM))
        hexstrip(d, M + 190, y + 5, [s["leafDark"], s["leafMid"], s["leafLight"]], 16, 4, label=True)
        hexstrip(d, M + 420, y + 5, [s["accent"]], 16, 4, label=True)
        hexstrip(d, M + 520, y + 5, [s["blossom"]], 16, 4, label=True)
        hexstrip(d, M + 620, y + 5, [s["bark"], s["barkDark"]], 16, 4, label=True)
        hexstrip(d, M + 760, y + 5, [s["stone"], s["stoneDark"]], 16, 4, label=True)
        d.text((M + 870, y + 4), f"{s['leafTex']} · {s['accentTex']} · {s['barkTex']}", font=font("regular", 12), fill=rgb(SOFT))
        d.text((M + 870, y + 21), f"blossom {s['blossomTex']} · stone {s['stoneTex']} (tint {s['barkTintHex']})", font=font("regular", 10), fill=rgb(DIM))
        y += 42
        d.line((M, y - 6, WIDTH - M, y - 6), fill=rgba(PANEL_EDGE, 255), width=1)
    y += 4
    paragraph(d, M, y, "Pool: 10 of 17 existing terrain_v78 keys (asphalt_road 127, slab_apron 81, curb_stone 12, plot_pad 13, path_p1..p6 4 each = 257 Texture children). hub_lawn stays on the lawn floor. 0 uploads, 0 overwritten ids.",
              font("regular", 12), WIDTH - 2 * M, MUTED, 18)
    y += 50

    # 4. budget
    y = section(d, y, "4", "Budget — stage 1+2 removes 15 parts, stage 3 adds 18, total stays under 2,995 draw calls", WIDTH)
    b = SPEC["budget"]
    rows = [
        ("Yard.Trees parts", "251 (40 props)", "236 (12 trees, 14 bushes, 6 rocks)", "−15"),
        ("Yard.Trees triangles", "49,716", "6,612", "−43,104 (−86.7 %)"),
        ("Ball parts in Yard.Trees", "42 (18,144 tris)", "0", "−42"),
        ("Workspace parts, repo place", "2,050", "2,035", "−15"),
        ("Workspace parts, live 0.82.0 (+ZoneDressV80)", "2,086", "2,071", "−15"),
        ("Parts total live / cap", "2,979 / 3,000", "2,964 / 3,000", "margin 36"),
        ("perfv44 pin / cap", "2,980 / 3,000", "2,965 / 3,000", "margin 35"),
        ("Texture children (0 parts, not in proxy sum)", "0", "257", "+257"),
        ("STAGE 3 verge layer: 6 zones x 3 parts", "—", "18 parts · 216 tris", "+18"),
        ("Stage 3 removals / palms restored", "—", "0 / 0", "—"),
        ("Stage 3 Texture children (hub_lawn new)", "—", "24 (pool 11 keys)", "+24"),
        ("Parts total live after stage 3 / cap", "2,979 / 3,000", "2,982 / 3,000", "margin 18"),
        ("perfv44 pin after stage 3 / cap", "2,980 / 3,000", "2,983 / 3,000", "margin 17"),
        ("Draw-call proxies after stage 1+2+3 / ceiling", "2,991 / 3,000", "2,994 / 2,995", "margin 1"),
    ]
    for a, c1, c2, delta in rows:
        d.text((M, y), a, font=font("semibold", 13), fill=rgb(TEXT))
        d.text((M + 520, y), c1, font=font("regular", 13), fill=rgb(MUTED))
        d.text((M + 760, y), c2, font=font("semibold", 13), fill=rgb(GREEN))
        d.text((M + 1080, y), delta, font=font("bold", 13), fill=rgb(AMBER))
        y += 26
        d.line((M, y - 6, WIDTH - M, y - 6), fill=rgba(PANEL_EDGE, 255), width=1)
    y += 12

    # 5. do / don't
    y = section(d, y, "5", "Do / don't for the swap", WIDTH)
    half = (WIDTH - 2 * M - 24) // 2
    panel(d, M, y, half, 190, edge="#2E7D5B")
    d.text((M + 18, y + 12), "DO", font=font("xbold", 16), fill=rgb(GREEN))
    dos = [
        "Match old parts by exact path; never by name search or prefix.",
        "Run the dry run first. Apply on a copy, then run it a second time: it must print 'already applied' and write nothing.",
        "Keep the 0.82.0 marker (QCTreesV80) on Yard.Trees; it is the idempotency key.",
        "Keep trunk cylinders solid, everything else decorative (CanCollide/CanQuery/CanTouch/CastShadow false).",
        "Only textures from terrain_v78/textures/asset_ids.json; never null, never a new id.",
    ]
    yy = y + 40
    for t in dos:
        yy = paragraph(d, M + 18, yy, "•  " + t, font("regular", 12), half - 36, SOFT, 17) + 3
    panel(d, M + half + 24, y, half, 190, edge="#8A3A44")
    d.text((M + half + 42, y + 12), "DON'T", font=font("xbold", 16), fill=rgb("#FF8894"))
    donts = [
        "Don't run the apply script on the live place from this pass; the publisher runs it.",
        "Don't edit Place1.rbxl, publish.mjs, GameConfig.Version or any GUI / palette file here.",
        "Don't add Ball parts (432 tris) or any part the swap cannot pay for; the cap is 3,000.",
        "Don't reuse hub_lawn as a tree texture (it is the lawn floor) and don't upload assets.",
        "Don't re-run atmosv78 / sectionsv78 after this pass if they rebuild Yard.Trees.",
    ]
    yy = y + 40
    for t in donts:
        yy = paragraph(d, M + half + 42, yy, "•  " + t, font("regular", 12), half - 36, SOFT, 17) + 3
    y += 214

    # 6. build + apply
    y = section(d, y, "6", "Build, check and apply (from the repo root)", WIDTH)
    cmds = [
        ("rebuild + validate spec", "python3 devtools/qctreesv80/build_qctrees.py"),
        ("dry run (writes nothing)", "lune run devtools/qctreesv80/apply_qctreesv80.luau"),
        ("apply on a copy, then again (must be a no-op)", "lune run devtools/qctreesv80/apply_qctreesv80.luau --apply --place /tmp/Place_qctrees_test.rbxl"),
        ("tests: pending repo place and applied copy", "cd devtools && lune run tests/qctreesv80_tests.luau [path]"),
        ("renders (Blender 4.5, 16 samples)", "blender --background --factory-startup --python devtools/qctreesv80/render_qctrees.py -- --samples 16"),
        ("boards + contact sheet + sheet", "python3 devtools/qctreesv80/compose_qctrees.py"),
        ("dry run + apply stage 3 (after stage 1+2)", "lune run devtools/qctreesv80/apply_qctrees_s3.luau [--apply]"),
        ("PUBLISHER apply (writes Place1.rbxl)", "lune run devtools/qctreesv80/apply_qctreesv80.luau --apply"),
        ("PUBLISHER apply stage 3 (writes Place1.rbxl)", "lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply"),
    ]
    for label, cmd in cmds:
        d.text((M, y), label, font=font("semibold", 12), fill=rgb(TEXT))
        d.rounded_rectangle((M + 380, y - 4, WIDTH - M, y + 22), radius=5, fill=rgb("#0D1830"), outline=rgba(PANEL_EDGE, 255))
        d.text((M + 392, y + 9), cmd, font=font("regular", 13), fill=rgb("#9FE8A8"), anchor="lm")
        y += 32
    y += 12

    # 7. checklist
    y = section(d, y, "7", "Checks, locked rules and what is NOT verified", WIDTH)
    left = [
        "Lune tests: qctreesv80 11/11 + qctreesv80_s3 11/11 (pending repo place, stage 1+2 copy, stage 1+2+3 copy).",
        "Dry run, apply and second apply (no-op) on copies: PASS; repo Place1.rbxl sha256 unchanged.",
        "Stage 1 PASS: 4 trees 432–540 tris (300–900), 15.38–21.26 st (12–22), 3 bushes 24–48 tris, 2 rocks 12–24 tris.",
        "Stage 2 PASS: 6 distinct skins, 10 pool keys, 257 Texture children, 0 new asset ids, 0 overwritten ids.",
        "Stage 3 PASS: 18 parts (6 zones x 3: QCGrass lawn strip, QCBush shrub, QCRock slab), 216 tris, 24 Textures, 4 pool keys, totals 2,982 / draw calls 2,994 (ceiling 2,995).",
    ]
    right = [
        "NOT tested in Studio and not on a phone; renders are Blender prototypes, not Studio screenshots.",
        "NOT seen: how 257 Texture children read under the real atmosphere / bloom / phone draw budget.",
        "NOT built in stage 3: 0 palm anchors restored (Frond Palm D = 15 parts; 9 = 135 parts, stage 3 has 18) and 1 rock per zone, not 2 (24 parts > 18); no merged MeshParts (no uploads).",
        "Publisher: apply stage 1+2, then stage 3, re-extract, then move the perfv44 and terrain_v78 count pins (see docs/QC_TREES_V80.md part F).",
    ]
    yy = y
    for t in left:
        yy = paragraph(d, M, yy, "✓  " + t, font("regular", 12), half - 10, SOFT, 17) + 3
    yy2 = y
    for t in right:
        yy2 = paragraph(d, M + half + 24, yy2, "!  " + t, font("regular", 12), half - 10, SOFT, 17) + 3
    y = max(yy, yy2) + 10
    d.text((M, y), "Locked rules: standard R15 rigs only · real manhwa titles as plain text only · free packs only · no PvP · version 0.0.0 · navy glass palette untouched (#051428–#0a1932, #00d4ff, #1e90ff).",
           font=font("regular", 11), fill=rgb(DIM))
    y += 40

    final = img.crop((0, 0, WIDTH, int(y) + 14))
    final.save(REF_OUT, "PNG", optimize=True)
    return REF_OUT


# ============================================================================ metrics + README
def make_metrics(boards: list[Path], sheet: Path, refsheet: Path) -> Path:
    b = SPEC["budget"]
    m = {
        "pass": SPEC["pass"],
        "version": SPEC["version"],
        "date": DATE,
        "renderer": "Blender 4.5.18 LTS, Cycles CPU, 16 samples, OpenImageDenoise, AgX",
        "note": "Blender prototypes built from the saved place dump + spec, not Roblox Studio screenshots",
        "camera": {"fovVerticalDeg": 55.0, "position": [5.2, 21.3, 34.5], "target": "tree centre, base y 16.1 + 0.5 + max(9.8, height × 0.52)", "distance": "about 35 studs", "resolution": [W, H]},
        "r15Dummy": {"heightStuds": SPEC["r15"]["height"], "parts": 15, "offsetFromTree": [3.2, 5.0], "yawDeg": 166.0},
        "scene": {"ground": "plane y = 16.1 with hub_lawn texture (yard floor)", "before": "old Yard.Trees parts at their anchor with full CFrame rotation (render_dump.json)", "after": "QCTree_01..06 parts + zone bush + zone rock at fixed offsets", "lighting": "atmosv78 zone fog colour, warm key sun, zone accent rim, zone second fill"},
        "boards": [{"file": p.name, "size": list(Image.open(p).size), "bytes": p.stat().st_size, "sha256": sha256(p)} for p in boards],
        "contactSheet": {"file": sheet.name, "size": list(Image.open(sheet).size), "bytes": sheet.stat().st_size, "sha256": sha256(sheet)},
        "referenceSheet": {"file": str(refsheet.relative_to(ROOT)), "size": list(Image.open(refsheet).size), "bytes": refsheet.stat().st_size, "sha256": sha256(refsheet)},
        "counts": {"props": 32, "trees": 12, "bushes": 14, "rocks": 6, "parts": 236, "triangles": 6612, "textureChildren": 257, "ballParts": 0},
        "old": {"props": 40, "parts": 251, "triangles": 49716},
        "budget": b,
    }
    path = OUT / "render_metrics.json"
    path.write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")
    return path


def make_readme() -> Path:
    text = """# promo/qctrees_v80 — QC Trees & Nature V80 renders

Blender 4.5 prototypes for the QC Trees V80 pass (0.82.0). **Not Roblox Studio screenshots.**

| File | What |
| --- | --- |
| `p1.png` .. `p6.png` | 390 × 844 boards, one per zone tree: AFTER 0.82.0 full frame, BEFORE 0.81.0 inset, R15 dummy beside the tree, zone skin chips. p1 QCTree_01 A, p2 QCTree_02 B, p3 QCTree_03 C, p4 QCTree_04 D, p5 QCTree_05 A, p6 QCTree_06 B |
| `p1_before.png` .. `p6_before.png` | 390 × 844 labelled BEFORE frames (old Tree_18/19/20, Palm_1, Tree_21, Tree_22) |
| `p1_after.png` .. `p6_after.png` | 390 × 844 labelled AFTER frames (tree + zone bush + zone rock) |
| `contact_sheet.png` | Six boards on one page |
| `render_metrics.json` | Camera, dummy pose, sizes, sha256, counts, budget |
| `_raw/` | Raw Cycles frames (`before_pN.png`, `after_pN.png`) |

Rebuild from the repo root:

```bash
lune run devtools/qctreesv80/export_render_dump.luau
blender --background --factory-startup --python devtools/qctreesv80/render_qctrees.py -- --samples 16
python3 devtools/qctreesv80/compose_qctrees.py
```

Reference sheet: `refsheets/qctrees_v80_reference.png` (7 blocks, written by `compose_qctrees.py`).
Plan and audit: `docs/QC_TREES_V80.md`.
"""
    path = OUT / "README.md"
    path.write_text(text, encoding="utf-8")
    return path


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    entries = zone_entries()
    boards = []
    for e in entries:
        zid = e["zone"]["id"]
        make_frame(e["zone"], e["prop"], False, OUT / f"{zid}_before.png")
        make_frame(e["zone"], e["prop"], True, OUT / f"{zid}_after.png")
        boards.append(make_board(e))
    sheet = make_contact_sheet(boards)
    ref = make_reference_sheet(entries)
    metrics = make_metrics(boards, sheet, ref)
    readme = make_readme()
    for p in boards + [sheet, ref, metrics, readme]:
        print("WROTE", p.relative_to(ROOT), Image.open(p).size if p.suffix == ".png" else "")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
