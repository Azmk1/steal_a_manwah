#!/usr/bin/env python3
"""render_phone.py - software box-proxy phone renders (390x844) for the V81 headroom pass.

Not Studio screenshots. Headsless CPU renderer (Pillow only): perspective projection, painter's
algorithm, simple shading, neon glow colour boost. Both frames of a pair use the same camera and
the same lighting, so a difference between before and after is a real geometry difference.

Run from the repo root:
  python3 devtools/perfv81/render_phone.py
Reads devtools/perfv81/render_before.json and render_after.json (export_render_scene.luau),
writes promo/perfv81/{safe_zone,p1,p5}_{before,after}.png and contact_sheet.png.
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "promo", "perfv81")
W, H = 390, 844
SS = 2  # supersample factor
RW, RH = W * SS, H * SS

# yaw degrees, pitch (look up positive? we use look target), target point
CAMERAS = [
    {
        "key": "safe_zone",
        "label": "Safe zone",
        "pos": (-100.0, 26.0, 646.0),
        "target": (-55.0, 24.0, 705.0),
        "fov": 74.0,
    },
    {
        "key": "p1",
        "label": "p1 Newsstand Alley",
        "pos": (-183.5, 21.5, 344.0),
        "target": (-183.5, 21.0, 235.0),
        "fov": 68.0,
    },
    {
        "key": "p5",
        "label": "p5 Archive Tower",
        "pos": (-183.5, 21.5, -392.0),
        "target": (-183.5, 21.0, -520.0),
        "fov": 68.0,
    },
]

LIGHT = (0.35, 0.8, 0.45)


def hex_rgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def norm(v):
    l = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    if l < 1e-9:
        return (0.0, 0.0, 0.0)
    return (v[0] / l, v[1] / l, v[2] / l)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def shade(col, mat, n, view_dir):
    # simple directional + ambient light; Neon self-lit
    l = max(0.0, dot(n, norm(LIGHT)))
    if mat == "Neon":
        base = 1.05 + 0.15 * l
    elif mat == "Slate":
        base = 0.45 + 0.55 * l
    elif mat == "Marble":
        base = 0.65 + 0.35 * l
    else:
        base = 0.58 + 0.42 * l
    r = min(255, int(col[0] * base + (28 if col[0] < 90 else 0)))
    g = min(255, int(col[1] * base + (36 if col[1] < 90 else 0)))
    b = min(255, int(col[2] * base + (52 if col[2] < 90 else 0)))
    return (r, g, b)


def rot_yaw(p, yaw_deg):
    r = math.radians(yaw_deg)
    c, s = math.cos(r), math.sin(r)
    return (p[0] * c - p[2] * s, p[1], p[0] * s + p[2] * c)


def render(scene, cam):
    img = Image.new("RGBA", (RW, RH), (5, 20, 40, 255))
    draw = ImageDraw.Draw(img, "RGBA")
    # sky gradient (navy palette)
    top = (5, 20, 40)
    mid = (11, 34, 68)
    low = (24, 52, 96)
    for y in range(RH):
        t = y / RH
        if t < 0.55:
            k = t / 0.55
            c = tuple(int(top[i] + (mid[i] - top[i]) * k) for i in range(3))
        else:
            k = (t - 0.55) / 0.45
            c = tuple(int(mid[i] + (low[i] - mid[i]) * k) for i in range(3))
        draw.line([(0, y), (RW, y)], fill=c + (255,))
    draw = ImageDraw.Draw(img, "RGBA")

    pos = cam["pos"]
    tgt = cam["target"]
    f = norm(sub(tgt, pos))
    r = norm(cross(f, (0.0, 1.0, 0.0)))
    u = cross(r, f)
    focal = (RH / 2.0) / math.tan(math.radians(cam["fov"]) / 2.0)

    def project(p):
        d = sub(p, pos)
        cz = dot(d, f)
        if cz <= 0.25:
            return None
        cx = dot(d, r)
        cy = dot(d, u)
        return (RW / 2.0 + cx * focal / cz, RH / 2.0 - cy * focal / cz, cz)

    faces = []  # (depth, polygon, colour, material)
    balls = []  # (depth, cx, cy, rx, ry, colour, mat, tr)
    for part in scene["parts"]:
        px, py, pz = part["x"], part["y"], part["z"]
        sx, sy, sz = part["sx"], part["sy"], part["sz"]
        yaw = part["ry"]
        # quick cull: distance
        dist = math.sqrt((px - pos[0]) ** 2 + (py - pos[1]) ** 2 + (pz - pos[2]) ** 2)
        if dist > 1100:
            continue
        shape = part["shape"]
        col = hex_rgb(part["colour"])
        mat = part["mat"]
        tr = part["tr"]
        if shape == "Ball":
            pr = project((px, py, pz))
            if pr is None:
                continue
            cx, cy, cz = pr
            radius = max(sx, sy, sz) / 2.0 * focal / cz
            if radius < 0.3:
                continue
            if cx + radius < 0 or cx - radius > RW or cy + radius < 0 or cy - radius > RH:
                continue
            if cz - radius > 700:
                continue
            balls.append((cz, cx, cy, radius, col, mat, tr))
            continue
        # axis-aligned box with yaw
        hx, hy, hz = sx / 2.0, sy / 2.0, sz / 2.0
        corners = []
        for dx in (-hx, hx):
            for dy in (-hy, hy):
                for dz in (-hz, hz):
                    q = rot_yaw((dx, dy, dz), yaw)
                    corners.append((px + q[0], py + q[1], pz + q[2]))
        proj = [project(c) for c in corners]
        if any(p is None for p in proj):
            continue
        xs = [p[0] for p in proj]
        ys = [p[1] for p in proj]
        if max(xs) < 0 or min(xs) > RW or max(ys) < 0 or min(ys) > RH:
            continue
        # faces: indices into corners (dx,dy,dz ordering)
        # corner index = ix*4 + iy*2 + iz
        quads = [
            ((0, 1, 3, 2), (0, 0, -1)),  # -z
            ((4, 5, 7, 6), (0, 0, 1)),   # +z
            ((0, 1, 5, 4), (0, -1, 0)),  # -y
            ((2, 3, 7, 6), (0, 1, 0)),   # +y
            ((0, 2, 6, 4), (-1, 0, 0)),  # -x
            ((1, 3, 7, 5), (1, 0, 0)),   # +x
        ]
        for idx, nloc in quads:
            n = rot_yaw(nloc, yaw)
            # face centre in world
            fc = [0.0, 0.0, 0.0]
            for ci in idx:
                c = corners[ci]
                fc[0] += c[0] / 4.0
                fc[1] += c[1] / 4.0
                fc[2] += c[2] / 4.0
            view = sub(pos, tuple(fc))
            if dot(n, view) <= 0:
                continue
            pts = [proj[ci] for ci in idx]
            depth = sum(p[2] for p in pts) / 4.0
            if depth > 900:
                continue
            sc = shade(col, mat, n, view)
            alpha = int(255 * max(0.0, min(1.0, 1.0 - tr)))
            faces.append((depth, [(p[0], p[1]) for p in pts], sc, alpha, mat))

    items = []
    for depth, pts, sc, alpha, mat in faces:
        items.append((depth, 0, pts, sc, alpha))
    for cz, cx, cy, radius, col, mat, tr in balls:
        items.append((cz, 1, (cx, cy, radius), col, mat, tr))
    items.sort(key=lambda it: -it[0])

    for item in items:
        depth, kind = item[0], item[1]
        if kind == 0:
            _, _, pts, sc, alpha = item
            if alpha >= 250:
                draw.polygon(pts, fill=sc + (255,))
            else:
                draw.polygon(pts, fill=sc + (alpha,))
        else:
            _, _, (cx, cy, radius), col, mat, tr = item
            alpha = int(255 * max(0.0, min(1.0, 1.0 - tr)))
            base = col
            if mat == "Neon":
                base = tuple(min(255, int(v * 1.15 + 10)) for v in col)
            else:
                base = tuple(min(255, int(v * 0.95 + 18)) for v in col)
            hi = tuple(min(255, int(v * 1.25 + 30)) for v in col)
            draw.ellipse([cx - radius, cy - radius, cx + radius, cy + radius], fill=base + (alpha,))
            if radius > 2:
                draw.ellipse(
                    [cx - radius * 0.72, cy - radius * 0.78, cx - radius * 0.18, cy - radius * 0.28],
                    fill=hi + (min(255, alpha),),
                )

    img = img.resize((W, H), Image.LANCZOS).convert("RGB")
    return img


def caption(img, text):
    d = ImageDraw.Draw(img)
    try:
        font = ImageFont.load_default(size=13)
    except Exception:
        font = ImageFont.load_default()
    bar_h = 30
    d.rectangle([0, H - bar_h, W, H], fill=(5, 20, 40))
    d.text((10, H - bar_h + 7), text, fill=(0, 212, 255), font=font)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(HERE, "render_before.json"), "r", encoding="utf-8") as f:
        before = json.load(f)
    with open(os.path.join(HERE, "render_after.json"), "r", encoding="utf-8") as f:
        after = json.load(f)
    pairs = []
    for cam in CAMERAS:
        frames = {}
        for tag, scene, ver in (("before", before, "0.84.0"), ("after", after, "0.85.0")):
            img = render(scene, cam)
            img = caption(img, f"{cam['label']}  {tag.upper()}  {ver}")
            path = os.path.join(OUT, f"{cam['key']}_{tag}.png")
            img.save(path)
            frames[tag] = img
        pairs.append((cam["key"], frames))
    # contact sheet: 3 rows x 2 columns of 390x844 at half scale for the repo overview
    sw, sh = W // 2, H // 2
    sheet = Image.new("RGB", (sw * 2 + 30, (sh + 10) * 3 + 10), (5, 20, 40))
    for i, (key, frames) in enumerate(pairs):
        for j, tag in enumerate(("before", "after")):
            sheet.paste(frames[tag].resize((sw, sh), Image.LANCZOS), (10 + j * (sw + 10), 10 + i * (sh + 10)))
    sheet.save(os.path.join(OUT, "contact_sheet.png"))
    print("rendered:", ", ".join(f"{k}_{t}.png" for k, _ in pairs for t in ("before", "after")), "and contact_sheet.png")


if __name__ == "__main__":
    main()
