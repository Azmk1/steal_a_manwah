#!/usr/bin/env python3
"""render_terrain.py: Terrain Ground Pass (0.78.0) promo renders.

Reads an applied-place part dump (terrain_v78/export_render_dump.luau) plus terrain_spec.json and
the generated textures in terrain_v78/textures/, then draws in software (Pillow + numpy):

  promo/terrain_v78/top_down_full_layout.png   full layout seen from above (safe zone, 5 plots, p1..p6)
  promo/terrain_v78/zone_p1.png .. zone_p6.png ground-level shot inside every zone (1280x720)
  promo/terrain_v78/contact_sheet.png          all shots + map key, 640x360 tiles
  promo/terrain_v78/contact_sheet_640x360.png  2 x 3 grid, every tile at 640x360
  promo/terrain_v78/contact_sheet_844x390.png  phone landscape sheet, tiles at 844x390
  promo/terrain_v78/contact_sheet_390x844.png  phone portrait feed, tiles at 390 wide

The renders show the real placed parts and the real uploaded PNG textures (tinted the way the
engine tints them with Texture.Color3), with a simple sun + Neon bloom look. They are
illustrative software renders, not Roblox engine screenshots.

Usage (from the repo root):
  lune run terrain_v78/export_render_dump.luau Place1.rbxl terrain_v78/render_dump.json
  python3 terrain_v78/render_terrain.py
  python3 terrain_v78/render_terrain.py --dump ../scratch/render_dump.json --only topdown
"""

from __future__ import annotations

import argparse
import json
import math
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
TEX_DIR = HERE / "textures"
OUT_DIR = REPO / "promo" / "terrain_v78"
FONT_DIR = REPO / "promo" / "trailer" / "fonts"

BG = (6, 15, 32)
PANEL = (11, 29, 58)
PANEL_EDGE = (26, 56, 104)
CYAN = (0, 212, 255)
WHITE = (242, 247, 255)
SLATE = (147, 164, 196)
FOG = np.array([0.035, 0.070, 0.135], np.float32)

ALPHA_TEX = {"drain_grate", "puddle", "manhole_cover"}


def hexc(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def hexf(h: str) -> np.ndarray:
    return np.array(hexc(h), np.float32) / 255.0


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.load_default(size) if not (FONT_DIR / name).is_file() else ImageFont.truetype(str(FONT_DIR / name), size)


class TexLib:
    def __init__(self, spec: dict):
        self.meta = spec["textures"]
        self.cache: dict[str, np.ndarray] = {}
        self.files = {k: TEX_DIR / v["file"] for k, v in self.meta.items()}

    def img(self, key: str) -> np.ndarray:
        if key not in self.cache:
            im = Image.open(self.files[key]).convert("RGBA")
            self.cache[key] = np.asarray(im, np.float32) / 255.0
        return self.cache[key]

    def tinted(self, key: str) -> bool:
        return bool(self.meta.get(key, {}).get("tinted"))


class Part:
    __slots__ = ("name", "parent", "shape", "pos", "R", "size", "col", "mat", "t", "tx", "terrain", "zone", "top")

    def __init__(self, d: dict):
        self.name = d["n"]
        self.parent = d["p"]
        self.shape = d.get("sh", "Block")
        self.pos = np.array(d["pos"], np.float32)
        self.R = np.array(d["rm"], np.float32).reshape(3, 3)
        self.size = np.array(d["sz"], np.float32)
        self.col = np.array(d["col"], np.float32)
        self.mat = d["m"]
        self.t = float(d.get("t", 0.0))
        self.tx = d.get("tx")
        self.terrain = self.parent.startswith("MapAdditions.Terrain")
        self.zone = ""
        if self.terrain:
            self.zone = self.parent.split(".")[-1].replace("Zone_", "")
        self.top = float(self.pos[1] + abs(self.R[1, 1]) * self.size[1] * 0.5 + abs(self.R[1, 0]) * self.size[0] * 0.5 + abs(self.R[1, 2]) * self.size[2] * 0.5)

    @property
    def neon(self) -> bool:
        return self.mat == "Neon"

    @property
    def is_decal(self) -> bool:
        return self.t >= 0.99 and self.tx is not None

    @property
    def invisible(self) -> bool:
        return self.t >= 0.99 and self.tx is None

    @property
    def alpha_pass(self) -> bool:
        if self.is_decal:
            return True
        if self.t > 0.01:
            return True
        if self.tx is not None and (self.tx.get("k") in ALPHA_TEX or self.tx.get("k") == ""):
            return True
        return False


def make_faces(part: Part):
    """Return list of (quad_world (4,3), uv4 (4,2), normal (3,), is_top, is_decal)."""
    hx, hy, hz = part.size * 0.5
    sx, sy, sz = part.size
    out = []
    if part.shape in ("Ball", "Cylinder"):
        if part.shape == "Ball":
            rad = float(min(part.size) * 0.5)
            nl, nlat = 10, 6
            def pt(a, b):
                th = a / nl * math.tau
                ph = (b / nlat - 0.5) * math.pi
                return np.array([math.cos(ph) * math.cos(th) * rad, math.sin(ph) * rad, math.cos(ph) * math.sin(th) * rad], np.float32)
            for b in range(nlat):
                for a in range(nl):
                    q = [part.pos + part.R @ pt(a, b), part.pos + part.R @ pt(a + 1, b), part.pos + part.R @ pt(a + 1, b + 1), part.pos + part.R @ pt(a, b + 1)]
                    q = [np.array(q[0]), np.array(q[1]), np.array(q[2]), np.array(q[3])]
                    c = (q[0] + q[1] + q[2] + q[3]) / 4
                    n = c - part.pos
                    ln = float(np.linalg.norm(n))
                    if ln < 1e-6:
                        continue
                    out.append((np.stack(q), np.zeros((4, 2), np.float32), n / ln, False, False))
            return out
        # Cylinder: local X axis, flat colour, 12 sides
        rad = float(min(sy, sz) * 0.5)
        ns = 12
        def cp(a, side):
            th = a / ns * math.tau
            return np.array([side * hx, math.cos(th) * rad, math.sin(th) * rad], np.float32)
        for a in range(ns):
            q = [part.pos + part.R @ cp(a, -1), part.pos + part.R @ cp(a + 1, -1), part.pos + part.R @ cp(a + 1, 1), part.pos + part.R @ cp(a, 1)]
            th = (a + 0.5) / ns * math.tau
            nl = np.array([0.0, math.cos(th), math.sin(th)], np.float32)
            out.append((np.stack(q), np.zeros((4, 2), np.float32), part.R @ nl, False, False))
        for side in (-1, 1):
            cx = part.pos + part.R @ np.array([side * hx, 0, 0], np.float32)
            nrm = part.R @ np.array([side, 0, 0], np.float32)
            for a in range(ns):
                q = [cx, part.pos + part.R @ cp(a, side), part.pos + part.R @ cp(a + 1, side), cx]
                out.append((np.stack(q), np.zeros((4, 2), np.float32), nrm, False, False))
        return out

    faces = [
        ("+Y", [(-hx, hy, -hz), (hx, hy, -hz), (hx, hy, hz), (-hx, hy, hz)], (0, 1, 0), lambda p: (p[0] + hx, p[2] + hz), True),
        ("-Y", [(-hx, -hy, hz), (hx, -hy, hz), (hx, -hy, -hz), (-hx, -hy, -hz)], (0, -1, 0), lambda p: (p[0] + hx, p[2] + hz), False),
        ("+Z", [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)], (0, 0, 1), lambda p: (p[0] + hx, p[1] + hy), False),
        ("-Z", [(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)], (0, 0, -1), lambda p: (p[0] + hx, p[1] + hy), False),
        ("+X", [(hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz)], (1, 0, 0), lambda p: (p[2] + hz, p[1] + hy), False),
        ("-X", [(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)], (-1, 0, 0), lambda p: (p[2] + hz, p[1] + hy), False),
    ]
    decal = part.is_decal
    for name, corners, nloc, uvf, is_top in faces:
        if decal and not is_top:
            continue
        if decal:
            continue  # decals are collected separately in decal_quad()
        lc = np.array(corners, np.float32)
        wc = part.pos[None, :] + lc @ part.R.T
        uv = np.array([uvf(c) for c in corners], np.float32)
        out.append((wc, uv, part.R @ np.array(nloc, np.float32), is_top, False))
    return out


def decal_quad(part: Part):
    hx, hy, hz = part.size * 0.5
    corners = np.array([(-hx, hy, -hz), (hx, hy, -hz), (hx, hy, hz), (-hx, hy, hz)], np.float32)
    wc = part.pos[None, :] + corners @ part.R.T
    uv = np.array([[0, 0], [1, 0], [1, 1], [0, 1]], np.float32)
    return wc, uv, part.R @ np.array([0, 1, 0], np.float32)


# ============================================================================ top-down map

def render_topdown(parts: list[Part], lib: TexLib, spec: dict):
    W, H = 1680, 3060
    X_MIN, Z_MAX, S = -514.0, 790.0, 1.60
    MAP_X0, MAP_Y0 = 56, 178
    MAP_W, MAP_H = 1050, 2600
    img = np.zeros((H, W, 3), np.float32) + np.array(BG, np.float32) / 255.0
    plate = np.zeros((MAP_H, MAP_W, 3), np.float32) + np.array([9, 21, 44], np.float32) / 255.0
    xs = (np.arange(MAP_W, dtype=np.float32) + 0.5) / S + X_MIN
    zs = Z_MAX - (np.arange(MAP_H, dtype=np.float32) + 0.5) / S
    X = np.broadcast_to(xs[None, :], (MAP_H, MAP_W))
    Z = np.broadcast_to(zs[:, None], (MAP_H, MAP_W))
    # faint blueprint grid every 20 studs
    gx = (np.abs(((xs - X_MIN) / 20.0) % 1.0 - 0.5) < 0.03)
    gz = (np.abs(((zs - X_MIN) / 20.0) % 1.0 - 0.5) < 0.03)
    plate[np.ix_(gz, np.ones(MAP_W, dtype=bool))] += 0.03
    plate[:, gx, :] += 0.03

    def sample_tex(key: str, u_tiles: np.ndarray, v_tiles: np.ndarray):
        timg = lib.img(key)
        th, tw = timg.shape[:2]
        ui = np.floor((u_tiles % 1.0) * tw).astype(np.int32) % tw
        vi = np.floor((v_tiles % 1.0) * th).astype(np.int32) % th
        return timg[vi, ui]

    order = sorted(parts, key=lambda p: p.top)
    for p in order:
        if p.invisible:
            continue
        if p.parent.startswith("steal_an_egg"):
            continue  # legacy baseplate under the map
        if p.parent.startswith("MapAdditions.SkyClouds"):
            continue  # sky clouds sit above the map, not on it
        if p.is_decal:
            wc, uv, _ = decal_quad(p)
            x0, x1 = float(wc[:, 0].min()), float(wc[:, 0].max())
            z0, z1 = float(wc[:, 2].min()), float(wc[:, 2].max())
            px0 = max(0, int((x0 - X_MIN) * S) - 1)
            px1 = min(MAP_W, int((x1 - X_MIN) * S) + 2)
            py0 = max(0, int((Z_MAX - z1) * S) - 1)
            py1 = min(MAP_H, int((Z_MAX - z0) * S) + 2)
            if px1 <= px0 or py1 <= py0:
                continue
            Xs, Zs = X[py0:py1, px0:px1], Z[py0:py1, px0:px1]
            dx, dz = Xs - p.pos[0], Zs - p.pos[2]
            lx = dx * p.R[0, 0] + dz * p.R[2, 0]
            lz = dx * p.R[0, 2] + dz * p.R[2, 2]
            hx, hz = p.size[0] * 0.5, p.size[2] * 0.5
            inside = (np.abs(lx) <= hx) & (np.abs(lz) <= hz)
            if not inside.any():
                continue
            key = p.tx.get("k") or ""
            if key not in lib.files or not lib.files[key].is_file():
                continue
            tex = sample_tex(key, (lx + hx) / max(1e-3, p.tx.get("u", 1.0)), (lz + hz) / max(1e-3, p.tx.get("v", 1.0)))
            tint = np.array(p.tx.get("col", [1, 1, 1]), np.float32)
            rgb = tex[..., :3] * tint
            a = tex[..., 3] * (1.0 - p.tx.get("tr", 0.0))
            sl = plate[py0:py1, px0:px1]
            sl[:] = np.where(inside[..., None], sl * (1 - a[..., None]) + rgb * a[..., None], sl)
            continue
        corners = np.array([(sx, 0, sz) for sx in (-0.5, 0.5) for sz in (-0.5, 0.5)], np.float32)
        loc = corners * np.array([p.size[0], 0, p.size[2]], np.float32)
        wc = p.pos[None, :] + loc @ p.R.T
        x0, x1 = float(wc[:, 0].min()), float(wc[:, 0].max())
        z0, z1 = float(wc[:, 2].min()), float(wc[:, 2].max())
        px0 = max(0, int((x0 - X_MIN) * S))
        px1 = min(MAP_W, int((x1 - X_MIN) * S) + 2)
        py0 = max(0, int((Z_MAX - z1) * S))
        py1 = min(MAP_H, int((Z_MAX - z0) * S) + 2)
        if px1 <= px0 or py1 <= py0:
            continue
        Xs, Zs = X[py0:py1, px0:px1], Z[py0:py1, px0:px1]
        dx, dz = Xs - p.pos[0], Zs - p.pos[2]
        lx = dx * p.R[0, 0] + dz * p.R[2, 0]
        lz = dx * p.R[0, 2] + dz * p.R[2, 2]
        hx, hz = p.size[0] * 0.5, p.size[2] * 0.5
        if p.shape == "Ball":
            r = float(min(p.size) * 0.5)
            inside = (dx * dx + dz * dz) <= r * r
        else:
            inside = (np.abs(lx) <= hx) & (np.abs(lz) <= hz)
        if not inside.any():
            continue
        sx_, sz_ = p.size[0], p.size[2]
        key = (p.tx or {}).get("k", "")
        pa = 1.0 - p.t
        if key and key in lib.files and lib.files[key].is_file():
            tex = sample_tex(key, (lx + hx) / max(1e-3, p.tx.get("u", sx_)), (lz + hz) / max(1e-3, p.tx.get("v", sz_)))
            tint = np.array(p.tx.get("col", [1, 1, 1]), np.float32)
            rgb = tex[..., :3] * tint
            pa = pa * (1.0 - p.tx.get("tr", 0.0))
        else:
            rgb = np.broadcast_to(p.col[None, None, :], Xs.shape + (3,))
        if p.neon:
            col = np.clip(rgb * 1.20, 0, 1)
        else:
            k = 0.90 + 0.22 * min(1.0, max(0.0, (p.top - 16.0) / 26.0))
            col = rgb * k
        if p.terrain and not p.neon and p.tx is None:
            # thin dark outline on flat Neon-free terrain pieces (border strips, curbs, rubble)
            edge = (np.abs(np.abs(lx) - hx) < 0.20) | (np.abs(np.abs(lz) - hz) < 0.20)
            col = np.where(edge[..., None], col * 0.45, col)
        sl = plate[py0:py1, px0:px1]
        m = inside[..., None] & (pa > 0.01)
        sl[:] = np.where(m, sl * (1 - pa) + col * pa, sl)

    img[MAP_Y0:MAP_Y0 + MAP_H, MAP_X0:MAP_X0 + MAP_W] = plate
    pil = Image.fromarray(np.clip(img * 255.0, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(pil)

    f_title = font("Michroma-Regular.ttf", 34)
    f_sub = font("Rajdhani-SemiBold.ttf", 23)
    f_h = font("Michroma-Regular.ttf", 20)
    f_zone = font("Michroma-Regular.ttf", 36)
    f_name = font("Rajdhani-Bold.ttf", 30)
    f_mid = font("Rajdhani-Bold.ttf", 23)
    f_small = font("Rajdhani-SemiBold.ttf", 20)
    f_tiny = font("Rajdhani-Medium.ttf", 18)

    def px(x: float) -> int:
        return int(round(MAP_X0 + (x - X_MIN) * S))

    def py(z: float) -> int:
        return int(round(MAP_Y0 + (Z_MAX - z) * S))

    def wrap(text: str, x: int, y: int, fnt, fill, maxw: int, step: int) -> int:
        cur = ""
        for wd in text.split(" "):
            test = (cur + " " + wd).strip()
            if d.textlength(test, font=fnt) > maxw and cur:
                d.text((x, y), cur, font=fnt, fill=fill)
                y += step
                cur = wd
            else:
                cur = test
        if cur:
            d.text((x, y), cur, font=fnt, fill=fill)
            y += step
        return y

    # header
    d.rectangle([0, 0, W, 122], fill=(8, 24, 48))
    d.rectangle([0, 120, W, 126], fill=CYAN)
    d.text((44, 22), "TERRAIN V78  ·  TOP-DOWN MAP OF THE FULL LAYOUT", font=f_title, fill=WHITE)
    d.text((44, 74), "Steal a Manhwa Pack 0.78.0 · safe zone + 5 home plots, then zones p1 to p6 · drawn from the applied place parts and uploaded textures", font=f_sub, fill=SLATE)
    d.rectangle([MAP_X0 - 2, MAP_Y0 - 2, MAP_X0 + MAP_W + 2, MAP_Y0 + MAP_H + 2], outline=PANEL_EDGE, width=2)

    zones = spec["zones"]
    report = spec["report"]
    # ------------------------------- hub block
    hx0 = px(-508.0)
    hy0 = py(760.0)
    d.rectangle([px(-510.0), py(770.0), px(-246.0), py(628.0)], fill=(6, 16, 36), outline=PANEL_EDGE, width=2)
    d.text((hx0 + 4, hy0), "SAFE ZONE", font=f_zone, fill=WHITE)
    d.text((hx0 + 4, hy0 + 46), "HUB · 5 HOME PLOTS", font=f_mid, fill=CYAN)
    yy = hy0 + 82
    for line in ["hub plaza, board, craft, market, sell and spawn", "YardFloor lawn + SafeBorder glass band", "16 Pave* and 24 borders restyled to dark navy", "5 plots: Pad + PlotDoormat, no new parts"]:
        yy = wrap(line, hx0 + 4, yy, f_tiny, SLATE, 380, 24)
    for i in range(5):
        cx = -200 + 48 * i
        x0, x1 = px(cx - 20), px(cx + 20)
        y0, y1 = py(705 + 20), py(705 - 20)
        d.rectangle([x0, y0, x1, y1], outline=(242, 247, 255), width=2)
        t1 = f"PLOT {i + 1}"
        bx0, by0 = px(cx) - 44, py(748)
        d.rectangle([bx0, by0, bx0 + 88, by0 + 26], fill=(6, 16, 34), outline=PANEL_EDGE)
        tw = d.textlength(t1, font=f_small)
        d.text((px(cx) - tw / 2, by0 + 1), t1, font=f_small, fill=CYAN)
    # boundary bar between hub and p1
    by = py(399.0)
    d.rectangle([px(-300.0), by, px(-67.0), by + 28], fill=(14, 29, 58), outline=CYAN)
    lab = "SAFE ZONE EDGE  ·  p1 STARTS HERE"
    tw = d.textlength(lab, font=f_small)
    d.text((px(-183.5) - tw / 2, by + 1), lab, font=f_small, fill=CYAN)
    d.line([(px(-508.0), py(391.0)), (px(148.0), py(391.0))], fill=CYAN, width=2)

    # ------------------------------- zones
    for z in zones:
        gz = z["gate_z"]
        accent = hexc(z["accent"])
        second = hexc(z["second"])
        y_gate = py(gz)
        y_top, y_bot = py(gz + 10.0), py(gz - 188.0)
        mid = (y_top + y_bot) // 2
        # left callout
        lx0 = MAP_X0 + 14
        d.rectangle([lx0, mid - 96, lx0 + 6, mid + 96], fill=accent)
        d.text((lx0 + 20, mid - 92), f"p{z['zone']}", font=f_zone, fill=accent)
        d.text((lx0 + 20, mid - 42), z["name"].upper(), font=f_name, fill=WHITE)
        d.text((lx0 + 20, mid - 4), f"“{z['title']}”", font=f_small, fill=SLATE)
        d.text((lx0 + 20, mid + 28), z["identity"], font=f_small, fill=accent)
        d.text((lx0 + 20, mid + 58), f"gate Speed {z['zone'] * 100 - 100} · gate z {gz}", font=f_tiny, fill=SLATE)
        d.text((lx0 + 20, mid + 84), f"{report['parts_per_zone_after'][z['id']]} parts after · 20 new", font=f_tiny, fill=SLATE)
        # faint zone ground outline so dark slabs (p6) still read against the plate
        edge_c = tuple(int(c * 0.55) for c in accent)
        d.rectangle([px(-264.5), py(gz + 10.0), px(-102.5), py(gz - 188.0)], outline=edge_c, width=2)
        # border strip markers: entry at gate + 8.4, exit at gate - 186.4
        d.line([(px(-264.0), py(gz + 8.4)), (px(-103.0), py(gz + 8.4))], fill=accent, width=2)
        d.line([(px(-264.0), py(gz - 186.4)), (px(-103.0), py(gz - 186.4))], fill=second, width=2)
        # gate line + gate label (drawn after the strips so the box stays clean)
        d.line([(px(-264.0), y_gate), (px(-103.0), y_gate)], fill=accent, width=3)
        d.rectangle([px(-183.5) - 86, y_gate - 15, px(-183.5) + 86, y_gate + 16], fill=(6, 16, 34), outline=accent)
        txt = f"GATE {z['zone'] * 100 - 100}"
        tw = d.textlength(txt, font=f_small)
        d.text((px(-183.5) - tw / 2, y_gate - 13), txt, font=f_small, fill=accent)
        # right card: path texture swatch + palette
        rx0 = px(-96.0)
        key = f"path_{z['id']}"
        d.text((rx0, mid - 118), f"PATH RUNNER", font=f_small, fill=accent)
        if (TEX_DIR / spec["textures"][key]["file"]).is_file():
            sw = Image.open(TEX_DIR / spec["textures"][key]["file"]).convert("RGB").resize((104, 104), Image.LANCZOS)
            pil.paste(sw, (rx0, mid - 88))
            d.rectangle([rx0, mid - 88, rx0 + 104, mid + 16], outline=PANEL_EDGE)
        d.text((rx0, mid + 24), key, font=f_small, fill=WHITE)
        chips = [("base", z["palette"]["base_target"]), ("road", z["palette"]["road_target"]), ("curb", z["palette"]["curb_fallback"]), ("accent", z["accent"]), ("second", z["second"])]
        for i, (lab_, hx_) in enumerate(chips):
            cy = mid - 86 + i * 34
            cx = rx0 + 122
            d.rectangle([cx, cy, cx + 30, cy + 22], fill=hexc(hx_), outline=(242, 247, 255))
            d.text((cx + 40, cy - 3), f"{lab_} {hx_}", font=f_tiny, fill=SLATE)

    # ------------------------------- right panel
    rx = MAP_X0 + MAP_W + 22
    ry = 150
    rw = W - rx - 30
    d.rectangle([rx, ry, rx + rw, H - 96], fill=PANEL, outline=PANEL_EDGE)
    tx0 = rx + 20
    maxw = rw - 40
    d.text((tx0, ry + 18), "LEGEND", font=f_h, fill=CYAN)
    d.rectangle([tx0, ry + 50, rx + rw - 20, ry + 52], fill=CYAN)
    ty = ry + 70
    d.text((tx0, ty), "ZONE GROUND · 20 NEW PARTS PER ZONE", font=f_mid, fill=WHITE)
    ty += 36

    def chip(y: int, col: tuple[int, int, int], line1: str, line2: str):
        d.rectangle([tx0, y, tx0 + 34, y + 24], fill=col, outline=(242, 247, 255))
        d.text((tx0 + 46, y - 4), line1, font=f_small, fill=WHITE)
        d.text((tx0 + 46, y + 20), line2, font=f_tiny, fill=SLATE)
        return y + 58

    ty = chip(ty, hexc("#6B7280"), "Base apron 162 x 198 (1 part)", "slab_apron detail map, tinted per zone")
    ty = chip(ty, hexc("#4B5563"), "Road 34 x 198 (1 part)", "asphalt_road detail map, 3 trunk cracks")
    ty = chip(ty, hexc("#9CA3AF"), "Path 6 x 140 (1 part)", "one runner texture per zone (right cards)")
    ty = chip(ty, hexc("#3E4764"), "Curbs L + R (2 parts)", "curb_stone, plus 2 Neon accent glow strips")
    ty = chip(ty, hexc("#FF8A2B"), "BorderEntry + BorderExit strips (2)", "Neon accent / second colour, 154 x 2.4")
    ty = chip(ty, hexc("#7C7B96"), "Rubble 4 chunks + 2 Neon shards", "ring of 6 pieces around the buried pack")
    ty = chip(ty, hexc("#8C96AE"), "2 drain grates (alpha)", "drain_grate, slots show the road below")
    ty = chip(ty, hexc("#2F6F9E"), "2 puddles (alpha)", "puddle, rain sheen, ripple and sky glint")
    ty = chip(ty, hexc("#3A4258"), "1 manhole cover (alpha)", "manhole_cover, iron with radial spokes")
    ty += 8
    d.text((tx0, ty), "HOW THE ZONES BLEND", font=f_mid, fill=WHITE)
    ty += 34
    for line in [
        "Canyon walls at x = -264.9 and -102.1 hide the lane ends.",
        "Every zone closes with two 154-stud border strips laid just",
        "inside its lane: the entry strip at gate z + 8.4 in the zone",
        "accent colour, the exit strip at gate z - 186.4 in the zone",
        "second colour. Neighbouring strips sit 12.4 studs apart:",
        "the exit strip of one zone and the entry strip of the next.",
        "Base, road, curbs and path end exactly at the zone gate z + 10",
        "and gate z - 188, so no ground part crosses a strip and no",
        "two zones share a part. Wall panels and the zone light stay.",
        "The hub ends in the cyan SafeBorder band (z 381 to 391); the",
        "p1 entry strip is 16.6 studs south at z 374.4. Hub lawn,",
        "plaza and avenue use the same navies as the zone slabs.",
    ]:
        ty = wrap(line, tx0, ty, f_tiny, SLATE, maxw, 24)
    ty += 10
    d.text((tx0, ty), "COUNTS · 0.78.0", font=f_mid, fill=WHITE)
    ty += 34
    for line in [
        f"Removed  {report['removed_parts']} old ground parts ({report['removed_triangles']:,} triangles)",
        f"Added    {report['added_parts']} Block Parts ({report['added_triangles']:,} triangles)",
        f"Net      {report['net_parts']:+d} parts, {report['net_triangles']:+d} triangles",
        "Hub      53 parts restyled in place, 0 new parts",
        f"Workspace parts {report['workspace_parts_before']:,} -> {report['workspace_parts_after']:,}",
        f"Total parts {report['parts_total_before']:,} -> {report['parts_total_after']:,} (cap {report['parts_cap']:,})",
        "Textures 17 PNGs, uploaded ids: textures/asset_ids.json",
        "Rendered zone parts (280 cap): p1 200 · p2 199 · p3 200+",
    ]:
        if "p3 200+" in line:
            line = "Rendered zone parts (280 cap): p1 200 · p2 199 · p3 208"
            d.text((tx0, ty), line, font=f_tiny, fill=SLATE)
            ty += 24
            d.text((tx0 + 46, ty), "p4 227 · p5 231 · p6 217", font=f_tiny, fill=SLATE)
            ty += 24
            continue
        d.text((tx0, ty), line, font=f_tiny, fill=SLATE)
        ty += 24
    ty += 12
    d.text((tx0, ty), "ZONE DESIGN TABLE", font=f_mid, fill=WHITE)
    ty += 34
    for z in zones:
        d.rectangle([tx0, ty + 2, tx0 + 26, ty + 26], fill=hexc(z["accent"]))
        d.text((tx0 + 38, ty - 2), f"p{z['zone']} {z['name']} · “{z['title']}”", font=f_small, fill=WHITE)
        ty += 28
        ty = wrap(f"Path {z['path']}.", tx0 + 38, ty, f_tiny, SLATE, maxw - 38, 23)
        ty = wrap(f"Cracks: {z['cracks']}.", tx0 + 38, ty, f_tiny, SLATE, maxw - 38, 23)
        ty += 10

    # footer
    d.rectangle([0, H - 74, W, H], fill=(8, 24, 48))
    d.rectangle([0, H - 76, W, H - 74], fill=CYAN)
    d.text((44, H - 52), "Scale 1 stud = 1.6 px · north = +Z (towards the safe zone) · drawn from the applied place (2,006 Workspace parts) and terrain_v78/textures/*.png", font=f_tiny, fill=SLATE)
    ft = "Terrain Ground Pass 0.78.0"
    d.text((W - 44 - d.textlength(ft, font=f_tiny), H - 52), ft, font=f_tiny, fill=CYAN)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    pil.save(OUT_DIR / "top_down_full_layout.png", optimize=True)
    return pil


# ============================================================================ perspective shots

def clip_near_tri(P: np.ndarray, uv, zc: np.ndarray, near: float = 0.25):
    """Sutherland-Hodgman clip of one triangle against the camera near plane (z >= near)."""
    outP = []
    outUV = []
    for i in range(3):
        j = (i + 1) % 3
        zi, zj = float(zc[i]), float(zc[j])
        ini, inj = zi >= near, zj >= near
        if ini:
            outP.append(P[i])
            outUV.append(None if uv is None else uv[i])
        if ini != inj:
            t = (near - zi) / (zj - zi)
            outP.append(P[i] + t * (P[j] - P[i]))
            outUV.append(None if uv is None else uv[i] + t * (uv[j] - uv[i]))
    if len(outP) < 3:
        return []
    tris = []
    for k in range(1, len(outP) - 1):
        tris.append((np.stack([outP[0], outP[k], outP[k + 1]]), None if uv is None else np.stack([outUV[0], outUV[k], outUV[k + 1]]).astype(np.float32)))
    return tris


class Raster:
    def __init__(self, W: int, H: int, cam_pos, cam_target, fov: float = 56.0):
        self.W, self.H = W, H
        self.pos = np.array(cam_pos, np.float32)
        fwd = np.array(cam_target, np.float32) - self.pos
        fwd /= np.linalg.norm(fwd)
        right = np.cross(fwd, np.array([0.0, 1.0, 0.0], np.float32))
        right /= np.linalg.norm(right)
        upv = np.cross(right, fwd)
        self.fwd, self.right, self.upv = fwd, right, upv
        self.f = (H * 0.5) / math.tan(math.radians(fov) * 0.5)
        self.cx, self.cy = W * 0.5, H * 0.5
        # sky gradient with horizon glow
        ys = (np.arange(H, dtype=np.float32) + 0.5)[:, None]
        dh = np.array([fwd[0], 0.0, fwd[2]], np.float32)
        dh /= max(1e-6, np.linalg.norm(dh))
        yh = self.cy - self.f * float(dh @ upv) / max(1e-6, float(dh @ fwd))
        t = np.clip((ys - 0.0) / max(1.0, H), 0.0, 1.0)
        top = np.array([0.016, 0.035, 0.090], np.float32)
        mid = np.array([0.050, 0.115, 0.235], np.float32)
        glowc = np.array([0.120, 0.240, 0.400], np.float32)
        ground = np.array([0.030, 0.050, 0.100], np.float32)
        col = np.zeros((H, 1, 3), np.float32)
        above = np.clip(ys / max(1.0, yh), 0.0, 1.0)
        sky = top[None, None, :] * (1 - above[..., None]) + mid[None, None, :] * above[..., None]
        band = np.exp(-((ys - yh) / (H * 0.10)) ** 2)
        sky = sky + glowc[None, None, :] * band[..., None] * 0.85
        below = ys > yh
        col[:] = np.where(below[..., None], ground[None, None, :], sky)
        self.col = np.broadcast_to(col, (H, W, 3)).astype(np.float32).copy()
        self.zbuf = np.full((H, W), np.inf, np.float32)
        self.emit = np.zeros((H, W, 3), np.float32)

    def project(self, P: np.ndarray):
        rel = P - self.pos
        xc = rel @ self.right
        yc = rel @ self.upv
        zc = rel @ self.fwd
        sx = self.cx + xc / np.maximum(zc, 1e-4) * self.f
        sy = self.cy - yc / np.maximum(zc, 1e-4) * self.f
        return sx, sy, zc

    def tri(self, P: np.ndarray, n: np.ndarray, uv: np.ndarray, *, rgb, tex_key=None, uv_tiles=False, alpha=None, emissive=False, decal=False, tint=None, tex_a=None, fog_k=0.0036):
        """Rasterise one triangle. rgb: (3,) flat colour or None when textured. alpha: per-pixel array or None."""
        if not decal:
            if float(n @ (self.pos - P[0])) <= 0.0:
                return False
        else:
            # decal faces are visible only from their front side
            if float(n @ (self.pos - P[0])) <= 0.0:
                return False
        zc_ = (P - self.pos) @ self.fwd
        if (zc_ < 0.9).any():
            # clip the triangle against a near plane 1.2 studs in front of the camera
            drew = False
            for Pc, uvc in clip_near_tri(P, uv, zc_, 1.2):
                if self.tri(Pc, n, uvc, rgb=rgb, tex_key=tex_key, uv_tiles=uv_tiles, alpha=alpha, emissive=emissive, decal=decal, tint=tint, tex_a=tex_a, fog_k=fog_k):
                    drew = True
            return drew
        sx, sy, zc = self.project(P)
        x0 = max(0, int(math.floor(float(sx.min()))))
        x1 = min(self.W - 1, int(math.ceil(float(sx.max()))))
        y0 = max(0, int(math.floor(float(sy.min()))))
        y1 = min(self.H - 1, int(math.ceil(float(sy.max()))))
        if x1 < x0 or y1 < y0:
            return False
        area = float((sx[1] - sx[0]) * (sy[2] - sy[0])) - float((sx[2] - sx[0]) * (sy[1] - sy[0]))
        if abs(area) < 1e-9:
            return False
        xs = np.arange(x0, x1 + 1, dtype=np.float64) + 0.5
        ys = np.arange(y0, y1 + 1, dtype=np.float64) + 0.5
        X, Y = np.meshgrid(xs, ys)
        ax, ay, bx, by, cx_, cy_ = float(sx[0]), float(sy[0]), float(sx[1]), float(sy[1]), float(sx[2]), float(sy[2])
        w0 = (X - bx) * (cy_ - by) - (Y - by) * (cx_ - bx)
        w1 = (X - cx_) * (ay - cy_) - (Y - cy_) * (ax - cx_)
        w2 = (X - ax) * (by - ay) - (Y - ay) * (bx - ax)
        wsum = w0 + w1 + w2
        sgn = 1.0 if float(wsum.flat[0]) > 0 else -1.0
        inside = (w0 * sgn >= -1e-4) & (w1 * sgn >= -1e-4) & (w2 * sgn >= -1e-4)
        if not inside.any():
            return False
        ws = wsum[inside]
        ws = np.where(np.abs(ws) < 1e-12, 1.0, ws)
        b0 = w0[inside] / ws
        b1 = w1[inside] / ws
        b2 = w2[inside] / ws
        iz = 1.0 / zc
        invz = b0 * float(iz[0]) + b1 * float(iz[1]) + b2 * float(iz[2])
        z = 1.0 / np.maximum(invz, 1e-6)
        yy, xx = np.nonzero(inside)
        yy += y0
        xx += x0
        vis = z < self.zbuf[yy, xx]
        if not vis.any():
            return False
        yy, xx, z, invz = yy[vis], xx[vis], z[vis], invz[vis]
        b0, b1, b2 = b0[vis], b1[vis], b2[vis]
        if alpha is not None and np.isscalar(alpha):
            alpha = np.full(len(yy), float(alpha), np.float32)
        fog = 1.0 - np.exp(-z * fog_k)
        fogc = FOG
        y1_, x1_ = yy, xx
        if tex_key is not None:
            timg = TEXLIB.img(tex_key)
            th, tw = timg.shape[:2]
            u = (b0 * float(uv[0, 0]) + b1 * float(uv[1, 0]) + b2 * float(uv[2, 0])) if not uv_tiles else None
            if uv_tiles:
                u = (b0 * float(uv[0, 0]) * float(iz[0]) + b1 * float(uv[1, 0]) * float(iz[1]) + b2 * float(uv[2, 0]) * float(iz[2])) / invz
                v = (b0 * float(uv[0, 1]) * float(iz[0]) + b1 * float(uv[1, 1]) * float(iz[1]) + b2 * float(uv[2, 1]) * float(iz[2])) / invz
            else:
                u = (b0 * float(uv[0, 0]) * float(iz[0]) + b1 * float(uv[1, 0]) * float(iz[1]) + b2 * float(uv[2, 0]) * float(iz[2])) / invz
                v = (b0 * float(uv[0, 1]) * float(iz[0]) + b1 * float(uv[1, 1]) * float(iz[1]) + b2 * float(uv[2, 1]) * float(iz[2])) / invz
            if uv_tiles:
                ui = np.floor((u % 1.0) * tw).astype(np.int32) % tw
                vi = np.floor((v % 1.0) * th).astype(np.int32) % th
            else:
                ui = np.clip((u * tw).astype(np.int32), 0, tw - 1)
                vi = np.clip(((1.0 - v) * th).astype(np.int32), 0, th - 1)
            texel = timg[vi, ui]
            trgb = texel[:, :3] * tint
            ta = texel[:, 3] * tex_a
            a = ta * alpha
            colnew = trgb * self.shade
        else:
            a = alpha
            colnew = np.broadcast_to(rgb * self.shade, (len(yy), 3))
        if emissive:
            self.emit[yy, xx] += colnew * a[:, None] * 0.85
        written = colnew * (1 - fog[:, None]) + fogc[None, :] * fog[:, None]
        if a is None or np.all(a >= 0.999):
            self.col[yy, xx] = written
            self.zbuf[yy, xx] = z
        else:
            self.col[yy, xx] = self.col[yy, xx] * (1 - a[:, None]) + written * a[:, None]
            if alpha is None or tex_a is not None:
                # opaque texels / opaque parts write depth; fully transparent texels do not
                zw = a > 0.9 if decal or tex_a is None or tex_key in ALPHA_TEX else a > 0.5
                self.zbuf[yy[zw], xx[zw]] = np.minimum(self.zbuf[yy[zw], xx[zw]], z[zw])
        return True


def render_shot(parts: list[Part], z: dict, spec: dict, W: int = 1280, H: int = 720, ss: int = 2, fov: float = 54.0):
    gz = z["gate_z"]
    cam = (SPEC_CX - 7.5, 16.2 + 5.4, gz - 86.0)
    tgt = (SPEC_CX + 2.5, 16.2 + 1.2, gz - 20.0)
    RW, RH = W * ss, H * ss
    ras = Raster(RW, RH, cam, tgt, fov)
    ras.f_scale = ras.f
    light = np.array([0.38, 0.80, 0.46], np.float32)
    light /= np.linalg.norm(light)
    fogc = FOG
    cx0, cy0, cz0 = cam
    maxd = 240.0
    opaque = []
    alpha = []
    for p in parts:
        if p.invisible:
            continue
        if p.top > 70.0 and not p.terrain:
            pass
        d2 = (p.pos[0] - cx0) ** 2 + (p.pos[2] - cz0) ** 2
        if d2 > maxd * maxd:
            continue
        # cull parts fully behind the camera
        if (p.pos - ras.pos) @ ras.fwd < -30.0:
            continue
        if p.alpha_pass:
            alpha.append(p)
        else:
            opaque.append(p)

    def draw_part(ras: Raster, p: Part, decal_pass: bool = False):
        if p.is_decal:
            wc, uv, n = decal_quad(p)
            key = p.tx.get("k", "")
            if key not in TEXLIB.files or not TEXLIB.files[key].is_file():
                return
            tint = np.array(p.tx.get("col", [1, 1, 1]), np.float32)
            col0 = p.col
            # two triangles
            for idx in ((0, 1, 2), (0, 2, 3)):
                P = wc[list(idx)]
                UV = uv[list(idx)]
                # alpha pass: no depth write unless opaque; use a temp trick: pass alpha multiplier 1 and mark tex_a alpha
                ras_setup(ras, P, n, UV, key, tint, 1.0 - p.tx.get("tr", 0.0), p, None, decal=True)
            return
        t = p.t
        tx = p.tx
        key = tx.get("k", "") if tx else ""
        has_tex = bool(key) and key in TEXLIB.files and TEXLIB.files[key].is_file()
        neon = p.neon
        for wc, uv, n, is_top, _ in make_faces(p):
            # shading from face normal
            ndl = max(0.0, float(n @ light))
            if neon:
                shade = 1.0
            else:
                shade = 0.50 + 0.52 * ndl + (0.08 if is_top else 0.0)
                if p.terrain and n[1] > 0.5:
                    shade = 0.96
                if p.terrain and not is_top and n[1] <= 0.5:
                    # box sides of flat ground parts: dark edge
                    shade = 0.45
            ras.shade = shade
            emissive = neon
            if has_tex:
                if lib_tinted(key):
                    tint = np.array(tx.get("col", [1, 1, 1]), np.float32)
                else:
                    tint = np.array(tx.get("col", [1, 1, 1]), np.float32)
                tu, tv = float(tx.get("u", 0.0)), float(tx.get("v", 0.0))
                if tu <= 0.01 or tv <= 0.01:
                    tu, tv = max(0.01, float(p.size[0])), max(0.01, float(p.size[2]))
                is_alpha_tex = key in ALPHA_TEX
                for idx in ((0, 1, 2), (0, 2, 3)):
                    P = wc[list(idx)]
                    UV = np.array(uv[list(idx)], np.float32) / np.array([tu, tv], np.float32)
                    if alpha_pass_part(p) and not is_alpha_tex:
                        pass
                    ras_setup(ras, P, n, UV, key, tint, 1.0 - t, p, None, emissive=emissive, uv_tiles=True)
            else:
                tint = None
                rgb = p.col * (1.0 if neon else 1.0)
                a_mul = 1.0 - t
                for idx in ((0, 1, 2), (0, 2, 3)):
                    P = wc[list(idx)]
                    if a_mul >= 0.999:
                        ras.tri(P, n, None, rgb=rgb, uv_tiles=True)
                    else:
                        ras.tri(P, n, None, rgb=rgb, alpha=float(a_mul))

    def ras_setup(ras: Raster, P, n, UV, key, tint, a_mul, p: Part, _x, decal=False, emissive=False, uv_tiles=False):
        timg = TEXLIB.img(key)
        th, tw = timg.shape[:2]
        mist = 1.0 - float(p.tx.get("tr", 0.0))
        # alpha multiplier: part transparency for textured parts, tex transparency via tex_a
        per_vertex_alpha = None
        if p.alpha_pass and not decal:
            per_vertex_alpha = np.array([a_mul * mist] * 3, np.float32)
            if a_mul >= 0.999 and mist >= 0.999:
                per_vertex_alpha = None
        ras.tri(P, n, UV, rgb=None, tex_key=key, uv_tiles=uv_tiles, alpha=1.0 if decal else (a_mul * mist), emissive=emissive, decal=decal, tint=tint, tex_a=(1.0 if decal else 1.0))

    # opaque pass
    for p in opaque:
        draw_part(ras, p)
    # alpha + decal pass, far to near
    alpha.sort(key=lambda p: -((p.pos[0] - cx0) ** 2 + (p.pos[2] - cz0) ** 2))
    zb_save = ras.zbuf.copy()
    em_save = ras.emit.copy()
    for p in alpha:
        # alpha parts test against the opaque depth buffer, and keep their own depth layer
        ras.zbuf = zb_save.copy()
        ras.emit = em_save.copy()
        draw_part(ras, p, True)
        zb_save = np.maximum(zb_save, ras.zbuf)
        em_save = ras.emit
    ras.emit = em_save

    # bloom + composite
    col = np.clip(ras.col, 0, 4.0)
    emi = np.clip(ras.emit, 0, 4.0)
    em_img = Image.fromarray(np.clip(emi * 255.0, 0, 255).astype(np.uint8), "RGB")
    b1 = np.asarray(em_img.filter(ImageFilter.GaussianBlur(radius=4 * ss)), np.float32) / 255.0
    b2 = np.asarray(em_img.filter(ImageFilter.GaussianBlur(radius=13 * ss)), np.float32) / 255.0
    out = col + emi * 0.26 + b1 * 0.62 + b2 * 0.42
    # soft tonemap to keep highlights from clipping hard
    out = 1.0 - np.exp(-out * 1.28)
    out = np.power(np.clip(out, 0, 1), 0.94)
    im = Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8), "RGB")
    if ss != 1:
        im = im.resize((W, H), Image.LANCZOS)
    return im


def alpha_pass_part(p: Part) -> bool:
    return p.alpha_pass


def lib_tinted(key: str) -> bool:
    return TEXLIB.tinted(key)


# ============================================================================ captions, sheets

def add_caption(im: Image.Image, z: dict, spec: dict) -> Image.Image:
    W, H = im.size
    im = im.convert("RGB")
    grad = Image.new("L", (1, H), 0)
    gp = grad.load()
    for y in range(H):
        v = 0
        if y > H - 150:
            v = int(235 * ((y - (H - 150)) / 150.0) ** 1.4)
        if y < 96:
            v = max(v, int(150 * (1 - y / 96.0) ** 1.5))
        gp[0, y] = v
    shade = Image.new("RGB", (W, H), (4, 10, 24))
    im = Image.composite(shade, im, grad.resize((W, H)))
    d = ImageDraw.Draw(im)
    accent = hexc(z["accent"])
    f_tag = font("Rajdhani-SemiBold.ttf", max(14, H // 34))
    f_name = font("Rajdhani-Bold.ttf", max(22, H // 15))
    f_mid = font("Rajdhani-SemiBold.ttf", max(14, H // 30))
    f_tiny = font("Rajdhani-Medium.ttf", max(12, H // 40))
    # top-left tag
    tag = f"p{z['zone']} · {z['name'].upper()} · “{z['title']}”"
    tw = d.textlength(tag, font=f_tag)
    d.rectangle([24, 22, 24 + tw + 44, 22 + int(H // 34) + 16], fill=(5, 14, 32))
    d.rectangle([24, 22, 31, 22 + int(H // 34) + 16], fill=accent)
    d.text((44, 28), tag, font=f_tag, fill=WHITE)
    # bottom captions
    y1 = H - int(H * 0.205)
    d.rectangle([28, y1, 36, H - 28], fill=accent)
    d.text((52, y1 - 8), f"{z['identity']}", font=f_name, fill=WHITE)
    d.text((52, y1 + int(H // 15) + 4), f"Ground-level shot inside zone p{z['zone']} · gate Speed {z['zone'] * 100 - 100} · accent {z['accent']} · border strip {z['second']}", font=f_mid, fill=SLATE)
    d.text((52, H - 40), "Terrain Ground Pass 0.78.0 · 20 new ground parts in this zone · software render from the applied place parts + uploaded textures", font=f_tiny, fill=SLATE)
    return im


def sheet_header(W: int, title: str, sub: str, h: int = 110) -> Image.Image:
    im = Image.new("RGB", (W, h), (8, 24, 48))
    d = ImageDraw.Draw(im)
    d.rectangle([0, h - 6, W, h], fill=CYAN)
    f_t = font("Michroma-Regular.ttf", max(18, min(34, W // 26)))
    while d.textlength(title, font=f_t) > W - 56 and f_t.size > 16:
        f_t = font("Michroma-Regular.ttf", f_t.size - 1)
    d.text((28, 16), title, font=f_t, fill=WHITE)
    fs = max(15, min(23, W // 44))
    f_s = font("Rajdhani-SemiBold.ttf", fs)
    while d.textlength(sub, font=f_s) > W - 56 and fs > 13:
        fs -= 1
        f_s = font("Rajdhani-SemiBold.ttf", fs)
    d.text((28, 58), sub, font=f_s, fill=SLATE)
    return im


def make_contact_sheets(shots: dict[str, Image.Image], top: Image.Image, spec: dict):
    zones = spec["zones"]
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    def tile(im: Image.Image, zoom: float = 1.0) -> Image.Image:
        w, h = im.size
        cw, ch = int(w * zoom), int(h * zoom)
        return im.resize((cw, ch), Image.LANCZOS)

    # ---- full contact sheet: top-down map + side card, then 3 x 2 zone shots at 640x360
    cw, ch, gap = 640, 360, 18
    W = 3 * cw + 4 * gap
    map_h = ch * 2 + gap
    top_small = top.resize((int(round(top.size[0] * map_h / top.size[1])), map_h), Image.LANCZOS)
    top_w = top_small.size[0]
    head = 116
    gy = head + 16 + map_h + gap
    H = gy + 2 * ch + gap + 68
    im = Image.new("RGB", (W, H), BG)
    im.paste(sheet_header(W, "TERRAIN V78 · CONTACT SHEET", "Steal a Manhwa Pack 0.78.0 · Terrain Ground Pass · top-down map and six ground-level zone shots at 640 x 360 · software renders from the applied place parts + uploaded textures"), (0, 0))
    y = head + 16
    im.paste(top_small, (gap, y))
    # side card next to the map: what changed + per zone list | uploaded texture ids
    d = ImageDraw.Draw(im)
    cx0 = gap + top_w + gap
    d.rectangle([cx0, y, W - gap, y + map_h], fill=PANEL, outline=PANEL_EDGE)
    f1 = font("Michroma-Regular.ttf", 18)
    f2 = font("Rajdhani-Bold.ttf", 26)
    f3 = font("Rajdhani-Medium.ttf", 19)
    ty = y + 18
    lx = cx0 + 22
    d.text((lx, ty), "WHAT CHANGED", font=f1, fill=CYAN)
    ty += 40
    rep = spec["report"]
    for line in [
        f"Removed {rep['removed_parts']} old ground parts",
        f"Added {rep['added_parts']} Block Parts (20 / zone)",
        f"Net {rep['net_parts']:+d} parts · {rep['net_triangles']:+d} tris",
        "Hub: 53 parts restyled, 0 new",
        "17 textures, all uploaded and approved",
        "",
        "Per zone after (280 cap):",
    ]:
        d.text((lx, ty), line, font=f3, fill=SLATE)
        ty += 26
    for z in zones:
        ty += 8
        d.rectangle([lx, ty, lx + 18, ty + 20], fill=hexc(z["accent"]))
        d.text((lx + 28, ty - 4), f"p{z['zone']} {z['name']}", font=f2, fill=WHITE)
        ty += 28
        d.text((lx + 28, ty), f"{z['title']} · {rep['parts_per_zone_after'][z['id']]} parts", font=f3, fill=SLATE)
        ty += 30
    # right column: uploaded texture ids
    rx = cx0 + 590
    rw = W - gap - rx
    d.line([rx - 24, y + 18, rx - 24, y + map_h - 18], fill=PANEL_EDGE, width=2)
    d.text((rx, y + 18), "17 TEXTURES · UPLOADED ASSET IDS", font=f1, fill=CYAN)
    d.text((rx, y + 46), "terrain_v78/textures/asset_ids.json · rbxassetid://<id> · group 5809182", font=font("Rajdhani-Medium.ttf", 17), fill=SLATE)
    try:
        raw_ids = json.loads((HERE / "textures" / "asset_ids.json").read_text(encoding="utf-8"))
        ids = raw_ids.get("textures", raw_ids)
    except Exception:
        ids = {}
    fk = font("Rajdhani-SemiBold.ttf", 18)
    fv = font("Rajdhani-Medium.ttf", 18)
    keys = [k for k, v in ids.items() if isinstance(v, dict) and v.get("assetId")]
    ncol = 3
    colw = (rw - 8) // ncol
    rowh = 34
    ty0 = y + 84
    for i, k in enumerate(keys):
        col, row = i // 6, i % 6
        if col >= ncol:
            break
        ex = rx + col * colw
        ey = ty0 + row * rowh
        d.rectangle([ex, ey + 22, ex + colw - 18, ey + 23], fill=(18, 34, 62))
        d.text((ex, ey), k, font=fk, fill=SLATE)
        d.text((ex + colw - 26 - d.textlength(str(ids[k]["assetId"]), font=fv), ey), str(ids[k]["assetId"]), font=fv, fill=WHITE)
    ny = ty0 + 6 * rowh + 14
    d.text((rx, ny), "HOW THE ZONES BLEND", font=f1, fill=CYAN)
    ny += 34
    for line in [
        "Each zone keeps the old lane footprint (162 x 198 studs, top 16.20), so every walkable height and raycast stays",
        "the same. Neighbouring lanes overlap 2 studs at each seam, so no gap can open. Every zone ends with an exit",
        "strip 2.4 studs wide at gate z - 186.4 and starts with its accent entry strip at gate z + 8.4; the pair reads as",
        "two colour lines with bare slab between them. Objects on top sit 0.02 to 0.06 studs above the base or road.",
        "At the hub side the lane runs 10 studs past its gate into the 53 restyled yard and plot parts (0 new parts).",
        "",
        "Full plan, part + triangle table, apply steps and test pins: docs/TERRAIN_V78.md",
    ]:
        d.text((rx, ny), line, font=f3, fill=SLATE if line else SLATE)
        ny += 28
    # zone tiles: 3 columns x 2 rows
    for i, z in enumerate(zones):
        sh = shots[z["id"]].resize((cw, ch), Image.LANCZOS)
        gx = gap + (i % 3) * (cw + gap)
        yy = gy + (i // 3) * (ch + gap)
        im.paste(sh, (gx, yy))
        d.rectangle([gx, yy, gx + cw - 1, yy + ch - 1], outline=PANEL_EDGE)
    d.text((gap, H - 44), "promo/terrain_v78/ · top_down_full_layout.png · zone_p1..p6.png (1280x720) · contact_sheet_640x360.png · contact_sheet_844x390.png · contact_sheet_390x844.png", font=f3, fill=SLATE)
    im.save(OUT_DIR / "contact_sheet.png", optimize=True)

    # ---- 640x360 sheet: 2 x 3 grid at native 640x360
    W = 2 * cw + 3 * gap
    H = 108 + 3 * ch + 4 * gap + 44
    im = Image.new("RGB", (W, H), BG)
    im.paste(sheet_header(W, "TERRAIN V78 · 640 x 360 SHEET", "Every zone shot at 640 x 360 (small landscape card size) · p1 to p6 in order · 0.78.0", 100), (0, 0))
    for i, z in enumerate(zones):
        gx = gap + (i % 2) * (cw + gap)
        gy = 100 + gap + (i // 2) * (ch + gap)
        im.paste(shots[z["id"]].resize((cw, ch), Image.LANCZOS), (gx, gy))
    d = ImageDraw.Draw(im)
    d.text((gap, H - 32), "Terrain Ground Pass 0.78.0 · zone_p1.png .. zone_p6.png scaled to 640 x 360", font=font("Rajdhani-Medium.ttf", 18), fill=SLATE)
    im.save(OUT_DIR / "contact_sheet_640x360.png", optimize=True)

    # ---- 844x390 sheet: phone landscape tiles
    cw2, ch2, gap2 = 844, 390, 20
    W = cw2 + 2 * gap2
    H = 118 + 6 * ch2 + 7 * 12 + 46
    im = Image.new("RGB", (W, H), BG)
    im.paste(sheet_header(W, "TERRAIN V78 · PHONE LANDSCAPE 844 x 390", "Each zone shot at 844 x 390 (phone landscape screen size) · scroll the feed · 0.78.0", 108), (0, 0))
    y = 118
    for z in zones:
        im.paste(shots[z["id"]].resize((cw2, ch2), Image.LANCZOS), (gap2, y))
        d = ImageDraw.Draw(im)
        d.rectangle([gap2, y, gap2 + cw2 - 1, y + ch2 - 1], outline=hexc(z["accent"]), width=2)
        y += ch2 + 12
    d.text((gap2, H - 32), "Terrain Ground Pass 0.78.0 · tiles at 844 x 390", font=font("Rajdhani-Medium.ttf", 18), fill=SLATE)
    im.save(OUT_DIR / "contact_sheet_844x390.png", optimize=True)

    # ---- 390x844 sheet: phone portrait feed
    cw3 = 390
    ch3 = int(round(cw3 * 9 / 16))
    gap3 = 14
    W = cw3 + 2 * gap3
    top3_h = int(round(top.size[1] * (cw3 / top.size[0])))
    H = 96 + gap3 + top3_h + gap3 + 6 * (ch3 + gap3) + 36
    im = Image.new("RGB", (W + gap3 * 2, H), BG)
    im.paste(sheet_header(W + gap3 * 2, "TERRAIN V78 · PHONE 390 x 844", "Portrait feed sized to a 390 px phone screen · 0.78.0", 90), (0, 0))
    y = 96 + gap3
    im.paste(top.resize((cw3, top3_h), Image.LANCZOS), (gap3 * 2, y))
    y += top3_h + gap3
    for z in zones:
        im.paste(shots[z["id"]].resize((cw3, ch3), Image.LANCZOS), (gap3 * 2, y))
        ImageDraw.Draw(im).rectangle([gap3 * 2, y, gap3 * 2 + cw3 - 1, y + ch3 - 1], outline=hexc(z["accent"]), width=2)
        y += ch3 + gap3
    ImageDraw.Draw(im).text((gap3 * 2, H - 28), "Terrain Ground Pass 0.78.0", font=font("Rajdhani-Medium.ttf", 16), fill=SLATE)
    im.save(OUT_DIR / "contact_sheet_390x844.png", optimize=True)


TEXLIB: TexLib
SPEC_CX = -183.5


def main() -> None:
    global TEXLIB
    ap = argparse.ArgumentParser()
    ap.add_argument("--dump", default=str(HERE / "render_dump.json"))
    ap.add_argument("--only", default="all", choices=["all", "topdown", "shots", "sheets"])
    ap.add_argument("--ss", type=int, default=2)
    args = ap.parse_args()
    spec = json.loads((HERE / "terrain_spec.json").read_text(encoding="utf-8"))
    TEXLIB = TexLib(spec)
    dump_path = Path(args.dump)
    zone_files = [OUT_DIR / f"zone_{z['id']}.png" for z in spec["zones"]]
    top_file = OUT_DIR / "top_down_full_layout.png"
    render_top = args.only in ("all", "topdown") or (args.only == "sheets" and not top_file.exists())
    render_shots = args.only in ("all", "shots") or (args.only == "sheets" and any(not f.exists() for f in zone_files))
    need_dump = render_top or render_shots or args.only in ("all", "topdown", "shots")
    dump = json.loads(dump_path.read_text(encoding="utf-8")) if need_dump else None
    parts = [Part(d) for d in dump] if dump is not None else []
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    if dump is not None:
        print(f"loaded {len(parts)} parts from {args.dump}")
    top = None
    if render_top:
        t0 = time.time()
        top = render_topdown(parts, TEXLIB, spec)
        print(f"top_down_full_layout.png {top.size} in {time.time() - t0:.1f}s")
    shots: dict[str, Image.Image] = {}
    if render_shots:
        for z in spec["zones"]:
            t0 = time.time()
            raw = render_shot(parts, z, spec, ss=args.ss)
            cap = add_caption(raw, z, spec)
            cap.save(OUT_DIR / f"zone_{z['id']}.png", optimize=True)
            shots[z["id"]] = cap
            print(f"zone_{z['id']}.png {cap.size} in {time.time() - t0:.1f}s")
    if args.only in ("all", "sheets"):
        if top is None:
            top = Image.open(OUT_DIR / "top_down_full_layout.png").convert("RGB")
        if not shots:
            for z in spec["zones"]:
                shots[z["id"]] = Image.open(OUT_DIR / f"zone_{z['id']}.png").convert("RGB")
        make_contact_sheets(shots, top, spec)
        print("contact sheets written")


if __name__ == "__main__":
    main()
