#!/usr/bin/env python3
"""render_feel.py: renders the 0.42.0 feel moments into promo/feel/ from the real FeelLogic data.

Layout and colours come from FeelLogic (docs/FEEL.md, docs/HUD_LOOK.md). Runs
`lune run feel/dump_feel.luau` and draws one 390x844 phone mock (2x) per key moment, the SLOW MODE
variant and a contact sheet. Needs Pillow (the cloud chat venv has it) and the pinned lune.

Run from devtools/:
    ../venv/bin/python feel/render_feel.py
"""

import json
import math
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
DEVTOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(DEVTOOLS)
OUT_DIR = os.path.join(ROOT, "promo", "feel")
REPORT = os.path.join(OUT_DIR, "report.txt")

W, H = 390, 844
S = 2  # 2x render (780 x 1688)


def find_lune():
    for base in (
        os.path.join(os.path.dirname(ROOT), "bin"),
        os.path.join(ROOT, "bin"),
        os.path.expanduser("~/.rokit/bin"),
    ):
        cand = os.path.join(base, "lune")
        if os.path.isfile(cand):
            return cand
    return "lune"


def load_data():
    out = subprocess.run([find_lune(), "run", "feel/dump_feel.luau"], cwd=DEVTOOLS, capture_output=True, text=True)
    if out.returncode != 0:
        sys.stderr.write(out.stdout + out.stderr)
        raise SystemExit("dump_feel.luau failed")
    text = out.stdout.strip().splitlines()[-1]
    return json.loads(text)


def rgb(hex_color):
    h = hex_color.lstrip("#")
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def rgba(hex_color, alpha):
    r, g, b = rgb(hex_color)
    return (r, g, b, int(max(0, min(1, alpha)) * 255))


def font(size, bold=True):
    try:
        return ImageFont.load_default(size=int(size))
    except Exception:
        return ImageFont.load_default()


def mix(c1, c2, t):
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))


def draw_gradient(img, top, bottom):
    px = img.load()
    for y in range(img.height):
        t = y / max(1, img.height - 1)
        c = mix(top, bottom, t)
        for x in range(img.width):
            px[x, y] = c + (255,)


def panel(draw, x, y, w, h, accent="#00d4ff", radius=3, alpha=255, top="#0a1932", bottom="#051428"):
    # Navy glass with top-to-bottom gradient, hairline accent stroke and corner ticks.
    scale = S
    x, y, w, h = x * scale, y * scale, w * scale, h * scale
    r = radius * scale
    draw.rounded_rectangle([x, y, x + w, y + h], radius=r, fill=rgb(top) + (alpha,))
    draw.rounded_rectangle([x, y, x + w, y + int(h * 0.55)], radius=r, fill=mix(rgb(top), rgb(bottom), 0.5) + (alpha,))
    draw.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=rgba(accent, 0.9), width=max(1, int(1.5 * scale)))
    tick_len, tick_t = 7 * scale, max(2, int(1.5 * scale))
    for cx, cy, dx, dy in ((x, y, 1, 1), (x + w, y, -1, 1), (x, y + h, 1, -1), (x + w, y + h, -1, -1)):
        draw.rectangle([min(cx, cx + dx * tick_len), min(cy, cy + dy * tick_t), max(cx, cx + dx * tick_len), max(cy, cy + dy * tick_t)], fill=rgba(accent, 0.95))
        draw.rectangle([min(cx, cx + dx * tick_t), min(cy, cy + dy * tick_len), max(cx, cx + dx * tick_t), max(cy, cy + dy * tick_len)], fill=rgba(accent, 0.95))


def draw_world(img):
    draw = ImageDraw.Draw(img, "RGBA")
    # Simple night lane backdrop so the HUD reads over a game-like frame.
    for i in range(5):
        y = int((520 + i * 70) * S)
        draw.line([(0, y), (W * S, y - 20 * S)], fill=(0, 212, 255, 22), width=2)
    for i in range(-4, 9):
        x = int((195 + i * 60) * S)
        draw.line([(x, 520 * S), (int((x - 195) * 2.2) + W * S // 2, H * S)], fill=(0, 212, 255, 16), width=2)
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([90 * S, 260 * S, 300 * S, 470 * S], fill=(0, 212, 255, 26))
    img.alpha_composite(glow)


def draw_hud(img, shifted=(0, 0)):
    draw = ImageDraw.Draw(img, "RGBA")
    sx, sy = shifted
    # Top bar chips.
    panel(draw, 12 + sx, 48 + sy, 138, 30, accent="#00d4ff")
    draw.text(((20 + sx) * S, (54 + sy) * S), "SPEED 240", font=font(13 * S), fill=rgb("#f0f8ff"))
    panel(draw, 240 + sx, 48 + sy, 138, 30, accent="#00d4ff")
    draw.text(((252 + sx) * S, (54 + sy) * S), "$12,450", font=font(13 * S), fill=rgb("#f0f8ff"))
    # 3 x 2 action grid.
    labels = ["PACK", "UNITS", "INV", "SHOP", "INDEX", "REBIRTH"]
    gw, gh, gap = 112, 56, 10
    for i, label in enumerate(labels):
        col, row = i % 3, i // 3
        x = 16 + col * (gw + gap) + sx
        y = 560 + row * (gh + gap) + sy
        accent = "#a855f7" if label == "REBIRTH" else "#00d4ff"
        panel(draw, x, y, gw, gh, accent=accent)
        tw = draw.textlength(label, font=font(13 * S))
        draw.text((x * S + (gw * S - tw) / 2, (y + 20) * S), label, font=font(13 * S), fill=rgb("#f0f8ff"))
    # Thumbstick and jump hint.
    draw.ellipse([16 * S, (H - 94) * S, 86 * S, (H - 24) * S], outline=(0, 212, 255, 80), width=2)
    draw.ellipse([(W - 94) * S, (H - 118) * S, (W - 24) * S, (H - 48) * S], outline=(0, 212, 255, 80), width=2)
    draw.text((24 * S, (H - 88) * S), "MOVE", font=font(11 * S), fill=(226, 240, 255, 150))
    draw.text(((W - 82) * S, (H - 110) * S), "JUMP", font=font(11 * S), fill=(226, 240, 255, 150))


def fit_font(text, max_width, start):
    size = start
    while size > 13:
        f = font(size * S)
        if ImageDraw.Draw(Image.new("RGB", (1, 1))).textlength(text, font=f) <= max_width * S - 24 * S:
            return f, size
        size -= 1
    return font(13 * S), 13


def draw_edge(img, color, alpha):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    t = 6
    col = rgba(color, alpha)
    c = rgb(color)
    for i in range(18):
        a = alpha * (1 - i / 18) * 0.45
        col_i = c + (int(a * 255),)
        d.rectangle([0, (t + i * 2) * S, W * S, (t + i * 2 + 2) * S], fill=col_i)
        d.rectangle([0, (H - t - i * 2 - 2) * S, W * S, (H - t - i * 2) * S], fill=col_i)
        d.rectangle([(t + i * 2) * S, 0, (t + i * 2 + 2) * S, H * S], fill=col_i)
        d.rectangle([(W - t - i * 2 - 2) * S, 0, (W - t - i * 2) * S, H * S], fill=col_i)
    d.rectangle([0, 0, W * S, t * S], fill=col)
    d.rectangle([0, (H - t) * S, W * S, H * S], fill=col)
    d.rectangle([0, 0, t * S, H * S], fill=col)
    d.rectangle([(W - t) * S, 0, W * S, H * S], fill=col)
    img.alpha_composite(layer)


def draw_tint(img, color, alpha):
    layer = Image.new("RGBA", img.size, rgba(color, alpha))
    img.alpha_composite(layer)


def draw_vfx(img, vfx, color):
    if not vfx:
        return
    name = vfx.get("name")
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = W * S // 2, int(400 * S)
    if name == "shadow_smoke":
        for i in range(8):
            ang = i * math.pi / 4
            px = cx + int(math.cos(ang) * (46 + (i % 3) * 12) * S)
            py = cy + int(math.sin(ang) * (30 + (i % 2) * 10) * S)
            rr = (16 + (i % 3) * 6) * S
            d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=(8, 12, 26, 150), outline=rgba("#00d4ff", 0.5), width=2)
    elif name == "hatch_burst_2":
        burst = vfx.get("emit", 24)
        for i in range(burst):
            ang = i * (2 * math.pi / burst)
            r0, r1 = 34 * S, (120 + (i % 3) * 22) * S
            x0, y0 = cx + int(math.cos(ang) * r0), cy + int(math.sin(ang) * r0)
            x1, y1 = cx + int(math.cos(ang) * r1), cy + int(math.sin(ang) * r1)
            d.line([x0, y0, x1, y1], fill=rgba(color, 0.85), width=3 * S)
        d.ellipse([cx - 66 * S, cy - 66 * S, cx + 66 * S, cy + 66 * S], outline=rgba(color, 0.9), width=4 * S)
    elif name == "gate_flash":
        gx = int(W * S * 0.5)
        for i in range(16):
            a = 0.24 * (1 - i / 16)
            half = (26 + i * 9) * S
            d.rectangle([gx - half, 270 * S, gx + half, 700 * S], fill=rgba("#00d4ff", a))
        d.rectangle([gx - 8 * S, 270 * S, gx + 8 * S, 700 * S], fill=rgba("#78e2ff", 0.55))
    elif name == "ripple_ring":
        for i in range(3):
            rw = (70 + i * 46) * S
            rh = (24 + i * 16) * S
            d.ellipse([cx - rw, int(650 * S) - rh, cx + rw, int(650 * S) + rh], outline=rgba(color, 0.75 - i * 0.2), width=(5 - i) * S)
    img.alpha_composite(layer)


def draw_sheen(img, color):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i in range(4):
        off = i * 14 * S
        d.polygon(
            [
                (int(80 * S) + off, int(300 * S)),
                (int(120 * S) + off, int(300 * S)),
                (int(340 * S) + off, int(620 * S)),
                (int(300 * S) + off, int(620 * S)),
            ],
            fill=rgba(color, 0.10 + 0.05 * i),
        )
    img.alpha_composite(layer)


def draw_banner(img, text, accent, offset=(0, 0)):
    draw = ImageDraw.Draw(img, "RGBA")
    sx, sy = offset
    bw, bh = 330, 46
    x = (W - bw) / 2 + sx
    y = 86 + sy
    panel(draw, x, y, bw, bh, accent=accent, radius=3)
    f, size = fit_font(text, bw, 20)
    tw = draw.textlength(text, font=f)
    ty = y * S + (bh * S - size * S) / 2 - 1 * S
    draw.text((int(x * S + (bw * S - tw) / 2), int(ty)), text, font=f, fill=rgb("#f0f8ff"))


def shake_offset(shake):
    if not shake:
        return (0, 0)
    deg = shake.get("degrees", 0)
    sec = shake.get("seconds", 0.2)
    t = sec * 0.35
    env = 1 - (t / max(sec, 0.001))
    x = math.sin(t * 61) * deg * env
    y = math.cos(t * 47) * deg * 0.6 * env
    return (x * 2.2, y * 2.2)


def render_moment(data, moment_id, sample_text, slow=False):
    defs = data["moments"][moment_id]
    fx = defs["slow"] if slow else defs["full"]
    img = Image.new("RGBA", (W * S, H * S))
    draw_gradient(img, (5, 20, 40), (10, 25, 50))
    draw_world(img)
    shift = (0, 0) if slow else shake_offset(fx.get("shake"))
    draw_hud(img, (round(shift[0] * 2), round(shift[1] * 2)))
    if fx.get("tint"):
        tint = fx["tint"]
        draw_tint(img, tint["color"], tint["alpha"])
    if not slow and fx.get("vfx"):
        draw_vfx(img, fx["vfx"], fx["color"])
    if not slow and fx.get("sheen"):
        draw_sheen(img, fx["edge"]["color"])
    if fx.get("edge"):
        draw_edge(img, fx["edge"]["color"], fx["edge"]["alpha"] * 0.9)
    draw_banner(img, sample_text, fx["edge"]["color"] if fx.get("edge") else defs["color"], (round(shift[0]), round(shift[1])))
    # Caption strip at the bottom, outside the action grid.
    cap = Image.new("RGBA", img.size, (0, 0, 0, 0))
    cd = ImageDraw.Draw(cap)
    cd.rectangle([0, (H - 26) * S, W * S, H * S], fill=(5, 20, 40, 230))
    if slow:
        cap_text = f"SLOW MODE  |  edge flash {fx['edge']['seconds']:.2f}s  |  no shake  |  no VFX  |  1 flash"
    else:
        shake = fx.get("shake")
        shake_text = f"shake {shake['degrees']:.1f} deg / {shake['seconds']:.2f}s  |  cap {data['shake']['maxDegrees']:.1f} deg, {data['shake']['maxDegreesPerSecond']:.1f} deg/s" if shake else "no shake"
        vfx = fx.get("vfx")
        vfx_text = f"vfx {vfx['name']}" if vfx else ("sheen card_shine" if fx.get("sheen") else "no VFX")
        cap_text = f"full  |  banner {fx['duration']:.1f}s  |  {shake_text}  |  {vfx_text}"
    cd.text((8 * S, (H - 22) * S), cap_text, font=font(10 * S), fill=rgb("#8eacd0"))
    img.alpha_composite(cap)
    return img.convert("RGB")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    data = load_data()
    samples = {
        "guardian_spots": "GUARDIAN SPOTTED",
        "chase_start": "CHASE! RUN HOME",
        "near_catch": "TOO CLOSE!",
        "caught_card": "CAUGHT! CARD LOST",
        "caught_pack": "CAUGHT! PACK RETURNED",
        "hatch_start": "HATCH STARTED · 30s",
        "hatch_lands": "HATCHED! · Lookism",
        "hatch_rare_lands": "MYTHIC HATCH! · Solo Leveling",
        "gate_open": "ZONE OPEN · Noblesse",
        "rebirth": "REBIRTH · x1.25",
        "pack_open": "LEGENDARY PACK!",
    }
    renders = []
    report = []
    for moment_id in data["order"]:
        img = render_moment(data, moment_id, samples[moment_id], slow=False)
        path = os.path.join(OUT_DIR, moment_id + ".png")
        img.save(path)
        renders.append(path)
        report.append(f"{moment_id}.png  banner='{samples[moment_id]}'  full={data['moments'][moment_id]['full']}")
    slow_img = render_moment(data, "hatch_rare_lands", "MYTHIC HATCH! · Solo Leveling", slow=True)
    slow_path = os.path.join(OUT_DIR, "slow_hatch_rare_lands.png")
    slow_img.save(slow_path)
    renders.append(slow_path)
    report.append("slow_hatch_rare_lands.png  SLOW MODE variant: edge pulse only, no shake, no VFX, no tint")

    # Contact sheet: 4 columns x 3 rows.
    cols = 4
    rows = math.ceil(len(renders) / cols)
    thumb_w, thumb_h = 390, 844
    sheet = Image.new("RGB", (cols * thumb_w, rows * thumb_h), (5, 20, 40))
    for i, path in enumerate(renders):
        im = Image.open(path).resize((thumb_w, thumb_h), Image.LANCZOS)
        sheet.paste(im, ((i % cols) * thumb_w, (i // cols) * thumb_h))
    sheet_path = os.path.join(OUT_DIR, "contact_sheet.png")
    sheet.save(sheet_path)

    lines = [
        f"FEEL RENDER: {len(renders)} moments + contact sheet, {W}x{H} @{S}x (Pillow)",
        f"Shake caps from FeelLogic: {data['shake']['maxDegrees']} deg / {data['shake']['maxSeconds']} s per event, {data['shake']['maxDegreesPerSecond']} deg per rolling second",
        "Note: still images show layout, colours, edge pulse, tint, banner and VFX. Camera shake and sound are not visible in a still; not tested in Roblox Studio.",
        "",
    ] + report + [f"contact_sheet.png  {cols}x{rows} tiles"]
    with open(REPORT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print(f"Rendered {len(renders)} images into {OUT_DIR}")


if __name__ == "__main__":
    main()
