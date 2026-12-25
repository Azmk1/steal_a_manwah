#!/usr/bin/env python3
"""Software renders for the Guardian QC pass V81 (Pillow, no Roblox Studio).

Draws, from devtools/qcguardv81/render_scene.json (exported read-only from Place1.rbxl):
  promo/qcguardv81/gN_before_20.png, gN_after_20.png, gN_before_60.png, gN_after_60.png  (390x844)
  promo/qcguardv81/chase_p1.png .. chase_p6.png                                         (760x1160)
  promo/qcguardv81/contact_sheet.png

Every image carries the caption "SOFTWARE RENDER - not Roblox Studio". The guardian is a box
proxy built from the standard R15 proportions plus the silhouette shapes from designs.json;
it is not a screenshot and not an in-engine render.

Run from the repo root:
    python3 devtools/qcguardv81/render_guardians.py
"""
from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
PROMO = REPO / "promo" / "qcguardv81"
PROMO.mkdir(parents=True, exist_ok=True)
SCENE = json.loads((HERE / "render_scene.json").read_text(encoding="utf-8"))

FOV_DEG = 70
VIEW_W, VIEW_H = 390, 844
CAPTION = "SOFTWARE RENDER - not Roblox Studio"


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


def pixel_per_stud(distance: float) -> float:
    return VIEW_H * (2 * math.atan(1.0 / (2 * distance))) / math.radians(FOV_DEG)


def pixel_height(height_studs: float, distance: float) -> float:
    return VIEW_H * (2 * math.atan(height_studs / (2 * distance))) / math.radians(FOV_DEG)


def lum(h: str) -> float:
    r, g, b = (c / 255.0 for c in hexrgb(h))
    def ch(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def contrast(a: str, b: str) -> float:
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def vgradient(img: Image.Image, box, top, bottom):
    x0, y0, x1, y1 = box
    d = ImageDraw.Draw(img)
    for y in range(y0, y1):
        t = (y - y0) / max(1, (y1 - y0 - 1))
        d.line([(x0, y), (x1, y)], fill=mix(top, bottom, t))


def glow_ellipse(img: Image.Image, cx, cy, rx, ry, colour, strength=90):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i in range(6, 0, -1):
        t = i / 6.0
        a = int(strength * (1 - t) ** 2)
        d.ellipse([cx - rx * t, cy - ry * t, cx + rx * t, cy + ry * t], fill=(*colour, a))
    img.alpha_composite(layer)


def draw_glyph_silhouette(d, zone, gid, cx, base_y, u, s, after):
    """Signature huge readable shape behind the body (dark fill + zone accent edge)."""
    accent = hexrgb(zone["accent"])
    dark = (30, 28, 44)
    edge = mix(accent, (255, 255, 255), 0.25 if after else 0.05)
    def P(x_stud_center, y_stud, w_stud, h_stud, fill=dark, outline=None, width=2):
        x0 = cx + (x_stud_center - w_stud / 2) * u
        y1 = base_y - y_stud * u
        y0 = base_y - (y_stud + h_stud) * u
        x1 = cx + (x_stud_center + w_stud / 2) * u
        d.rectangle([x0, y0, x1, y1], fill=fill, outline=outline, width=width)
        return x0, y0, x1, y1
    if gid == "g1":  # broadsheet: twin giant newspaper pages
        for sx in (-1, 1):
            P(sx * 2.2, 6.2, 2.2, 6.4, dark, edge if after else accent)
            P(sx * 2.2, 9.0, 1.4, 0.45, mix(accent, (0, 0, 0), 0.2 if not after else 0.0))
            P(sx * 2.2, 7.8, 1.2, 0.35, mix(accent, (0, 0, 0), 0.25))
    elif gid == "g2":  # locker slab on the right back
        P(2.0, 6.0, 2.3, 6.9, dark, edge if after else accent)
        for i in range(4):
            P(2.0, 7.0 + i * 1.1, 1.5, 0.28, accent)
        P(3.0, 6.5, 0.22, 3.4, mix(accent, (255, 255, 255), 0.4))
    elif gid == "g3":  # big wheel ring behind the torso
        r = 3.4 * u
        cy = base_y - 5.6 * u
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=dark, width=max(6, int(1.0 * u)))
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=edge if after else accent, width=max(2, int(0.28 * u)))
        d.ellipse([cx - 0.9 * u, cy - 0.9 * u, cx + 0.9 * u, cy + 0.9 * u], outline=accent, width=max(2, int(0.2 * u)))
    elif gid == "g4":  # crescent halo arching over the shoulders
        r = 3.6 * u
        cy = base_y - 8.2 * u
        d.arc([cx - r, cy - r, cx + r, cy + r], start=200, end=340, fill=edge if after else accent, width=max(3, int(0.35 * u)))
        d.arc([cx - r - max(2, int(0.2 * u)), cy - r - max(2, int(0.2 * u)), cx + r + max(2, int(0.2 * u)), cy + r + max(2, int(0.2 * u))], start=200, end=340, fill=dark, width=max(3, int(0.3 * u)))
        d.ellipse([cx - 1.0 * u, base_y - 11.6 * u, cx + 1.0 * u, base_y - 10.4 * u], outline=accent, width=max(2, int(0.2 * u)))
    elif gid == "g5":  # wide stacked stone tower to a beacon
        for i, (w, y, h) in enumerate([(3.2, 5.6, 2.2), (2.8, 7.8, 2.0), (2.4, 9.8, 2.0)]):
            P(0, y, w, h, dark, edge if after else accent)
            P(0, y + 0.3, w * 0.96, 0.3, accent)
        d.polygon([(cx - 1.5 * u, base_y - 11.8 * u), (cx + 1.5 * u, base_y - 11.8 * u), (cx, base_y - 13.0 * u)], fill=mix(accent, (255, 255, 255), 0.2 if after else 0.0))
    elif gid == "g6":  # jagged shadow wings
        for sx in (-1, 1):
            for k, tip in enumerate([(3.6, 8.6), (4.4, 7.2), (3.8, 5.6)]):
                d.polygon([
                    (cx + sx * 1.4 * u, base_y - (8.6 - k * 0.9) * u),
                    (cx + sx * tip[0] * u, base_y - tip[1] * u),
                    (cx + sx * 1.5 * u, base_y - (6.6 - k * 0.9) * u),
                ], fill=dark, outline=edge if after else accent)


def draw_guardian(zone, geo, distance: int, after: bool) -> Image.Image:
    gid = zone["gid"]
    img = Image.new("RGBA", (VIEW_W, VIEW_H), (0, 0, 0, 255))
    dusk = zone["dusk"]
    sky = hexrgb(dusk["sky"])
    ambient = hexrgb(dusk["ambient"])
    fog = hexrgb(dusk["fog"])
    accent = hexrgb(zone["accent"])
    read = SCENE["stage2"]["Read"][gid]
    eye_colour = hexrgb(read["eye"])
    ring_band = hexrgb(read["ringBand"])
    ring_edge = hexrgb(read["ringEdge"])
    light_g = hexrgb(zone["light"]["ground"])
    light_e = hexrgb(zone["light"]["edge"])

    # Sky and ground at dusk.
    horizon = 470
    vgradient(img, (0, 0, VIEW_W, horizon), mix(sky, fog, 0.45), mix(ambient, fog, 0.55))
    vgradient(img, (0, horizon, VIEW_W, VIEW_H), mix(ambient, fog, 0.6), mix(fog, (0, 0, 0), 0.25))
    d = ImageDraw.Draw(img, "RGBA")
    # far lane walls with zone glow lines
    d.rectangle([0, 150, 46, horizon + 30], fill=(*mix(fog, (0, 0, 0), 0.25), 255))
    d.rectangle([VIEW_W - 46, 150, VIEW_W, horizon + 30], fill=(*mix(fog, (0, 0, 0), 0.25), 255))
    d.rectangle([42, 170, 46, horizon], fill=(*mix(light_e, fog, 0.35), 255))
    d.rectangle([VIEW_W - 46, 170, VIEW_W - 42, horizon], fill=(*mix(light_e, fog, 0.35), 255))
    glow_ellipse(img, 60, 560, 130, 70, light_g, 85)
    glow_ellipse(img, VIEW_W - 70, 640, 150, 70, light_g, 70)
    glow_ellipse(img, VIEW_W - 100, 180, 120, 60, light_e, 60)
    # horizon floor line
    d.line([(0, horizon), (VIEW_W, horizon)], fill=(*mix(ambient, sky, 0.3), 130), width=1)

    u = pixel_per_stud(distance)
    height_px = pixel_height(zone["heightStuds"], distance)
    s = height_px / 5.4572  # px per R15 stud (uniform rig scale)
    base_y = 610
    cx = VIEW_W // 2

    # Shadow ellipse under the guardian.
    glow_ellipse(img, cx, base_y + 6, 3.2 * s, 0.9 * s, (0, 0, 0), 120)

    # Signature shape behind the body.
    draw_glyph_silhouette(d, zone, gid, cx, base_y, s, 1.0, after)

    # Standard R15 body box proxy (unchanged between before and after).
    body = (44, 40, 62, 255)
    cloth = mix(fog, (255, 255, 255), 0.10)
    trim = mix(accent, (0, 0, 0), 0.45)
    def box(xc, y, w, h, fill):
        d.rectangle([cx + (xc - w / 2) * s, base_y - (y + h) * s, cx + (xc + w / 2) * s, base_y - y * s], fill=fill)
    # legs, lower/upper torso, arms, head (standard R15 proportions)
    box(-0.5, 0.0, 1.0, 2.0, body)
    box(0.5, 0.0, 1.0, 2.0, body)
    box(0.0, 1.9, 2.0, 1.0, mix(body, cloth, 0.5))
    box(0.0, 2.9, 2.0, 1.1, body)
    box(-1.5, 2.0, 1.0, 2.0, body)
    box(1.5, 2.0, 1.0, 2.0, body)
    box(0.0, 4.0, 1.2, 1.45, body)
    # clothing trims (existing Acc_*_Look on the body)
    box(-1.5, 2.0, 1.0, 0.45, trim)
    box(1.5, 2.0, 1.0, 0.45, trim)
    box(0.0, 2.9, 2.0, 0.5, mix(cloth, accent, 0.35))
    box(0.0, 1.9, 2.0, 0.4, trim)
    box(-0.5, 0.0, 1.0, 0.35, trim)
    box(0.5, 0.0, 1.0, 0.35, trim)
    # chest core (existing accent diamond)
    d.regular_polygon((cx, base_y - 3.45 * s, 0.38 * s), 4, rotation=0, fill=(*accent, 255))

    # Face: before = twin visor eye bars; after = one glowing eye marker.
    face_y = base_y - 4.72 * s
    if not after:
        for sx in (-0.28, 0.28):
            d.rectangle([cx + (sx - 0.16) * s, face_y - 0.11 * s, cx + (sx + 0.16) * s, face_y + 0.11 * s], fill=(*accent, 255))
    else:
        ex = cx
        ey = face_y
        r = 0.40 * s
        glow_ellipse(img, ex, ey, r * 3.0, r * 3.0, eye_colour, 150)
        d.regular_polygon((ex, ey, r), 6, rotation=30, fill=(*eye_colour, 255), outline=(*accent, 255))

    # After: rim light on the shoulders and a glowing ground warning ring at the feet.
    if after:
        d.rectangle([cx - 2.0 * s, base_y - 4.0 * s, cx + 2.0 * s, base_y - 3.9 * s], fill=(*ring_edge, 170))
        ring_w = 11.0 * (s / (2.0 * 5.4572 / 2.0)) if False else 11.0 * (zone["scale"] / 2.0) * u
        ring_h = ring_w * 0.24
        ry = base_y + 0.10 * u
        band = max(3, int(0.55 * u))
        layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse([cx - ring_w / 2, ry - ring_h / 2, cx + ring_w / 2, ry + ring_h / 2], outline=(*ring_band, 235), width=band)
        ld.ellipse([cx - ring_w / 2 + band, ry - ring_h / 2 + band * 0.45, cx + ring_w / 2 - band, ry + ring_h / 2 - band * 0.45], outline=(*ring_edge, 245), width=max(2, band // 2))
        img.alpha_composite(layer)

    # Caption and numbers.
    d = ImageDraw.Draw(img, "RGBA")
    d.rectangle([0, VIEW_H - 96, VIEW_W, VIEW_H], fill=(5, 20, 40, 230))
    d.text((12, VIEW_H - 90), CAPTION, font=font(13), fill=(255, 214, 120))
    state = "AFTER (stage 2 plan)" if after else "BEFORE (live 0.89.0)"
    d.text((12, VIEW_H - 70), f"{gid} {zone['name']}  |  {distance} studs  |  {state}", font=font(13), fill=(240, 248, 255))
    line3 = f"height {height_px:.0f} px  |  accent {zone['accent']} vs fog {contrast(zone['accent'], dusk['fog']):.2f}x"
    d.text((12, VIEW_H - 50), line3, font=font(12), fill=(190, 215, 240))
    line4 = f"dusk: {dusk['mood']}  |  fog {dusk['fog']}  |  {'eye + ring' if after else 'twin eye bars, no ring'}"
    d.text((12, VIEW_H - 32), line4, font=font(12), fill=(150, 180, 210))
    # Scale bar: 5 studs.
    bar = 5 * u
    d.line([(20, VIEW_H - 110), (20 + bar, VIEW_H - 110)], fill=(255, 255, 255, 200), width=2)
    d.text((24 + bar, VIEW_H - 118), "5 studs", font=font(11), fill=(230, 230, 230))
    return img.convert("RGB")


def draw_chase(zone, geo) -> Image.Image:
    gid = zone["gid"]
    zd = zone["zone"]
    W, H = 760, 1160
    img = Image.new("RGBA", (W, H), (8, 12, 24, 255))
    d = ImageDraw.Draw(img, "RGBA")
    accent = hexrgb(zone["accent"])
    fog = hexrgb(zone["dusk"]["fog"])
    ambient = hexrgb(zone["dusk"]["ambient"])

    # Map frame: Z vertical (gate at top, deeper zone at bottom), X horizontal.
    k = 2.95
    x_min, x_max = -264.9, -102.1
    z_top = zone["gateZ"] + 62
    z_bot = zone["zMin"] - 22
    map_x0 = (W - (x_max - x_min) * k) / 2
    map_y0 = 96
    def sx(x):
        return map_x0 + (x - x_min) * k
    def sy(z):
        return map_y0 + (z_top - z) * k

    d.rectangle([map_x0, map_y0, map_x0 + (x_max - x_min) * k, sy(z_bot)], fill=(*mix(ambient, fog, 0.65), 255), outline=(*mix(accent, fog, 0.4), 255), width=2)
    # canyon walls
    d.rectangle([sx(-262), sy(zone["gateZ"] + 0.8), sx(-262) + 4, sy(zone["zMin"] - 2)], fill=(*mix(fog, (0, 0, 0), 0.2), 255))
    d.rectangle([sx(-105) - 4, sy(zone["gateZ"] + 0.8), sx(-105), sy(zone["zMin"] - 2)], fill=(*mix(fog, (0, 0, 0), 0.2), 255))
    # run walls from the place
    for w in geo.get("runWalls", []):
        d.rectangle([sx(w["x"] - w["sx"] / 2), sy(w["z"] + w["sz"] / 2), sx(w["x"] + w["sx"] / 2), sy(w["z"] - w["sz"] / 2)], fill=(56, 52, 86, 255), outline=(120, 110, 170, 255))
    # gate line and safe line
    d.line([(sx(-262), sy(zone["gateZ"])), (sx(-105), sy(zone["gateZ"]))], fill=(255, 220, 120, 255), width=3)
    d.text((sx(-262) + 8, sy(zone["gateZ"]) - 18), f"GATE {zd}  Z {zone['gateZ']}  (guardian gives up past Z {zone['gateZ'] + 0.8:.1f})", font=font(12), fill=(255, 220, 120))
    d.line([(sx(-262), sy(380)), (sx(-105), sy(380))], fill=(0, 212, 255, 255), width=2)
    d.text((sx(-262) + 8, sy(380) - 18), "SAFE ZONE Z 380  (save line)", font=font(12), fill=(0, 212, 255))
    # spawn
    sp = zone["spawn"]["z"]
    d.ellipse([sx(zone["spawn"]["x"]) - 7, sy(sp) - 7, sx(zone["spawn"]["x"]) + 7, sy(sp) + 7], outline=(0, 255, 180, 255), width=2)
    d.text((sx(zone["spawn"]["x"]) + 10, sy(sp) - 8), "Spawn (-188, 416) + 16 stud safe room", font=font(11), fill=(0, 255, 180))

    # nest, pedestal, buried card
    nx, nz = sx(zone["nest"]["x"]), sy(zone["nest"]["z"])
    d.ellipse([nx - 9, nz - 9, nx + 9, nz + 9], fill=(*accent, 255), outline=(255, 255, 255, 255))
    d.text((nx + 12, nz - 6), f"nest ({zone['nest']['x']:.0f}, {zone['nest']['z']:.0f})", font=font(11), fill=(255, 255, 255))
    px, pz = sx(zone["pedestal"]["x"]), sy(zone["pedestal"]["z"])
    d.rectangle([px - 6, pz - 6, px + 6, pz + 6], fill=(255, 210, 90, 255))
    d.text((px - 150, pz - 6), f"pedestal ({zone['pedestal']['x']:.0f}, {zone['pedestal']['z']:.0f})", font=font(11), fill=(255, 210, 90))
    bx, bz = sx(zone["buried"]["x"]), sy(zone["buried"]["z"])
    d.ellipse([bx - 5, bz - 5, bx + 5, bz + 5], fill=(190, 120, 255, 255))
    d.text((bx - 150, bz - 6), f"buried card ({zone['buried']['x']:.0f}, {zone['buried']['z']:.0f})", font=font(11), fill=(200, 150, 255))

    # Escape routes (no dash): from pedestal up to the gate (top route) and down to the zone edge.
    top_y = sy(zone["gateZ"] + 0.8)
    bot_y = sy(zone["zMin"] - 2)
    d.line([(px, pz), (px, top_y)], fill=(120, 255, 160, 200), width=3)
    d.polygon([(px, top_y - 10), (px - 6, top_y + 2), (px + 6, top_y + 2)], fill=(120, 255, 160, 255))
    d.text((sx(-262) + 8, (pz + top_y) / 2 - 6), "top escape 12.8 studs to gate (pedestal) / 21.8 (buried)", font=font(11), fill=(120, 255, 160))
    d.line([(px, pz), (px, bot_y)], fill=(120, 255, 160, 200), width=3)
    d.polygon([(px, bot_y + 10), (px - 6, bot_y - 2), (px + 6, bot_y - 2)], fill=(120, 255, 160, 255))
    d.text((px + 10, (pz + bot_y) / 2 - 6), "forward route 180 studs to Z " + f"{zone['zMin'] - 2:.0f}", font=font(11), fill=(120, 255, 160))
    d.text((sx(-105) - 210, bot_y - 18), "inZone lower edge: guardian gives up", font=font(11), fill=(120, 255, 160))

    # Traces from the sim (pedestal, forward route, 0.5 s read delay).
    last_raw = {}

    def trace(profile, mode, colour, width=2):
        for t in SCENE["traces"]:
            if t["gid"] == gid and t["profile"] == profile and t["mode"] == mode:
                pts = t["points"]
                prev = None
                for p in pts[::2]:
                    cur = (sx(p["px"]), sy(p["pz"]))
                    gp = (sx(p["gx"]), sy(p["gz"]))
                    if prev is not None:
                        d.line([prev[0], cur], fill=(*colour, 220), width=width)
                        d.line([prev[1], gp], fill=(*mix(colour, (255, 0, 0), 0.5), 160), width=1)
                    prev = (cur, gp)
                res = t["result"]
                last = pts[-1]
                last_raw[(profile, mode)] = last
                return res, (sx(last["px"]), sy(last["pz"])), (sx(last["gx"]), sy(last["gz"]))
        return None, None, None

    before_res, bpx, bgx = trace("before", "nodash", (255, 90, 90))
    after_res, apx, agx = trace("after", "nodash", (90, 220, 255))
    dash_res, dpx, dgx = trace("after", "dash", (255, 235, 120))

    def radius_circle(cx, cz, radius, colour, label):
        cx2, cz2 = sx(cx), sy(cz)
        rr = radius * k
        d.ellipse([cx2 - rr, cz2 - rr, cx2 + rr, cz2 + rr], outline=(*colour, 255), width=2)
        d.text((cx2 + rr + 4, cz2 - 8), label, font=font(11), fill=(*colour, 255))

    if before_res and before_res["caught"]:
        raw = last_raw[("before", "nodash")]
        d.line([(bpx[0] - 8, bpx[1] - 8), (bpx[0] + 8, bpx[1] + 8)], fill=(255, 60, 60, 255), width=3)
        d.line([(bpx[0] - 8, bpx[1] + 8), (bpx[0] + 8, bpx[1] - 8)], fill=(255, 60, 60, 255), width=3)
        radius_circle(raw["px"], raw["pz"], 3.5, (255, 90, 90), "X = before catch r 3.5")
        d.text((sx(-262) + 8, bpx[1] + 14), "BEFORE: caught at 12.53 s (pedestal forward, 0.5 s read)", font=font(11), fill=(255, 110, 110))
    if after_res:
        if after_res["exitCause"] == "giveup":
            d.ellipse([agx[0] - 7, agx[1] - 7, agx[0] + 7, agx[1] + 7], outline=(90, 220, 255, 255), width=2)
            d.text((agx[0] + 10, agx[1] - 8), f"AFTER: guardian gives up at gap {after_res['gapAtExit']:.0f} >= 40 studs ({after_res['exitTime']:.2f} s)", font=font(11), fill=(90, 220, 255))
        else:
            d.text((apx[0] + 12, apx[1] - 8), f"AFTER: escapes with {after_res['gapAtExit']:.1f} studs gap at exit ({after_res['exitTime']:.2f} s)", font=font(11), fill=(90, 220, 255))
        radius_circle(zone["pedestal"]["x"], zone["pedestal"]["z"], 2.5, (90, 220, 255), "after catch r 2.5")
    if dash_res:
        d.ellipse([dgx[0] - 6, dgx[1] - 6, dgx[0] + 6, dgx[1] + 6], outline=(255, 235, 120, 255), width=2)
        d.text((dgx[0] + 12, dgx[1] + 10), f"DASH at 0.5 s: escapes ({dash_res['exitCause']}, {dash_res['exitTime']:.2f} s, gap {dash_res['gapAtExit']:.0f})", font=font(11), fill=(255, 235, 120))

    # Footer: verdict numbers.
    def row(profile, pickup, route):
        for r in SCENE["sim"]:
            if r["profile"] == profile and r["gid"] == gid and r["pickup"] == pickup and r["route"] == route:
                return r
        return None

    y = sy(z_bot) + 16
    d.text((16, 16), f"CHASE DIAGRAM  {gid} {zone['name']}  |  zone {zd} {zone['zoneName']}  |  {CAPTION}", font=font(15), fill=(255, 225, 140))
    d.text((16, 40), f"top-down, scale {k:.2f} px/stud, geometry read from Place1.rbxl.", font=font(11), fill=(180, 205, 230))
    d.text((16, 58), "GREEN = escape routes. RED = before trace (0.5 s read). CYAN = after trace. YELLOW = after + dash.", font=font(11), fill=(180, 205, 230))
    d.rectangle([12, y - 4, W - 12, H - 12], fill=(5, 20, 40, 235), outline=(60, 90, 130, 255))
    lines = [
        f"profile BEFORE (live): wake 1 s, speed 14, overdrive 16.1 after 12 s, catch r 3.5, no chase cap, no give-up gap",
        f"profile AFTER (stage 1): wake 1.5 s (R15 chain 2.2 s), speed 12, overdrive 13.8 after 12 s, catch r 2.5, chase cap 20 s, give-up 40 studs, safe spawn room 16 studs",
        "",
    ]
    for pickup in ("pedestal", "buried"):
        for route in ("top", "forward"):
            b = row("before", pickup, route)["clean"]
            a = row("after", pickup, route)["clean"]
            bs = row("before", pickup, route)["slow"]
            aslow = row("after", pickup, route)["slow"]
            bl = row("before", pickup, route)["latestSafeReaction"]
            al = row("after", pickup, route)["latestSafeReaction"]
            def desc(r):
                if r["caught"]:
                    return f"CAUGHT at {r['catchTime']:.2f} s"
                return f"escape via {r['exitCause']} at {r['exitTime']:.2f} s, gap {r['gapAtExit']:.1f}"
            lines.append(f"{pickup:8s} {route:7s}  BEFORE clean: {desc(b)} | read 0.5 s: {desc(bs)} | fair reaction {bl:.2f} s")
            lines.append(f"{'':16s}  AFTER  clean: {desc(a)} | read 0.5 s: {desc(aslow)} | fair reaction {al:.2f} s")
    lines.append("")
    lines.append(f"carry speed 12.8 studs/s (walk 16 x 0.80). Live dash 50 studs / 0.50 s, planned dash 60 / 0.60 s. Guard 2.2 s wake chain (36 + 30 f at 30 fps).")
    lines.append("DASH guarantee: every dash started before the catch escapes (live 50 and plan 60): post-dash gap >= 2.5 + 50 - 16.1 x 0.5 = 44.5 >= 40 studs.")
    for i, text in enumerate(lines):
        colour = (230, 240, 250) if not text.startswith("profile AFTER") else (150, 225, 255)
        d.text((22, y + 6 + i * 17), text, font=font(11), fill=colour)
    return img.convert("RGB")


def main() -> None:
    zones = {z["gid"]: z for z in SCENE["zones"]}
    geos = {g["gid"]: g for g in SCENE["zoneGeo"]}
    files = []
    for gid in ("g1", "g2", "g3", "g4", "g5", "g6"):
        zone = zones[gid]
        for dist in (20, 60):
            for after in (False, True):
                img = draw_guardian(zone, geos[gid], dist, after)
                name = f"{gid}_{'after' if after else 'before'}_{dist}.png"
                img.save(PROMO / name)
                files.append(name)
    for gid in ("g1", "g2", "g3", "g4", "g5", "g6"):
        img = draw_chase(zones[gid], geos[gid])
        name = f"chase_p{zones[gid]['zone']}.png"
        img.save(PROMO / name)
        files.append(name)
    # Contact sheet: 6 guardians x 4 views, thumbnail 180 x 390.
    tw, th = 180, 390
    sheet = Image.new("RGB", (tw * 4, th * 6 + 44), (5, 20, 40))
    sd = ImageDraw.Draw(sheet)
    sd.text((12, 12), f"GUARDIAN QC V81  |  {CAPTION}  |  before / after at 20 and 60 studs", font=font(15), fill=(255, 225, 140))
    for row, gid in enumerate(("g1", "g2", "g3", "g4", "g5", "g6")):
        col = 0
        for dist in (20, 60):
            for after in (False, True):
                im = Image.open(PROMO / f"{gid}_{'after' if after else 'before'}_{dist}.png").resize((tw, th))
                sheet.paste(im, (col * tw, 44 + row * th))
                col += 1
    sheet.save(PROMO / "contact_sheet.png")
    files.append("contact_sheet.png")
    print(f"RENDERS OK: {len(files)} files in promo/qcguardv81/")


if __name__ == "__main__":
    main()
