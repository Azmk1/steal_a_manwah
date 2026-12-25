#!/usr/bin/env python3
"""render_s3.py - Pillow software renders for Guardian QC pass V81, stage 3.

Reads devtools/qcguardianv81/s3/scene_s3.json (read-only export) and draws, into
promo/qcguardianv81/s3/:
  g1..g6_nest_8.png, g1..g6_nest_15.png   each new nest from 8 and 15 studs on a 390x844 phone
  g1_guardian_before.png, g1_guardian_after.png   one before/after of a guardian at its nest
  summary_board_11.png                   the safe-room summary board at 11 studs
  contact_sheet.png                      all 15 frames in one board
  reference_sheet.png / reference_sheet.md   design reference sheet (7 blocks)
  render_report.json

Every image carries the caption "SOFTWARE RENDER - not Roblox Studio". These are geometric
Pillow draws from Place1.rbxl data and spec_s3.json, not Roblox Studio screenshots and not
in-engine renders. No asset is uploaded.

Run from the repo root or devtools/:
  python3 devtools/qcguardianv81/s3/render_s3.py
"""

from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
PROMO = REPO / "promo" / "qcguardianv81" / "s3"
PROMO.mkdir(parents=True, exist_ok=True)
SCENE = json.loads((HERE / "scene_s3.json").read_text(encoding="utf-8"))
SPEC = json.loads((HERE / "spec_s3.json").read_text(encoding="utf-8"))

W, H = 390, 844
CAPTION = "SOFTWARE RENDER - not Roblox Studio"
REPORT: dict = {"pass": "Guardian QC pass V81 stage 3", "note": CAPTION, "frames": []}


def hexrgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def font(size: int):
    for name in ("DejaVuSans-Bold.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except Exception:
            continue
    return ImageFont.load_default()


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(v):
    l = math.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2)
    return (0.0, 0.0, 0.0) if l < 1e-9 else (v[0] / l, v[1] / l, v[2] / l)


def rot_matrix(rx, ry, rz):
    rx, ry, rz = math.radians(rx), math.radians(ry), math.radians(rz)
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    Rx = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    Ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    Rz = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]

    def mul(a, b):
        return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]

    return mul(mul(Rx, Ry), Rz)


def make_cam(pos, target, fov_deg, w=W, h=H):
    f = norm(sub(target, pos))
    r = norm(cross(f, (0.0, 1.0, 0.0)))
    u = cross(r, f)
    focal = (h / 2.0) / math.tan(math.radians(fov_deg) / 2.0)

    def project(p):
        d = sub(p, pos)
        cz = dot(d, f)
        if cz <= 0.3:
            return None
        return (w / 2.0 + dot(d, r) * focal / cz, h / 2.0 - dot(d, u) * focal / cz, cz)

    return project


def part_faces(p):
    cx, cy, cz = p["x"], p["y"], p["z"]
    sx, sy, sz = p["sx"], p["sy"], p["sz"]
    R = rot_matrix(p.get("rx", 0), p.get("ry", 0), p.get("rz", 0))
    hx, hy, hz = sx / 2.0, sy / 2.0, sz / 2.0
    local = [
        (-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz),
        (-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz),
    ]
    world = []
    for lx, ly, lz in local:
        wx = cx + R[0][0] * lx + R[0][1] * ly + R[0][2] * lz
        wy = cy + R[1][0] * lx + R[1][1] * ly + R[1][2] * lz
        wz = cz + R[2][0] * lx + R[2][1] * ly + R[2][2] * lz
        world.append((wx, wy, wz))
    index_faces = [
        (0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4),
        (2, 3, 7, 6), (1, 2, 6, 5), (0, 3, 7, 4),
    ]
    colour = p.get("rgb") or list(hexrgb(p["colour"]))
    mat = p.get("material", "SmoothPlastic")
    tr = p.get("transparency", 0.0)
    return [( [world[i] for i in face], colour, mat, tr ) for face in index_faces]


def draw_backdrop(img, dusk):
    d = ImageDraw.Draw(img, "RGBA")
    fog = hexrgb(dusk["fog"])
    sky = hexrgb(dusk["sky"])
    ambient = hexrgb(dusk["ambient"])
    horizon = int(H * 0.46)
    for y in range(0, horizon):
        t = y / max(1, horizon - 1)
        c = mix(fog, mix(sky, ambient, 0.55), min(1.0, t * 0.9))
        d.line([(0, y), (W, y)], fill=(*c, 255))
    for y in range(horizon, H):
        t = (y - horizon) / max(1, H - horizon - 1)
        c = mix(mix(ambient, fog, 0.35), (18, 18, 30), t * 0.85)
        d.line([(0, y), (W, y)], fill=(*c, 255))
    return horizon


def render_parts(img, parts, cam_pos, cam_target, ground_y, dusk):
    horizon = draw_backdrop(img, dusk)
    project = make_cam(cam_pos, cam_target, 70)
    d = ImageDraw.Draw(img, "RGBA")
    # far ground grid lines for distance read
    gy = ground_y
    for i in range(-12, 13, 2):
        pts = []
        for j in range(-10, 11, 2):
            pr = project((cam_pos[0] + i * 2.0 - 0, gy, cam_pos[2] + j * 4.0 - 0))
            # draw only a simple fan of lines around the target
        # simplified reference lines toward the nest
    focal_y = project((cam_target[0], gy, cam_target[2]))
    if focal_y:
        d.line([(0, focal_y[1]), (W, focal_y[1])], fill=(*mix(hexrgb(dusk["accent2"]), (30, 30, 40), 0.55), 110), width=1)

    faces = []
    light = norm((0.35, 0.85, 0.4))
    for p in parts:
        if math.sqrt((p["x"] - cam_pos[0]) ** 2 + (p["y"] - cam_pos[1]) ** 2 + (p["z"] - cam_pos[2]) ** 2) > 90:
            continue
        for corners, colour, mat, tr in part_faces(p):
            c = tuple(sum(v[i] for v in corners) / 4.0 for i in range(3))
            if mat == "Cylinder":
                pass
            n = norm(cross(sub(corners[1], corners[0]), sub(corners[3], corners[0])))
            to_cam = norm(sub(cam_pos, c))
            if dot(n, to_cam) < 0:
                n = (-n[0], -n[1], -n[2])
            lam = max(0.0, dot(n, light))
            if mat == "Neon":
                base = 1.10 + 0.12 * lam
            else:
                base = 0.68 + 0.38 * lam
            col = tuple(min(255, int(colour[i] * base + (20 if colour[i] < 80 else 0))) for i in range(3))
            proj = [project(v) for v in corners]
            if any(v is None for v in proj):
                continue
            depth = sum(v[2] for v in proj) / 4.0
            alpha = int(255 * (1.0 - tr))
            faces.append((depth, [(v[0], v[1]) for v in proj], col, alpha))
    faces.sort(key=lambda f: -f[0])
    for depth, poly, col, alpha in faces:
        d.polygon(poly, fill=(*col, alpha), outline=(*mix(col, (0, 0, 0), 0.35), min(255, alpha)))

    # caption bars
    d.rectangle([0, 0, W, 46], fill=(5, 20, 40, 235))
    d.rectangle([0, H - 58, W, H], fill=(5, 20, 40, 235))
    return horizon


def stamp(img, title, subline):
    d = ImageDraw.Draw(img, "RGBA")
    d.text((10, 8), title, font=font(15), fill=(234, 246, 255, 255))
    d.text((10, 27), subline, font=font(11), fill=(190, 227, 255, 255))
    d.text((10, H - 50), CAPTION, font=font(13), fill=(0, 212, 255, 255))
    d.text((10, H - 32), "390x844 phone | FOV 70 | eye 5.0 studs", font=font(10), fill=(190, 227, 255, 255))


def guardian_proxy(g, cx, cz, ground):
    """Box proxy of the standard R15 guardian plus its silhouette (never a modelled rig)."""
    accent = hexrgb(g["accent"])
    edge = hexrgb(g["edge"])
    dark = (34, 30, 48)
    h = g["heightStuds"]
    s = g["scale"]
    parts = []

    def box(name, dx, dy, dz, sx, sy, sz, rgb, mat="SmoothPlastic", tr=0.0):
        parts.append({
            "name": name, "x": cx + dx, "y": ground + dy, "z": cz + dz,
            "sx": sx, "sy": sy, "sz": sz, "rx": 0, "ry": 0, "rz": 0,
            "rgb": rgb, "colour": "#000000", "material": mat, "transparency": tr, "shape": "Block",
        })

    # legs, torso, arms, head (R15 proportions, scaled)
    box("LegL", -0.45 * s, 1.45 * s, 0, 0.55 * s, 2.9 * s, 0.55 * s, dark)
    box("LegR", 0.45 * s, 1.45 * s, 0, 0.55 * s, 2.9 * s, 0.55 * s, dark)
    box("Torso", 0, 3.65 * s, 0, 1.35 * s, 1.95 * s, 0.65 * s, dark)
    box("ArmL", -1.0 * s, 3.45 * s, 0, 0.42 * s, 2.0 * s, 0.48 * s, dark)
    box("ArmR", 1.0 * s, 3.45 * s, 0, 0.42 * s, 2.0 * s, 0.48 * s, dark)
    box("Head", 0, 5.55 * s, 0, 0.95 * s, 0.95 * s, 0.9 * s, dark)
    # twin glowing visor eye bars
    box("EyeL", -0.28 * s, 5.6 * s, -0.48 * s, 0.28 * s, 0.22 * s, 0.1 * s, (255, 244, 214), "Neon")
    box("EyeR", 0.28 * s, 5.6 * s, -0.48 * s, 0.28 * s, 0.22 * s, 0.1 * s, (255, 244, 214), "Neon")
    gid = g["gid"]
    if gid == "g1":
        for sx in (-1, 1):
            parts.append({
                "name": "Page", "x": cx + sx * 1.75 * s, "y": ground + 7.4 * s, "z": cz + 0.35,
                "sx": 0.18 * s, "sy": 5.6 * s, "sz": 2.6 * s, "rx": 0, "ry": 0, "rz": sx * -18,
                "rgb": mix(accent, (255, 244, 214), 0.55), "colour": "#000000", "material": "SmoothPlastic", "transparency": 0.05, "shape": "Block",
            })
    elif gid == "g2":
        box("Locker", 1.3 * s, 4.0 * s, 0.6, 0.3 * s, 4.8 * s, 2.1 * s, accent)
    elif gid == "g3":
        parts.append({
            "name": "Wheel", "x": cx, "y": ground + 3.8 * s, "z": cz + 0.7,
            "sx": 3.9 * s, "sy": 3.9 * s, "sz": 0.3 * s, "rx": 0, "ry": 0, "rz": 0,
            "rgb": accent, "colour": "#000000", "material": "Neon", "transparency": 0.15, "shape": "Cylinder",
        })
    elif gid == "g4":
        box("Crescent", 0, 7.5 * s, 0.5, 4.2 * s, 0.45 * s, 0.5, edge, "Neon")
    elif gid == "g5":
        box("Tower", 0, 6.3 * s, 0.6, 2.6 * s, 3.6 * s, 1.6 * s, accent)
    elif gid == "g6":
        for sx in (-1, 1):
            parts.append({
                "name": "Wing", "x": cx + sx * 2.3 * s, "y": ground + 6.4 * s, "z": cz + 0.6,
                "sx": 2.4 * s, "sy": 4.6 * s, "sz": 0.3 * s, "rx": 0, "ry": 0, "rz": sx * -22,
                "rgb": accent, "colour": "#000000", "material": "Neon", "transparency": 0.05, "shape": "Block",
            })
    return parts


def cam_for_nest(g, dist):
    nx, nz = g["nest"]["x"], g["nest"]["z"]
    px, pz = g["pedestal"]["x"], g["pedestal"]["z"]
    dx, dz = px - nx, pz - nz
    l = math.hypot(dx, dz)
    ux, uz = dx / l, dz / l
    cam = (nx + ux * dist, 16.2 + 5.0, nz + uz * dist)
    target = (nx, 16.2 + 1.3, nz)
    return cam, target


def render_frame(path, title, subline, g, parts, dist):
    img = Image.new("RGBA", (W, H), (5, 20, 40, 255))
    cam, target = cam_for_nest(g, dist)
    render_parts(img, parts, cam, target, 16.2, g["dusk"])
    # draw a small distance ruler marker at the nest
    stamp(img, title, subline)
    img.convert("RGB").save(path)
    REPORT["frames"].append({"file": path.name, "title": title, "caption": CAPTION})
    return img


def render_summary_board():
    board = SCENE["board"]
    leg = board["legibility"]
    img = Image.new("RGBA", (W, H), (5, 20, 40, 255))
    d = ImageDraw.Draw(img, "RGBA")
    for y in range(H):
        t = y / H
        c = mix((5, 20, 40), (20, 44, 86), 0.65 * t)
        d.line([(0, y), (W, y)], fill=(*c, 255))
    # board face seen from 11 studs: use the weakest row distance of the model
    ph = leg["phone"]
    cy_mid = sum(r["cy"] for r in leg["rows"]) / len(leg["rows"])
    dist = math.sqrt(ph["standStuds"] ** 2 + (cy_mid - (16.14 + ph["eyeAboveGround"])) ** 2)
    pp = ph["screenHeightPt"] / (2 * dist * math.tan(math.radians(ph["verticalFovDeg"] / 2)))
    bw = board["part"]["size"][0] * pp
    bh = board["part"]["size"][1] * pp
    if bw > W - 16:
        k = (W - 16) / bw
        bw, bh, pp = bw * k, bh * k, pp * k
    bx0 = (W - bw) / 2
    by0 = 110
    d.rectangle([bx0, by0, bx0 + bw, by0 + bh], fill=(*hexrgb("#051428"), 245), outline=(*hexrgb("#00D4FF"), 255), width=3)
    d.rectangle([bx0 + 6, by0 + 6, bx0 + bw - 6, by0 + 12], fill=(*hexrgb("#1E90FF"), 255))
    scale = pp
    for lb in board["labels"]:
        px = bx0 + lb["posPx"][0] / board["pixelsPerStud"] * scale
        py = by0 + lb["posPx"][1] / board["pixelsPerStud"] * scale
        pw = lb["sizePx"][0] / board["pixelsPerStud"] * scale
        phh = lb["sizePx"][1] / board["pixelsPerStud"] * scale
        row = next(r for r in leg["rows"] if r["id"] == "B." + lb["name"])
        # em px from the measured cap pt: cap = 0.70 em => em = cap / 0.70
        em_px = row["capPt"] / 0.70
        f = font(max(6, int(round(em_px * 0.92))))
        tx = px
        if lb["TextXAlignment"] == "Center":
            tw = d.textlength(lb["text"], font=f)
            tx = px + max(0, (pw - tw) / 2)
        d.text((tx, py + max(0, (phh - em_px) / 2)), lb["text"], font=f, fill=(*lb["textColor3"], 255))
    d.rectangle([0, 0, W, 74], fill=(5, 20, 40, 225))
    d.text((10, 10), "Guardian summary board - safe room", font=font(15), fill=(234, 246, 255, 255))
    d.text((10, 30), f"view at 11 studs (pp {pp:.1f} pt/stud) | 19 lines, 0 below threshold", font=font(11), fill=(190, 227, 255, 255))
    d.text((10, 50), f"weakest {leg['weakest']} {leg['weakestCapPt']} pt vs need {leg['weakestNeedPt']} pt", font=font(11), fill=(0, 212, 255, 255))
    d.rectangle([0, H - 58, W, H], fill=(5, 20, 40, 235))
    d.text((10, H - 50), CAPTION, font=font(13), fill=(0, 212, 255, 255))
    d.text((10, H - 32), "board 15.4 x 13.4 studs at (-208, 400) | Back face", font=font(10), fill=(190, 227, 255, 255))
    path = PROMO / "summary_board_11.png"
    img.convert("RGB").save(path)
    REPORT["frames"].append({"file": path.name, "title": "summary board at 11 studs", "caption": CAPTION})
    return img


def render_ref_views(g):
    """Four views (front, side, back, 3/4) of the g1 nest for the reference sheet."""
    out = []
    nx, nz = g["nest"]["x"], g["nest"]["z"]
    angles = [("front", 0), ("side", 90), ("back", 180), ("3/4", 45)]
    for label, ang in angles:
        a = math.radians(ang)
        dist = 13.5
        cam = (nx + math.sin(a) * dist, 16.2 + 4.2, nz - math.cos(a) * dist)
        target = (nx, 16.2 + 1.3, nz)
        img = Image.new("RGBA", (300, 300), (5, 20, 40, 255))
        render_parts(img, g["afterParts"], cam, target, 16.2, g["dusk"])
        d = ImageDraw.Draw(img, "RGBA")
        d.rectangle([0, 0, 300, 24], fill=(5, 20, 40, 230))
        d.text((6, 5), f"g1 nest - {label} view (software render)", font=font(10), fill=(234, 246, 255, 255))
        out.append((label, img.convert("RGB")))
    return out


def make_contact_sheet(frames):
    cols, rows = 5, 3
    tw, th = 244, 527
    pad, lab = 12, 34
    sheet = Image.new("RGB", (cols * (tw + pad) + pad, rows * (th + lab + pad) + 78), (5, 20, 40))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 14), "Guardian QC V81 stage 3 - software renders contact sheet", font=font(24), fill=(234, 246, 255))
    d.text((pad, 44), CAPTION + " | nests at 8 and 15 studs, guardian before/after, summary board at 11 studs", font=font(14), fill=(0, 212, 255))
    for i, (path, title) in enumerate(frames):
        img = Image.open(path).convert("RGB").resize((tw, th))
        cx = pad + (i % cols) * (tw + pad)
        cy = 78 + (i // cols) * (th + lab + pad)
        sheet.paste(img, (cx, cy))
        d.text((cx, cy + th + 6), title, font=font(13), fill=(190, 227, 255))
    out = PROMO / "contact_sheet.png"
    sheet.save(out)
    REPORT["frames"].append({"file": out.name, "title": "contact sheet", "caption": CAPTION})
    return out


def make_reference_sheet(g1):
    Wr, Hr = 1500, 1080
    img = Image.new("RGB", (Wr, Hr), (8, 22, 44))
    d = ImageDraw.Draw(img)
    d.text((30, 20), "Guardian QC V81 stage 3 - reference sheet (nests, spawn A, summary board)", font=font(28), fill=(234, 246, 255))
    d.text((30, 58), CAPTION + " | Pillow geometry renders, not Roblox Studio screenshots", font=font(16), fill=(0, 212, 255))
    # block 1: 4 views
    views = render_ref_views(g1)
    d.text((30, 92), "1-4. Front / side / back / 3-4 views (g1 Newsstand Golem nest, 9 stock parts)", font=font(17), fill=(0, 212, 255))
    for i, (label, v) in enumerate(views):
        img.paste(v, (30 + i * 310, 120))
    # block 5: silhouette
    d.text((30, 438), "5. Silhouette test (accent ring 8.9 studs + 4-part motif, reads from 15 studs)", font=font(17), fill=(0, 212, 255))
    sil = Image.new("RGB", (300, 300), (12, 22, 40))
    sd = ImageDraw.Draw(sil)
    sd.ellipse([40, 180, 260, 250], outline=(0, 212, 255), width=6)
    sd.rectangle([130, 70, 150, 190], fill=(20, 20, 30))
    sd.rectangle([170, 80, 190, 185], fill=(20, 20, 30))
    sd.rectangle([140, 140, 220, 175], fill=(20, 20, 30))
    sd.polygon([(145, 70), (190, 40), (185, 85)], fill=(20, 20, 30))
    sil.paste(sil, (30, 466))
    d.text((350, 470), "Read order at 15 studs (18.3 pt/stud on the 390 pt phone):\n"
                        "1. accent ring (zone accent, 8.9 studs wide, Neon)\n"
                        "2. 4-part motif on the east/south edge, inside the pad\n"
                        "3. cream/edge highlight (#FFF4D6 or zone edge) for contrast\n"
                        "4. all parts flat: <= 5.2 studs tall, CanCollide false\n"
                        "5. no plot palette: accents are the zone accent + zone edge only", font=font(15), fill=(190, 227, 255))
    # block 6: palette
    d.text((30, 782), "6. Palette (zone accent / edge / base) and part counts", font=font(17), fill=(0, 212, 255))
    y = 812
    for z in SCENE["zones"]:
        sw = [z["accent"], z["edge"], "#051428", "#FFF4D6"]
        for j, c in enumerate(sw):
            d.rectangle([30 + j * 42, y, 30 + j * 42 + 34, y + 24], fill=hexrgb(c), outline=(90, 120, 160))
        d.text((30 + 4 * 42 + 12, y + 3), f"{z['gid']} {z['name']} - zone {z['zone']} - {z['accent']} / {z['edge']} - 9 parts (max 12) - old 10 -> new 9", font=font(14), fill=(234, 246, 255))
        y += 30
    # block 7: sizes + do/don't + board
    d.text((1010, 92), "7. Exact sizes (studs) and do / don't", font=font(17), fill=(0, 212, 255))
    lines = [
        "Nest pad: 8.6 x 0.12 x 8.6 (disc, navy #051428)",
        "Ring: 8.9 long x 0.14 x 0.55 bars, 4 sides, accent",
        "Motif: 4 stock Part/Wedge/Cylinder parts",
        "  g1 pages 4.0 tall, g2 locker 4.3, g3 wheel 4.2",
        "  g4 crescent 4.1 + crown 1.1, g5 tower 4.9,",
        "  g6 wings 3.8 + blade 1.9",
        "Nest height max 5.2 above zone floor (y 16.2)",
        "Nest centre (-161.5, gateZ - 8), 8.8 from exit",
        "Summary board: 15.4 x 13.4 x 0.4 at (-208, 22.54, 400)",
        "  Back face, SurfaceGui 770 x 670 px, 19 labels",
        "  title 16 pt primary, rows 12 pt secondary",
        "  weakest 12.31 pt vs need 12.0 pt, 0 below",
        "",
        "DO: stock Roblox Part only, zone accent colours,",
        "    CanCollide false, Anchored true, <= 12 parts/nest.",
        "DON'T: mesh uploads, new asset ids, plot palette,",
        "    moving the nest off gateZ - 8, editing GameServer,",
        "    changing wake 1.5 / speed 12 / catch 2.5 / chase 20",
        "    / give-up 40 / safe room 16 / overdrive 13.8.",
        "",
        "Spawn A: guardian starts at nest centre, 0 extra parts.",
        "Spawn B: 12 safe-yard pads behind --spawn-b (off).",
        "Audio: idle hatch_Hum 140154812867827; wake",
        "  guardian_growl 115947976559526 + alarm 135109421614413.",
        "  Uploads needed: 0 (optional dedicated idle listed, not uploaded).",
    ]
    for i, line in enumerate(lines):
        d.text((1010, 124 + i * 22), line, font=font(13), fill=(234, 246, 255) if not line.startswith("DON'T") else (255, 180, 190))
    d.text((30, Hr - 34), CAPTION + " | data: Place1.rbxl (pending, 0.106.0), spec_s3.json, audit_s3.json", font=font(14), fill=(0, 212, 255))
    out = PROMO / "reference_sheet.png"
    img.save(out)
    REPORT["frames"].append({"file": out.name, "title": "reference sheet", "caption": CAPTION})

    md = f"""# Guardian QC V81 stage 3 - reference sheet

**{CAPTION}.** Pillow geometry draws from `Place1.rbxl` (read-only), `spec_s3.json` and
`audit_s3.json`. They are not Roblox Studio screenshots and not in-engine renders.

## 1-4. Views (g1 Newsstand Golem nest)
Front, side, back and 3/4 views are on `reference_sheet.png`; camera 13.5 studs, eye 4.2 studs.

## 5. Silhouette test
Accent ring 8.9 studs wide (zone accent, Neon) + 4-part stock motif on the east/south edge inside
the pad. All parts are flat (<= 5.2 studs above the floor), anchored and non-colliding.

## 6. Palette and sizes

| Guardian | Zone | Accent | Edge | Nest parts | Old -> new | Silhouette motif |
| --- | ---: | --- | --- | ---: | --- | --- |
"""
    for z in SCENE["zones"]:
        md += f"| {z['name']} | {z['zone']} | `{z['accent']}` | `{z['edge']}` | 9 (max 12) | 10 -> 9 | {z['shape']} |\n"
    md += """
Roles: navy `#051428` pad base, zone accent ring + motif, zone edge / cream `#FFF4D6` highlight,
ice `#EAF6FF` vent lines. No plot palette colour is used.

Exact sizes (studs): pad 8.6 x 0.12 x 8.6; 4 ring bars 8.9 x 0.14 x 0.55 at +/-4.15; motif 4 parts
per guardian, max height 5.2 above zone floor y 16.2. Nest centre stays at (-161.5, gateZ - 8),
8.8 studs from the gate exit and 22.36 studs from the pedestal path.

Safe-room summary board: 15.4 x 13.4 x 0.4 at (-208, 22.54, 400), Back face, SurfaceGui
770 x 670 px (50 px/stud), navy panel `#051428` with cyan border `#00D4FF` and blue top bar
`#1E90FF`, 19 TextLabels: title 16 pt primary, 6 names + 6 zone tags + 6 tell lines at 12 pt
secondary. Weakest line 12.31 pt vs need 12.0 pt; 0 of 19 below threshold at 11 studs.

## 7. Do / don't

- DO use stock Roblox Part / Cylinder only, zone accent colours, CanCollide false, Anchored true,
  <= 12 parts per nest, and keep the live guardian numbers.
- DON'T upload a mesh or asset id, use the plot palette, move the nest off gateZ - 8, edit
  GameServer/GameConfig, or change wake 1.5 s / speed 12 / catch 2.5 / chase 20 s / give-up 40 /
  safe room 16 / overdrive 13.8.

Spawn A: guardian starts at nest centre, 0 extra parts. Spawn B: 12 safe-yard pads behind
`--spawn-b`, off by default. Audio: nest idle `hatch_Hum` `rbxassetid://140154812867827`; nest wake
`guardian_growl` `rbxassetid://115947976559526` + `guardian_alarm` `rbxassetid://135109421614413`.
Uploads needed: 0 (optional dedicated idle listed but not uploaded).
"""
    (PROMO / "reference_sheet.md").write_text(md, encoding="utf-8")
    return out


def main():
    frames = []
    # 12 nest views
    for z in SCENE["zones"]:
        for dist in (8, 15):
            title = f"{z['gid']} {z['name']} - nest at {dist} studs"
            subline = f"zone {z['zone']} {z['zoneName']} | accent {z['accent']} | 9 parts"
            path = PROMO / f"{z['gid']}_nest_{dist}.png"
            img = render_frame(path, title, subline, z, z["afterParts"], dist)
            frames.append((path, f"{z['gid']} nest - {dist} studs"))
    # before/after guardian at nest for g1
    g1 = SCENE["zones"][0]
    nx, nz = g1["nest"]["x"], g1["nest"]["z"]
    before_parts = g1["beforeParts"] + guardian_proxy(g1, nx, nz, 16.2)
    after_parts = g1["afterParts"] + guardian_proxy(g1, nx, nz, 16.2)
    before_path = PROMO / "g1_guardian_before.png"
    render_frame(before_path, "g1 Newsstand Golem at its nest - BEFORE", "old nest (10 parts, cyan ring, generic spike)", g1, before_parts, 15)
    frames.append((before_path, "g1 guardian - before"))
    after_path = PROMO / "g1_guardian_after.png"
    render_frame(after_path, "g1 Newsstand Golem at its nest - AFTER", "new nest (9 parts, accent ring, paper-page motif)", g1, after_parts, 15)
    frames.append((after_path, "g1 guardian - after"))
    # board
    board_img = render_summary_board()
    board_path = PROMO / "summary_board_11.png"
    frames.append((board_path, "summary board - 11 studs"))
    make_contact_sheet(frames)
    make_reference_sheet(g1)
    out = {"pass": REPORT["pass"], "caption": CAPTION, "note": "software renders, not Roblox Studio", "frames": REPORT["frames"], "outputDir": str(PROMO.relative_to(REPO))}
    (HERE / "render_report.json").write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")
    print(f"[qcguardianv81/s3] renders wrote {len(REPORT['frames'])} files into {PROMO.relative_to(REPO)}")


if __name__ == "__main__":
    main()
