#!/usr/bin/env python3
"""Build the Steal a Manhwa Pack VFX pack 2 textures.

Nine original, wordless RGBA PNG sprites for Roblox ParticleEmitters and Beams.
Every texture is power-of-two sized, at most 512 px, has a transparent border and
stays under 200 KB so phones can stream it quickly.

Usage (from the repo root):
  python3 vfxkit/build_vfx2.py            # build all nine PNGs + validate
  python3 vfxkit/build_vfx2.py --only verify
  python3 vfxkit/build_vfx2.py --only hatch_burst_2,coin_pop

Needs Pillow and NumPy. In this repo: devtools/.venv/bin/python vfxkit/build_vfx2.py
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT_DIR = HERE / "textures"
MAX_BYTES = 200 * 1024

# name -> (width, height, description)
SPECS: dict[str, tuple[int, int, str]] = {
    "hatch_burst_2": (512, 512, "Bigger, sharper six-spoke burst ring for a Legendary or Mythic hatch"),
    "card_shine": (256, 256, "Thin diagonal light streak that sweeps across a card face"),
    "coin_pop": (128, 128, "Small soft gold coin glint for income pickups"),
    "gate_flash": (256, 512, "Vertical cyan light curtain for a zone gate opening"),
    "shadow_smoke": (256, 256, "Soft dark smoke puff with a cyan rim light"),
    "spark_trail": (64, 64, "Small bright cyan-white spark for the sprint trail"),
    "zone_mote_warm": (32, 32, "Tiny warm gold drifting mote"),
    "zone_mote_cool": (32, 32, "Tiny cool cyan-blue drifting mote"),
    "ripple_ring": (512, 512, "Flat elliptical ground ripple ring for a landing or rebirth pulse"),
}

ORDER = list(SPECS.keys())

# Palette shared with GuiTheme and hatch/README.md.
WHITE = (244, 250, 255)
ICE = (207, 246, 255)
CYAN = (0, 212, 255)
BLUE = (30, 144, 255)
VIOLET = (157, 78, 221)
GOLD = (255, 182, 39)
LIGHT_GOLD = (255, 226, 138)
WARM_WHITE = (255, 248, 230)
AMBER = (255, 138, 31)


def rgb(value: tuple[int, int, int]) -> np.ndarray:
    return np.asarray(value, dtype=np.float32) / 255.0


def coords(w: int, h: int) -> tuple[np.ndarray, np.ndarray]:
    """Pixel centers mapped to [-1, 1]; x is right, y is down."""
    xs = (np.arange(w, dtype=np.float32) + 0.5) / w * 2.0 - 1.0
    ys = (np.arange(h, dtype=np.float32) + 0.5) / h * 2.0 - 1.0
    return np.meshgrid(xs, ys)


def smoothstep(e0: float, e1: float, value: np.ndarray | float) -> np.ndarray:
    t = np.clip((value - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def gauss(distance: np.ndarray | float, sigma: float) -> np.ndarray:
    return np.exp(-0.5 * (distance / sigma) ** 2)


def ray(along: np.ndarray, across: np.ndarray, length: float, width: float) -> np.ndarray:
    """A tapered light ray centered at 0. Width shrinks to a point at +/- length."""
    t = np.clip(np.abs(along) / length, 0.0, 1.0)
    w = width * (1.0 - t) ** 1.35 + 0.0028
    return np.exp(-((across / w) ** 2)) * (1.0 - smoothstep(0.84, 1.0, t))


def fbm(x: np.ndarray, y: np.ndarray, seed: float = 0.0) -> np.ndarray:
    """Cheap deterministic 2D turbulence in roughly [-1, 1] (no random state)."""
    total = np.zeros_like(x, dtype=np.float32)
    amp = 0.55
    freq = 2.1
    for i in range(4):
        phase = seed + i * 1.731
        total += amp * np.sin((x * math.cos(phase) + y * math.sin(phase)) * freq + i * 2.17)
        total += amp * np.cos((x * math.cos(phase + 0.9) - y * math.sin(phase + 0.9)) * (freq * 1.13) - i)
        amp *= 0.55
        freq *= 1.9
    return total / 1.6


class Canvas:
    """Straight-alpha float canvas composited back-to-front with 'over'."""

    def __init__(self, w: int, h: int):
        self.w = w
        self.h = h
        self.rgb = np.zeros((h, w, 3), dtype=np.float32)
        self.a = np.zeros((h, w), dtype=np.float32)

    def add(self, alpha: np.ndarray | float, color: tuple[int, int, int] | np.ndarray) -> None:
        a = np.clip(np.broadcast_to(np.asarray(alpha, dtype=np.float32), (self.h, self.w)), 0.0, 1.0)
        col = rgb(color) if isinstance(color, tuple) else np.asarray(color, dtype=np.float32)
        if col.ndim == 1:
            col = col[None, None, :]
        out_a = a + self.a * (1.0 - a)
        safe = np.maximum(out_a, 1e-6)
        self.rgb = (col * a[..., None] + self.rgb * (self.a * (1.0 - a))[..., None]) / safe[..., None]
        self.a = out_a

    def mask(self, amount: np.ndarray) -> None:
        self.a = np.clip(self.a * amount, 0.0, 1.0)

    def save(self, path: Path) -> int:
        a = np.clip(self.a, 0.0, 1.0)
        a[0, :] = 0.0
        a[-1, :] = 0.0
        a[:, 0] = 0.0
        a[:, -1] = 0.0
        a8 = np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8)
        rgb8 = np.clip(self.rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)
        rgba = np.dstack([rgb8, a8])
        # Zero RGB under fully transparent pixels so PNG compression stays small.
        rgba[a8 <= 2, :3] = 0
        rgba[a8 <= 2, 3] = 0
        img = Image.fromarray(rgba, "RGBA")
        img.save(path, "PNG", optimize=True)
        return path.stat().st_size


# --------------------------------------------------------------------------- textures


def build_hatch_burst_2() -> Canvas:
    w, h = SPECS["hatch_burst_2"][:2]
    x, y = coords(w, h)
    r = np.hypot(x, y)
    theta = np.arctan2(y, x)
    c = Canvas(w, h)

    # Wide halo behind the ring, then the crisp main ring (white core, cyan fringe).
    c.add(0.22 * gauss(r - 0.565, 0.16), BLUE)
    c.add(0.34 * gauss(r - 0.565, 0.075), CYAN)
    c.add(0.80 * gauss(r - 0.565, 0.030), CYAN)
    c.add(1.00 * gauss(r - 0.565, 0.0115), WHITE)

    # Secondary inner ring.
    c.add(0.40 * gauss(r - 0.40, 0.012), BLUE)
    c.add(0.55 * gauss(r - 0.40, 0.0075), CYAN)
    c.add(0.75 * gauss(r - 0.40, 0.0038), ICE)

    # Broken arcs between the spokes: keeps the hexagon rhythm without closing it.
    between = smoothstep(0.15, 0.85, -np.cos(6.0 * theta))
    c.add(0.62 * gauss(r - 0.725, 0.010) * between, CYAN)
    c.add(0.75 * gauss(r - 0.725, 0.0042) * between, WHITE)
    c.add(0.30 * gauss(r - 0.845, 0.007) * between, BLUE)
    c.add(0.35 * gauss(r - 0.845, 0.003) * between, CYAN)

    # Six main spokes: point-up hexagon layout (30, 90, 150, 210, 270, 330 deg).
    for k in range(6):
        ang = math.radians(30.0 + 60.0 * k)
        ca, sa = math.cos(ang), math.sin(ang)
        along = x * ca + y * sa
        perp = np.abs(-x * sa + y * ca)
        t = np.clip((along - 0.18) / (0.92 - 0.18), 0.0, 1.0)
        width = 0.024 * (1.0 - t) ** 1.15 + 0.0035
        inside = smoothstep(-0.02, 0.06, along - 0.18) * (1.0 - smoothstep(0.84, 0.99, t))
        core = (1.0 - smoothstep(width * 0.45, width, perp)) * inside
        glow = gauss(perp, 0.050) * inside
        c.add(0.62 * glow, CYAN)
        c.add(np.clip(core, 0.0, 1.0), WHITE)

        # Thin secondary spoke at +30 deg, short and bright.
        ang2 = ang + math.radians(30.0)
        cb, sb = math.cos(ang2), math.sin(ang2)
        along2 = x * cb + y * sb
        perp2 = np.abs(-x * sb + y * cb)
        t2 = np.clip((along2 - 0.60) / (0.815 - 0.60), 0.0, 1.0)
        width2 = 0.010 * (1.0 - t2) + 0.0025
        inside2 = smoothstep(0.0, 0.12, t2) * (1.0 - smoothstep(0.80, 1.0, t2))
        c.add(0.55 * gauss(perp2, 0.022) * inside2, CYAN)
        c.add((1.0 - smoothstep(width2 * 0.4, width2, perp2)) * inside2 * 0.9, ICE)

        # Diamond node on the ring at each spoke root.
        u = np.abs(x * ca + y * sa - 0.565) + np.abs(-x * sa + y * ca)
        c.add(0.55 * gauss(u, 0.085), CYAN)
        c.add(0.95 * (1.0 - smoothstep(0.040, 0.060, u)), WHITE)
        # Small round node on the inner ring.
        nx, ny = 0.40 * ca, 0.40 * sa
        dnode = np.hypot(x - nx, y - ny)
        c.add(0.85 * gauss(dnode, 0.028), ICE)
        c.add(0.90 * (1.0 - smoothstep(0.012, 0.022, dnode)), WHITE)

    # Spark motes near the spoke tips and in the gaps.
    sparks = [
        (0.80, math.radians(30), 0.018, 0.9),
        (0.86, math.radians(90), 0.014, 0.8),
        (0.86, math.radians(150), 0.016, 0.85),
        (0.80, math.radians(210), 0.013, 0.75),
        (0.86, math.radians(270), 0.015, 0.8),
        (0.86, math.radians(330), 0.012, 0.7),
        (0.70, math.radians(0), 0.020, 0.8),
        (0.76, math.radians(60), 0.013, 0.7),
        (0.72, math.radians(120), 0.017, 0.75),
        (0.76, math.radians(180), 0.012, 0.65),
        (0.70, math.radians(240), 0.016, 0.7),
        (0.76, math.radians(300), 0.013, 0.7),
        (0.29, math.radians(60), 0.014, 0.65),
        (0.29, math.radians(180), 0.012, 0.6),
        (0.29, math.radians(300), 0.014, 0.65),
    ]
    for radius, ang, size, strength in sparks:
        sx, sy = radius * math.cos(ang), radius * math.sin(ang)
        d = np.hypot(x - sx, y - sy)
        c.add(0.55 * strength * gauss(d, size * 2.6), CYAN)
        c.add(0.95 * strength * gauss(d, size), WHITE)

    c.mask(1.0 - smoothstep(0.92, 0.995, r))
    return c


def build_card_shine() -> Canvas:
    w, h = SPECS["card_shine"][:2]
    x, y = coords(w, h)
    c = Canvas(w, h)
    ang = math.radians(62.0)  # steep diagonal, like a card sleeve catching light
    ca, sa = math.cos(ang), math.sin(ang)
    u = x * ca + y * sa
    v = -x * sa + y * ca
    env = np.exp(-((u / 0.64) ** 4)) * (1.0 - smoothstep(0.84, 0.95, np.abs(u)))

    # Wide cyan haze, main streak, white-hot core.
    c.add(0.26 * gauss(v, 0.11) * env, BLUE)
    c.add(0.55 * gauss(v, 0.055) * env, CYAN)
    c.add(0.95 * gauss(v, 0.020) * env, ICE)
    c.add(1.00 * gauss(v, 0.0075) * env, WHITE)

    # Faint echo line running parallel to the streak.
    v2 = v - 0.125
    env2 = np.exp(-((u + 0.05) / 0.50) ** 4) * (1.0 - smoothstep(0.74, 0.88, np.abs(u)))
    c.add(0.45 * gauss(v2, 0.010) * env2, CYAN)
    c.add(0.55 * gauss(v2, 0.0038) * env2, WHITE)

    # Small glint star riding the streak.
    gx = 0.10 * ca
    gy = 0.10 * sa
    su = np.abs((x - gx) * ca + (y - gy) * sa)
    sv = np.abs(-(x - gx) * sa + (y - gy) * ca)
    star = np.maximum(
        np.exp(-((su / 0.15) ** 2)) * np.exp(-((sv / 0.0055) ** 2)),
        np.exp(-((sv / 0.095) ** 2)) * np.exp(-((su / 0.0055) ** 2)),
    )
    c.add(0.45 * gauss(np.hypot(x - gx, y - gy), 0.055), CYAN)
    c.add(0.95 * np.clip(star, 0.0, 1.0), WHITE)
    c.add(0.95 * gauss(np.hypot(x - gx, y - gy), 0.022), WHITE)

    c.mask(1.0 - smoothstep(0.86, 0.985, np.maximum(np.abs(x), np.abs(y))))
    return c


def build_coin_pop() -> Canvas:
    w, h = SPECS["coin_pop"][:2]
    x, y = coords(w, h)
    r = np.hypot(x, y)
    theta = np.arctan2(y, x)
    c = Canvas(w, h)

    # Soft warm bloom.
    c.add(0.34 * gauss(r, 0.44), AMBER)
    c.add(0.62 * gauss(r, 0.27), GOLD)
    c.add(0.55 * gauss(r, 0.15), LIGHT_GOLD)

    # Partial coin-edge glint arcs (three bright arcs on a thin ring).
    arcs = 0.22 + 0.78 * smoothstep(-0.15, 0.75, np.sin(3.0 * theta + 0.7))
    c.add(0.80 * gauss(r - 0.54, 0.030) * arcs, GOLD)
    c.add(0.85 * gauss(r - 0.54, 0.012) * arcs, WARM_WHITE)

    # Four-point glint star plus two short diagonal rays.
    u45 = (x + y) / math.sqrt(2.0)
    v45 = (x - y) / math.sqrt(2.0)
    star = np.maximum(ray(x, y, 0.86, 0.050), ray(y, x, 0.86, 0.050))
    diag = 0.55 * np.maximum(ray(u45, v45, 0.52, 0.032), ray(v45, u45, 0.52, 0.032))
    c.add(0.90 * np.clip(star, 0.0, 1.0), LIGHT_GOLD)
    c.add(np.clip(0.70 * star + diag, 0.0, 1.0), WARM_WHITE)
    c.add(1.00 * gauss(r, 0.085), WARM_WHITE)
    c.add(0.95 * np.maximum(ray(x, y, 0.70, 0.020), ray(y, x, 0.70, 0.020)), WARM_WHITE)

    c.mask(1.0 - smoothstep(0.86, 0.985, np.maximum(np.abs(x), np.abs(y))))
    return c


def build_gate_flash() -> Canvas:
    w, h = SPECS["gate_flash"][:2]
    x, y = coords(w, h)
    c = Canvas(w, h)

    bottom = 0.685

    # Broad cyan veil rising from the threshold.
    veil_env = smoothstep(-0.92, -0.20, y) * (1.0 - smoothstep(0.70, 0.88, y))
    c.add(0.30 * gauss(x, 0.42) * veil_env, BLUE)
    c.add(0.26 * gauss(x, 0.24) * veil_env, CYAN)

    # Curtain columns: center column is tallest and brightest, edge columns short.
    columns = [
        (-0.62, 0.010, -0.10, 0.72),
        (-0.38, 0.014, -0.44, 0.86),
        (-0.15, 0.020, -0.78, 1.00),
        (0.13, 0.024, -0.86, 1.00),
        (0.36, 0.014, -0.48, 0.88),
        (0.60, 0.010, -0.12, 0.72),
    ]
    for cx, width, top, strength in columns:
        env = smoothstep(top - 0.20, top + 0.22, y) * (1.0 - smoothstep(bottom - 0.02, bottom + 0.16, y))
        d = np.abs(x - cx)
        glow = gauss(d, width * 5.0)
        core = 1.0 - smoothstep(width * 0.30, width, d)
        # Each column narrows a little as it rises.
        rise = 0.55 + 0.45 * smoothstep(top, bottom, y)
        c.add(0.46 * strength * glow * env * rise, CYAN)
        c.add(0.72 * strength * core * env * rise, ICE)
        c.add(0.88 * strength * (1.0 - smoothstep(width * 0.10, width * 0.52, d)) * env * rise, WHITE)
        # Bright bead near the base of each column.
        dbead = np.hypot(x - cx, y - (bottom - 0.06))
        c.add(0.75 * strength * gauss(dbead, 0.035), ICE)

    # Horizontal shimmer bands across the curtain.
    for band_y, band_alpha in ((-0.52, 0.16), (-0.20, 0.22), (0.14, 0.26), (0.42, 0.30)):
        env = 1.0 - smoothstep(0.74, 0.94, y)
        band = gauss(y - band_y, 0.013) * gauss(x, 0.52) * env
        c.add(band_alpha * band, ICE)
        c.add(band_alpha * 0.45 * gauss(y - band_y, 0.035) * gauss(x, 0.40) * env, CYAN)

    # Ground threshold: bright line with a soft elliptical bloom.
    c.add(0.55 * gauss(y - (bottom + 0.035), 0.070) * gauss(x, 0.52), BLUE)
    c.add(0.60 * gauss(y - (bottom + 0.015), 0.036) * gauss(x, 0.40), CYAN)
    line_env = smoothstep(0.80, 0.50, np.abs(x))
    c.add(0.90 * gauss(y - bottom, 0.012) * line_env, ICE)
    c.add(1.00 * gauss(y - bottom, 0.0055) * line_env, WHITE)

    # Small rising sparkles in the curtain.
    sparkles = [
        (-0.50, 0.30, 0.016, 0.75), (-0.26, -0.34, 0.014, 0.70), (0.02, -0.62, 0.018, 0.80),
        (0.04, -0.05, 0.013, 0.65), (0.24, 0.22, 0.016, 0.75), (0.48, -0.18, 0.013, 0.65),
        (0.30, -0.64, 0.012, 0.6), (-0.40, -0.02, 0.011, 0.55),
    ]
    for sx, sy, size, strength in sparkles:
        d = np.hypot(x - sx, y - sy)
        c.add(0.50 * strength * gauss(d, size * 2.8), CYAN)
        c.add(0.95 * strength * gauss(d, size), WHITE)

    c.mask(
        (1.0 - smoothstep(0.86, 0.99, np.abs(x)))
        * smoothstep(-1.0, -0.90, y)
        * (1.0 - smoothstep(0.86, 0.985, y))
    )
    return c


def build_shadow_smoke() -> Canvas:
    w, h = SPECS["shadow_smoke"][:2]
    x, y = coords(w, h)
    c = Canvas(w, h)

    blobs = [
        (0.02, -0.06, 0.38, 0.94),
        (-0.24, 0.10, 0.33, 0.88),
        (0.23, 0.11, 0.34, 0.88),
        (-0.05, 0.29, 0.27, 0.74),
        (0.37, -0.05, 0.25, 0.72),
        (-0.39, -0.09, 0.24, 0.70),
        (0.08, -0.35, 0.25, 0.68),
        (-0.20, -0.30, 0.21, 0.62),
        (0.29, 0.29, 0.20, 0.55),
        (-0.29, 0.25, 0.20, 0.55),
    ]

    def density(px: np.ndarray, py: np.ndarray, wobble: bool = True) -> np.ndarray:
        dens = np.zeros_like(px, dtype=np.float32)
        turb = fbm(px * 1.7, py * 1.7, seed=0.4) if wobble else 0.0
        for bx, by, rad, strength in blobs:
            dx = px - bx
            dy = py - by
            angle = np.arctan2(dy, dx)
            lump = 1.0 + 0.14 * np.sin(angle * 3.0 + (bx + by) * 9.0) + 0.08 * np.sin(angle * 5.0 - bx * 14.0)
            d = np.hypot(dx, dy) / (rad * lump) * (1.0 + 0.10 * turb)
            b = (1.0 - smoothstep(0.50, 1.02, d)) * strength
            dens = 1.0 - (1.0 - dens) * (1.0 - b)
        return dens

    dens = density(x, y)
    # Cyan rim glow peeking out on the upper-left (light from the top-left).
    dens_up = density(x + 0.055, y + 0.065, wobble=True)
    glow_side = smoothstep(0.02, 0.55, dens_up) * (0.35 + 0.65 * smoothstep(0.25, -0.55, x + y))
    c.add(0.52 * glow_side * (1.0 - 0.55 * dens), CYAN)
    halo_src = np.clip(density(x + 0.10, y + 0.11) * 1.8, 0.0, 1.0)
    c.add(0.26 * halo_src * (1.0 - dens), BLUE)

    # Dark smoke body with soft inner shade variation.
    shade = 0.5 + 0.5 * fbm(x * 2.3, y * 2.3, seed=1.9)
    dark_a = rgb((8, 12, 26))
    dark_b = rgb((27, 42, 74))
    body_col = dark_a[None, None, :] + (dark_b - dark_a)[None, None, :] * np.clip(shade * 0.85 + 0.1, 0.0, 1.0)[..., None]
    body_alpha = np.clip(dens * 0.90, 0.0, 0.88)
    c.add(body_alpha, body_col)

    # Cyan rim light on the lit edges of the puffs.
    gy, gx = np.gradient(dens)
    scale = w / 2.0
    gx = gx * scale
    gy = gy * scale
    glen = np.hypot(gx, gy) + 1e-6
    # Outward normal is -grad; light comes from the top-left: (-0.55, -0.80).
    lit = np.clip((-(gx * -0.55 + gy * -0.80)) / glen, 0.0, 1.0)
    # Wait: dot(outward normal, light dir) = dot(-grad, (-0.55, -0.80)) / |grad|.
    outward = (-gx / glen, -gy / glen)
    lit = np.clip(outward[0] * -0.55 + outward[1] * -0.80, 0.0, 1.0)
    rim = np.clip(glen * 0.42, 0.0, 1.0) * lit * smoothstep(0.02, 0.30, dens)
    rim_col = rgb((4, 150, 210))[None, None, :] + (rgb(CYAN) - rgb((4, 150, 210)))[None, None, :] * np.clip(
        rim * 1.3, 0.0, 1.0
    )[..., None]
    c.add(np.clip(rim * 0.85, 0.0, 0.85), rim_col)
    c.add(np.clip((rim - 0.55) * 1.6, 0.0, 0.75), ICE)

    # Thin wisps curling off the top-left edge.
    wisp_a = smoothstep(0.45, 0.85, dens_up) * smoothstep(0.1, 0.55, -x - y) * (1.0 - dens)
    c.add(0.40 * wisp_a, CYAN)
    c.add(0.22 * smoothstep(0.62, 0.92, dens_up) * (1.0 - dens) * smoothstep(0.0, 0.5, -x - y), ICE)

    c.mask(1.0 - smoothstep(0.88, 0.995, np.maximum(np.abs(x), np.abs(y))))
    return c


def build_spark_trail() -> Canvas:
    w, h = SPECS["spark_trail"][:2]
    x, y = coords(w, h)
    r = np.hypot(x, y)
    c = Canvas(w, h)
    u45 = (x + y) / math.sqrt(2.0)
    v45 = (x - y) / math.sqrt(2.0)

    c.add(0.30 * gauss(r, 0.44), BLUE)
    c.add(0.62 * gauss(r, 0.25), CYAN)
    c.add(0.85 * gauss(r, 0.115), ICE)

    star = np.maximum(ray(x, y, 0.88, 0.052), ray(y, x, 0.88, 0.052))
    diag = 0.50 * np.maximum(ray(u45, v45, 0.52, 0.034), ray(v45, u45, 0.52, 0.034))
    c.add(0.85 * np.clip(star, 0.0, 1.0), ICE)
    c.add(0.75 * np.clip(diag, 0.0, 1.0), CYAN)
    core = np.maximum(ray(x, y, 0.80, 0.026), ray(y, x, 0.80, 0.026))
    c.add(np.clip(core, 0.0, 1.0), WHITE)
    c.add(gauss(r, 0.070), WHITE)

    c.mask(1.0 - smoothstep(0.90, 0.995, np.maximum(np.abs(x), np.abs(y))))
    return c


def build_zone_mote(warm: bool) -> Canvas:
    name = "zone_mote_warm" if warm else "zone_mote_cool"
    w, h = SPECS[name][:2]
    x, y = coords(w, h)
    r = np.hypot(x, y)
    c = Canvas(w, h)
    if warm:
        c.add(0.36 * gauss(r, 0.45), AMBER)
        c.add(0.78 * gauss(r, 0.26), GOLD)
        c.add(1.00 * gauss(r, 0.115), WARM_WHITE)
        c.add(0.55 * gauss(r, 0.060), WARM_WHITE)
    else:
        c.add(0.38 * gauss(r, 0.44), BLUE)
        c.add(0.78 * gauss(r, 0.25), CYAN)
        c.add(1.00 * gauss(r, 0.110), ICE)
        c.add(0.60 * gauss(r, 0.058), WHITE)
    c.mask(1.0 - smoothstep(0.84, 0.985, np.maximum(np.abs(x), np.abs(y))))
    return c


def build_ripple_ring() -> Canvas:
    w, h = SPECS["ripple_ring"][:2]
    x, y = coords(w, h)
    aspect = 0.60
    ry = y / aspect
    re = np.hypot(x, ry)
    theta = np.arctan2(ry, x)
    c = Canvas(w, h)

    # Faint blue energy pooled inside the rings.
    c.add(0.20 * gauss(re - 0.30, 0.30) * (1.0 - smoothstep(0.90, 1.10, re)), BLUE)
    c.add(0.12 * gauss(re - 0.55, 0.20) * (1.0 - smoothstep(0.85, 1.05, re)), CYAN)

    # Outer ripple ring with a gentle 7-lobe brightness variation.
    lobes = 0.80 + 0.20 * np.cos(7.0 * theta + 0.4) ** 2
    c.add(0.30 * gauss(re - 0.82, 0.065) * lobes, BLUE)
    c.add(0.70 * gauss(re - 0.82, 0.030) * lobes, CYAN)
    c.add(0.90 * gauss(re - 0.82, 0.017) * lobes, ICE)
    c.add(1.00 * gauss(re - 0.82, 0.0075) * lobes, WHITE)

    # Middle ring.
    lobes2 = 0.72 + 0.28 * np.cos(5.0 * theta - 0.9) ** 2
    c.add(0.30 * gauss(re - 0.60, 0.040) * lobes2, BLUE)
    c.add(0.62 * gauss(re - 0.60, 0.018) * lobes2, CYAN)
    c.add(0.82 * gauss(re - 0.60, 0.0085) * lobes2, ICE)

    # Inner rings, thinner and dimmer.
    c.add(0.46 * gauss(re - 0.39, 0.022), CYAN)
    c.add(0.70 * gauss(re - 0.39, 0.0080), ICE)
    c.add(0.34 * gauss(re - 0.20, 0.015), CYAN)
    c.add(0.46 * gauss(re - 0.20, 0.0060), ICE)

    # Four bright glints riding the outer ring.
    for ang in (0.38, math.pi / 2 + 0.22, math.pi + 0.38, 3 * math.pi / 2 + 0.22):
        gx, gy = 0.82 * math.cos(ang), 0.82 * aspect * math.sin(ang)
        d = np.hypot(x - gx, y - gy)
        c.add(0.65 * gauss(d, 0.055), CYAN)
        c.add(0.95 * gauss(d, 0.024), WHITE)

    c.mask(
        (1.0 - smoothstep(0.90, 0.995, np.abs(x)))
        * (1.0 - smoothstep(0.84, 0.995, np.abs(y)))
        * (1.0 - smoothstep(0.95, 1.03, re))
    )
    return c


BUILDERS = {
    "hatch_burst_2": build_hatch_burst_2,
    "card_shine": build_card_shine,
    "coin_pop": build_coin_pop,
    "gate_flash": build_gate_flash,
    "shadow_smoke": build_shadow_smoke,
    "spark_trail": build_spark_trail,
    "zone_mote_warm": lambda: build_zone_mote(True),
    "zone_mote_cool": lambda: build_zone_mote(False),
    "ripple_ring": build_ripple_ring,
}


# --------------------------------------------------------------------------- validation


def is_power_of_two(value: int) -> bool:
    return value > 0 and (value & (value - 1)) == 0


def validate_texture(name: str) -> list[str]:
    w, h, _ = SPECS[name]
    path = OUT_DIR / f"{name}.png"
    issues: list[str] = []
    if not path.is_file():
        return [f"{name}.png: missing"]
    size = path.stat().st_size
    if size >= MAX_BYTES:
        issues.append(f"{name}.png: {size} bytes is not under {MAX_BYTES}")
    with Image.open(path) as img:
        if img.format != "PNG":
            issues.append(f"{name}.png: format {img.format}, expected PNG")
        if img.mode != "RGBA":
            issues.append(f"{name}.png: mode {img.mode}, expected RGBA")
            return issues
        if img.size != (w, h):
            issues.append(f"{name}.png: size {img.size[0]}x{img.size[1]}, expected {w}x{h}")
        if not (is_power_of_two(img.size[0]) and is_power_of_two(img.size[1])):
            issues.append(f"{name}.png: size {img.size[0]}x{img.size[1]} is not power-of-two")
        if max(img.size) > 512:
            issues.append(f"{name}.png: {max(img.size)} px is over the 512 px cap")
        arr = np.asarray(img)
        alpha = arr[..., 3]
        if alpha.max() == 0:
            issues.append(f"{name}.png: fully transparent")
        if alpha.min() != 0:
            issues.append(f"{name}.png: has no transparent pixels")
        border = np.concatenate([alpha[0, :], alpha[-1, :], alpha[:, 0], alpha[:, -1]])
        if border.max() != 0:
            issues.append(f"{name}.png: border is not fully transparent (max {int(border.max())})")
        visible = int((alpha > 8).sum())
        if visible < 40:
            issues.append(f"{name}.png: only {visible} visible pixels")
    return issues


def run_verify(selected: list[str]) -> bool:
    print(f"{'file':<18} {'size':>10} {'bytes':>8} {'alpha0%':>8} {'peak':>5}  status")
    ok = True
    for name in selected:
        w, h, _ = SPECS[name]
        path = OUT_DIR / f"{name}.png"
        issues = validate_texture(name)
        if not path.is_file():
            print(f"{name + '.png':<18} {'-':>10} {'-':>8} {'-':>8} {'-':>5}  FAIL: missing")
            ok = False
            continue
        with Image.open(path) as img:
            alpha = np.asarray(img)[..., 3]
            zero_pct = 100.0 * float((alpha == 0).sum()) / float(alpha.size)
            peak = int(alpha.max())
        status = "ok" if not issues else "FAIL: " + "; ".join(issues)
        print(f"{name + '.png':<18} {f'{w}x{h}':>10} {path.stat().st_size:>8} {zero_pct:>7.1f}% {peak:>5}  {status}")
        if issues:
            for line in issues:
                print(f"  - {line}")
            ok = False
    return ok


def main() -> int:
    parser = argparse.ArgumentParser(description="Build the VFX pack 2 textures.")
    parser.add_argument("--only", default="", help="'verify' or a comma list of texture names")
    parser.add_argument("--verify-only", action="store_true", help="Only validate existing PNGs")
    args = parser.parse_args()

    only = [part.strip() for part in args.only.split(",") if part.strip()]
    selected = ORDER if not only else only
    for name in selected:
        if name != "verify" and name not in SPECS:
            parser.error(f"unknown texture {name!r} (choose from {', '.join(ORDER)})")

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    build_names = [] if args.verify_only or only == ["verify"] else [n for n in selected if n != "verify"]
    for name in build_names:
        canvas = BUILDERS[name]()
        size = canvas.save(OUT_DIR / f"{name}.png")
        print(f"built {name}.png ({SPECS[name][0]}x{SPECS[name][1]}, {size} bytes)")

    check_names = ORDER if (not only or only == ["verify"]) else [n for n in selected if n != "verify"]
    ok = run_verify(check_names if only != ["verify"] or not build_names else ORDER)
    if not ok:
        print("VERIFY: FAIL")
        return 1
    print(f"VERIFY: PASS ({len(check_names) if check_names else len(ORDER)} textures checked)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
