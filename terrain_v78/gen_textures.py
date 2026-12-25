#!/usr/bin/env python3
"""gen_textures.py: Terrain Ground Pass (0.78.0) texture generator.

Writes 17 tileable PNG textures + material_sheet.png + asset_ids.json (reserved names,
assetId null until the publisher chat uploads them) into terrain_v78/textures/.

Look: dark, clean, stylised, the same navy/cyan family as the dark navy glass GUI, with
each zone's locked accent colour. No cover art, no character likeness, no logos and no
readable text or letters in any texture (p6 rune bars are abstract geometric blocks).

Run from the repo root:  python3 terrain_v78/gen_textures.py
Needs Pillow and numpy. Deterministic: every random source has a fixed seed.
"""

from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
OUT = HERE / "textures"
SPEC = json.loads((HERE / "terrain_spec.json").read_text(encoding="utf-8")) if (HERE / "terrain_spec.json").is_file() else None
FONT_DIR = HERE.parent / "promo" / "trailer" / "fonts"

ACCENTS = {"p1": "#FF8A2B", "p2": "#00D4FF", "p3": "#C8F53A", "p4": "#5B33D6", "p5": "#14C7B0", "p6": "#F0384B"}
SECOND = {"p1": "#FFD24A", "p2": "#F2F7FF", "p3": "#FF6A3D", "p4": "#E8C15A", "p5": "#FFC94A", "p6": "#8B4DFF"}


def hexc(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def tile_fbm(h: int, w: int, seed: int, base: int = 4, octaves: int = 4, persistence: float = 0.5) -> np.ndarray:
    """Periodic smooth value noise in 0..1, tileable in both axes."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp, tot = 1.0, 0.0
    ys = (np.arange(h, dtype=np.float32) + 0.5) / h
    xs = (np.arange(w, dtype=np.float32) + 0.5) / w
    for o in range(octaves):
        n = base * (2 ** o)
        g = rng.random((n, n)).astype(np.float32)
        y = ys * n
        x = xs * n
        y0 = np.floor(y).astype(int) % n
        y1 = (y0 + 1) % n
        x0 = np.floor(x).astype(int) % n
        x1 = (x0 + 1) % n
        fy = (y - np.floor(y))[:, None]
        fx = (x - np.floor(x))[None, :]
        fy = fy * fy * (3 - 2 * fy)
        fx = fx * fx * (3 - 2 * fx)
        v = (
            g[np.ix_(y0, x0)] * (1 - fx) * (1 - fy)
            + g[np.ix_(y0, x1)] * fx * (1 - fy)
            + g[np.ix_(y1, x0)] * (1 - fx) * fy
            + g[np.ix_(y1, x1)] * fx * fy
        )
        out += v * amp
        tot += amp
        amp *= persistence
    return out / tot


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def wrapped_draw(size: tuple[int, int], fn, ss: int = 2) -> Image.Image:
    """Run fn(draw, offset_x, offset_y) on a transparent RGBA layer, wrapped 3x3 so it tiles."""
    w, h = size[0] * ss, size[1] * ss
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for ox in (-w, 0, w):
        for oy in (-h, 0, h):
            fn(d, ox, oy, ss)
    return layer.resize(size, Image.LANCZOS)


def crack_polyline(rng: np.random.Generator, start: tuple[float, float], angle: float, length: float, step: float = 14.0, jitter: float = 0.55) -> list[tuple[float, float]]:
    pts = [start]
    x, y = start
    a = angle
    n = int(length / step)
    for _ in range(n):
        a += rng.normal(0.0, jitter)
        x += math.cos(a) * step
        y += math.sin(a) * step
        pts.append((x, y))
    return pts


def draw_cracks(size: tuple[int, int], seed: int, count: int, trunk_len=(180, 320), branch: bool = True, ss: int = 2):
    """Tileable crack layer (RGBA). Returns an RGBA image at `size`."""
    rng = np.random.default_rng(seed)
    w, h = size[0] * ss, size[1] * ss
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cracks = []
    for _ in range(count):
        sx, sy = rng.random() * w, rng.random() * h
        ang = rng.random() * math.tau
        ln = rng.uniform(*trunk_len) * ss / 2
        main = crack_polyline(rng, (sx, sy), ang, ln, step=13 * ss / 2, jitter=0.5)
        cracks.append((main, 2.2 * ss / 2, 255))
        if branch:
            for _b in range(rng.integers(1, 3)):
                i = int(rng.integers(len(main) // 4, max(len(main) // 4 + 1, len(main) - 2)))
                b = crack_polyline(rng, main[i], ang + rng.choice([-1, 1]) * rng.uniform(0.6, 1.2), ln * 0.38, step=11 * ss / 2, jitter=0.6)
                cracks.append((b, 1.5 * ss / 2, 190))
    for ox in (-w, 0, w):
        for oy in (-h, 0, h):
            for pts, wd, a in cracks:
                shifted = [(x + ox, y + oy) for x, y in pts]
                d.line(shifted, fill=(20, 18, 30, a), width=max(1, int(round(wd))), joint="curve")
    return layer.resize(size, Image.LANCZOS)


def save_rgb(arr: np.ndarray, name: str) -> None:
    """arr: HxWx3 float 0..255 -> RGB PNG."""
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")
    img.save(OUT / name, optimize=True)


def save_img(img: Image.Image, name: str) -> None:
    img.save(OUT / name, optimize=True)


def grain(h: int, w: int, seed: int, sigma: float) -> np.ndarray:
    rng = np.random.default_rng(seed)
    return rng.normal(0.0, sigma, (h, w)).astype(np.float32)


# --------------------------------------------------------------------------- detail maps (tinted in engine)

def tex_slab_apron() -> Image.Image:
    S = 512
    ss = 2
    W = S * ss
    # running bond: row 0 joints at x=0, 256; row 1 joints at x=128, 384
    lum = np.zeros((W, W), np.float32)
    rng = np.random.default_rng(7801)
    rows = [(0, 256, [0, 256]), (256, 512, [128, 384])]
    fill = Image.new("L", (W, W), 0)
    fd = ImageDraw.Draw(fill)
    for (y0, y1, xs) in rows:
        slabs = [(xs[0], xs[1]), (xs[1], xs[0] + 512)]
        for (a, b) in slabs:
            tone = int(rng.uniform(0.925, 0.975) * 255)
            x_a, x_b = a * ss, b * ss
            for ox in (-W, 0, W):
                fd.rectangle([x_a + ox, y0 * ss, x_b + ox, y1 * ss], fill=tone)
    lum = np.asarray(fill, np.float32) / 255.0
    # joints + bevels
    jl = Image.new("L", (W, W), 0)
    hl = Image.new("L", (W, W), 0)
    jd = ImageDraw.Draw(jl)
    hd = ImageDraw.Draw(hl)
    jw = 6 * ss
    bw = 3 * ss
    for (y0, y1, xs) in rows:
        for ox in (-W, 0, W):
            # horizontal joints at y0 (and y1 for the last row)
            jd.rectangle([0 + ox, y0 * ss - jw // 2, W + ox, y0 * ss + jw // 2], fill=255)
            hd.rectangle([0 + ox, y0 * ss + jw // 2, W + ox, y0 * ss + jw // 2 + bw], fill=255)
            for x in xs:
                jd.rectangle([x * ss - jw // 2 + ox, y0 * ss, x * ss + jw // 2 + ox, y1 * ss], fill=255)
                hd.rectangle([x * ss + jw // 2 + ox, y0 * ss + jw // 2, x * ss + jw // 2 + bw + ox, y1 * ss], fill=255)
    jm = np.asarray(jl, np.float32) / 255.0
    hm = np.asarray(hl, np.float32) / 255.0
    lum = np.where(jm > 0.5, 0.36, lum)
    lum = np.where((hm > 0.5) & (jm < 0.5), np.minimum(1.0, lum + 0.075), lum)
    # grain + fine noise
    noise = tile_fbm(W, W, 7802, base=10, octaves=3, persistence=0.55) - 0.5
    lum += noise * 0.075
    lum += grain(W, W, 7803, 0.012)
    # aggregate speckles
    sp = Image.fromarray((np.clip(lum, 0, 1) * 255).astype(np.uint8), "L").convert("RGB")
    sd = ImageDraw.Draw(sp)
    for _ in range(520):
        x, y = int(rng.random() * W), int(rng.random() * W)
        r = int(rng.integers(1, 4))
        c = int(rng.uniform(0.44, 0.58) * 255) if rng.random() < 0.55 else int(rng.uniform(0.98, 1.0) * 252)
        sd.ellipse([x - r, y - r, x + r, y + r], fill=(c, c, c))
    sp = sp.resize((S, S), Image.LANCZOS)
    lum2 = np.asarray(sp, np.float32)[:, :, 0] / 255.0
    # cracks (tileable)
    cracks = draw_cracks((S, S), 7804, 4, trunk_len=(150, 260))
    ck = np.asarray(cracks, np.float32)
    ca = ck[:, :, 3] / 255.0 * 0.95
    lum2 = lum2 * (1 - ca) + 0.30 * ca
    # soft dark edge halo beside cracks for depth
    halo = np.asarray(cracks.filter(ImageFilter.GaussianBlur(2.2)), np.float32)[:, :, 3] / 255.0
    lum2 = lum2 * (1 - halo * 0.22)
    rgb = np.repeat(lum2[:, :, None] * 255.0, 3, axis=2)
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def tex_asphalt_road() -> Image.Image:
    S = 512
    ss = 2
    W = S * ss
    rng = np.random.default_rng(7811)
    base = np.full((W, W), 0.885, np.float32)
    # broad worn patches
    base += (tile_fbm(W, W, 7812, base=3, octaves=4) - 0.5) * 0.11
    # fine grain: per-pixel salt softened
    g = rng.normal(0.0, 0.045, (W, W)).astype(np.float32)
    g = np.asarray(Image.fromarray(np.clip(g * 255 + 128, 0, 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(0.8)).resize((S, S), Image.LANCZOS), np.float32)
    g = np.repeat(np.repeat((g - 128) / 255.0, ss, axis=0), ss, axis=1)
    base += g
    # aggregate stones
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8), "L").convert("RGB")
    d = ImageDraw.Draw(img)
    for _ in range(2600):
        x, y = int(rng.random() * W), int(rng.random() * W)
        r = int(rng.integers(1, 4))
        if rng.random() < 0.5:
            c = int(rng.uniform(0.62, 0.76) * 255)
        else:
            c = int(rng.uniform(0.93, 1.0) * 250)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(c, c, c))
    # worn wheel lanes along V (two slightly lighter vertical bands)
    a = np.asarray(img.resize((S, S), Image.LANCZOS), np.float32)[:, :, 0] / 255.0
    xs = (np.arange(S, dtype=np.float32) + 0.5) / S
    lane = np.exp(-((xs - 0.30) / 0.085) ** 2) + np.exp(-((xs - 0.70) / 0.085) ** 2)
    a += lane[None, :] * 0.045
    # tar seams: rectilinear repair seams
    seam = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(seam)
    for ox in (-S, 0, S):
        for oy in (-S, 0, S):
            sd.line([(40 + ox, 300 + oy), (210 + ox, 300 + oy), (210 + ox, 512 + 300 + oy)], fill=(14, 14, 22, 150), width=3)
            sd.line([(330 + ox, 0 + oy), (330 + ox, 130 + oy), (512 + 40 + ox, 130 + oy)], fill=(14, 14, 22, 140), width=3)
    sa = np.asarray(seam, np.float32)[:, :, 3] / 255.0
    a = a * (1 - sa * 0.85) + 0.42 * sa * 0.85
    # trunk cracks along V
    cracks = draw_cracks((S, S), 7813, 4, trunk_len=(220, 330))
    ck = np.asarray(cracks, np.float32)
    ca = ck[:, :, 3:4] / 255.0 * 0.95
    a = a * (1 - ca[:, :, 0]) + 0.34 * ca[:, :, 0]
    halo = np.asarray(cracks.filter(ImageFilter.GaussianBlur(2.0)), np.float32)[:, :, 3] / 255.0
    a = a * (1 - halo * 0.2)
    rgb = np.repeat(a[:, :, None] * 255.0, 3, axis=2)
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def tex_curb_stone() -> Image.Image:
    W, H = 256, 512  # 1.1 studs across x 8 studs along (2 blocks per tile)
    base_col = np.array(hexc("#3E4764"), np.float32)
    rng = np.random.default_rng(7821)
    img = np.zeros((H, W, 3), np.float32)
    xs = (np.arange(W, dtype=np.float32) + 0.5) / W
    for row in range(2):
        tone = 1.0 + rng.uniform(-0.05, 0.05)
        y0, y1 = row * 256, (row + 1) * 256
        img[y0:y1, :, :] = base_col * tone
    # bevel: brighter at the two long edges, darker at the outer 5 px
    edge = np.exp(-((xs - 0.06) / 0.035) ** 2) + np.exp(-((xs - 0.94) / 0.035) ** 2)
    img += edge[None, :, None] * 34.0
    img[:, :5, :] *= 0.55
    img[:, -5:, :] *= 0.55
    img[:, 5:9, :] += 12
    img[:, -9:-5, :] += 12
    # joints every 256 px with bevel line above
    for jy in (0, 256):
        for yy in range(jy - 4, jy + 4):
            y = yy % H
            img[y, :, :] *= 0.34
        yy = (jy - 6) % H
        img[yy, :, :] += 26
        img[(jj := jy + 5) % H, :, :] -= 14
    # grain + scuffs
    n = tile_fbm(H, W, 7822, base=8, octaves=3) - 0.5
    img += n[:, :, None] * 26.0
    img += grain(H, W, 7823, 0.015)[:, :, None] * 255.0
    scuff = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(scuff)
    for _ in range(14):
        x, y = rng.random() * W, rng.random() * H
        ln = rng.uniform(14, 42)
        sd.line([(x, y), (x + rng.uniform(-5, 5), y + ln)], fill=(14, 18, 32, 90), width=2)
    sa = np.asarray(scuff, np.float32)[:, :, 3:4] / 255.0
    img = img * (1 - sa * 0.5) + np.array(hexc("#141826"), np.float32) * sa * 0.5
    # faint accent-ready groove highlight down the middle of the top face
    mid = np.exp(-((xs - 0.5) / 0.012) ** 2)
    img += mid[None, :, None] * 10.0
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")


def tex_hub_lawn() -> Image.Image:
    S = 512
    rng = np.random.default_rng(7831)
    base = np.array(hexc("#3F7F58"), np.float32)
    img = np.zeros((S, S, 3), np.float32)
    xs = (np.arange(S, dtype=np.float32) + 0.5) / S
    stripe = np.where((xs * 4).astype(int) % 2 == 0, 1.07, 0.93)  # 4 bands = 8 studs each on a 32-stud tile
    img[:, :, :] = base[None, None, :] * stripe[None, :, None]
    # soft patches
    pat = tile_fbm(S, S, 7832, base=4, octaves=4) - 0.5
    img += pat[:, :, None] * 28.0
    # blade flecks
    fl = rng.normal(0.0, 1.0, (S, S)).astype(np.float32)
    img += np.clip(fl, -1.6, 1.6)[:, :, None] * 9.0
    pic = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(pic)
    # leaf clumps (three-dot sprigs) and dark tufts
    for _ in range(90):
        x, y = int(rng.random() * S), int(rng.random() * S)
        c = (108, 170, 122) if rng.random() < 0.55 else (44, 98, 70)
        for dx, dy in ((0, 0), (5, -4), (-5, -4), (0, -8)):
            d.ellipse([x + dx - 2, y + dy - 2, x + dx + 2, y + dy + 2], fill=c)
    # tiny flowers (stylised, pale cyan-white dots)
    for _ in range(26):
        x, y = int(rng.random() * S), int(rng.random() * S)
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(198, 228, 222))
        d.point((x, y), fill=(240, 248, 200))
    return pic


def tex_hub_plaza() -> Image.Image:
    S = 512
    ss = 2
    W = S * ss
    rng = np.random.default_rng(7841)
    fill = Image.new("L", (W, W), 0)
    fd = ImageDraw.Draw(fill)
    for ty in range(2):
        for tx in range(2):
            tone = int(rng.uniform(0.915, 0.972) * 255)
            fd.rectangle([tx * 256 * ss / 2 * 2 / 2 * 0 + tx * 128 * ss, ty * 128 * ss, (tx + 1) * 128 * ss, (ty + 1) * 128 * ss], fill=tone)
    lum = np.asarray(fill, np.float32) / 255.0
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    t = 128  # one plaza tile = 8 studs on a 16-stud tile
    for ox in (-S, 0, S):
        for oy in (-S, 0, S):
            for k in range(1, 4):
                p = k * t
                # joints
                d.line([(p + ox, 0 + oy), (p + ox, S + oy)], fill=(28, 30, 48, 235), width=5)
                d.line([(0 + ox, p + oy), (S + ox, p + oy)], fill=(28, 30, 48, 235), width=5)
                # bevel highlight (top, left of each tile)
                d.line([(p + 4 + ox, 0 + oy), (p + 4 + ox, S + oy)], fill=(255, 255, 255, 170), width=2)
                d.line([(0 + ox, p + 4 + oy), (S + ox, p + 4 + oy)], fill=(255, 255, 255, 170), width=2)
            for ty in range(4):
                for tx in range(4):
                    x0, y0 = tx * t + ox, ty * t + oy
                    # inner inlay square
                    d.rectangle([x0 + 26, y0 + 26, x0 + t - 26, y0 + t - 26], outline=(40, 42, 64, 150), width=2)
                    # corner studs
                    for sx, sy in ((18, 18), (t - 18, 18), (18, t - 18), (t - 18, t - 18)):
                        d.ellipse([x0 + sx - 4, y0 + sy - 4, x0 + sx + 4, y0 + sy + 4], fill=(54, 58, 86, 220))
    a = np.asarray(lay.resize((S, S), Image.LANCZOS), np.float32)
    la = a[:, :, 3:4] / 255.0
    lc = a[:, :, 0:3] / 255.0
    lum = np.asarray(fill.resize((S, S), Image.LANCZOS), np.float32) / 255.0
    lum3 = np.repeat(lum[:, :, None], 3, axis=2)
    # treat layer as multiplicative detail (dark drawn pixels darken, white lights lighten)
    dark = np.where(lc < 0.5, la, 0.0)
    light = np.where(lc > 0.9, la, 0.0)
    out = lum3 * (1 - dark) + (lc * 0.62) * dark
    out = out * (1 - light * 0.22) + 1.0 * light * 0.22
    n = tile_fbm(S, S, 7842, base=10, octaves=3) - 0.5
    out += n[:, :, None] * 0.06
    out += grain(S, S, 7843, 0.011)[:, :, None]
    return Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8), "RGB")


def tex_plot_pad() -> Image.Image:
    S = 512
    rng = np.random.default_rng(7851)
    lum = np.zeros((S, S), np.float32)
    t = 128  # 5 studs on a 20-stud tile -> 4x4 per tile
    for ty in range(4):
        for tx in range(4):
            lum[ty * t:(ty + 1) * t, tx * t:(tx + 1) * t] = rng.uniform(0.935, 0.985)
    lay = Image.new("RGBA", (S * 2, S * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    for ox in (-S * 2, 0, S * 2):
        for oy in (-S * 2, 0, S * 2):
            for k in range(5):
                p = k * t * 2
                d.line([(p + ox, 0 + oy), (p + ox, S * 2 + oy)], fill=(120, 112, 98, 210), width=7)
                d.line([(0 + ox, p + oy), (S * 2 + ox, p + oy)], fill=(120, 112, 98, 210), width=7)
                d.line([(p + 7 + ox, 0 + oy), (p + 7 + ox, S * 2 + oy)], fill=(255, 255, 255, 150), width=3)
                d.line([(0 + ox, p + 7 + oy), (S * 2 + ox, p + 7 + oy)], fill=(255, 255, 255, 150), width=3)
            for ty in range(4):
                for tx in range(4):
                    x0, y0 = tx * t * 2 + ox, ty * t * 2 + oy
                    # corner L ticks
                    for cx, cy, dx, dy in ((24, 24, 1, 1), (t * 2 - 24, 24, -1, 1), (24, t * 2 - 24, 1, -1), (t * 2 - 24, t * 2 - 24, -1, -1)):
                        d.line([(x0 + cx, y0 + cy), (x0 + cx + 30 * dx, y0 + cy)], fill=(130, 122, 108, 170), width=4)
                        d.line([(x0 + cx, y0 + cy), (x0 + cx, y0 + cy + 30 * dy)], fill=(130, 122, 108, 170), width=4)
                    # small diamond inlay
                    mx, my = x0 + 128, y0 + 128
                    d.polygon([(mx, my - 20), (mx + 20, my), (mx, my + 20), (mx - 20, my)], outline=(138, 130, 114, 150), width=3)
    a = np.asarray(lay.resize((S, S), Image.LANCZOS), np.float32)
    la = a[:, :, 3:4] / 255.0
    c = a[:, :, 0:3] / 255.0
    lum3 = np.repeat(lum[:, :, None], 3, axis=2)
    out = lum3 * (1 - la) + c * la
    n = tile_fbm(S, S, 7852, base=12, octaves=3) - 0.5
    out += n[:, :, None] * 0.035
    out += grain(S, S, 7853, 0.010)[:, :, None]
    # speckle
    rng2 = np.random.default_rng(7854)
    mask = rng2.random((S, S)) < 0.010
    out[mask] *= 0.86
    return Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8), "RGB")


# --------------------------------------------------------------------------- full-colour hub textures

def tex_hub_safe_band() -> Image.Image:
    W, H = 1024, 256  # 24 studs x 10 studs
    ys = (np.arange(H, dtype=np.float32) + 0.5) / H
    xs = (np.arange(W, dtype=np.float32) + 0.5) / W
    top = np.array(hexc("#0B1832"), np.float32)
    mid = np.array(hexc("#132B55"), np.float32)
    img = np.zeros((H, W, 3), np.float32)
    g = np.exp(-((ys - 0.5) / 0.36) ** 2)
    img[:, :, :] = top[None, None, :] * (1 - g[:, None, None]) + mid[None, None, :] * g[:, None, None]
    # scanlines
    scan = (np.sin(ys * H * 0.5 * math.pi / 3.0) * 0.5 + 0.5) * 0.05
    img += scan[:, None, None] * np.array([120, 200, 255], np.float32)
    # diagonal glass sheen bands
    sheen = np.clip(np.sin((xs[None, :] * 8 + ys[:, None] * 2.2) * math.pi) * 0.5 + 0.5, 0, 1) ** 6 * 0.08
    img += sheen[:, :, None] * np.array([140, 210, 255], np.float32)
    pic = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").convert("RGBA")

    def draw(d: ImageDraw.ImageDraw, ss: int = 1):
        cyan = hexc("#00D4FF")
        ice = hexc("#9FE8FF")
        deep = hexc("#061020")
        period = 128  # 3 studs, 8 per tile
        for ox in (-W, 0, W):
            # outer dark frame
            d.rectangle([0 + ox, 0, W + ox, 8], fill=deep + (255,))
            d.rectangle([0 + ox, H - 8, W + ox, H], fill=deep + (255,))
            # cyan edge lines with glow
            d.rectangle([0 + ox, 14, W + ox, 19], fill=cyan + (70,))
            d.rectangle([0 + ox, 16, W + ox, 18], fill=cyan + (255,))
            d.rectangle([0 + ox, H - 19, W + ox, H - 14], fill=cyan + (70,))
            d.rectangle([0 + ox, H - 18, W + ox, H - 16], fill=cyan + (255,))
            # inner hairlines
            d.line([(0 + ox, 38), (W + ox, 38)], fill=cyan + (110,), width=1)
            d.line([(0 + ox, H - 38), (W + ox, H - 38)], fill=cyan + (110,), width=1)
            # chevrons pointing +V (up)
            for cx in range(period // 2, W + period, period):
                x = cx + ox
                d.line([(x - 22, 150), (x, 118), (x + 22, 150)], fill=cyan + (60,), width=16, joint="curve")
                d.line([(x - 22, 150), (x, 118), (x + 22, 150)], fill=ice + (235,), width=5, joint="curve")
                d.line([(x - 16, 178), (x, 156), (x + 16, 178)], fill=cyan + (170,), width=4, joint="curve")
                # tick studs between chevrons
                sx = x + period // 2
                d.rectangle([sx - 5, H // 2 - 5, sx + 5, H // 2 + 5], fill=cyan + (210,))
                d.rectangle([sx - 5, H // 2 - 5, sx + 5, H // 2 + 5], outline=ice + (160,), width=1)
            # corner tick marks at each 3-stud cell
            for cx in range(0, W + period, period):
                x = cx + ox
                d.line([(x, 44), (x, 62)], fill=cyan + (120,), width=2)
                d.line([(x, H - 62), (x, H - 44)], fill=cyan + (120,), width=2)

    lay = wrapped_draw((W, H), lambda d, ox, oy, ss: None, 1)
    # draw directly (already tiled manually above)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw(ImageDraw.Draw(layer))
    pic.alpha_composite(layer)
    return pic.convert("RGB")


def tex_hub_avenue() -> Image.Image:
    W, H = 256, 512  # 4.2 studs x 24 studs
    ys = (np.arange(H, dtype=np.float32) + 0.5) / H
    xs = (np.arange(W, dtype=np.float32) + 0.5) / W
    edge = np.abs(xs - 0.5) * 2
    base = np.array(hexc("#12224A"), np.float32)
    img = np.zeros((H, W, 3), np.float32)
    img[:, :, :] = base[None, None, :] * (1.08 - 0.22 * edge[None, :, None])
    scan = (np.sin(ys * 40 * math.pi) * 0.5 + 0.5) * 4.0
    img += scan[:, None, None] * np.array([90, 160, 255], np.float32) / 255.0
    pic = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cyan = hexc("#00D4FF")
    ice = hexc("#9FE8FF")
    deep = hexc("#071226")
    for ox in (0,):
        for oy in (-H, 0, H):
            # dark gutters and cyan edge lines
            d.rectangle([0 + ox, 0 + oy, 10, H + oy], fill=deep + (255,))
            d.rectangle([W - 10 + ox, 0 + oy, W + ox, H + oy], fill=deep + (255,))
            d.rectangle([16 + ox, 0 + oy, 20 + ox, H + oy], fill=cyan + (235,))
            d.rectangle([W - 20 + ox, 0 + oy, W - 16 + ox, H + oy], fill=cyan + (235,))
            d.rectangle([30 + ox, 0 + oy, 31 + ox, H + oy], fill=cyan + (90,))
            d.rectangle([W - 31 + ox, 0 + oy, W - 30 + ox, H + oy], fill=cyan + (90,))
            # chevrons pointing +V
            for cy in (128, 384):
                y = cy + oy
                d.line([(88 + ox, y + 26), (128 + ox, y - 16), (168 + ox, y + 26)], fill=cyan + (70,), width=16, joint="curve")
                d.line([(88 + ox, y + 26), (128 + ox, y - 16), (168 + ox, y + 26)], fill=ice + (235,), width=5, joint="curve")
            # centre dashes
            for cy in (0, 256):
                y0 = cy + 26 + oy
                y1 = cy + 166 + oy
                d.rectangle([122 + ox, y0, 134 + ox, y1], fill=ice + (240,))
                d.rectangle([118 + ox, y0, 138 + ox, y1], fill=cyan + (70,))
    layer = layer.resize((W, H), Image.LANCZOS)
    pic.alpha_composite(layer)
    return pic.convert("RGB")


# --------------------------------------------------------------------------- zone path runners (6 studs x 20 studs tiles)

def _path_p1() -> Image.Image:
    W, H = 512, 512
    ss = 2
    pic = Image.new("RGB", (W * ss, H * ss), hexc("#241C2C"))
    d = ImageDraw.Draw(pic)
    orange, sunny, plum, dark = hexc("#FF8A2B"), hexc("#FFD24A"), hexc("#2E2238"), hexc("#160F1E")
    Wf, Hf = W * ss, H * ss
    d.rectangle([0, 0, Wf, Hf], fill=plum)
    # bands across width (in final px * ss)
    def band(x0, x1, col):
        d.rectangle([x0 * ss, 0, x1 * ss, Hf], fill=col)
    band(0, 26, dark)
    band(26, 54, orange)
    band(54, 82, plum)
    band(82, 430, sunny)
    band(430, 458, plum)
    band(458, 486, orange)
    band(486, 512, dark)
    # diagonal awning stripes inside the sunny field (period 128 px along V -> 4 per tile)
    stripe = Image.new("RGB", (Wf, Hf), sunny)
    sd = ImageDraw.Draw(stripe)
    for k in range(-8, 16):
        x = 82 * ss + k * 128 * ss
        sd.polygon([(x, 0), (x + 64 * ss, 0), (x + 64 * ss + Hf, Hf), (x + Hf, Hf)], fill=orange)
    mask = Image.new("L", (Wf, Hf), 0)
    ImageDraw.Draw(mask).rectangle([82 * ss, 0, 430 * ss, Hf], fill=255)
    pic.paste(stripe, (0, 0), mask)
    d = ImageDraw.Draw(pic)
    # dark seams and stitching on band edges
    for x in (26, 54, 82, 430, 458, 486):
        d.line([(x * ss, 0), (x * ss, Hf)], fill=dark, width=2 * ss)
    for x in (40, 68, 96, 416, 444, 472):
        for yy in range(0, H, 16):
            d.ellipse([x * ss - 2, yy * ss - 2, x * ss + 2, yy * ss + 2], fill=dark)
    # scalloped valance ticks along both long edges
    for yy in range(0, H, 32):
        d.pieslice([68 * ss, yy * ss, 100 * ss, (yy + 32) * ss], 0, 180, fill=plum)
        d.pieslice([412 * ss, yy * ss, 444 * ss, (yy + 32) * ss], 0, 180, fill=plum)
    img = pic.resize((W, H), Image.LANCZOS)
    a = np.asarray(img, np.float32)
    a += (tile_fbm(H, W, 7861, base=12, octaves=2) - 0.5)[:, :, None] * 14.0
    a += grain(H, W, 7862, 0.012)[:, :, None] * 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")


def _path_p2() -> Image.Image:
    W, H = 512, 512
    ss = 2
    Wf, Hf = W * ss, H * ss
    ys = np.linspace(0, 1, Hf, dtype=np.float32)[:, None]
    top, bot = np.array(hexc("#00A9D8"), np.float32), np.array(hexc("#007FAE"), np.float32)
    grad = top[None, None, :] * (1 - ys[:, :, None]) + bot[None, None, :] * ys[:, :, None]
    arr = np.broadcast_to(grad, (Hf, Wf, 3)).copy()
    pic = Image.fromarray(arr.astype(np.uint8), "RGB")
    d = ImageDraw.Draw(pic)
    white, ice, deep = hexc("#F2F7FF"), hexc("#9BE9FF"), hexc("#053A56")
    # dark gutters
    d.rectangle([0, 0, 14 * ss, Hf], fill=deep)
    d.rectangle([(512 - 14) * ss, 0, Wf, Hf], fill=deep)
    # white edge lines + inner cyan hairlines
    d.rectangle([22 * ss, 0, 44 * ss, Hf], fill=white)
    d.rectangle([(512 - 44) * ss, 0, (512 - 22) * ss, Hf], fill=white)
    d.rectangle([52 * ss, 0, 56 * ss, Hf], fill=ice)
    d.rectangle([(512 - 56) * ss, 0, (512 - 52) * ss, Hf], fill=ice)
    # centre dashes (period 256 px)
    for cy in (0, 256):
        y0, y1 = (cy + 46) * ss, (cy + 174) * ss
        d.rectangle([(256 - 9) * ss, y0, (256 + 9) * ss, y1], fill=white)
        d.rectangle([(256 - 13) * ss, y0 - 4 * ss, (256 + 13) * ss, y1 + 4 * ss], outline=ice, width=2 * ss)
    # crosswalk chevrons pointing along the lane, 2 per tile
    for cy in (128, 384):
        y = cy * ss
        for cx, col in ((256, white),):
            d.line([(cx * ss - 78 * ss, y + 30 * ss), (cx * ss, y - 22 * ss), (cx * ss + 78 * ss, y + 30 * ss)], fill=col, width=13 * ss, joint="curve")
            d.line([(cx * ss - 68 * ss, y + 46 * ss), (cx * ss, y + 0 * ss), (cx * ss + 68 * ss, y + 46 * ss)], fill=col, width=6 * ss, joint="curve")
        # zebra ticks at the tile joints
        for tx in range(-96, 100, 32):
            d.rectangle([(256 + tx) * ss - 6 * ss, 8 * ss, (256 + tx) * ss + 6 * ss, 22 * ss], fill=white)
            d.rectangle([(256 + tx) * ss - 6 * ss, (512 - 22) * ss, (256 + tx) * ss + 6 * ss, (512 - 8) * ss], fill=white)
    img = pic.resize((W, H), Image.LANCZOS)
    a = np.asarray(img, np.float32)
    a += (tile_fbm(H, W, 7871, base=10, octaves=2) - 0.5)[:, :, None] * 12.0
    a += grain(H, W, 7872, 0.010)[:, :, None] * 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")


def _path_p3() -> Image.Image:
    W, H = 512, 512
    ss = 2
    Wf, Hf = W * ss, H * ss
    pic = Image.new("RGB", (Wf, Hf), hexc("#16262C"))
    d = ImageDraw.Draw(pic)
    lime, coral, ink, paper = hexc("#C8F53A"), hexc("#FF6A3D"), hexc("#121C22"), hexc("#F5F0DC")
    cols = [lime, coral, coral, lime]  # 4 rows x 2 columns alternate
    rows = 4
    cw, rh = Wf // 2, Hf // rows
    for r in range(rows):
        for c in range(2):
            base = cols[(r + c) % 2] if False else (lime if (r + c) % 2 == 0 else coral)
            x0, y0 = c * cw, r * rh
            d.rectangle([x0, y0, x0 + cw, y0 + rh], fill=base)
            # plate inner border
            d.rectangle([x0 + 14 * ss, y0 + 12 * ss, x0 + cw - 14 * ss, y0 + rh - 12 * ss], outline=ink, width=3 * ss)
            # halftone dots (gradient across the plate)
            n = 7
            for gy in range(n):
                for gx in range(n):
                    fx = (gx + 0.5) / n
                    fy = (gy + 0.5) / n
                    strength = (fx if c == 0 else 1 - fx) * 0.6 + (fy if r % 2 == 0 else 1 - fy) * 0.4
                    rad = (0.7 + strength * 3.4) * ss
                    px = x0 + 40 * ss + fx * (cw - 80 * ss)
                    py = y0 + 34 * ss + fy * (rh - 68 * ss)
                    d.ellipse([px - rad, py - rad, px + rad, py + rad], fill=ink)
            # crop marks at plate corners
            for (cx, cy, dx, dy) in ((34, 24, 1, 1), (512 - 34, 24, -1, 1), (34, 128 - 24, 1, -1), (512 - 34, 128 - 24, -1, -1)):
                cx0, cy0 = c * 512 + cx, r * 128 + cy
                d.line([(cx0 * ss, cy0 * ss), ((cx0 + 22 * dx) * ss, cy0 * ss)], fill=ink, width=3 * ss)
                d.line([(cx0 * ss, cy0 * ss), (cx0 * ss, (cy0 + 22 * dy) * ss)], fill=ink, width=3 * ss)
            # registration target (concentric circle + crosshair, geometric)
            rx, ry = x0 + cw - 74 * ss, y0 + rh - 58 * ss
            d.ellipse([rx - 26 * ss, ry - 26 * ss, rx + 26 * ss, ry + 26 * ss], outline=paper, width=4 * ss)
            d.ellipse([rx - 12 * ss, ry - 12 * ss, rx + 12 * ss, ry + 12 * ss], outline=ink, width=3 * ss)
            d.line([(rx - 36 * ss, ry), (rx + 36 * ss, ry)], fill=ink, width=3 * ss)
            d.line([(rx, ry - 36 * ss), (rx, ry + 36 * ss)], fill=ink, width=3 * ss)
            # ink bar strip (abstract bars, no text)
            bx, by = x0 + 58 * ss, y0 + rh - 54 * ss
            for i, bw in enumerate((40, 16, 28, 52, 12, 34)):
                d.rectangle([bx, by, bx + bw * ss, by + 14 * ss], fill=ink)
                bx += (bw + 8) * ss
    img = pic.resize((W, H), Image.LANCZOS)
    a = np.asarray(img, np.float32)
    a += (tile_fbm(H, W, 7881, base=14, octaves=2) - 0.5)[:, :, None] * 14.0
    a += grain(H, W, 7882, 0.012)[:, :, None] * 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")


def _path_p4() -> Image.Image:
    W, H = 512, 512
    ss = 2
    Wf, Hf = W * ss, H * ss
    pic = Image.new("RGB", (Wf, Hf), hexc("#4A2AB8"))
    d = ImageDraw.Draw(pic)
    violet, violet_d, gold, gold_d, deep = hexc("#5B33D6"), hexc("#3A1E9C"), hexc("#E8C15A"), hexc("#B98F32"), hexc("#1A0F52")
    # woven field
    for x in range(0, Wf, 8 * ss):
        d.line([(x, 0), (x, Hf)], fill=violet_d, width=2 * ss)
    for y in range(0, Hf, 8 * ss):
        d.line([(0, y), (Wf, y)], fill=violet, width=2 * ss)
    # diamond lattice
    step = 128 * ss
    for k in range(-8, 12):
        d.line([(k * step, 0), (k * step + Hf, Hf)], fill=gold + (0,), width=3 * ss)
    lat = Image.new("RGBA", (Wf, Hf), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lat)
    for k in range(-8, 12):
        ld.line([(k * step, 0), (k * step + Hf, Hf)], fill=gold + (140,), width=3 * ss)
        ld.line([(k * step, 0), (k * step - Hf, Hf)], fill=gold + (140,), width=3 * ss)
    for gy in range(-2, 6):
        for gx in range(-2, 6):
            cx = gx * step // 2 + (step // 2 if gy % 2 else 0)
            cy = gy * step // 2
            r = 14 * ss
            ld.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=gold + (200,))
    pic.paste(Image.alpha_composite(pic.crop((0, 0, Wf, Hf)).convert("RGBA"), lat).convert("RGB"), (0, 0))
    d = ImageDraw.Draw(pic)
    # borders: deep gutter, gold band, dark gap, gold hairline, deep gutter
    d.rectangle([0, 0, 14 * ss, Hf], fill=deep)
    d.rectangle([(512 - 14) * ss, 0, Wf, Hf], fill=deep)
    d.rectangle([24 * ss, 0, 56 * ss, Hf], fill=gold)
    d.rectangle([(512 - 56) * ss, 0, (512 - 24) * ss, Hf], fill=gold)
    d.rectangle([24 * ss, 0, 30 * ss, Hf], fill=gold_d)
    d.rectangle([50 * ss, 0, 56 * ss, Hf], fill=gold_d)
    d.rectangle([(512 - 56) * ss, 0, (512 - 50) * ss, Hf], fill=gold_d)
    d.rectangle([(512 - 30) * ss, 0, (512 - 24) * ss, Hf], fill=gold_d)
    d.rectangle([66 * ss, 0, 72 * ss, Hf], fill=gold)
    d.rectangle([(512 - 72) * ss, 0, (512 - 66) * ss, Hf], fill=gold)
    # tassel ticks along the borders
    for yy in range(0, H, 16):
        d.rectangle([(56 - 3) * ss, yy * ss, (56 + 2) * ss, (yy + 6) * ss], fill=gold)
        d.rectangle([(512 - 58) * ss, yy * ss, (512 - 53) * ss, (yy + 6) * ss], fill=gold)
    img = pic.resize((W, H), Image.LANCZOS)
    a = np.asarray(img, np.float32)
    a += (tile_fbm(H, W, 7891, base=10, octaves=2) - 0.5)[:, :, None] * 10.0
    a += grain(H, W, 7892, 0.010)[:, :, None] * 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")


def _path_p5() -> Image.Image:
    W, H = 512, 512
    ss = 2
    Wf, Hf = W * ss, H * ss
    rng = np.random.default_rng(7901)
    pic = Image.new("RGB", (W, H), hexc("#12101F"))
    teal, teal_d, teal_l = hexc("#14C7B0"), hexc("#0E9585"), hexc("#3FE0CB")
    slate, slate_d, slate_l = hexc("#2A2745"), hexc("#1B1930"), hexc("#413D68")
    stone_set = [(teal, teal_d, teal_l), (slate, slate_d, slate_l), (teal_d, hexc("#0A6B60"), teal), (slate, slate_d, slate_l)]
    mortar = 10.0
    cw = 512.0 / 3.0
    cells = []
    for r in range(4):
        y0 = r * 128 + mortar / 2
        hcell = 128 - mortar
        if r % 2 == 0:
            for c in range(3):
                cells.append((c * cw + mortar / 2, y0, cw - mortar, hcell, (r + c) % len(stone_set)))
        else:
            for c in range(4):
                cells.append((-cw / 2 + c * cw + mortar / 2, y0, cw - mortar, hcell, (r + c + 1) % len(stone_set)))
    layer = Image.new("RGBA", (Wf, Hf), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    for (x, y, w, h, si) in cells:
        base, dk, lt = stone_set[si]
        tone = float(rng.uniform(0.94, 1.05))
        base_c = tuple(int(min(255, v * tone)) for v in base)
        for ox in (-W, 0, W):
            for oy in (-H, 0, H):
                bx0, by0 = round((x + ox) * ss), round((y + oy) * ss)
                bx1, by1 = round((x + w + ox) * ss), round((y + h + oy) * ss)
                if bx1 <= 0 or by1 <= 0 or bx0 >= Wf or by0 >= Hf:
                    continue
                ld.rounded_rectangle([bx0, by0, bx1, by1], radius=7 * ss, fill=base_c + (255,))
                lw = max(2, int(3 * ss))
                ld.line([(bx0 + 28 * ss, by0 + lw), (bx1 - 28 * ss, by0 + lw)], fill=lt + (235,), width=lw)
                ld.line([(bx0 + lw, by0 + 28 * ss), (bx0 + lw, by1 - 28 * ss)], fill=lt + (190,), width=lw)
                ld.line([(bx0 + 28 * ss, by1 - lw), (bx1 - 28 * ss, by1 - lw)], fill=dk + (240,), width=lw)
                ld.line([(bx1 - lw, by0 + 28 * ss), (bx1 - lw, by1 - 28 * ss)], fill=dk + (240,), width=lw)
                ins = 12 * ss
                if bx1 - bx0 > 2 * ins + 8 and by1 - by0 > 2 * ins + 8:
                    ld.rounded_rectangle([bx0 + ins, by0 + ins, bx1 - ins, by1 - ins], radius=4 * ss, outline=dk + (120,), width=2)
                    for _ in range(6):
                        fx = rng.uniform(bx0 + ins + 8, max(bx0 + ins + 9, bx1 - ins - 8))
                        fy = rng.uniform(by0 + ins + 8, max(by0 + ins + 9, by1 - ins - 8))
                        rr = float(rng.uniform(1.0, 2.4)) * ss / 2
                        cc = lt if rng.random() < 0.5 else dk
                        ld.ellipse([fx - rr, fy - rr, fx + rr, fy + rr], fill=cc + (110,))
    small = layer.resize((W, H), Image.LANCZOS)
    pic.paste(small, (0, 0), small)
    img = pic.resize((W, H), Image.LANCZOS)
    a = np.asarray(img, np.float32)
    a += (tile_fbm(H, W, 7902, base=8, octaves=3) - 0.5)[:, :, None] * 14.0
    a += grain(H, W, 7903, 0.011)[:, :, None] * 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")


def _path_p6() -> Image.Image:
    W, H = 512, 512
    ss = 2
    Wf, Hf = W * ss, H * ss
    rng = np.random.default_rng(7911)
    pic = Image.new("RGB", (Wf, Hf), hexc("#0E0B1C"))
    # subtle obsidian facets
    arr = np.asarray(pic, np.float32)
    d = ImageDraw.Draw(pic)
    # outer gutters and violet edge hairlines
    d.rectangle([0, 0, 12 * ss, Hf], fill=hexc("#07060F"))
    d.rectangle([(512 - 12) * ss, 0, Wf, Hf], fill=hexc("#07060F"))
    d.rectangle([18 * ss, 0, 21 * ss, Hf], fill=hexc("#8B4DFF"))
    d.rectangle([(512 - 21) * ss, 0, (512 - 18) * ss, Hf], fill=hexc("#8B4DFF"))
    # violet fissures (wrapped polylines)
    fis = Image.new("RGBA", (Wf, Hf), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fis)
    polylines = []
    for _ in range(5):
        sx, sy = rng.random() * Wf, rng.random() * Hf
        pts = [(sx, sy)]
        ang = rng.uniform(0.9, 2.2)
        for _i in range(12):
            ang += rng.normal(0, 0.55)
            sx += math.cos(ang) * 34 * ss
            sy += math.sin(ang) * 34 * ss
            pts.append((sx, sy))
        polylines.append(pts)
    for ox in (-Wf, 0, Wf):
        for oy in (-Hf, 0, Hf):
            for pts in polylines:
                fd.line([(x + ox, y + oy) for x, y in pts], fill=hexc("#8B4DFF") + (205,), width=2 * ss, joint="curve")
    glow = fis.filter(ImageFilter.GaussianBlur(5 * ss))
    pic = Image.alpha_composite(pic.convert("RGBA"), glow).convert("RGB")
    pic = Image.alpha_composite(pic.convert("RGBA"), fis).convert("RGB")
    d = ImageDraw.Draw(pic)
    # three rune bar plates (abstract geometric glyph blocks, no letters or words)
    crimson, ember, plate, plate_hi = hexc("#F0384B"), hexc("#FF8E9A"), hexc("#2A0E18"), hexc("#4A1626")
    for by in (56, 232, 408):
        y0, y1 = by * ss, (by + 56) * ss
        d.rectangle([56 * ss, y0, 456 * ss, y1], fill=plate)
        d.rectangle([56 * ss, y0, 456 * ss, y1], outline=crimson, width=3 * ss)
        d.rectangle([62 * ss, y0 + 6 * ss, 450 * ss, y0 + 9 * ss], fill=plate_hi)
        # glyph blocks: original abstract geometric marks (no letters, no words)
        x = 78
        for i in range(9):
            kind = (i * 2 + by // 16) % 7
            gx, gy = x * ss, y0 + 12 * ss
            sz = 32 * ss
            if kind == 0:  # two stacked bars + centre dot
                d.rectangle([gx + 4 * ss, gy + 2 * ss, gx + sz - 4 * ss, gy + 8 * ss], fill=crimson)
                d.rectangle([gx + 4 * ss, gy + sz - 8 * ss, gx + sz - 4 * ss, gy + sz - 2 * ss], fill=crimson)
                d.rectangle([gx + sz // 2 - 4 * ss, gy + sz // 2 - 4 * ss, gx + sz // 2 + 4 * ss, gy + sz // 2 + 4 * ss], fill=ember)
            elif kind == 1:  # diamond outline + centre dot
                d.polygon([(gx + sz // 2, gy), (gx + sz, gy + sz // 2), (gx + sz // 2, gy + sz), (gx, gy + sz // 2)], outline=crimson, width=3 * ss)
                d.rectangle([gx + sz // 2 - 3 * ss, gy + sz // 2 - 3 * ss, gx + sz // 2 + 3 * ss, gy + sz // 2 + 3 * ss], fill=ember)
            elif kind == 2:  # notched vertical bar
                d.rectangle([gx + sz // 2 - 4 * ss, gy, gx + sz // 2 + 4 * ss, gy + sz], fill=crimson)
                d.rectangle([gx + 2 * ss, gy + 7 * ss, gx + sz // 2 - 4 * ss, gy + 11 * ss], fill=crimson)
                d.rectangle([gx + sz // 2 + 4 * ss, gy + sz - 11 * ss, gx + sz - 2 * ss, gy + sz - 7 * ss], fill=crimson)
            elif kind == 3:  # chevron down + raised dot
                d.line([(gx, gy + 4 * ss), (gx + sz // 2, gy + sz // 2), (gx + sz, gy + 4 * ss)], fill=crimson, width=5 * ss, joint="curve")
                d.rectangle([gx + sz // 2 - 5 * ss, gy + sz - 9 * ss, gx + sz // 2 + 5 * ss, gy + sz - 3 * ss], fill=ember)
                d.rectangle([gx + 3 * ss, gy + sz - 7 * ss, gx + 9 * ss, gy + sz - 3 * ss], fill=crimson)
                d.rectangle([gx + sz - 9 * ss, gy + sz - 7 * ss, gx + sz - 3 * ss, gy + sz - 3 * ss], fill=crimson)
            elif kind == 4:  # split ring + diagonal stroke
                d.arc([gx + 2 * ss, gy, gx + sz - 2 * ss, gy + sz - 4 * ss], 200, 340, fill=crimson, width=4 * ss)
                d.arc([gx + 2 * ss, gy, gx + sz - 2 * ss, gy + sz - 4 * ss], 20, 160, fill=crimson, width=4 * ss)
                d.line([(gx + sz // 2, gy + 6 * ss), (gx + sz // 2, gy + sz - 6 * ss)], fill=ember, width=3 * ss)
            elif kind == 5:  # opposed brackets
                d.line([(gx + 10 * ss, gy + 2 * ss), (gx + 2 * ss, gy + 2 * ss), (gx + 2 * ss, gy + sz - 2 * ss), (gx + 10 * ss, gy + sz - 2 * ss)], fill=crimson, width=4 * ss, joint="curve")
                d.line([(gx + sz - 10 * ss, gy + 2 * ss), (gx + sz - 2 * ss, gy + 2 * ss), (gx + sz - 2 * ss, gy + sz - 2 * ss), (gx + sz - 10 * ss, gy + sz - 2 * ss)], fill=crimson, width=4 * ss, joint="curve")
                d.rectangle([gx + sz // 2 - 4 * ss, gy + sz // 2 - 4 * ss, gx + sz // 2 + 4 * ss, gy + sz // 2 + 4 * ss], fill=ember)
            else:  # offset squares + bar
                d.rectangle([gx, gy + 4 * ss, gx + sz // 2 - 4 * ss, gy + sz // 2], fill=crimson)
                d.rectangle([gx + sz // 2 + 4 * ss, gy + sz // 2, gx + sz, gy + sz - 4 * ss], fill=crimson)
                d.rectangle([gx + sz // 2 - 3 * ss, gy + sz // 2 - 3 * ss, gx + sz // 2 + 3 * ss, gy + sz // 2 + 3 * ss], fill=ember)
                d.rectangle([gx + 4 * ss, gy + sz - 8 * ss, gx + sz // 2 - 4 * ss, gy + sz - 4 * ss], fill=ember)
            x += 42
        # centre ember line
        d.rectangle([70 * ss, y0 + 27 * ss, 442 * ss, y0 + 28 * ss + 1], fill=ember)
    img = pic.resize((W, H), Image.LANCZOS)
    a = np.asarray(img, np.float32)
    a += (tile_fbm(H, W, 7912, base=6, octaves=3) - 0.5)[:, :, None] * 14.0
    a += grain(H, W, 7913, 0.010)[:, :, None] * 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")


PATH_FUNCS = {"path_p1": _path_p1, "path_p2": _path_p2, "path_p3": _path_p3, "path_p4": _path_p4, "path_p5": _path_p5, "path_p6": _path_p6}


# --------------------------------------------------------------------------- alpha decals

def tex_drain_grate() -> Image.Image:
    W, H = 512, 256
    ss = 2
    img = Image.new("RGBA", (W * ss, H * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    steel, steel_hi, steel_lo, bolt = hexc("#8C96AE"), hexc("#C2CBDD"), hexc("#55607A"), hexc("#3A4258")
    # rounded frame
    d.rounded_rectangle([8 * ss, 8 * ss, (W - 8) * ss, (H - 8) * ss], radius=30 * ss, fill=steel + (255,), outline=hexc("#2B3348") + (255,), width=4 * ss)
    d.rounded_rectangle([14 * ss, 14 * ss, (W - 14) * ss, (H - 14) * ss], radius=26 * ss, outline=steel_hi + (220,), width=3 * ss)
    # inner window: transparent slots between steel bars
    x0, y0, x1, y1 = 44 * ss, 40 * ss, (W - 44) * ss, (H - 40) * ss
    d.rounded_rectangle([x0, y0, x1, y1], radius=12 * ss, fill=(0, 0, 0, 0))
    # draw bars as the frame's inner remainder: start from full steel inner, then cut transparent slots
    d.rounded_rectangle([x0, y0, x1, y1], radius=12 * ss, fill=steel + (255,))
    slot = Image.new("RGBA", (W * ss, H * ss), (0, 0, 0, 0))
    sd = ImageDraw.Draw(slot)
    top = y0 + 14 * ss
    bottom = y1 - 14 * ss
    n_slots = 4
    gap = 16 * ss
    total = bottom - top
    slot_h = (total - gap * (n_slots - 1)) / n_slots
    for i in range(n_slots):
        sy0 = top + i * (slot_h + gap)
        sd.rounded_rectangle([x0 + 26 * ss, sy0, x1 - 26 * ss, sy0 + slot_h], radius=8 * ss, fill=(0, 0, 0, 0))
    # cut slots out by compositing with dstout not available in basic ImageDraw: build alpha
    base_arr = np.asarray(img).copy()
    slot_arr = np.asarray(slot)
    cut = slot_arr[:, :, 3] == 0
    win = np.zeros_like(base_arr)
    # region inside window: keep steel where slot layer is transparent (draw helper draws transparent shapes on transparent bg, so use a mask layer with opaque white)
    mask = Image.new("L", (W * ss, H * ss), 255)
    md = ImageDraw.Draw(mask)
    for i in range(n_slots):
        sy0 = top + i * (slot_h + gap)
        md.rounded_rectangle([x0 + 26 * ss, sy0, x1 - 26 * ss, sy0 + slot_h], radius=8 * ss, fill=0)
    ma = np.asarray(mask, np.float32) / 255.0
    arr = np.asarray(img, np.float32)
    arr[:, :, 3] *= ma
    img = Image.fromarray(arr.astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img)
    # centre support rib over the slots
    d.rectangle([W * ss // 2 - 7 * ss, y0, W * ss // 2 + 7 * ss, y1], fill=steel_lo + (255,))
    d.rectangle([W * ss // 2 - 3 * ss, y0, W * ss // 2 + 3 * ss, y1], fill=steel_hi + (200,))
    # highlights on bars: top edge of each slot
    for i in range(n_slots + 1):
        yb = top + i * (slot_h + gap) - 5 * ss
        if y0 < yb < y1:
            d.line([(x0 + 26 * ss, yb), (x1 - 26 * ss, yb)], fill=steel_hi + (200,), width=2 * ss)
    # corner bolts
    for bx, by in ((26, 26), (W - 26, 26), (26, H - 26), (W - 26, H - 26)):
        d.ellipse([(bx - 9) * ss, (by - 9) * ss, (bx + 9) * ss, (by + 9) * ss], fill=bolt + (255,), outline=steel_hi + (200,), width=2 * ss)
    # subtle top-light gradient on the frame
    a = np.asarray(img.resize((W, H), Image.LANCZOS), np.float32)
    ys = (np.arange(H, dtype=np.float32) / H)[:, None, None]
    a[:, :, :3] *= (1.10 - 0.22 * ys)
    a[:, :, :3] = np.clip(a[:, :, :3], 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def tex_puddle() -> Image.Image:
    W, H = 512, 384
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    u = (xs + 0.5) / W - 0.5
    v = (ys + 0.5) / H - 0.5
    # warp for an organic edge
    wx = (tile_fbm(H, W, 7921, base=4, octaves=3) - 0.5) * 0.16
    wy = (tile_fbm(H, W, 7922, base=4, octaves=3) - 0.5) * 0.18
    uu, vv = u + wx, v + wy
    d1 = ((uu - 0.02) / 0.40) ** 2 + ((vv - 0.02) / 0.30) ** 2
    d2 = ((uu + 0.20) / 0.22) ** 2 + ((vv - 0.10) / 0.17) ** 2
    d3 = ((uu - 0.22) / 0.19) ** 2 + ((vv + 0.10) / 0.15) ** 2
    f = np.minimum(np.minimum(d1, d2), d3)
    body = 1.0 - smoothstep(0.86, 1.0, f)
    inner = 1.0 - smoothstep(0.55, 1.0, f)
    # base colours
    deep = np.array(hexc("#0B2036"), np.float32)
    mid = np.array(hexc("#1D4A6B"), np.float32)
    sky = np.array(hexc("#9BDCFF"), np.float32)
    grad = np.clip((vv + 0.32) / 0.64, 0, 1)
    col = deep[None, None, :] * (1 - grad[:, :, None]) + mid[None, None, :] * grad[:, :, None]
    # sky reflection patch (upper-left)
    rx = (uu + 0.16) / 0.20
    ry = (vv + 0.12) / 0.10
    refl = np.exp(-(rx * rx + ry * ry)) * 0.60
    col = col * (1 - refl[:, :, None]) + sky[None, None, :] * refl[:, :, None]
    # ripple rings
    for cx, cy, rr in ((0.08, 0.06, 0.085), (0.10, 0.08, 0.16)):
        rd = np.sqrt((uu - cx) ** 2 + ((vv - cy) * 0.75) ** 2)
        ring = np.exp(-((rd - rr * 0.75) / 0.014) ** 2) * 0.55
        col = col * (1 - ring[:, :, None]) + np.array([214, 244, 255], np.float32)[None, None, :] * ring[:, :, None]
    # rim highlight on upper-left edge
    rim = np.clip(body - (1.0 - smoothstep(0.80, 1.0, f)), 0, 1) * np.clip(0.5 - vv * 2.2 - uu * 0.9, 0, 1) * 1.6
    col = col * (1 - rim[:, :, None]) + np.array([190, 236, 255], np.float32)[None, None, :] * rim[:, :, None]
    # dark outer edge line for definition
    edge = np.clip(body - inner * 0.15, 0, 1) * 0.0
    alpha = body * (0.62 + 0.26 * inner)
    out = np.zeros((H, W, 4), np.float32)
    out[:, :, :3] = np.clip(col, 0, 255)
    out[:, :, 3] = np.clip(alpha, 0, 1) * 255.0
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def tex_manhole_cover() -> Image.Image:
    W = 512
    ss = 2
    S = W * ss
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = S // 2
    iron, iron_d = hexc("#2B3247"), hexc("#1D2233")
    steel, steel_hi, steel_lo = hexc("#7C87A0"), hexc("#B4BDD2"), hexc("#525C76")
    r = 236 * ss
    # outer steel rim
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=steel + (255,), outline=hexc("#111524") + (255,), width=5 * ss)
    d.ellipse([cx - r + 8 * ss, cy - r + 8 * ss, cx + r - 8 * ss, cy + r - 8 * ss], outline=steel_hi + (220,), width=4 * ss)
    # bolts on rim
    for i in range(20):
        a = i / 20 * math.tau + 0.08
        bx, by = cx + math.cos(a) * (r - 15 * ss), cy + math.sin(a) * (r - 15 * ss)
        d.ellipse([bx - 6 * ss, by - 6 * ss, bx + 6 * ss, by + 6 * ss], fill=iron_d + (255,), outline=steel_hi + (160,), width=1 * ss)
    # inner disc
    ri = 204 * ss
    d.ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=iron + (255,), outline=hexc("#0E1220") + (255,), width=6 * ss)
    # concentric rings
    for rr, wd, colr in ((170, 5, steel_lo), (122, 4, steel_lo), (72, 4, steel_lo)):
        d.ellipse([cx - rr * ss, cy - rr * ss, cx + rr * ss, cy + rr * ss], outline=colr + (230,), width=wd * ss)
    # radial spokes between r=72 and r=170
    for i in range(24):
        a = i / 24 * math.tau
        x0, y0 = cx + math.cos(a) * 74 * ss, cy + math.sin(a) * 74 * ss
        x1, y1 = cx + math.cos(a) * 168 * ss, cy + math.sin(a) * 168 * ss
        d.line([(x0, y0), (x1, y1)], fill=steel_lo + (210,), width=4 * ss)
    # alternating raised pads on the mid ring
    for i in range(12):
        a0 = i / 12 * math.tau
        a1 = a0 + math.tau / 24
        rr = 146 * ss
        px, py = cx + math.cos(a0) * rr, cy + math.sin(a0) * rr
        d.ellipse([px - 10 * ss, py - 10 * ss, px + 10 * ss, py + 10 * ss], fill=steel + (235,), outline=iron_d + (255,), width=2 * ss)
        px, py = cx + math.cos(a1) * rr, cy + math.sin(a1) * rr
        d.ellipse([px - 7 * ss, py - 7 * ss, px + 7 * ss, py + 7 * ss], fill=iron_d + (255,), outline=steel_lo + (220,), width=2 * ss)
    # centre hexagon
    hexr = 58 * ss
    pts = [(cx + math.cos(math.tau * i / 6 + math.pi / 6) * hexr, cy + math.sin(math.tau * i / 6 + math.pi / 6) * hexr) for i in range(6)]
    d.polygon(pts, fill=hexc("#1A2032") + (255,), outline=steel + (255,), width=4 * ss)
    inner_pts = [(cx + math.cos(math.tau * i / 6 + math.pi / 6) * hexr * 0.55, cy + math.sin(math.tau * i / 6 + math.pi / 6) * hexr * 0.55) for i in range(6)]
    d.polygon(inner_pts, fill=steel + (255,), outline=steel_hi + (220,), width=2 * ss)
    # crescent highlight on the top-left
    hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hl)
    hd.arc([cx - ri + 14 * ss, cy - ri + 14 * ss, cx + ri - 14 * ss, cy + ri - 14 * ss], 190, 250, fill=(220, 232, 255, 120), width=10 * ss)
    hd.arc([cx - r + 4 * ss, cy - r + 4 * ss, cx + r - 4 * ss, cy + r - 4 * ss], 196, 244, fill=(240, 246, 255, 170), width=6 * ss)
    img = Image.alpha_composite(img, hl.filter(ImageFilter.GaussianBlur(2 * ss)))
    out = img.resize((W, W), Image.LANCZOS)
    return out


# --------------------------------------------------------------------------- material sheet

def load_font(name: str, size: int):
    from PIL import ImageFont
    path = FONT_DIR / name
    try:
        return ImageFont.truetype(str(path), size)
    except Exception:
        return ImageFont.load_default()


def build_material_sheet(spec: dict | None) -> None:
    W, H = 1800, 2620
    bg = hexc("#061226")
    panel = hexc("#0B1D3A")
    cyan = hexc("#00D4FF")
    white = hexc("#F2F7FF")
    slate = hexc("#93A4C4")
    img = Image.new("RGB", (W, H), bg)
    d = ImageDraw.Draw(img)
    f_title = load_font("Michroma-Regular.ttf", 34)
    f_sub = load_font("Rajdhani-SemiBold.ttf", 24)
    f_name = load_font("Michroma-Regular.ttf", 14)
    f_body = load_font("Rajdhani-SemiBold.ttf", 21)
    f_small = load_font("Rajdhani-Medium.ttf", 19)
    f_tiny = load_font("Rajdhani-Medium.ttf", 17)
    d.rectangle([0, 0, W, 112], fill=hexc("#081830"))
    d.rectangle([0, 110, W, 114], fill=cyan)
    d.text((48, 26), "TERRAIN V78  ·  MATERIAL & TEXTURE SHEET", font=f_title, fill=white)
    ids_doc = {}
    if (OUT / "asset_ids.json").is_file():
        try:
            ids_doc = json.loads((OUT / "asset_ids.json").read_text(encoding="utf-8")).get("textures", {})
        except Exception:
            ids_doc = {}
    up_n = sum(1 for v in ids_doc.values() if isinstance(v.get("assetId"), int) and v.get("assetId", 0) > 0)
    ok_n = sum(1 for v in ids_doc.values() if v.get("moderationState") == "Approved")
    if up_n == 0:
        up_txt = "reserved names TerrainV78_* · none uploaded yet"
    else:
        up_txt = f"names TerrainV78_* · {up_n} of 17 uploaded to group 5809182 · {ok_n} approved"
    d.text((48, 72), "Steal a Manhwa Pack 0.78.0 · Terrain Ground Pass · 17 textures · " + up_txt, font=f_sub, fill=slate)

    tex = spec["textures"] if spec else {}
    order = spec["upload_order"] if spec else list(ACCENTS.keys())
    cols, rows = 3, 6
    x0, y0 = 48, 138
    cw, ch = (W - 96) // cols, 404
    tw, th = 244, 196
    for i, key in enumerate(order):
        cx = x0 + (i % cols) * cw
        cy = y0 + (i // cols) * ch
        t = tex.get(key, {})
        d.rectangle([cx + 4, cy + 4, cx + cw - 16, cy + ch - 16], fill=panel, outline=hexc("#17325E"))
        path = OUT / t.get("file", f"{key}.png")
        if not path.is_file():
            continue
        src = Image.open(path).convert("RGBA")
        pw, ph = src.size
        scale = max(tw / (pw * 2), th / (ph * 2))
        tile = src.resize((max(1, int(round(pw * scale))), max(1, int(round(ph * scale)))), Image.LANCZOS)
        prev = Image.new("RGBA", (tw, th), hexc("#040914") + (255,))
        ox0 = -((tile.size[0] * 2 - tw) // 2) if tile.size[0] * 2 > tw else 0
        oy0 = -((tile.size[1] * 2 - th) // 2) if tile.size[1] * 2 > th else 0
        for ty in range(-1, 4):
            for tx in range(-1, 4):
                px = tx * tile.size[0] + ox0
                py = ty * tile.size[1] + oy0
                if -tile.size[0] < px < tw and -tile.size[1] < py < th:
                    prev.alpha_composite(tile, (px, py))
        img.paste(prev.convert("RGB"), (cx + 22, cy + 22))
        d.rectangle([cx + 22, cy + 22, cx + 22 + tw, cy + 22 + th], outline=hexc("#1F4278"))
        tx0 = cx + 22 + tw + 16
        maxw = cw - tw - 58
        nm = t.get("reserved_name", key)
        size_px = f_name.size
        while d.textlength(nm, font=f_name) > maxw and size_px > 9:
            size_px -= 1
            f_name = load_font("Michroma-Regular.ttf", size_px)
        d.text((tx0, cy + 24), nm, font=f_name, fill=cyan)
        f_name = load_font("Michroma-Regular.ttf", 14)
        lines = [
            f"file   {t.get('file', '')}",
            f"pixels {t.get('px', ['?', '?'])[0]} x {t.get('px', ['?', '?'])[1]}",
            f"tile   {t.get('tile_studs', ['?', '?'])[0]} x {t.get('tile_studs', ['?', '?'])[1]} studs",
            "tint   " + ("grey x Color3" if t.get("tinted") else "full colour"),
            "",
            f"used   {t.get('used_on', '')}",
            "",
            f"look   {t.get('look', '')}",
        ]
        ly = cy + 58
        for ln in lines:
            if ln == "":
                ly += 6
                continue
            cur = ""
            for wd in ln.split(" "):
                test = (cur + " " + wd).strip()
                if d.textlength(test, font=f_tiny) > maxw and cur:
                    d.text((tx0, ly), cur, font=f_tiny, fill=slate)
                    ly += 19
                    cur = wd
                else:
                    cur = test
            d.text((tx0, ly), cur, font=f_tiny, fill=slate)
            ly += 20
        d.text((cx + 24, cy + 22 + th + 10), key, font=f_body, fill=white)
        idv = ids_doc.get(key, {}).get("assetId") if isinstance(ids_doc.get(key), dict) else None
        meta_txt = f"rbxassetid://{idv}" if isinstance(idv, int) and idv > 0 else "assetId: not uploaded"
        d.text((cx + 24 + d.textlength(key, font=f_body) + 14, cy + 24 + th + 9), meta_txt, font=f_small, fill=cyan if isinstance(idv, int) and idv > 0 else slate)
    # palette cell
    last = len(order)
    cx = x0 + (last % cols) * cw
    cy = y0 + (last // cols) * ch
    d.rectangle([cx + 4, cy + 4, cx + cw - 16, cy + ch - 16], fill=panel, outline=hexc("#17325E"))
    d.text((cx + 22, cy + 20), "ZONE PALETTE", font=f_name, fill=cyan)
    labels = [("p1", "Newsstand Alley", "#FF8A2B", "#2E2B40", "#3A3648"), ("p2", "Bookstore Row", "#00D4FF", "#27304F", "#303C5E"),
              ("p3", "Print House", "#C8F53A", "#20343D", "#2A4049"), ("p4", "Webtoon Studio", "#5B33D6", "#251F4E", "#322B62"),
              ("p5", "Archive Tower", "#14C7B0", "#252E40", "#303A4E"), ("p6", "Finale Spire", "#F0384B", "#1B172B", "#261F3C")]
    for i, (zid, nm, acc, base, road) in enumerate(labels):
        px = cx + 22
        py = cy + 52 + i * 46
        d.rectangle([px, py, px + 34, py + 34], fill=hexc(acc), outline=hexc("#F2F7FF"))
        d.rectangle([px + 42, py + 2, px + 76, py + 15], fill=hexc(base))
        d.rectangle([px + 42, py + 19, px + 76, py + 32], fill=hexc(road))
        d.text((px + 88, py - 4), f"{zid} {nm}", font=f_small, fill=white)
        d.text((px + 88, py + 14), f"accent {acc} · base {base} · road {road}", font=f_tiny, fill=slate)
    hy = cy + 52 + 6 * 46 + 8
    d.text((cx + 22, hy), "Hub: lawn #3D7A54 · plaza tint #3D4E78 · safe band #0B1832/#00D4FF", font=f_tiny, fill=slate)
    d.text((cx + 22, hy + 21), "Pad tint #FBF4E6 · doormat #33415F · avenue #12224A", font=f_tiny, fill=slate)
    d.text((cx + 22, hy + 42), "No cover art, no titles and no letters in any texture.", font=f_tiny, fill=cyan)
    d.rectangle([0, H - 62, W, H], fill=hexc("#081830"))
    d.rectangle([0, H - 64, W, H - 62], fill=cyan)
    d.text((48, H - 44), "Reserved names and asset ids live in terrain_v78/textures/asset_ids.json · upload with terrain_v78/upload_textures.py · attach with terrain_v78/apply_terrain_v78.luau --apply", font=f_tiny, fill=slate)
    img.save(OUT / "material_sheet.png", optimize=True)


def file_sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_asset_ids(spec: dict | None) -> None:
    ids_path = OUT / "asset_ids.json"
    existing = {}
    if ids_path.is_file():
        try:
            existing = json.loads(ids_path.read_text(encoding="utf-8")).get("textures", {})
        except Exception:
            existing = {}
    tex = spec["textures"] if spec else {}
    order = spec["upload_order"] if spec else list(ACCENTS.keys())
    out = {
        "schema": 1,
        "pack": "terrain_v78",
        "pass": "Terrain Ground Pass 0.78.0",
        "game": "Steal a Manhwa Pack",
        "creatorGroupId": "5809182",
        "assetType": "Image",
        "uploadEndpoint": "https://apis.roblox.com/assets/v1/assets",
        "note": (
            "Upload ledger for the Terrain Ground Pass (0.78.0). Reserved displayName = reservedName (TerrainV78_*) "
            "on creator group 5809182. assetId is null until the PNG is uploaded with terrain_v78/upload_textures.py "
            "(or Studio) and is filled by that script; moderationState is the Roblox moderation state when written "
            "(Approved = passed). terrain_v78/apply_terrain_v78.luau --apply attaches one Texture child per part for "
            "every key that has an assetId; rerunning it after upload only adds or refreshes those Texture children."
        ),
        "updatedAt": "2026-12-25",
        "textures": {},
    }
    for key in order:
        e = existing.get(key, {})
        t = tex.get(key, {})
        path = OUT / t.get("file", f"{key}.png")
        entry = {k: e[k] for k in ("rbxassetid", "assetType", "displayName", "state", "uploadedAt") if k in e}
        entry.update({
            "reservedName": t.get("reserved_name", e.get("reservedName", f"TerrainV78_{key}")),
            "file": t.get("file", f"{key}.png"),
            "assetId": e.get("assetId"),
            "moderationState": e.get("moderationState", "NotUploaded"),
            "bytes": path.stat().st_size if path.is_file() else None,
            "sha256": file_sha(path) if path.is_file() else None,
            "maxBytes": 200 * 1024,
            "px": t.get("px", e.get("px")),
            "tileStuds": t.get("tile_studs", e.get("tileStuds")),
            "tinted": t.get("tinted", e.get("tinted")),
            "usedOn": t.get("used_on", e.get("usedOn")),
            "look": t.get("look", e.get("look")),
        })
        out["textures"][key] = entry
    ids_path.write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    made = {}

    def put(name: str, img: Image.Image) -> None:
        img = img.convert("RGB") if name not in ("drain_grate.png", "puddle.png", "manhole_cover.png") else img
        p = OUT / name
        if img.mode == "RGB":
            # Palette PNG keeps every texture under the 200 KB image upload limit (dither hides the steps).
            tmp = OUT / "_tmp_compact.png"
            for colors in (192, 144, 112, 80, 56, 36):
                q = img.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG)
                q.save(tmp, optimize=True)
                if tmp.stat().st_size < 180 * 1024:
                    break
            tmp.replace(p)
        else:
            save_img(img, name)
        made[name] = (p.stat().st_size, img.size, "P" if img.mode == "RGB" else img.mode)
        print(f"  {name:22s} {img.size[0]}x{img.size[1]} {made[name][2]:4s} {p.stat().st_size/1024:6.1f} KB")

    print("TERRAIN V78 TEXTURES:")
    put("slab_apron.png", tex_slab_apron())
    put("asphalt_road.png", tex_asphalt_road())
    put("curb_stone.png", tex_curb_stone())
    for key, fn in PATH_FUNCS.items():
        put(f"{key}.png", fn())
    put("drain_grate.png", tex_drain_grate())
    put("puddle.png", tex_puddle())
    put("manhole_cover.png", tex_manhole_cover())
    put("hub_lawn.png", tex_hub_lawn())
    put("hub_plaza.png", tex_hub_plaza())
    put("hub_safe_band.png", tex_hub_safe_band())
    put("hub_avenue.png", tex_hub_avenue())
    put("plot_pad.png", tex_plot_pad())
    build_material_sheet(SPEC)
    write_asset_ids(SPEC)
    # stats for the report
    stats = {k: {"bytes": v[0], "w": v[1][0], "h": v[1][1], "mode": v[2]} for k, v in made.items()}
    (HERE / "texture_stats.json").write_text(json.dumps(stats, indent=1) + "\n", encoding="utf-8")
    over = [k for k, v in made.items() if v[0] >= 200 * 1024]
    print(f"TEXTURES: {len(made)} PNGs + material_sheet.png; over 200 KB: {over if over else 'none'}")


if __name__ == "__main__":
    main()
