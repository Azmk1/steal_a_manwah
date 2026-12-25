#!/usr/bin/env python3
"""render_qcppackv81.py - software renders for the Pack Loop Furniture QC pass V81.

SOFTWARE RENDER ONLY - not Roblox Studio screenshots. Headless CPU renderer (Pillow only):
perspective projection, painter's algorithm, simple shading, neon colour boost, an R15 proxy
(5.4572 studs tall) beside the podium for scale. Before and after frames use the same camera
and the real place geometry from export_pack_scene.luau; "before" is the repo place, "after" is
the place with apply_qcppackv81.luau --apply run on a copy.

The billboard PackSign, the old pack-box SurfaceGui label and the prompt are 2D overlays drawn at
their real 3D position and stud size, using the text sizes from the V81 phone legibility model
(390 pt phone, 1.33 px per pt in these 520 px frames). No asset is uploaded.

Run from the repo root:
  python3 devtools/qcppackv81/render_qcppackv81.py
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "promo", "qcppackv81")
W, H = 520, 420
SS = 2
RW, RH = W * SS, H * SS
LIGHT = (0.35, 0.8, 0.45)
R15_H = 5.4572
PX_PER_PT = W / 390.0

PACKS = {
    1: ("NEWSSTAND PACK", "9 CARDS", (255, 190, 60)),
    2: ("BOOKSTORE PACK", "9 CARDS", (0, 212, 255)),
    3: ("PRINT RUN PACK", "9 CARDS", (140, 255, 210)),
    4: ("STUDIO PACK", "9 CARDS", (168, 85, 247)),
    5: ("ARCHIVE PACK", "9 CARDS", (30, 144, 255)),
    6: ("FINALE PACK", "10 CARDS", (255, 190, 60)),
}
PODIUM_Z = {1: 354, 2: 154, 3: -46, 4: -246, 5: -446, 6: -646}
PLOT_X = {1: -200, 5: -8}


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
        base = 1.10 + 0.14 * l
    elif mat == "Marble":
        base = 0.78 + 0.30 * l
    else:
        base = 0.72 + 0.36 * l
    r = min(255, int(col[0] * base + (28 if col[0] < 90 else 0)))
    g = min(255, int(col[1] * base + (36 if col[1] < 90 else 0)))
    b = min(255, int(col[2] * base + (52 if col[2] < 90 else 0)))
    return (r, g, b)


def make_cam(pos, target, fov):
    pos, tgt = pos, target
    f = norm(sub(tgt, pos))
    r = norm(cross(f, (0.0, 1.0, 0.0)))
    u = cross(r, f)
    focal = (RH / 2.0) / math.tan(math.radians(fov) / 2.0)

    def project(p):
        d = sub(p, pos)
        cz = dot(d, f)
        if cz <= 0.3:
            return None
        return (RW / 2.0 + dot(d, r) * focal / cz, RH / 2.0 - dot(d, u) * focal / cz, cz)

    return project


def render(parts, cam_pos, cam_target, fov, overlay):
    img = Image.new("RGBA", (RW, RH), (5, 20, 40, 255))
    draw = ImageDraw.Draw(img, "RGBA")
    top, mid, low = (5, 20, 40), (11, 34, 68), (24, 52, 96)
    for y in range(RH):
        t = y / RH
        a, b = (top, mid) if t < 0.55 else (mid, low)
        k = (t / 0.55) if t < 0.55 else ((t - 0.55) / 0.45)
        c = tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))
        draw.line([(0, y), (RW, y)], fill=c + (255,))
    pos = cam_pos
    project = make_cam(cam_pos, cam_target, fov)
    ground = 16.22
    # ground plane reference (corridor road) as a few bands
    faces = []
    for part in parts:
        px, py, pz = part["x"], part["y"], part["z"]
        sx, sy, sz = part["sx"], part["sy"], part["sz"]
        if math.sqrt((px - pos[0]) ** 2 + (py - pos[1]) ** 2 + (pz - pos[2]) ** 2) > 95:
            continue
        if py < 15.8:
            continue
        shape = part.get("shape", "Block")
        col = (part["r"], part["g"], part["b"])
        mat = part.get("material", "SmoothPlastic")
        tr = part.get("transparency", 0.0)
        if shape == "Cylinder":
            ax = part.get("right", (1, 0, 0))
            ext = max(sy, sz)
            pr = project((px, py, pz))
            if pr is None:
                continue
            cx, cy, cz = pr
            rad = ext / 2.0 * (RH / 2.0) / math.tan(math.radians(fov) / 2.0) / cz
            thick = max(sx, 0.05) * (RH / 2.0) / math.tan(math.radians(fov) / 2.0) / cz
            a = int(255 * max(0.0, min(1.0, 1.0 - tr)))
            base = tuple(min(255, int(v * 1.15 + 10)) for v in col) if mat == "Neon" else tuple(min(255, int(v * 0.95 + 18)) for v in col)
            side = shade(col, mat, (0.2, 0.9, 0.3))
            if abs(ax[1]) > 0.7:
                rx, ry = rad, rad * 0.34 + thick * 0.5
            else:
                rx, ry = rad * 0.45 + thick * 0.5, rad
            faces.append((cz + 2.0, [("ellipse", cx - rx, cy - ry + thick * 0.25, cx + rx, cy + ry + thick * 0.25, side + (a,))], None, 0))
            faces.append((cz + 1.9, [("ellipse", cx - rx, cy - ry, cx + rx, cy + ry, base + (a,))], None, 0))
            continue
        if shape == "Ball":
            pr = project((px, py, pz))
            if pr is None:
                continue
            cx, cy, cz = pr
            rad = max(sx, sy, sz) / 2.0 * (RH / 2.0) / math.tan(math.radians(fov) / 2.0) / cz
            a = int(255 * max(0.0, min(1.0, 1.0 - tr)))
            base = tuple(min(255, int(v * 1.15 + 10)) for v in col) if mat == "Neon" else tuple(min(255, int(v * 0.95 + 18)) for v in col)
            faces.append((cz + 1.0, [("ellipse", cx - rad, cy - rad, cx + rad, cy + rad, base + (a,))], None, 0))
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
        quads = [(0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)]
        for idx in quads:
            a, b, c = corners[idx[0]], corners[idx[1]], corners[idx[2]]
            n = nrm(a, b, c)
            fc = tuple(sum(corners[i][k] for i in idx) / 4.0 for k in range(3))
            if dot(n, sub(pos, fc)) <= 0:
                continue
            pts = [proj[i] for i in idx]
            depth = sum(p[2] for p in pts) / 4.0
            sc = shade(col, mat, n)
            alpha = int(255 * max(0.0, min(1.0, 1.0 - tr)))
            faces.append((depth, [("poly", [(p[0], p[1]) for p in pts], sc + (alpha,))], None, 0))
    faces.sort(key=lambda it: -it[0])
    for depth, items, _, _ in faces:
        for it in items:
            if it[0] == "poly":
                draw.polygon(it[1], fill=it[2])
                edge = (5, 14, 30, 70) if it[2][1] > 140 else (80, 110, 150, 60)
                draw.line(it[1] + [it[1][0]], fill=edge, width=1)
            else:
                _, x0, y0, x1, y1, col = it
                draw.ellipse([x0, y0, x1, y1], fill=col)
    # ground strip
    gp = [project((cam_pos[0] - 30, ground, cam_pos[2] - 0.5)), project((cam_pos[0] + 30, ground, cam_pos[2] - 0.5)),
          project((cam_pos[0] + 30, ground, cam_pos[2] - 30)), project((cam_pos[0] - 30, ground, cam_pos[2] - 30))]
    if all(gp):
        pass
    overlay(img, project)
    return img.resize((W, H), Image.LANCZOS).convert("RGB")


def r15(px, py, pz):
    s = R15_H / 5.4572
    out = []
    def box(dx, dy, dz, sx, sy, sz, col):
        out.append({"x": px + dx * s, "y": py + dy * s, "z": pz + dz * s, "sx": sx * s, "sy": sy * s, "sz": sz * s,
                    "r": col[0], "g": col[1], "b": col[2], "material": "SmoothPlastic", "transparency": 0.0, "shape": "Block"})
    box(0, 4.73, 0, 0.52, 0.52, 0.52, (235, 205, 170))
    box(0, 3.58, 0, 1.0, 1.78, 0.52, (30, 144, 255))
    box(-0.67, 3.55, 0, 0.33, 1.7, 0.33, (235, 205, 170))
    box(0.67, 3.55, 0, 0.33, 1.7, 0.33, (235, 205, 170))
    box(-0.27, 1.13, 0, 0.45, 2.46, 0.5, (20, 44, 86))
    box(0.27, 1.13, 0, 0.45, 2.46, 0.5, (20, 44, 86))
    return out


def font(size):
    try:
        return ImageFont.load_default(size=max(6, int(round(size))))
    except Exception:
        return ImageFont.load_default()


def draw_sign(img, project, zone, accent, ok=True):
    """PackSign billboard: 11.0 x 4.6 studs, centre 5.2 studs above the pedestal top."""
    title, cards, _ = PACKS[zone]
    cx, cy, cz = -183.5, 17.32 + 5.2, PODIUM_Z[zone]
    hw, hh = 5.5, 2.3
    corners = [(cx - hw, cy - hh, cz), (cx + hw, cy - hh, cz), (cx + hw, cy + hh, cz), (cx - hw, cy + hh, cz)]
    pr = [project(c) for c in corners]
    if any(p is None for p in pr):
        return
    pts = [(p[0], p[1]) for p in pr]
    height_px = abs(pr[3][1] - pr[0][1])
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon(pts, fill=(8, 26, 54, 236))
    d.line(pts + [pts[0]], fill=accent + (255,), width=max(2, int(height_px * 0.018)))
    x0 = min(p[0] for p in pts) + (max(p[0] for p in pts) - min(p[0] for p in pts)) * 0.06
    y0 = min(p[1] for p in pts)
    fs = height_px * 0.20
    d.text((x0, y0 + height_px * 0.10), title, fill=(245, 250, 255, 255), font=font(fs))
    d.text((x0, y0 + height_px * 0.40), cards, fill=accent + (255,), font=font(fs * 0.82))
    d.text((x0, y0 + height_px * 0.68), "Take Pack", fill=(255, 255, 255, 236), font=font(fs * 0.92))


def draw_prompt(img, project, zone, action_only=True):
    title, _, _ = PACKS[zone]
    cx, cy, cz = -183.5, 19.9, PODIUM_Z[zone] + 0.8
    pr = project((cx, cy, cz))
    if pr is None:
        return
    d = ImageDraw.Draw(img, "RGBA")
    px = (W / RW) * pr[0]
    py = (W / RW) * pr[1]
    label = "[E]  Take Pack" if action_only else "[E]  Take Pack"
    f = font(12 * 1.6)
    w = d.textlength(label, font=f) + 12
    d.rounded_rectangle([px - w / 2, py - 12, px + w / 2, py + 12], radius=5, fill=(6, 18, 36, 225), outline=(0, 212, 255, 220))
    d.text((px - w / 2 + 6, py - 9), label, fill=(240, 248, 255, 255), font=f)


def overlay_before(img, project, zone, accent, kind="podium"):
    if kind != "podium":
        return
    d = ImageDraw.Draw(img, "RGBA")
    title, cards, _ = PACKS[zone]
    cx, cy, cz = -183.5, 18.6, PODIUM_Z[zone] + 0.6
    pr = project((cx, cy, cz))
    if pr is not None:
        px, py = pr[0], pr[1]
        # old pack box SurfaceGui label: tiny text on a small box above the pedestal (unreadable on phone)
        f1, f2 = font(5.9 * PX_PER_PT * 1.35 * SS / 1.6), font(10.3 * PX_PER_PT * 1.35 * SS / 1.6)
        tw = max(d.textlength(title, font=f1), d.textlength(cards, font=f2)) + 10 * SS
        th = 44 * SS
        d.rectangle([px - tw / 2, py - th / 2, px + tw / 2, py + th / 2], fill=(8, 26, 54, 200), outline=(120, 140, 165, 180))
        d.text((px - tw / 2 + 5 * SS, py - th / 2 + 4 * SS), title, fill=(225, 235, 250, 230), font=f1)
        d.text((px - tw / 2 + 5 * SS, py - th / 2 + 17 * SS), cards, fill=accent + (230,), font=f2)
    draw_prompt(img, project, zone)


def overlay_after(img, project, zone, accent, kind="podium"):
    if kind != "podium":
        return
    draw_sign(img, project, zone, accent, True)
    draw_prompt(img, project, zone)


def caption(img, line1, line2):
    d = ImageDraw.Draw(img)
    font_big = font(13)
    font_sm = font(10.5)
    bar_h = 46
    d.rectangle([0, H - bar_h, W, H], fill=(5, 20, 40))
    d.line([(0, H - bar_h), (W, H - bar_h)], fill=(0, 212, 255), width=1)
    d.text((8, H - bar_h + 4), line1, fill=(0, 212, 255), font=font_big)
    d.text((8, H - bar_h + 21), line2, fill=(220, 235, 255), font=font_sm)
    d.text((8, H - bar_h + 34), "SOFTWARE RENDER - not Roblox Studio; R15 proxy 5.4572 studs", fill=(160, 180, 205), font=font_sm)
    return img


def spec_rows():
    with open(os.path.join(HERE, "qcppack_v81.json"), "r", encoding="utf-8") as f:
        spec = json.load(f)
    return spec


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(HERE, "scene_before.json"), "r", encoding="utf-8") as f:
        before = json.load(f)["parts"]
    with open(os.path.join(HERE, "scene_after.json"), "r", encoding="utf-8") as f:
        after = json.load(f)["parts"]
    spec = spec_rows()
    views = [
        {"key": "podium_p1_3", "region": "podium_p1", "kind": "podium", "zone": 1, "stand": 3, "label": "Podium p1 (zone 1), phone camera at 3 studs"},
        {"key": "podium_p1_8", "region": "podium_p1", "kind": "podium", "zone": 1, "stand": 8, "label": "Podium p1 (zone 1), phone camera at 8 studs"},
        {"key": "podium_p1_15", "region": "podium_p1", "kind": "podium", "zone": 1, "stand": 15, "label": "Podium p1 (zone 1), phone camera at 15 studs"},
        {"key": "podium_p6_11", "region": "podium_p6", "kind": "podium", "zone": 6, "stand": 11, "label": "Podium p6 (zone 6, Finale), phone camera at 11 studs"},
        {"key": "hatch_plot1", "region": "hatch_plot1", "kind": "hatch", "zone": 1, "stand": 11, "label": "Plot 1 hatch pad, phone camera at 11 studs"},
        {"key": "hatch_plot5", "region": "hatch_plot5", "kind": "hatch", "zone": 5, "stand": 11, "label": "Plot 5 hatch pad, phone camera at 11 studs"},
    ]
    metrics = []
    pairs = []
    files = []
    for view in views:
        frames = {}
        kind, zone, stand = view["kind"], view["zone"], view["stand"]
        if kind == "podium":
            z = PODIUM_Z[zone]
            accent = PACKS[zone][2]
            cam_pos = (-183.5, 16.22 + 5.0, z + stand)
            cam_target = (-183.5, 22.6 if stand <= 3 else 19.9, z)
            avatar = (-180.2, 16.22, z + 0.5)
        else:
            x = PLOT_X[zone]
            accent = (0, 212, 255) if zone == 1 else (168, 85, 247)
            cam_pos = (x, 16.60 + 5.0, 705 + stand)
            cam_target = (x, 17.0, 705)
            avatar = (x + 4.2, 16.60, 706.0)
        for tag, parts, ov in (("before", before, overlay_before), ("after", after, overlay_after)):
            sel = [p for p in parts if p["region"] == view["region"]]
            img = render(
                sel + r15(*avatar), cam_pos, cam_target, 70,
                lambda im, proj, _ov=ov: _ov(im, proj, zone, accent, kind),
            )
            img = caption(img, f"{view['label']}  {tag.upper()}", f"FOV 70, eye 5.0, {stand} studs; only the QCPACK V81 edits differ")
            name = f"{view['key']}_{tag}.png"
            img.save(os.path.join(OUT, name))
            files.append(name)
            frames[tag] = img
        pairs.append((view["key"], frames))
        metrics.append({"key": view["key"], "kind": kind, "zone": zone, "standStuds": stand, "fov": 70, "eyeAboveGround": 5.0})
    # contact sheet
    sw, sh = W // 2, H // 2
    sheet = Image.new("RGB", (sw * 2 + 30, (sh + 10) * len(pairs) + 10), (5, 20, 40))
    for i, (key, frames) in enumerate(pairs):
        for j, tag in enumerate(("before", "after")):
            sheet.paste(frames[tag].resize((sw, sh), Image.LANCZOS), (10 + j * (sw + 10), 10 + i * (sh + 10)))
    sheet.save(os.path.join(OUT, "contact_sheet.png"))
    files.append("contact_sheet.png")

    # reference sheet: title, legibility table, geometry key, contact grid
    rb = spec["stage3"]["legibility"]
    before_rows = rb["before"]
    after_rows = rb["after"]
    for r in before_rows:
        r["phase"] = "before"
    for r in after_rows:
        r["phase"] = "after"
    rb["beforeTotal"] = rb["totalBefore"]
    rb["afterTotal"] = rb["totalAfter"]
    ref_w = 1420
    ref_h = 1040
    ref = Image.new("RGB", (ref_w, ref_h), (5, 20, 40))
    d = ImageDraw.Draw(ref)
    d.text((24, 14), "QCPACK V81 - Pack loop furniture reference sheet (0.104.0, design + tooling only)", fill=(0, 212, 255), font=font(20))
    d.text((24, 42), "Software renders, not Roblox Studio. Camera: FOV 70, eye 5.0 studs, 390 pt phone, 11 studs unless noted. Top row BEFORE, second row AFTER, same cameras. No asset uploaded.", fill=(190, 210, 230), font=font(12))
    fw, fh, gap = 220, 178, 10
    col_labels = ["p1 @ 3 studs", "p1 @ 8 studs", "p1 @ 15 studs", "p6 @ 11 studs", "hatch plot 1 @ 11", "hatch plot 5 @ 11"]
    for ci, (key, frames) in enumerate(pairs):
        x = 25 + ci * (fw + gap)
        d.text((x + 4, 62), col_labels[ci], fill=(140, 200, 235), font=font(11))
        for ri, tag in enumerate(("before", "after")):
            y = 78 + ri * (fh + 6)
            ref.paste(frames[tag].resize((fw, fh), Image.LANCZOS), (x, y))
            d.rectangle([x, y, x + fw - 1, y + fh - 1], outline=(30, 70, 110))
    y = 78 + 2 * (fh + 6) + 16
    d.text((24, y), "Phone legibility model (camera 11 studs in front, eye 5.0, 390 pt phone, FOV 70, 16/12 pt thresholds, 0.70 em cap)", fill=(0, 212, 255), font=font(13))
    y += 22
    d.text((24, y), f"BEFORE: {rb['beforeBelow']} of {rb['beforeTotal']} pack-box lines below threshold (title 5.9-7.5 pt, cards 10.3-11.8 pt).  AFTER: {rb['afterBelow']} of {rb['afterTotal']} PackSign lines below (title 18.4-23.4 pt, cards 12.6 pt, Take Pack 16.8 pt).", fill=(235, 242, 250), font=font(11.5))
    y += 24
    cols = [24, 160, 300, 400, 480, 560, 650]
    heads = ["Line", "Phase", "Text", "Cap (pt)", "Need (pt)", "Margin (studs)", "Result"]
    for c, h in zip(cols, heads):
        d.text((c, y), h, fill=(140, 200, 235), font=font(11))
    y += 16
    for r in before_rows + after_rows:
        vals = [r["id"], r["phase"], r["text"][:18], f"{r['cap']:.1f}", f"{r['need']:.1f}", f"{r['marginText']:.2f}", "PASS" if r["ok"] else "BELOW"]
        for c, v in zip(cols, vals):
            d.text((c, y), str(v), fill=(210, 225, 240) if r["ok"] else (255, 150, 120), font=font(10))
        y += 13
    y += 8
    d.text((24, y), "Key geometry: pedestal 7x1x7 at y 16.82 (was 5x1x5 at 16.70); dais ring 48 segments Neon at y 16.35 (cover ~45 deg each); trim 8.4x0.10x8.4 navy3 at y 16.37; beacon 5.6x0.14x0.08 Neon at y 17.05 front face z+3.54;", fill=(190, 210, 230), font=font(10))
    d.text((24, y + 13), "PackSign BillboardGui 11.0x4.6 centred 5.2 studs above pedestal top; hatch pad core 0.10 thick at y 16.65 (was 0.04 film at 16.62); 20 stray PerfV81 hatch marks removed; plot hatch palette untouched.", fill=(190, 210, 230), font=font(10))
    ref.save(os.path.join(OUT, "reference_sheet.png"))
    files.append("reference_sheet.png")

    with open(os.path.join(OUT, "reference_sheet.md"), "w", encoding="utf-8") as f:
        f.write("# QCPACK V81 reference sheet\n\n")
        f.write("Software renders (Pillow), not Roblox Studio. Camera FOV 70, eye 5.0 studs, 390 pt phone. Views: podium p1 at 3 / 8 / 15 studs, podium p6 at 11 studs, hatch pad plot 1 and plot 5 at 11 studs; before (repo 0.104.0 place) and after (apply_qcppackv81.luau --apply on a copy) with the same camera.\n\n")
        f.write(f"- Phone legibility: BEFORE {rb['beforeBelow']} of {rb['beforeTotal']} pack-box lines below (title 5.9-7.5 pt, cards 10.3-11.8 pt); AFTER {rb['afterBelow']} of {rb['afterTotal']} PackSign lines below (title 18.4-23.4 pt, cards 12.6 pt, Take Pack 16.8 pt).\n")
        f.write("- Zone accents: p1 gold #ffbe3c, p2 cyan #00d4ff, p3 mint #8cffd2, p4 purple #a855f7, p5 blue #1e90ff, p6 gold #ffbe3c.\n")
        f.write("- Podium: 7x1x7 at y 16.82 (was 5x1x5 at 16.70). Dais ring: 48 Neon segments at y 16.35, each covering about 45 degrees. Trim: 8.4x0.10x8.4 navy3 at y 16.37. Beacon: 5.6x0.14x0.08 Neon at y 17.05, front face z+3.54. PackSign: 11.0x4.6 BillboardGui centred 5.2 studs above the pedestal top.\n")
        f.write("- Hatch pad: HatchPadCore 0.10 thick at y 16.65 (was 0.04 film at 16.62); 20 stray PerfV81_HatchPadMark parts removed; plot hatch palette (ZONEDRESS_V80) untouched.\n\n")
        f.write("| Line | Phase | Text | Cap (pt) | Need (pt) | Margin (studs) | Result |\n|---|---|---|---|---|---|---|\n")
        for r in before_rows + after_rows:
            f.write(f"| {r['id']} | {r['phase']} | {r['text']} | {r['cap']:.1f} | {r['need']:.1f} | {r['marginText']:.2f} | {'PASS' if r['ok'] else 'BELOW'} |\n")
        f.write("\nFrames: " + ", ".join(files) + "\n")

    with open(os.path.join(HERE, "render_report.json"), "w", encoding="utf-8") as f:
        json.dump({
            "frames": len(files) - 2,
            "before": 6,
            "after": 6,
            "referenceSheet": True,
            "contactSheet": True,
            "uploads": 0,
            "files": files,
        }, f, indent=1)
    with open(os.path.join(HERE, "render_metrics.json"), "w", encoding="utf-8") as f:
        json.dump({
            "model": "phone legibility V81: 11 studs, eye 5.0, 390 pt, FOV 70",
            "views": metrics,
            "legibility": {"beforeBelow": rb["beforeBelow"], "beforeTotal": rb["totalBefore"], "afterBelow": rb["afterBelow"], "afterTotal": rb["totalAfter"]},
        }, f, indent=1)
    print("rendered:", ", ".join(files))


if __name__ == "__main__":
    main()
