#!/usr/bin/env python3
"""render_qcpickupv81.py — Pillow software renders for the QC Pickup V81 pass.

Draws box models with a small perspective renderer (Pillow only): BEFORE / AFTER of the carried
pack on the standard R15 body seen at 8 studs, the pickup effect frame at 8 studs and the hatch
pad in its three states (plus the 0.105.0 zone-accent pad for reference), then builds a contact
sheet and a reference sheet. These are SOFTWARE MODELS, not Roblox Studio screenshots.

Reads  devtools/qcpickupv81/qcpickup_v81.json (palette, model, pickup, pad look)
Writes promo/qcpickupv81/*.png, reference_sheet.md, README.md,
       devtools/qcpickupv81/render_report.json, devtools/qcpickupv81/render_metrics.json
Run from the repo root or devtools/:  python3 devtools/qcpickupv81/render_qcpickupv81.py
"""

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
SPEC = json.loads((HERE / "qcpickup_v81.json").read_text(encoding="utf-8"))
PROMO = ROOT / "promo" / "qcpickupv81"
PROMO.mkdir(parents=True, exist_ok=True)

W, H = 390, 844
FOV = 70.0
SOFT_NOTE = "Software render (Pillow box model), not a Roblox Studio screenshot"
NAVY_BG_TOP = (5, 20, 40)
NAVY_BG_BOT = (10, 25, 50)
CYAN = (0, 212, 255)
BLUE = (30, 144, 255)
WHITE = (242, 248, 255)
DIM = (120, 150, 190)


def font(size, bold=False):
    names = ["DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf", "DejaVuSans.ttf"]
    for n in names:
        for base in ("/usr/share/fonts/truetype/dejavu/", "/usr/share/fonts/dejavu/", ""):
            try:
                return ImageFont.truetype(base + n, size)
            except Exception:
                continue
    return ImageFont.load_default()


# ===== tiny 3D helpers =====
def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def mul(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    l = math.sqrt(dot(a, a)) or 1.0
    return (a[0] / l, a[1] / l, a[2] / l)


class Camera:
    def __init__(self, pos, target, fov=FOV, w=W, h=H):
        self.pos = pos
        self.f = (h / 2) / math.tan(math.radians(fov / 2))
        self.w, self.h = w, h
        self.forward = norm(sub(target, pos))
        self.right = norm(cross(self.forward, (0, 1, 0)))
        self.up = cross(self.right, self.forward)

    def view(self, p):
        d = sub(p, self.pos)
        return (dot(d, self.right), dot(d, self.up), dot(d, self.forward))

    def project(self, p):
        x, y, z = self.view(p)
        if z < 0.15:
            z = 0.15
        return (self.w / 2 + x / z * self.f, self.h / 2 - y / z * self.f, z)


LIGHT = norm((-0.4, 0.8, -0.45))


def shade(rgb, normal, min_k=0.45):
    k = max(min_k, min(1.08, 0.55 + 0.55 * abs(dot(normal, LIGHT))))
    return tuple(max(0, min(255, int(c * k))) for c in rgb)


def draw_face(draw, cam, verts, rgb, normal=None, alpha=255, outline=None):
    pts = [cam.project(v) for v in verts]
    vs = [cam.view(v) for v in verts]
    if any(v[2] < 0.15 for v in vs):
        return None
    if normal is not None:
        rgb = shade(rgb, normal)
    poly = [(p[0], p[1]) for p in pts]
    fill = (rgb[0], rgb[1], rgb[2], alpha) if alpha < 255 else rgb
    draw.polygon(poly, fill=fill)
    if outline:
        draw.line(poly + [poly[0]], fill=outline, width=1)
    return sum(p[2] for p in pts) / len(pts)


def box_faces(center, size, rgb):
    cx, cy, cz = center
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    v = [
        (cx - hx, cy - hy, cz - hz), (cx + hx, cy - hy, cz - hz),
        (cx + hx, cy + hy, cz - hz), (cx - hx, cy + hy, cz - hz),
        (cx - hx, cy - hy, cz + hz), (cx + hx, cy - hy, cz + hz),
        (cx + hx, cy + hy, cz + hz), (cx - hx, cy + hy, cz + hz),
    ]
    faces = [
        ([v[4], v[5], v[6], v[7]], (0, 0, 1)),
        ([v[1], v[0], v[3], v[2]], (0, 0, -1)),
        ([v[3], v[2], v[6], v[7]], (0, 1, 0)),
        ([v[0], v[1], v[5], v[4]], (0, -1, 0)),
        ([v[5], v[1], v[2], v[6]], (1, 0, 0)),
        ([v[0], v[4], v[7], v[3]], (-1, 0, 0)),
    ]
    out = []
    for verts, n in faces:
        out.append({"verts": verts, "rgb": rgb, "normal": n})
    return out


def disc_faces(center, radius, thickness, rgb, segments=28):
    cx, cy, cz = center
    out = []
    top = [(cx + math.cos(i / segments * math.tau) * radius, cy + thickness / 2, cz + math.sin(i / segments * math.tau) * radius) for i in range(segments)]
    bot = [(p[0], cy - thickness / 2, p[2]) for p in top]
    for i in range(segments):
        j = (i + 1) % segments
        out.append({"verts": [top[i], top[j], bot[j], bot[i]], "rgb": rgb, "normal": (math.cos((i + 0.5) / segments * math.tau), 0.2, math.sin((i + 0.5) / segments * math.tau))})
    out.append({"verts": list(reversed(top)), "rgb": rgb, "normal": (0, 1, 0)})
    return out


def ring_faces(center, radius, width, height, rgb, segments=16, arc_deg=20.0):
    cx, cy, cz = center
    out = []
    for i in range(segments):
        a0 = math.radians(i * (360.0 / segments) - arc_deg / 2)
        a1 = math.radians(i * (360.0 / segments) + arc_deg / 2)
        r0, r1 = radius - width / 2, radius + width / 2
        p = [
            (cx + math.cos(a0) * r0, cy + height / 2, cz + math.sin(a0) * r0),
            (cx + math.cos(a0) * r1, cy + height / 2, cz + math.sin(a0) * r1),
            (cx + math.cos(a1) * r1, cy + height / 2, cz + math.sin(a1) * r1),
            (cx + math.cos(a1) * r0, cy + height / 2, cz + math.sin(a1) * r0),
        ]
        out.append({"verts": list(reversed(p)), "rgb": rgb, "normal": (0, 1, 0)})
    return out


def ring_loop_points(center, radius, segments=64, y=None):
    cx, cy, cz = center
    yy = cy if y is None else y
    return [(cx + math.cos(i / segments * math.tau) * radius, yy, cz + math.sin(i / segments * math.tau) * radius) for i in range(segments)]


class Scene:
    def __init__(self, cam, bg_top=NAVY_BG_TOP, bg_bot=NAVY_BG_BOT):
        self.cam = cam
        self.img = Image.new("RGB", (W, H), bg_top)
        # vertical navy gradient
        px = self.img.load()
        for y in range(H):
            t = y / (H - 1)
            c = tuple(int(bg_top[i] + (bg_bot[i] - bg_top[i]) * t) for i in range(3))
            for x in range(W):
                px[x, y] = c
        self.draw = ImageDraw.Draw(self.img, "RGBA")
        self.faces = []

    def add(self, faces):
        self.faces.extend(faces)

    def ground(self, y=0.0, half=60.0, rgb=(22, 34, 54), grid=True):
        cx, cz = self.cam.pos[0], self.cam.pos[2]
        # big floor quad around the scene
        near = 1.0
        quad = [(cx - half, y, cz - half * 0.05), (cx + half, y, cz - half * 0.05), (cx + half, y, cz + half), (cx - half, y, cz + half)]
        self.add([{"verts": quad, "rgb": rgb, "normal": (0, 1, 0), "floor": True}])
        if grid:
            gx = -24
            while gx <= 24:
                for z in range(-18, 30, 4):
                    self.add([{"verts": [(gx, y + 0.01, z), (gx + 0.06, y + 0.01, z), (gx + 0.06, y + 0.01, z + 4), (gx, y + 0.01, z + 4)], "rgb": (32, 52, 82), "normal": (0, 1, 0), "floor": True}])
                gx += 4
            gz = -16
            while gz <= 28:
                self.add([{"verts": [(-24, y + 0.01, gz), (24, y + 0.01, gz), (24, y + 0.01, gz + 0.06), (-24, y + 0.01, gz + 0.06)], "rgb": (32, 52, 82), "normal": (0, 1, 0), "floor": True}])
                gz += 4

    def labels(self, items):
        # billboards drawn after solids: (world_pos, text_lines, bg_rgb, border_rgb, width_studs, height_studs)
        self.labels_list = items

    def render(self):
        self.faces.sort(key=lambda f: -sum(self.cam.view(v)[2] for v in f["verts"]) / len(f["verts"]))
        for f in self.faces:
            draw_face(self.draw, self.cam, f["verts"], f["rgb"], f.get("normal"), outline=f.get("outline"))

    def draw_billboards(self, items):
        for pos, lines, bg, border, sw, sh, text_rgb, title in items:
            x, y, z = self.cam.view(pos)
            if z < 0.2:
                continue
            sx = W / 2 + x / z * self.cam.f
            sy = H / 2 - y / z * self.cam.f
            # pixels per stud at this depth
            pps = self.cam.f / z
            bw, bh = sw * pps, sh * pps
            rect = [sx - bw / 2, sy - bh / 2, sx + bw / 2, sy + bh / 2]
            self.draw.rounded_rectangle(rect, radius=max(4, int(bh * 0.10)), fill=bg + (235,), outline=border + (255,), width=max(2, int(pps * 0.10)))
            n = len(lines)
            sizes = [max(9, int(bh * ln[1])) for ln in lines]
            gap = max(4, int(bh * 0.05))
            total = sum(sizes) + gap * (n - 1)
            ty = sy - total / 2
            for (text, size_frac, color), fsize in zip(lines, sizes):
                ft = font(fsize, bold=True)
                tw = self.draw.textlength(text, font=ft)
                self.draw.text((sx - tw / 2, ty), text, font=ft, fill=color)
                ty += fsize + gap

    def banner(self, title, sub, foot):
        d = self.draw
        d.rectangle([0, 0, W, 74], fill=(5, 20, 40, 220))
        d.text((16, 12), title, font=font(22, True), fill=WHITE)
        d.text((16, 44), sub, font=font(13), fill=CYAN)
        d.rectangle([0, H - 62, W, H], fill=(5, 20, 40, 240))
        d.text((16, H - 55), foot, font=font(12), fill=WHITE)
        d.text((16, H - 37), SOFT_NOTE, font=font(11), fill=DIM)
        d.text((16, H - 19), "QC Pickup V81 - version label 0.0.0 (GameConfig stays 0.105.0)", font=font(11), fill=DIM)

    def save(self, path):
        self.img.save(path, "PNG")
        return path


# ===== R15 stock body software model =====
def r15_parts(feet_y=0.0):
    # Standard R15 proportions at scale 1 (total height about 5.46 studs): 2 legs, torso, 2 arms, head.
    return [
        ((-0.5, feet_y + 1.0, 0.0), (0.92, 2.0, 0.95), (206, 210, 220)),   # left leg
        ((0.5, feet_y + 1.0, 0.0), (0.92, 2.0, 0.95), (206, 210, 220)),    # right leg
        ((0.0, feet_y + 3.05, 0.0), (2.0, 2.1, 1.0), (36, 92, 168)),        # torso (y 2.0..4.1)
        ((-1.42, feet_y + 3.0, 0.0), (0.82, 2.0, 0.88), (206, 210, 220)),  # left arm
        ((1.42, feet_y + 3.0, 0.0), (0.82, 2.0, 0.88), (206, 210, 220)),   # right arm
        ((0.0, feet_y + 4.70, 0.0), (1.3, 1.2, 1.2), (238, 200, 160)),      # head (y 4.1..5.3)
    ]


def add_r15(scene, feet_y=0.0, carry_pack=False, origin=(0.0, 0.0)):
    ox, oz = origin
    for (cx, cy, cz), size, rgb in r15_parts(feet_y):
        scene.add(box_faces((ox + cx, cy, oz + cz), size, rgb))
    if carry_pack:
        for part, rgb in zip(SPEC["model"]["parts"], [p["rgb"] for p in SPEC["model"]["parts"]]):
            off = part["offset"]
            scene.add(box_faces((ox + off[0], feet_y + 3.05 + off[1], oz + off[2]), part["size"], tuple(rgb)))


# ===== frames =====
def frame_carry(after: bool):
    cam = Camera((4.3, 4.1, 7.5), (0.0, 2.55, 0.4))
    scene = Scene(cam)
    scene.ground()
    add_r15(scene, carry_pack=after)
    scene.render()
    if after:
        lit = 1
    else:
        lit = 0
    scene.banner(
        "Carried pack on R15 - " + ("AFTER" if after else "BEFORE"),
        "Standard R15 body, 5.4572 studs tall - camera 8 studs behind-right",
        ("Pack: 3 stock parts welded to UpperTorso (body + band + cyan glow)" if after else "BEFORE: hands and back empty (D14: no carried-pack model)"),
    )
    scene.draw.rectangle([14, H - 128, 376, H - 94], fill=(10, 25, 50, 230), outline=CYAN, width=1)
    scene.draw.text((24, H - 121), ("3 runtime parts - one pack at a time" if after else "CarryingPackId written, read by no client"), font=font(13, True), fill=WHITE)
    return scene.img


def frame_pickup(after: bool):
    cam = Camera((0.6, 3.4, 8.8), (0.0, 1.6, 0.0))
    scene = Scene(cam)
    scene.ground()
    # podium: 7 x 1 x 7 navy2, trim navy3, cyan/gold beacon, dais ring accent gold (zone 1)
    scene.add(box_faces((0, 0.5, 0), (7.0, 1.0, 7.0), (10, 25, 50)))
    scene.add(box_faces((0, 0.06, 0), (8.4, 0.12, 8.4), (20, 44, 86)))
    scene.add(box_faces((0, 1.05, 3.56), (5.6, 0.14, 0.08), (255, 190, 60)))
    # dais ring segments (gold accent zone 1)
    ring = []
    for i in range(8):
        a = i / 8 * math.tau
        c = (math.cos(a) * 5.4, 0.16, math.sin(a) * 5.4)
        ring.extend(box_faces(c, (4.1, 0.06, 0.55), (255, 190, 60)))
    scene.add(ring)
    if not after:
        # pack box on the pedestal (grey 215,215,222 podium pack colour) + glow ring
        scene.add(box_faces((0, 2.55, 0), (3.4, 3.4, 0.9), (215, 215, 222)))
        scene.add(box_faces((0, 3.60, 0), (3.46, 0.26, 0.94), (10, 25, 50)))
        scene.add(box_faces((0, 2.95, 0.47), (2.2, 0.16, 0.06), (0, 212, 255)))
        scene.add(box_faces((0, 4.28, 0), (3.5, 0.12, 1.0), (10, 25, 50)))
    else:
        # cyan ring burst at the pack position (hatch_land_ring_v81 look: flat cyan ring, 0 particles)
        ring_pts = ring_loop_points((0, 1.12, 0), 3.5, segments=72)
        proj = [cam.project(p) for p in ring_pts]
        for width, alpha, col in ((26, 60, CYAN), (14, 130, CYAN), (5, 255, (230, 250, 255))):
            scene.draw.line([(p[0], p[1]) for p in proj] + [(proj[0][0], proj[0][1])], fill=col + (alpha,), width=width, joint="curve")
        # inner second ring
        ring2 = [cam.project(p) for p in ring_loop_points((0, 1.15, 0), 2.2, segments=56)]
        scene.draw.line([(p[0], p[1]) for p in ring2] + [(ring2[0][0], ring2[0][1])], fill=(0, 212, 255, 190), width=4)
        # small sparkle dots (visual only; the real effect is a 0-particle Beam)
        for i in range(10):
            a = i / 10 * math.tau + 0.3
            sx, sy, _ = cam.project((math.cos(a) * 2.7, 1.5 + (i % 3) * 0.3, math.sin(a) * 2.7))
            scene.draw.ellipse([sx - 2.2, sy - 2.2, sx + 2.2, sy + 2.2], fill=(220, 250, 255, 255))
    scene.render()
    if not after:
        scene.draw_billboards([((0, 4.5, 0), [("NEWSSTAND", 0.34, WHITE), ("9 CARDS", 0.15, (255, 190, 60)), ("Take Pack", 0.21, CYAN)], (10, 25, 50), (255, 190, 60), 4.2, 1.7, WHITE, "sign")])
    scene.banner(
        "Pickup effect - " + ("AFTER" if after else "BEFORE"),
        "Podium zone 1 - camera 8 studs - phone 390 x 844, FOV 70",
        ("AFTER: pack hidden, PackSign off, cyan ring burst (1 part, 0 particles)" if after else "BEFORE: pack and PackSign shown, no sound and no VFX (D13)"),
    )
    scene.draw.rectangle([14, H - 128, 376, H - 94], fill=(10, 25, 50, 230), outline=CYAN, width=1)
    scene.draw.text((24, H - 121), ("whoosh + hatch_land_ring_v81 (ids reused)" if after else "prompt hides, pack and sign hide together"), font=font(13, True), fill=WHITE)
    return scene.img


def frame_pad(state: str):
    cam = Camera((8.0, 11.0, 9.6), (0.0, 0.2, 0.0))
    scene = Scene(cam)
    scene.ground(rgb=(22, 34, 54), grid=False)
    # plot Pad top colour (warm plot slab), hatch core disc + 16 ring segments
    scene.add(box_faces((0, -0.05, 0), (26.0, 0.42, 26.0), (233, 225, 207)))
    if state == "before":
        core_rgb, ring_rgb, core_t, ring_t = (0, 212, 255), (0, 212, 255), 0.12, 0.20
    else:
        look = SPEC["pad"]["look"][state]
        core_rgb, ring_rgb = tuple(look["coreRgb"]), tuple(look["ringRgb"])
        core_t, ring_t = look["coreTransparency"], look["ringTransparency"]
    blend_core = tuple(int(c + (233 - c) * core_t) for c in core_rgb)
    blend_ring = tuple(int(c + (233 - c) * ring_t) for c in ring_rgb)
    scene.add(disc_faces((0, 0.20, 0), 4.8, 0.10, blend_core))
    ring = []
    for i in range(16):
        a = i / 16 * math.tau
        ring.extend(box_faces((math.cos(a) * 6.2, 0.24, math.sin(a) * 6.2), (0.55, 0.06, 2.36), blend_ring))
    # rotate ring segments roughly along the tangent: draw as facets on a circle instead
    ring = []
    for i in range(16):
        a0 = math.radians(i * 22.5 - 10.2)
        a1 = math.radians(i * 22.5 + 10.2)
        r0, r1 = 6.2 - 0.27, 6.2 + 0.27
        pts = [
            (math.cos(a0) * r0, 0.22, math.sin(a0) * r0), (math.cos(a0) * r1, 0.22, math.sin(a0) * r1),
            (math.cos(a1) * r1, 0.22, math.sin(a1) * r1), (math.cos(a1) * r0, 0.22, math.sin(a1) * r0),
        ]
        ring.append({"verts": list(reversed(pts)), "rgb": blend_ring, "normal": (0, 1, 0)})
    scene.add(ring)
    if state == "ready":
        add_r15(scene, carry_pack=True)
    if state == "hatching":
        # hatch anchor card billboard (the existing 30 s hatch animation, anchored above the pad)
        pass
    scene.render()
    labels = [
        ((0, 1.15, 9.6), [("HATCH PAD", 0.34, WHITE), ("STAND HERE WITH A PACK", 0.13, CYAN)], (10, 25, 50), CYAN, 6.4, 2.2, WHITE, "padlabel"),
    ]
    if state == "hatching":
        labels = [((0, 5.6, 0), [("30", 0.34, CYAN), ("TIMER BAR", 0.12, WHITE)], (5, 20, 40), CYAN, 2.6, 3.6, CYAN, "hatch")]
    scene.draw_billboards(labels)
    titles = {
        "before": "Hatch pad BEFORE (0.105.0) - zone accent, no job",
        "idle": "Hatch pad state: IDLE",
        "ready": "Hatch pad state: READY",
        "hatching": "Hatch pad state: HATCHING",
    }
    subs = {
        "before": "Plot 1 saved look: cyan zone accent, 0 script references (D15)",
        "idle": "Navy 1 core + navy 3 rings - no player with a pack on the pad",
        "ready": "Cyan core + cyan rings - player standing on the pad carrying a pack",
        "hatching": "Blue core + blue rings - a 30 s hatch is running for the plot owner",
    }
    foots = {
        "before": "BEFORE: pad colours follow the plot zone accent (cyan / blue / mint / gold / purple)",
        "idle": "Idle: #051428 core, navy3 #142c56 rings (plot palette)",
        "ready": "Ready: cyan #00d4ff - stand on the pad with a pack to open one pack",
        "hatching": "Hatching: blue #1e90ff - card hatch 30 s, pull 2.5 s, lands where you tap (unchanged)",
    }
    scene.banner(titles[state], subs[state], foots[state])
    scene.draw.rectangle([14, H - 128, 376, H - 94], fill=(10, 25, 50, 230), outline=CYAN, width=1)
    scene.draw.text((24, H - 121), "17 saved pad parts recoloured, 0 new parts", font=font(13, True), fill=WHITE)
    return scene.img


def contact_sheet(frames):
    cols, rows = 4, 2
    tw, th = 292, 632
    pad = 16
    head = 96
    sheet = Image.new("RGB", (cols * (tw + pad) + pad, head + rows * (th + pad + 34) + pad), (5, 20, 40))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 18), "QC Pickup V81 - before / after contact sheet", font=font(30, True), fill=WHITE)
    d.text((pad, 58), SOFT_NOTE + " - carried pack, pickup effect, hatch pad states", font=font(15), fill=CYAN)
    for i, (name, img, caption) in enumerate(frames):
        r, c = divmod(i, cols)
        x = pad + c * (tw + pad)
        y = head + r * (th + pad + 34)
        sheet.paste(img.resize((tw, th), Image.LANCZOS), (x, y))
        d.text((x + 2, y + th + 6), caption, font=font(13, True), fill=WHITE)
    return sheet


def reference_sheet():
    img = Image.new("RGB", (1280, 980), (5, 20, 40))
    d = ImageDraw.Draw(img)
    d.text((28, 22), "QC Pickup V81 - reference sheet (software model, not a Studio screenshot)", font=font(28, True), fill=WHITE)
    d.text((28, 62), "Palette - carried pack model - pickup cue - hatch pad states - R15 reference", font=font(15), fill=CYAN)

    # palette swatches
    pal = [("navy1", (5, 20, 40), "idle pad core / GUI glass"), ("navy2", (10, 25, 50), "pedestal body / pack band"),
           ("navy3", (20, 44, 86), "idle pad rings / trim"), ("cyan", (0, 212, 255), "ready pad / pack glow"),
           ("blue", (30, 144, 255), "hatching pad"), ("pack grey", (215, 215, 222), "podium pack box = carried body")]
    x = 28
    for name, rgb, role in pal:
        d.rounded_rectangle([x, 96, x + 180, 176], radius=10, fill=rgb, outline=(90, 120, 160))
        d.text((x + 8, 184), name, font=font(15, True), fill=WHITE)
        d.text((x + 8, 205), "#%02x%02x%02x" % rgb, font=font(12), fill=CYAN)
        d.text((x + 8, 223), role, font=font(11), fill=DIM)
        x += 206

    # model diagram
    d.text((28, 268), "Carried pack model (3 stock Block parts, welded to R15 UpperTorso)", font=font(17, True), fill=CYAN)
    y0 = 300
    for i, p in enumerate(SPEC["model"]["parts"]):
        yy = y0 + i * 34
        d.rectangle([36, yy + 4, 60, yy + 24], fill=tuple(p["rgb"]), outline=(255, 255, 255))
        d.text((72, yy), f"{p['name']}: size {p['size']} studs, offset {p['offset']}, rgb {p['rgb']}, {p['material']}", font=font(13), fill=WHITE)
    d.text((28, 412), "R15 reference: standard rig height 5.4572 studs, body 192 tris, UpperTorso 2 x 2 x 1, pack 2.2 x 2.8 x 0.7 on the back (+z).", font=font(13), fill=WHITE)
    d.text((28, 434), "One pack at a time. Model appears when CarryingPackId is set and vanishes when it clears (hatch end, drop, secure, catch).", font=font(13), fill=DIM)

    # pickup cue table
    d.text((28, 478), "Pickup cue (reused, 0 uploads, 0 new ids)", font=font(17, True), fill=CYAN)
    rows = [
        ("Sound cue", "whoosh", "rbxassetid://114293279859922", "AudioLogic.SoundIds.whoosh - reused, no upload"),
        ("VFX effect", "hatch_land_ring_v81", "rbxassetid://120891337225639", "VfxV81 hatch_land_ring_v81 / ripple_ring - reused, no upload"),
        ("Cost", "1 host part, 0 particles", "<= 3 parts per pickup", "peak +1 runtime part / proxy"),
    ]
    y = 508
    for a, b, c, e in rows:
        d.text((36, y), f"{a}: {b}   |   {c}   |   {e}", font=font(13), fill=WHITE)
        y += 26

    # pad states
    d.text((28, 610), "Hatch pad states (plot palette only, never the zone accents)", font=font(17, True), fill=CYAN)
    heads = ["State", "Core colour", "Ring colour", "When"]
    xs = [36, 170, 350, 530]
    for i, h in enumerate(heads):
        d.text((xs[i], 644), h, font=font(14, True), fill=CYAN)
    state_rows = [
        ("idle", "#051428", "#142c56", "no player with a pack on the pad and no hatch running"),
        ("ready", "#00d4ff", "#00d4ff", "player stands on own HatchPadCore carrying a pack (hand or secured)"),
        ("hatching", "#1e90ff", "#1e90ff", "a hatch anchor owned by the player exists (30 s hatch)"),
    ]
    y = 674
    for st, c1, c2, when in state_rows:
        d.text((xs[0], y), st, font=font(14, True), fill=WHITE)
        d.text((xs[1], y), c1 + "  " + c2, font=font(13), fill=WHITE)
        d.text((xs[3], y), when, font=font(12), fill=DIM)
        d.line([(28, y + 26), (1252, y + 26)], fill=(30, 52, 82))
        y += 36
    d.text((28, y + 10), "Trigger: stand on own plot HatchPadCore with a pack -> openPackAtPlot once per stand; step off to rearm. Existing 30 s hatch, 2.5 s pull and tap-to-land unchanged.", font=font(13), fill=WHITE)
    d.text((28, y + 34), "Do: stock parts, podium colours, reused ids, plot palette. Don't: upload meshes or sounds, recolour with zone accents, add parts.", font=font(13), fill=DIM)
    d.text((28, 940), "Software render (Pillow box model), not a Roblox Studio screenshot. QC Pickup V81 - version label 0.0.0.", font=font(13), fill=CYAN)
    return img


def main():
    frames = []
    carry_before = frame_carry(False)
    carry_after = frame_carry(True)
    pickup_before = frame_pickup(False)
    pickup_after = frame_pickup(True)
    pad_before = frame_pad("before")
    pad_idle = frame_pad("idle")
    pad_ready = frame_pad("ready")
    pad_hatching = frame_pad("hatching")

    order = [
        ("carry_r15_8_before.png", carry_before, "Carried pack on R15 at 8 studs - BEFORE"),
        ("carry_r15_8_after.png", carry_after, "Carried pack on R15 at 8 studs - AFTER"),
        ("pickup_effect_before.png", pickup_before, "Pickup at podium 8 studs - BEFORE"),
        ("pickup_effect_after.png", pickup_after, "Pickup effect frame - AFTER"),
        ("hatch_pad_before.png", pad_before, "Hatch pad BEFORE (zone accent)"),
        ("hatch_pad_idle.png", pad_idle, "Hatch pad - IDLE"),
        ("hatch_pad_ready.png", pad_ready, "Hatch pad - READY"),
        ("hatch_pad_hatching.png", pad_hatching, "Hatch pad - HATCHING"),
    ]
    files = []
    for name, img, caption in order:
        img.save(PROMO / name, "PNG")
        files.append(name)

    sheet = contact_sheet(order)
    sheet.save(PROMO / "contact_sheet.png", "PNG")
    ref = reference_sheet()
    ref.save(PROMO / "reference_sheet.png", "PNG")

    metrics = {
        "views": [
            {"name": "carry_r15_8_before", "standStuds": 8, "camera": "behind-right, 8 studs", "subject": "R15 body, empty back", "carriedPackParts": 0},
            {"name": "carry_r15_8_after", "standStuds": 8, "camera": "behind-right, 8 studs", "subject": "R15 body + carried pack", "carriedPackParts": 3},
            {"name": "pickup_effect_before", "standStuds": 8, "camera": "front, 8 studs", "subject": "podium with pack and PackSign", "pickupParts": 0},
            {"name": "pickup_effect_after", "standStuds": 8, "camera": "front, 8 studs", "subject": "podium empty + cyan ring burst", "pickupParts": 1, "pickupParticles": 0},
            {"name": "hatch_pad_before", "standStuds": 11, "camera": "3/4 above, 11 studs", "state": "zone accent (0.105.0)", "padPartsAdded": 0},
            {"name": "hatch_pad_idle", "standStuds": 11, "camera": "3/4 above, 11 studs", "state": "idle", "core": "#051428", "ring": "#142c56", "padPartsAdded": 0},
            {"name": "hatch_pad_ready", "standStuds": 11, "camera": "3/4 above, 11 studs", "state": "ready", "core": "#00d4ff", "ring": "#00d4ff", "padPartsAdded": 0},
            {"name": "hatch_pad_hatching", "standStuds": 11, "camera": "3/4 above, 11 studs", "state": "hatching", "core": "#1e90ff", "ring": "#1e90ff", "padPartsAdded": 0},
        ],
        "carriedPackParts": 3,
        "pickupParts": 1,
        "pickupParticles": 0,
        "padPartsAdded": 0,
        "phoneFrame": [W, H],
        "fovDeg": FOV,
        "softwareRender": True,
        "studioScreenshots": False,
    }
    (HERE / "render_metrics.json").write_text(json.dumps(metrics, indent=1) + "\n", encoding="utf-8")
    report = {
        "pass": "QC Pickup V81",
        "softwareRender": True,
        "studioScreenshots": False,
        "note": SOFT_NOTE,
        "frames": len(files),
        "files": files,
        "referenceSheet": True,
        "contactSheet": True,
        "uploads": 0,
        "newAssetIds": 0,
    }
    (HERE / "render_report.json").write_text(json.dumps(report, indent=1) + "\n", encoding="utf-8")

    # reference_sheet.md (text twin of the PNG)
    md = [
        "# QC Pickup V81 - reference sheet (software model, not a Studio screenshot)",
        "",
        "All images in `promo/qcpickupv81/` are **software renders**: Pillow box models drawn with a small",
        "perspective renderer. They are **not Roblox Studio screenshots**. No asset was uploaded.",
        "",
        "## Palette",
        "",
        "| Role | Hex | RGB | Used for |",
        "| --- | --- | --- | --- |",
        "| navy1 | #051428 | 5, 20, 40 | idle pad core, GUI glass |",
        "| navy2 | #0a1932 | 10, 25, 50 | pedestal body, carried pack band |",
        "| navy3 | #142c56 | 20, 44, 86 | idle pad rings, podium trim |",
        "| cyan | #00d4ff | 0, 212, 255 | ready pad, carried pack glow |",
        "| blue | #1e90ff | 30, 144, 255 | hatching pad |",
        "| pack grey | #d7d7de | 215, 215, 222 | podium pack box body = carried pack body |",
        "",
        "Zone accents (never used on the hatch pad): p1/p6 gold #ffbe3c, p2 cyan #00d4ff, p3 mint #8cffd2,",
        "p4 purple #a855f7, p5 blue #1e90ff.",
        "",
        "## Carried pack model (3 stock Block parts, welded to R15 UpperTorso)",
        "",
        "| Part | Size (studs) | Offset from UpperTorso centre | RGB | Material |",
        "| --- | --- | --- | --- | --- |",
    ]
    for p in SPEC["model"]["parts"]:
        md.append(f"| {p['name']} | {p['size']} | {p['offset']} | {p['rgb']} | {p['material']} |")
    md += [
        "",
        "R15 reference: standard Roblox R15 rig, height 5.4572 studs, body 192 tris, UpperTorso 2 x 2 x 1",
        "(back face at local z = +0.5). The pack is 2.2 x 2.8 x 0.7 studs and hangs on the back. One pack",
        "at a time. The model appears when `CarryingPackId` is set and vanishes when it clears (hatch end,",
        "drop, secure, guardian catch, respawn).",
        "",
        "## Pickup cue (all reused, 0 uploads, 0 new asset ids)",
        "",
        "| Cue | Name | Asset id | Source | Upload needed |",
        "| --- | --- | --- | --- | --- |",
        "| Sound | whoosh | rbxassetid://114293279859922 | AudioLogic.SoundIds.whoosh | No |",
        "| VFX | hatch_land_ring_v81 | rbxassetid://120891337225639 | VfxV81 effects.hatch_land_ring_v81 (ripple_ring) | No |",
        "",
        "Cost: 1 host part, 0 particles (a Beam), at most 3 parts per pickup effect.",
        "",
        "## Hatch pad states (plot palette only)",
        "",
        "| State | Core | Ring | When |",
        "| --- | --- | --- | --- |",
        "| idle | #051428 | #142c56 (navy3) | no player with a pack on the pad and no hatch running |",
        "| ready | #00d4ff | #00d4ff | player stands on own HatchPadCore carrying a pack (in hand or secured) |",
        "| hatching | #1e90ff | #1e90ff | a hatch anchor owned by the player exists (30 s hatch) |",
        "",
        "Trigger: stand on the plot hatch pad while carrying a pack -> `openPackAtPlot` opens one pack per",
        "stand; step off the pad to rearm. The existing 30 s card hatch, 2.5 s pull and tap-to-land are",
        "unchanged.",
        "",
        "## Do / Don't",
        "",
        "- Do use stock Roblox parts and the podium pack colours.",
        "- Do reuse the existing whoosh sound and VFX kit ids.",
        "- Do keep the pad on the plot palette (navy / cyan / blue).",
        "- Don't upload meshes or sounds in this pass.",
        "- Don't colour the pad with the zone accents.",
        "- Don't add Workspace parts for the pad; recolour the saved 17 parts.",
        "",
        "## Frames",
        "",
    ]
    for name, _, caption in order:
        md.append(f"- `{name}` - {caption}")
    md += ["- `contact_sheet.png` - all 8 frames", "- `reference_sheet.png` - this sheet as an image", ""]
    (PROMO / "reference_sheet.md").write_text("\n".join(md), encoding="utf-8")

    readme = """# promo/qcpickupv81 - QC Pickup V81 software renders

**Software renders only.** Every PNG here is drawn by `devtools/qcpickupv81/render_qcpickupv81.py`
with Pillow box models. These are **not Roblox Studio screenshots**. No asset was uploaded.

| File | Shows |
| --- | --- |
| `carry_r15_8_before.png` | Standard R15 body at 8 studs, back and hands empty (D14 before) |
| `carry_r15_8_after.png` | Same camera with the 3-part carried pack welded to UpperTorso |
| `pickup_effect_before.png` | Podium zone 1 at 8 studs: pack and PackSign shown, no cue (D13 before) |
| `pickup_effect_after.png` | Pickup effect frame: pack hidden, cyan `hatch_land_ring_v81` ring burst |
| `hatch_pad_before.png` | Plot hatch pad 0.105.0: zone accent colour, decoration only (D15 before) |
| `hatch_pad_idle.png` | Pad state idle - navy 1 core, navy 3 rings |
| `hatch_pad_ready.png` | Pad state ready - cyan, player standing on the pad with a pack |
| `hatch_pad_hatching.png` | Pad state hatching - blue, 30 s hatch running |
| `contact_sheet.png` | All 8 frames with captions |
| `reference_sheet.png` / `reference_sheet.md` | Palette, model dimensions, reused ids and pad state table |

Regenerate from the repo root: `python3 devtools/qcpickupv81/render_qcpickupv81.py`.
"""
    (PROMO / "README.md").write_text(readme, encoding="utf-8")
    print(f"renders: {len(files)} frames, contact sheet, reference sheet -> {PROMO}")


if __name__ == "__main__":
    main()
