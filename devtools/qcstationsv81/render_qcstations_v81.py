#!/usr/bin/env python3
"""render_qcstations_v81.py - software box-proxy phone renders for the Stations and Signs QC pass V81.

SOFTWARE RENDER ONLY - not Roblox Studio screenshots. Headless CPU renderer (Pillow only):
perspective projection, painter's algorithm, simple shading, neon colour boost, an R15 proxy
(5.4572 studs tall) beside every station for scale. Both frames of a pair use the same camera
and the real place geometry from the same export script; "before" is the repo place, "after" is
the place with apply_qcstationsv81.luau --apply run on a copy.

Run from the repo root:
  python3 devtools/qcstationsv81/render_qcstations_v81.py
Reads devtools/qcstationsv81/scene_before.json and scene_after.json (export_station_scene.luau),
writes promo/qcstations_v81/<view>_before.png, <view>_after.png and contact_sheet.png.
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "promo", "qcstations_v81")
W, H = 520, 420
SS = 2
RW, RH = W * SS, H * SS
LIGHT = (0.35, 0.8, 0.45)
R15_H = 5.4572


def norm(v):
    l = math.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2)
    return (0.0, 0.0, 0.0) if l < 1e-9 else (v[0] / l, v[1] / l, v[2] / l)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def shade(col, mat, n):
    l = max(0.0, dot(n, norm(LIGHT)))
    if mat == "Neon":
        base = 1.10 + 0.12 * l
    elif mat == "Marble":
        base = 0.66 + 0.34 * l
    else:
        base = 0.58 + 0.42 * l
    r = min(255, int(col[0] * base + (28 if col[0] < 90 else 0)))
    g = min(255, int(col[1] * base + (36 if col[1] < 90 else 0)))
    b = min(255, int(col[2] * base + (52 if col[2] < 90 else 0)))
    return (r, g, b)


def render(parts, cam):
    img = Image.new("RGBA", (RW, RH), (5, 20, 40, 255))
    draw = ImageDraw.Draw(img, "RGBA")
    top, mid, low = (5, 20, 40), (11, 34, 68), (24, 52, 96)
    for y in range(RH):
        t = y / RH
        k = t / 0.55 if t < 0.55 else 0.5 + 0.5 * (t - 0.55) / 0.45
        a, b = (top, mid) if t < 0.55 else (mid, low)
        k = k if t < 0.55 else (t - 0.55) / 0.45
        c = tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))
        draw.line([(0, y), (RW, y)], fill=c + (255,))
    pos, tgt = cam["pos"], cam["target"]
    f = norm(sub(tgt, pos))
    r = norm(cross(f, (0.0, 1.0, 0.0)))
    u = cross(r, f)
    focal = (RH / 2.0) / math.tan(math.radians(cam["fov"]) / 2.0)

    def project(p):
        d = sub(p, pos)
        cz = dot(d, f)
        if cz <= 0.3:
            return None
        return (RW / 2.0 + dot(d, r) * focal / cz, RH / 2.0 - dot(d, u) * focal / cz, cz)

    faces = []
    for part in parts:
        px, py, pz = part["x"], part["y"], part["z"]
        sx, sy, sz = part["sx"], part["sy"], part["sz"]
        if math.sqrt((px - pos[0]) ** 2 + (py - pos[1]) ** 2 + (pz - pos[2]) ** 2) > 95:
            continue
        shape = part.get("shape", "Block")
        col = (part["r"], part["g"], part["b"])
        mat = part.get("material", "SmoothPlastic")
        tr = part.get("transparency", 0.0)
        if shape == "Cylinder":
            # cylinder: local X is the axis; draw as an ellipse disc facing the camera, sized by its
            # two non-axis sides, plus its thickness projected along the axis.
            ax = part.get("right", (1, 0, 0))
            ext = max(sy, sz)
            pr = project((px, py, pz))
            if pr is None:
                continue
            cx, cy, cz = pr
            rad = ext / 2.0 * focal / cz
            thick = sx * focal / cz
            a = int(255 * max(0.0, min(1.0, 1.0 - tr)))
            base = tuple(min(255, int(v * 1.15 + 10)) for v in col) if mat == "Neon" else tuple(min(255, int(v * 0.95 + 18)) for v in col)
            side = shade(col, mat, (0.2, 0.9, 0.3))
            # axis mostly vertical (|ax.y|) -> flat disc: width rad*2, height rad*0.45 + thick
            if abs(ax[1]) > 0.7:
                rx, ry = rad, rad * 0.34 + thick * 0.5
            else:
                rx, ry = rad * 0.45 + thick * 0.5, rad
            draw.ellipse([cx - rx, cy - ry + thick * 0.25, cx + rx, cy + ry + thick * 0.25], fill=side + (a,))
            draw.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=base + (a,))
            continue
        if shape == "Ball":
            pr = project((px, py, pz))
            if pr is None:
                continue
            cx, cy, cz = pr
            rad = max(sx, sy, sz) / 2.0 * focal / cz
            a = int(255 * max(0.0, min(1.0, 1.0 - tr)))
            base = tuple(min(255, int(v * 1.15 + 10)) for v in col) if mat == "Neon" else tuple(min(255, int(v * 0.95 + 18)) for v in col)
            hi = tuple(min(255, int(v * 1.25 + 30)) for v in col)
            draw.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=base + (a,))
            if rad > 2:
                draw.ellipse([cx - rad * 0.72, cy - rad * 0.78, cx - rad * 0.18, cy - rad * 0.28], fill=hi + (a,))
            continue
        rx, uy, lz = part.get("right", (1, 0, 0)), part.get("up", (0, 1, 0)), part.get("look", (0, 0, -1))
        corners = []
        for dx in (-sx / 2.0, sx / 2.0):
            for dy in (-sy / 2.0, sy / 2.0):
                for dz in (-sz / 2.0, sz / 2.0):
                    corners.append((
                        px + dx * rx[0] + dy * uy[0] + dz * lz[0],
                        py + dx * rx[1] + dy * uy[1] + dz * lz[1],
                        pz + dx * rx[2] + dy * uy[2] + dz * lz[2],
                    ))
        proj = [project(c) for c in corners]
        if any(p is None for p in proj):
            continue
        xs = [p[0] for p in proj]
        ys = [p[1] for p in proj]
        if max(xs) < 0 or min(xs) > RW or max(ys) < 0 or min(ys) > RH:
            continue

        def nrm(a, b, c):
            return norm(cross(sub(b, a), sub(c, a)))
        quads = [
            ((0, 1, 3, 2), None), ((4, 5, 7, 6), None), ((0, 1, 5, 4), None),
            ((2, 3, 7, 6), None), ((0, 2, 6, 4), None), ((1, 3, 7, 5), None),
        ]
        for idx, _ in quads:
            a, b, c = corners[idx[0]], corners[idx[1]], corners[idx[2]]
            n = nrm(a, b, c)
            fc = tuple(sum(corners[i][k] for i in idx) / 4.0 for k in range(3))
            if dot(n, sub(pos, fc)) <= 0:
                continue
            pts = [proj[i] for i in idx]
            depth = sum(p[2] for p in pts) / 4.0
            sc = shade(col, mat, n)
            alpha = int(255 * max(0.0, min(1.0, 1.0 - tr)))
            faces.append((depth, [(p[0], p[1]) for p in pts], sc, alpha))
    faces.sort(key=lambda it: -it[0])
    for depth, pts, sc, alpha in faces:
        draw.polygon(pts, fill=sc + (alpha,))
        draw.line(pts + [pts[0]], fill=(5, 14, 30, min(90, alpha)), width=1)
    return img.resize((W, H), Image.LANCZOS).convert("RGB")


def r15(px, py, pz, yaw=0.0):
    """Box proxy of a standard R15 character, 5.4572 studs tall, facing -Z."""
    s = R15_H / 5.4572
    out = []
    def box(dx, dy, dz, sx, sy, sz, col):
        out.append({"x": px + dx * s, "y": py + dy * s, "z": pz + dz * s, "sx": sx * s, "sy": sy * s, "sz": sz * s,
                    "r": col[0], "g": col[1], "b": col[2], "material": "SmoothPlastic", "transparency": 0.0, "shape": "Block"})
    box(0, 4.73, 0, 0.52, 0.52, 0.52, (235, 205, 170))          # head top 4.99 .. hat none
    box(0, 3.58, 0, 1.0, 1.78, 0.52, (30, 144, 255))             # torso centre 2.69..4.47
    box(-0.67, 3.55, 0, 0.33, 1.7, 0.33, (235, 205, 170))        # arm L
    box(0.67, 3.55, 0, 0.33, 1.7, 0.33, (235, 205, 170))         # arm R
    box(-0.27, 1.13, 0, 0.45, 2.46, 0.5, (20, 44, 86))           # leg L 0..2.26
    box(0.27, 1.13, 0, 0.45, 2.46, 0.5, (20, 44, 86))            # leg R
    return out


VIEWS = [
    {"key": "helper_stand", "region": "helper_stand", "label": "Helper stand", "cam": {"pos": (42, 19.6, 672), "target": (42, 20.6, 690.5), "fov": 62}, "avatar": (47.5, 16.16, 678.0)},
    {"key": "rebirth_altar", "region": "rebirth_altar", "label": "Rebirth altar + sign", "cam": {"pos": (72, 20.8, 680), "target": (72, 20.0, 700), "fov": 62}, "avatar": (66.0, 16.16, 688.5)},
    {"key": "upgrade_board", "region": "upgrade_board", "label": "Upgrade board", "cam": {"pos": (-262, 21.6, 639), "target": (-262, 22.0, 656), "fov": 62}, "avatar": (-256.4, 16.16, 647.5)},
    {"key": "plot_front", "region": "plot", "label": "Plot 1: treadmill, rings, helper station", "cam": {"pos": (-183.5, 19.4, 661), "target": (-185.5, 18.0, 682), "fov": 60}, "avatar": (-177.6, 16.10, 672.0)},
    {"key": "plot_hatch", "region": "plot", "label": "Plot 1: hatch pad, fence, board", "cam": {"pos": (-200, 19.6, 690), "target": (-200, 16.8, 712), "fov": 62}, "avatar": (-192.5, 16.60, 696.0)},
    {"key": "zone_gate", "region": "gate", "label": "Zone 1 gate", "cam": {"pos": (-183.5, 34, 453), "target": (-183.5, 38, 366), "fov": 76}, "avatar": (-183.5, 16.22, 382.0)},
    {"key": "zone_sign", "region": "gate", "label": "Zone 1 sign", "cam": {"pos": (-183.5, 24, 314), "target": (-183.5, 24.2, 290), "fov": 62}, "avatar": (-194.0, 16.22, 303.0)},
    {"key": "spawn_sign", "region": "spawn", "label": "Spawn sign frame", "cam": {"pos": (-188, 22.4, 434), "target": (-188, 22.6, 416), "fov": 60}, "avatar": (-185.0, 16.16, 424.0)},
]


def caption(img, line1, line2):
    d = ImageDraw.Draw(img)
    try:
        font = ImageFont.load_default(size=12)
        font_big = ImageFont.load_default(size=14)
    except Exception:
        font = font_big = ImageFont.load_default()
    bar_h = 46
    d.rectangle([0, H - bar_h, W, H], fill=(5, 20, 40))
    d.line([(0, H - bar_h), (W, H - bar_h)], fill=(0, 212, 255), width=1)
    d.text((8, H - bar_h + 4), line1, fill=(0, 212, 255), font=font_big)
    d.text((8, H - bar_h + 22), line2, fill=(220, 235, 255), font=font)
    d.text((8, H - bar_h + 35), "SOFTWARE RENDER - not Roblox Studio; R15 proxy 5.4572 studs", fill=(160, 180, 205), font=font)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(HERE, "scene_before.json"), "r", encoding="utf-8") as f:
        before = json.load(f)["parts"]
    with open(os.path.join(HERE, "scene_after.json"), "r", encoding="utf-8") as f:
        after = json.load(f)["parts"]
    pairs = []
    for view in VIEWS:
        frames = {}
        for tag, parts in (("before", before), ("after", after)):
            sel = [p for p in parts if p["region"] == view["region"]]
            ax, ay, az = view["avatar"]
            img = render(sel + r15(ax, ay, az), view["cam"])
            img = caption(img, f"{view['label']}  {tag.upper()}", "same camera, same place geometry; only the QC Stations V81 edits differ")
            img.save(os.path.join(OUT, f"{view['key']}_{tag}.png"))
            frames[tag] = img
        pairs.append((view["key"], frames))
    sw, sh = W // 2, H // 2
    sheet = Image.new("RGB", (sw * 2 + 30, (sh + 10) * len(pairs) + 10), (5, 20, 40))
    for i, (key, frames) in enumerate(pairs):
        for j, tag in enumerate(("before", "after")):
            sheet.paste(frames[tag].resize((sw, sh), Image.LANCZOS), (10 + j * (sw + 10), 10 + i * (sh + 10)))
    sheet.save(os.path.join(OUT, "contact_sheet.png"))
    with open(os.path.join(HERE, "render_report.json"), "w", encoding="utf-8") as f:
        json.dump({"views": [v["key"] for v in VIEWS], "before": len(before), "after": len(after)}, f, indent=1)
    print("rendered:", ", ".join(f"{k}_{t}.png" for k, _ in pairs for t in ("before", "after")), "and contact_sheet.png")


if __name__ == "__main__":
    main()
