#!/usr/bin/env python3
"""render_previews.py: VFX V81 contact sheets and peak stills.

Run from the repo root after `lune run vfxv81/export_previews.luau` (from devtools/):
    python3 devtools/vfxv81/render_previews.py

Reads devtools/vfxv81/out/vfx_v81_frames.json and the real vfxkit textures, then writes for
every stage 1, stage 2 and stage 3 effect:
  promo/vfx_v81/<id>_contact.png  - 4 frames in one row
  promo/vfx_v81/<id>_peak.png     - one still at the peak
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FRAMES = ROOT / "devtools" / "vfxv81" / "out" / "vfx_v81_frames.json"
TEXTURES = ROOT / "vfxkit" / "textures"
OUT = ROOT / "promo" / "vfx_v81"

CELL = 420
HEADER = 60
CAPTION = 34
SCALE = 46.0  # pixels per stud
GROUND_STUDS = -2.4

NAVY_TOP = (5, 20, 40)
NAVY_BOTTOM = (10, 25, 50)
TEXT_COLOR = (226, 240, 255)
DIM_COLOR = (143, 163, 191)
CYAN = (0, 212, 255)


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def load_texture(name):
    return Image.open(TEXTURES / f"{name}.png").convert("RGBA")


def background(w, h, tint):
    img = Image.new("RGBA", (w, h), NAVY_TOP + (255,))
    draw = ImageDraw.Draw(img)
    for y in range(h):
        k = y / max(1, h - 1)
        c = tuple(int(NAVY_TOP[i] + (NAVY_BOTTOM[i] - NAVY_TOP[i]) * k) for i in range(3))
        draw.line([(0, y), (w, y)], fill=c + (255,))
    # Soft radial glow in the effect colour.
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    r = int(min(w, h) * 0.42)
    cx, cy = w // 2, int(h * 0.46)
    for i in range(8, 0, -1):
        rr = int(r * i / 8)
        a = int(16 * (1 - i / 9))
        gd.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=(tint[0], tint[1], tint[2], a))
    img = Image.alpha_composite(img, glow)
    # Faint ground line at y = -2.4 studs (the unit, pack and guardian stand on it).
    draw = ImageDraw.Draw(img)
    gy = int(h * 0.5 - GROUND_STUDS * SCALE)
    gy = min(h - 20, max(20, gy))
    draw.line([(int(w * 0.08), gy), (int(w * 0.92), gy)], fill=(0, 212, 255, 46), width=2)
    return img


def tint_sprite(tex, rgb, alpha):
    if alpha <= 0.01:
        return None
    r, g, b = rgb
    solid = Image.new("RGBA", tex.size, (int(r), int(g), int(b), 255))
    out = Image.new("RGBA", tex.size, (0, 0, 0, 0))
    src_a = tex.getchannel("A")
    a_scaled = src_a.point(lambda v: int(v * max(0.0, min(1.0, alpha))))
    out.paste(solid, (0, 0), a_scaled)
    out.putalpha(a_scaled)
    return out


def draw_particles(canvas, effect_entry, frame, textures):
    w, h = canvas.size
    cx = w // 2
    ground_px = int(h * 0.5 - GROUND_STUDS * SCALE)
    tex = textures.get(effect_entry["texture"])
    if tex is None:
        return
    particles = frame.get("particles", [])
    # Draw larger particles first, brightest last.
    for p in sorted(particles, key=lambda q: -q["size"]):
        px = int(cx + p["x"] * SCALE)
        py = int(ground_px - p["y"] * SCALE)
        size_px = max(3, int(p["size"] * SCALE))
        sprite = tex.resize((size_px, size_px), Image.LANCZOS)
        sprite = tint_sprite(sprite, (p["r"], p["g"], p["b"]), p["alpha"])
        if sprite is None:
            continue
        if abs(p.get("rot", 0)) > 0.5:
            sprite = sprite.rotate(p["rot"], expand=True, resample=Image.BICUBIC)
        canvas.paste(sprite, (px - sprite.width // 2, py - sprite.height // 2), sprite)


def draw_card_face(canvas):
    w, h = canvas.size
    cw, ch = int(3.2 * SCALE), int(4.6 * SCALE)
    x0, y0 = (w - cw) // 2, (h - ch) // 2 - 6
    card = Image.new("RGBA", (cw, ch), (8, 26, 54, 255))
    d = ImageDraw.Draw(card)
    d.rounded_rectangle([0, 0, cw - 1, ch - 1], radius=14, outline=CYAN + (210,), width=3)
    d.rounded_rectangle([10, 10, cw - 11, ch - 11], radius=9, outline=(30, 144, 255, 120), width=2)
    canvas.alpha_composite(card, (x0, y0))
    return x0, y0, cw, ch


def draw_beam(canvas, effect_entry, frame, textures):
    beam = frame.get("beam")
    if not beam:
        return
    beam = dict(beam)
    beam["t"] = frame.get("t", 0.0)
    w, h = canvas.size
    cx = w // 2
    rgb = (beam["r"], beam["g"], beam["b"])
    if beam["kind"] == "ring":
        tex = textures["ripple_ring"]
        width_px = int(beam["width"] * SCALE * beam["scale"])
        if beam.get("fit"):
            width_px = min(width_px, int(w * 0.86))
        height_px = int(width_px * 0.36)
        sprite = tex.resize((max(8, width_px), max(8, height_px)), Image.LANCZOS)
        sprite = tint_sprite(sprite, rgb, beam["alpha"])
        if sprite is not None:
            ground_px = int(h * 0.5 - GROUND_STUDS * SCALE)
            canvas.paste(sprite, (cx - sprite.width // 2, ground_px - sprite.height // 2), sprite)
        return
    if beam["kind"] == "pillar":
        # Rebirth column: one vertical gate_flash sheet, fitted to the frame height, base on the ground.
        tex = textures["gate_flash"]
        k = 0.30
        height_px = int(beam["height"] * SCALE * k)
        width_studs = beam["width"] + (beam["widthEnd"] - beam["width"]) * min(1.0, beam["t"] / 1.2)
        width_px = max(8, int(width_studs * SCALE * k))
        sprite = tex.resize((width_px, max(8, height_px)), Image.LANCZOS)
        sprite = tint_sprite(sprite, rgb, beam["alpha"])
        if sprite is not None:
            ground_px = int(h * 0.5 + abs(GROUND_STUDS) * SCALE)
            ground_px = min(h - 18, max(20, ground_px))
            canvas.paste(sprite, (cx - sprite.width // 2, ground_px - sprite.height), sprite)
        return
    # Card sheen: wordless card face with one diagonal light streak sweeping across it.
    x0, y0, cw, ch = draw_card_face(canvas)
    tex = textures["card_shine"]
    sheen = tex.resize((cw, ch), Image.LANCZOS)
    sheen = tint_sprite(sheen, rgb, beam["alpha"])
    if sheen is None:
        return
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    layer.paste(sheen, (x0 + int(beam["offsetX"] * SCALE * 0.5), y0), sheen)
    canvas.alpha_composite(layer)


def draw_scene(canvas, effect_entry, frame, textures):
    if effect_entry["kind"] == "Beam":
        draw_beam(canvas, effect_entry, frame, textures)
    else:
        draw_particles(canvas, effect_entry, frame, textures)


def effect_title(entry):
    return f"{entry['id']}  -  stage {entry['stage']}  -  {entry['particleCount']} particles  -  {entry['texture']}"


def render_contact(entry, textures):
    w = CELL * 4
    h = CELL + HEADER + CAPTION
    if entry["kind"] == "Beam":
        beam = entry["peak"]["beam"]
        tint = (beam["r"], beam["g"], beam["b"])
    else:
        ps = entry["peak"]["particles"]
        mid = ps[len(ps) // 2] if ps else {"r": 0, "g": 212, "b": 255}
        tint = (mid["r"], mid["g"], mid["b"])
    sheet = background(w, h, tint)
    draw = ImageDraw.Draw(sheet)
    draw.text((18, 16), effect_title(entry), font=font(24), fill=TEXT_COLOR)
    draw.text(
        (18, 220),
        f"lifetime {entry['lifetimeMin']:.2f}-{entry['lifetimeMax']:.2f} s  |  host {entry['duration']:.2f} s  |  Slow Mode: off  |  1 part max",
        font=font(16),
        fill=DIM_COLOR,
    )
    for i, frame in enumerate(entry["frames"]):
        cell = background(CELL, CELL, tint)
        draw_scene(cell, entry, frame, textures)
        cd = ImageDraw.Draw(cell)
        cd.text((12, CELL - 26), f"frame {i + 1}  t = {frame['t']:.2f} s", font=font(16), fill=TEXT_COLOR)
        sheet.paste(cell, (i * CELL, HEADER))
        if i > 0:
            draw.line([(i * CELL, HEADER), (i * CELL, HEADER + CELL)], fill=(0, 212, 255, 90), width=2)
    draw.text(
        (18, HEADER + CELL + 8),
        "VFX V81 preview - deterministic 2D projection of the module settings (not an engine render)",
        font=font(15),
        fill=DIM_COLOR,
    )
    return sheet


def render_peak(entry, textures):
    size = 512
    frame = entry["peak"]
    if entry["kind"] == "Beam":
        beam = frame["beam"]
        tint = (beam["r"], beam["g"], beam["b"])
    else:
        ps = frame["particles"]
        mid = ps[len(ps) // 2] if ps else {"r": 0, "g": 212, "b": 255}
        tint = (mid["r"], mid["g"], mid["b"])
    img = background(size, size, tint)
    draw_scene(img, entry, frame, textures)
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, size - CAPTION, size, size], fill=(5, 20, 40, 235))
    draw.text(
        (12, size - CAPTION + 8),
        f"{entry['id']}  peak t = {frame['t']:.2f} s  -  {entry['particleCount']} particles",
        font=font(16),
        fill=TEXT_COLOR,
    )
    return img


def main():
    data = json.loads(FRAMES.read_text(encoding="utf-8"))
    OUT.mkdir(parents=True, exist_ok=True)
    textures = {}
    for entry in data["effects"]:
        name = entry["texture"]
        if name not in textures:
            textures[name] = load_texture(name)
    for entry in data["effects"]:
        contact = render_contact(entry, textures).convert("RGB")
        contact.save(OUT / f"{entry['id']}_contact.png", optimize=True)
        peak = render_peak(entry, textures).convert("RGB")
        peak.save(OUT / f"{entry['id']}_peak.png", optimize=True)
        print(f"wrote promo/vfx_v81/{entry['id']}_contact.png and _peak.png")


if __name__ == "__main__":
    main()
