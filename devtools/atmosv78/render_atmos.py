#!/usr/bin/env python3
"""render_atmos.py -- 0.78.0 lighting and atmosphere prototype renders for promo/atmos_v78/.

  python3 devtools/atmosv78/render_atmos.py --stage render [--only p1,p2] [--ss 1.3]
  python3 devtools/atmosv78/render_atmos.py --stage sheets
  python3 devtools/atmosv78/render_atmos.py --stage all

What this is: a ray-cast proxy render from the real place coordinates (Place1.rbxl, read-only
inspection in devtools/atmosv78/inspect_atmos.luau / inspect_layout.luau / inspect_colors.luau),
the real zone prop lists (devtools/zonedetail/zone_p1.json .. zone_p6.json) and the profile
numbers in atmos_profiles.json. It models: per-pixel sky gradient, sun and hemisphere light,
the 28 accent glow lights (PointLight falloff, no shadows), Neon emission, linear fog
(FogStart..FogEnd) plus Atmosphere density/haze, Bloom (bright pass + gaussian), and the
ColorCorrection grade (brightness, contrast, saturation, tint). It is NOT an in-engine Roblox
screenshot: there is no Roblox Studio in the cloud chat. Shadow casting is not modelled.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
ZONEDIR = REPO / "devtools" / "zonedetail"
OUT = REPO / "promo" / "atmos_v78"
FONTS = REPO / "promo" / "trailer" / "fonts"
DATA = json.loads((HERE / "atmos_profiles.json").read_text(encoding="utf-8"))
PROFILES = DATA["profiles"]
SLOW_PROFILE = DATA["slow"]
LIGHTS = DATA["lights"]

NAVY = (5, 20, 40)
PANEL = (9, 24, 46)
PANEL_EDGE = (28, 70, 118)
WHITE = (240, 248, 255)
MUTED = (150, 176, 208)
CYAN = (0, 212, 255)
BLUE = (30, 144, 255)

CX = -183.5
LANE_Y = 16.2
GATE_Z = {1: 366, 2: 166, 3: -34, 4: -234, 5: -434, 6: -634}
LANE_CENTER_Z = {1: 277, 2: 77, 3: -123, 4: -323, 5: -523, 6: -723}

# From Place1.rbxl (inspect_layout.luau / inspect_colors.luau), read-only.
LANE_FLOOR = {1: "#488EEC", 2: "#805CE0", 3: "#30A684", 4: "#FFA246", 5: "#CEB2FF", 6: "#B03050"}
ROAD = {1: "#D6E8FF", 2: "#EADEFA", 3: "#F4EAD2", 4: "#FFF2DC", 5: "#FAF3FF", 6: "#FAE2AA"}
CANYON = {1: "#1C4A94", 2: "#623ABA", 3: "#128472", 4: "#223466", 5: "#9E7CE0", 6: "#741C36"}
CANYON_GLOW = {1: "#00D4FF", 2: "#FFC43C", 3: "#5CFFC8", 4: "#FF5C60", 5: "#FF8CBA", 6: "#FFBA2C"}
CANYON_CAP = {1: "#00D4FF", 2: "#FFC43C", 3: "#F5EAD0", 4: "#FFD840", 5: "#FFDEE8", 6: "#FFBA2C"}
PEDESTAL = {1: "#051428", 2: "#180C38", 3: "#062A26", 4: "#0A1228", 5: "#201440", 6: "#120E24"}
BURIED = {1: "#00D4FF", 2: "#FFC43C", 3: "#5CFFC8", 4: "#FF5C60", 5: "#FF8CBA", 6: "#FFBA2C"}
GATE_POST = {1: "#051428", 2: "#180C38", 3: "#062A26", 4: "#0A1228", 5: "#201440", 6: "#120E24"}
LANDMARK_COLORS = {
    1: ("#FFD24A", "#1B2A4A", "#F2E7CE"),
    2: ("#F2E7CE", "#8C2B36", "#1B2A4A"),
    3: ("#FF6A3D", "#1B2A4A", "#00D4FF"),
    4: ("#24213A", "#E8C15A", "#4A7BD6"),
    5: ("#5A5878", "#FFC53D", "#E8C15A"),
    6: ("#1E1A38", "#4A1FC0", "#8B4DFF"),
}

# Render-only look inputs (not Roblox properties): the sky gradient, sun and glow see-through
# colours the profile numbers are meant to produce at that ClockTime. Tuned by eye to match the
# dark navy GUI (#051428 / #0a1932) with cyan #00d4ff and blue #1e90ff light.
RENDER_LOOK = {
    "safe": dict(sky_top="#06122A", sky_horizon="#173F78", sun_color="#FFD9A8", sun_azim=-32, sun_elev=9, sun_power=0.62, next_glow="#FF8A2B"),
    "p1": dict(sky_top="#081430", sky_horizon="#5E3A58", sun_color="#FFB36B", sun_azim=-24, sun_elev=11, sun_power=0.86, next_glow="#00D4FF"),
    "p2": dict(sky_top="#051630", sky_horizon="#16407A", sun_color="#C4E6FF", sun_azim=-20, sun_elev=8, sun_power=0.52, next_glow="#C8F53A"),
    "p3": dict(sky_top="#08152C", sky_horizon="#2C4A5A", sun_color="#E6EFA6", sun_azim=-18, sun_elev=7, sun_power=0.46, next_glow="#5B33D6"),
    "p4": dict(sky_top="#080826", sky_horizon="#2E2470", sun_color="#C9B6FF", sun_azim=-15, sun_elev=6, sun_power=0.38, next_glow="#14C7B0"),
    "p5": dict(sky_top="#051A26", sky_horizon="#17525E", sun_color="#A8E8DC", sun_azim=-15, sun_elev=6, sun_power=0.42, next_glow="#F0384B"),
    "p6": dict(sky_top="#090614", sky_horizon="#481634", sun_color="#FF9AA0", sun_azim=-12, sun_elev=5, sun_power=0.36, next_glow="#0A1932"),
    "slow": dict(sky_top="#08152E", sky_horizon="#20427A", sun_color="#DCE8FF", sun_azim=-30, sun_elev=10, sun_power=0.62, next_glow="#FF8A2B"),
}
# The 0.76.0 lighting in Place1.rbxl before this pass (maprevamp styleLighting: bright 13:30 sky).
OLD_PROFILE = dict(
    clockTime=13.5, brightness=2.6, ambient="#7688A0", outdoorAmbient="#9EB4CC", exposure=0.12,
    envDiffuse=1.0, envSpec=1.0, shadowSoftness=0.18, fogColor="#BAE2FF", fogStart=340, fogEnd=1600,
    atmosphere=dict(color="#CDE6FF", decay="#78A0D7", density=0.24, glare=0.08, haze=1.05, offset=0.12),
    bloom=dict(enabled=True, intensity=0.72, size=20, threshold=1.15),
    grade=dict(enabled=True, brightness=0.03, contrast=0.05, saturation=0.12, tintColor="#FFFAF4"),
)
OLD_LOOK = dict(sky_top="#5E9BE6", sky_horizon="#BAE2FF", sun_color="#FFF7E6", sun_azim=-30, sun_elev=52, sun_power=1.25, next_glow="#88C8F0")
OLD_TINT = (255, 250, 244)


def hx(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], dtype=np.float32)


def hx_tuple(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def unit(v):
    v = np.asarray(v, dtype=np.float32)
    n = float(np.linalg.norm(v))
    return v / n if n > 1e-9 else v


# ---------------------------------------------------------------- scene primitives
class Scene:
    def __init__(self):
        self.c = []
        self.h = []
        self.col = []
        self.emit = []
        self.kind = []
        self.yaw = []

    def box(self, x1, x2, y1, y2, z1, z2, col, emit=0.0, kind="part", yaw=0.0):
        c = np.array([(x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5], dtype=np.float32)
        h = np.array([abs(x2 - x1) * 0.5, abs(y2 - y1) * 0.5, abs(z2 - z1) * 0.5], dtype=np.float32)
        self._add(c, h, col, emit, kind, yaw)

    def cbox(self, cx, cy, cz, sx, sy, sz, col, emit=0.0, kind="part", yaw=0.0):
        c = np.array([cx, cy, cz], dtype=np.float32)
        h = np.array([sx * 0.5, sy * 0.5, sz * 0.5], dtype=np.float32)
        self._add(c, h, col, emit, kind, yaw)

    def _add(self, c, h, col, emit, kind, yaw):
        self.c.append(c)
        self.h.append(h)
        self.col.append(hx(col) if isinstance(col, str) else np.asarray(col, dtype=np.float32))
        self.emit.append(float(emit))
        self.kind.append(kind)
        self.yaw.append(float(yaw))

    def arrays(self):
        return (np.array(self.c, dtype=np.float32), np.array(self.h, dtype=np.float32),
                np.array(self.col, dtype=np.float32), np.array(self.emit, dtype=np.float32),
                np.array(self.yaw, dtype=np.float32), list(self.kind))


def obox(scene: Scene, cx, cy, cz, sx, sy, sz, col, yaw_deg=0.0, emit=0.0, kind="part"):
    scene.cbox(cx, cy, cz, sx, sy, sz, col, emit, kind, yaw=math.radians(yaw_deg))


# ---------------------------------------------------------------- zone geometry
def prop_proxy(scene: Scene, entry, accent: str, second: str):
    key = entry["modelKey"]
    x, y, z, yaw = entry["x"], entry["y"], entry["z"], entry["yaw"]
    dark = "#141C30"
    if key == "bin":
        scene.box(x - 0.65, x + 0.65, y, y + 2.0, z - 0.65, z + 0.65, accent, kind="prop")
        scene.box(x - 0.75, x + 0.75, y + 2.0, y + 2.35, z - 0.75, z + 0.75, dark, kind="prop")
        scene.box(x - 0.68, x + 0.68, y + 1.03, y + 1.17, z - 0.68, z + 0.68, accent, emit=1.1, kind="prop")
    elif key == "bench":
        w, d = (entry["depth"], entry["width"]) if yaw in (90, 270) else (entry["width"], entry["depth"])
        scene.box(x - w / 2 - 0.05, x + w / 2 + 0.05, y, y + 0.5, z - d / 2 - 0.05, z + d / 2 + 0.05, dark, kind="prop")
        scene.box(x - w / 2, x + w / 2, y + 0.5, y + 0.85, z - d / 2, z + d / 2, accent, kind="prop")
        if yaw in (90, 270):
            bx = x - (0.55 if yaw == 90 else -0.55)
            scene.box(bx - 0.14, bx + 0.14, y + 0.85, y + 1.95, z - d / 2, z + d / 2, second, kind="prop")
        else:
            bz = z - (0.55 if yaw == 0 else -0.55)
            scene.box(x - w / 2, x + w / 2, y + 0.85, y + 1.95, bz - 0.14, bz + 0.14, second, kind="prop")
    elif key == "planter":
        scene.box(x - 0.95, x + 0.95, y, y + 1.5, z - 0.95, z + 0.95, second, kind="prop")
        scene.box(x - 1.15, x + 1.15, y + 1.5, y + 1.75, z - 1.15, z + 1.15, accent, emit=0.5, kind="prop")
        scene.box(x - 0.85, x + 0.85, y + 1.75, y + 2.6, z - 0.85, z + 0.85, "#3F9B4A", kind="prop")
        scene.box(x - 0.5, x + 0.5, y + 2.6, y + 2.9, z - 0.5, z + 0.5, accent, kind="prop")
    elif key == "market_crate_stack":
        scene.box(x - 1.1, x + 1.1, y, y + 1.5, z - 1.1, z + 1.1, "#B98A55", kind="prop")
        scene.box(x - 1.05, x + 0.45, y + 1.5, y + 2.6, z - 0.95, z + 0.55, "#8E6238", kind="prop")
        scene.box(x + 0.25, x + 0.95, y + 1.5, y + 2.7, z - 0.4, z + 1.0, "#F2E7CE", kind="prop")
        scene.box(x - 0.8, x + 0.8, y + 0.78, y + 1.22, z - 1.17, z - 1.05, accent, kind="prop")
    elif key == "market_sandwich_board":
        w, d = (entry["depth"], entry["width"]) if yaw in (90, 270) else (entry["width"], entry["depth"])
        scene.box(x - w * 0.35, x + w * 0.35, y, y + 3.4, z - d * 0.3, z + d * 0.3, "#0B1322", kind="prop")
        nx = 1.0 if yaw == 270 else -1.0 if yaw == 90 else 0.0
        if yaw in (90, 270):
            px = x + nx * d * 0.32
            scene.box(px - 0.07, px + 0.07, y + 1.0, y + 3.0, z - w * 0.32, z + w * 0.32, "#F2F7FF", kind="prop")
            scene.box(px - 0.09, px + 0.09, y + 3.2, y + 3.42, z - w * 0.36, z + w * 0.36, accent, emit=1.2, kind="prop")
        else:
            pz = z + nx * d * 0.32
            scene.box(x - w * 0.32, x + w * 0.32, y + 1.0, y + 3.0, pz - 0.07, pz + 0.07, "#F2F7FF", kind="prop")
            scene.box(x - w * 0.36, x + w * 0.36, y + 3.2, y + 3.42, pz - 0.09, pz + 0.09, accent, emit=1.2, kind="prop")
        scene.box(x - w * 0.4, x + w * 0.4, y + 3.42, y + 3.6, z - d * 0.35, z + d * 0.35, accent, kind="prop")
    elif key == "lamp_post":
        scene.box(x - 0.5, x + 0.5, y, y + 0.5, z - 0.5, z + 0.5, dark, kind="prop")
        scene.box(x - 0.22, x + 0.22, y + 0.5, y + 5.6, z - 0.22, z + 0.22, "#2B3652", kind="prop")
        scene.box(x - 1.6, x + 1.6, y + 5.5, y + 5.72, z - 0.16, z + 0.16, dark, kind="prop")
        for dx in (-1.3, 1.3):
            scene.box(x + dx - 0.3, x + dx + 0.3, y + 5.58, y + 6.12, z - 0.3, z + 0.3, accent, emit=1.5, kind="prop")


def landmark_proxy(scene: Scene, zone_id: int, accent: str, second: str):
    x, z = CX, GATE_Z[zone_id] - 146
    y = LANE_Y
    main, dark, trim = LANDMARK_COLORS[zone_id]
    neon_accent = accent

    def b(cx, cy, cz, sx, sy, sz, col, emit=0.0, yaw=0.0):
        obox(scene, cx, cy, cz, sx, sy, sz, col, yaw, emit, kind="landmark")

    if zone_id == 1:
        b(x, y + 0.7, z, 15.0, 1.4, 8.4, "#C9B9A0")
        b(x, y + 4.2, z, 14.2, 5.6, 7.4, main)
        b(x, y + 4.4, z + 3.75, 7.4, 2.8, 0.2, dark)
        b(x, y + 8.4, z + 3.9, 15.2, 1.0, 2.6, accent)
        b(x, y + 13.0, z, 5.0, 9.0, 4.8, "#1B2A4A")
        b(x, y + 18.2, z, 6.2, 1.2, 5.8, dark)
        b(x, y + 12.0, z + 3.2, 5.2, 5.2, 0.4, "#F2E7CE")
        b(x, y + 12.0, z + 3.45, 5.8, 5.8, 0.2, trim, emit=0.8)
        b(x, y + 22.0, z, 1.5, 1.5, 1.5, neon_accent, emit=1.6)
    elif zone_id == 2:
        b(x, y + 0.8, z, 16.4, 1.6, 8.0, "#B8B0A0")
        for sx in (-1, 1):
            b(x + sx * 6.2, y + 8.4, z, 2.6, 15.0, 2.6, main)
            b(x + sx * 6.2, y + 6.0, z, 2.9, 1.0, 2.9, "#8C2B36")
            b(x + sx * 6.2, y + 12.0, z + 1.4, 0.5, 2.4, 0.2, neon_accent, emit=1.6)
        b(x, y + 16.2, z, 15.0, 1.2, 2.8, main)
        b(x, y + 18.2, z, 16.0, 2.4, 4.6, dark)
        b(x, y + 6.0, z, 9.6, 10.4, 0.5, dark)
        b(x, y + 19.8, z + 2.4, 2.2, 2.2, 0.4, "#E8C15A", emit=0.4)
        b(x, y + 11.0, z + 1.6, 8.6, 2.6, 0.4, "#1B2A4A")
    elif zone_id == 3:
        b(x, y + 0.5, z, 13.0, 1.0, 5.31, "#9CA2AC")
        for sx in (-4.2, 4.2):
            b(x + sx, y + 7.0, z, 1.0, 12.0, 1.0, main)
        b(x, y + 13.2, z, 11.0, 0.8, 1.2, dark)
        b(x, y + 15.6, z, 9.4, 5.2, 0.5, main)
        b(x, y + 15.6, z + 0.35, 8.2, 4.0, 0.15, dark)
        b(x, y + 15.6, z + 0.5, 6.0, 0.5, 0.1, trim, emit=1.4)
        for i in range(3):
            b(x + 1.6 + i * 1.2, y + 1.6, z + 1.8, 1.6, 0.2, 1.6, dark)
        b(x - 2.2, y + 1.2, z + 1.8, 2.6, 1.8, 0.6, main)
        b(x, y + 20.5, z, 0.4, 3.6, 0.4, "#E8C15A")
        b(x, y + 22.2, z, 1.1, 1.1, 1.1, trim, emit=1.6)
    elif zone_id == 4:
        b(x, y + 0.8, z, 16.0, 1.6, 9.4, main)
        b(x, y + 2.8, z, 11.0, 2.4, 11.0, "#2C2A44")
        b(x, y + 4.1, z, 9.3, 0.3, 9.3, "#4A7BD6")
        b(x, y + 6.8, z, 2.0, 5.2, 2.0, dark)
        b(x, y + 9.7, z, 5.2, 1.2, 5.2, main)
        b(x, y + 12.0, z, 1.4, 3.2, 1.4, "#E8C15A")
        b(x, y + 13.8, z + 0.2, 1.1, 1.1, 1.1, trim, emit=1.4)
        for sx in (-1, 1):
            b(x + sx * 4.0, y + 5.6, z + 3.6, 1.0, 2.4, 1.0, dark)
            b(x + sx * 4.0, y + 7.2, z + 3.6, 0.7, 0.9, 0.7, neon_accent, emit=1.6)
    elif zone_id == 5:
        b(x, y + 1.0, z, 16.0, 2.0, 8.4, main)
        for sx in (-1, 1):
            b(x + sx * 5.6, y + 10.2, z, 3.2, 16.4, 3.4, main)
            b(x + sx * 5.6, y + 12.0, z, 3.5, 1.0, 3.7, "#FFC53D")
            b(x + sx * 5.6, y + 15.0, z + 1.8, 0.8, 5.0, 0.2, neon_accent, emit=1.6)
        b(x, y + 20.6, z, 15.6, 3.2, 4.6, main)
        b(x, y + 7.0, z + 0.4, 7.6, 11.0, 1.0, dark)
        b(x, y + 18.6, z + 2.4, 1.8, 1.8, 0.6, "#FFC53D", emit=0.4)
        b(x, y + 23.6, z, 2.2, 3.2, 2.2, trim, emit=1.2)
        b(x, y + 23.6, z, 3.0, 0.5, 3.0, neon_accent, emit=1.4)
    else:
        b(x, y + 1.0, z, 16.2, 2.0, 7.6, main)
        for sx in (-1, 1):
            b(x + sx * 6.2, y + 8.0, z, 2.2, 14.0, 2.4, main)
            b(x + sx * 3.0, y + 15.8, z, 8.0, 1.4, 1.8, main, yaw=sx * 18)
            b(x + sx * 7.8, y + 4.0, z + 1.4, 0.8, 4.0, 0.8, dark)
            b(x + sx * 6.2, y + 9.0, z + 1.3, 0.5, 5.0, 0.2, neon_accent, emit=1.6)
        b(x, y + 9.7, z + 0.2, 8.56, 16.9, 0.4, dark)
        b(x, y + 9.7, z + 0.5, 6.8, 14.4, 0.2, trim, emit=1.2)
        b(x, y + 17.2, z + 0.6, 2.4, 2.4, 1.2, neon_accent, yaw=45, emit=1.6)


def add_lane_geometry(scene: Scene, zone_id: int, accent: str, second: str, include_landmark=True):
    """The real lane geometry for one zone: floor, road, canyon walls, glow strips, treatment,
    old zone art, repeat props, sign, landmark, buried card dais and the next-zone glow."""
    gz = GATE_Z[zone_id]
    z0, z1 = gz - 189.0, gz + 9.0  # real lane: 198 long, ends 10 studs north of the gate line (y=16.2)
    scene.box(-264.5, -102.5, 16.0, 16.2, z0, z1, LANE_FLOOR[zone_id], kind="floor")
    scene.box(-200.5, -166.5, 16.2, 16.3, z0, z1, ROAD[zone_id], kind="road")
    for side in (-1, 1):
        wx1, wx2 = (-265.3, -264.5) if side < 0 else (-102.5, -101.7)
        scene.box(wx1, wx2, 16.2, 40.2, z0, z1, CANYON[zone_id], kind="wall")
        scene.box(wx1 - 0.2, wx2 + 0.2, 40.2, 40.8, z0 - 0.2, z1 + 0.2, CANYON_CAP[zone_id], emit=0.35, kind="wall")
        gx1, gx2 = (-264.65, -264.35) if side < 0 else (-102.65, -102.35)
        scene.box(gx1, gx2, 33.8, 34.6, z0 + 5.0, z1 - 5.0, CANYON_GLOW[zone_id], emit=1.5, kind="neon")
        rx1, rx2 = (-200.05, -199.15) if side < 0 else (-167.85, -166.95)
        scene.box(rx1, rx2, 16.2, 16.3, z0 + 4.0, z1 - 4.0, CANYON_GLOW[zone_id], emit=1.2, kind="neon")
    data = json.loads((ZONEDIR / f"zone_p{zone_id}.json").read_text(encoding="utf-8"))
    for part in data["treatment"]:
        if part["role"] == "light":
            continue
        sx, sy, sz = part["size"]
        x, y, z = part["x"], part["y"], part["z"]
        col = part["color"]
        if part["role"] == "accent":
            scene.box(x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2 + 0.02, z - sz / 2, z + sz / 2, col, emit=1.6, kind="neon")
        elif part["role"] == "wall":
            scene.box(x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2, z - sz / 2, z + sz / 2, col, emit=0.12, kind="wallpanel")
        else:
            scene.box(x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2 + 0.02, z - sz / 2, z + sz / 2, col, emit=0.04, kind="floor")
    # 0.32.0 zone art: sign with plain-text title (wordless in the render), old bin / bench / planter.
    sx_, sz_ = -205.0, gz - 8.0
    scene.box(sx_ - 1.95, sx_ + 1.95, LANE_Y, LANE_Y + 1.3, sz_ - 0.65, sz_ + 0.65, "#1B2A4A", kind="prop")
    scene.box(sx_ - 2.2, sx_ + 2.2, LANE_Y + 1.4, LANE_Y + 5.6, sz_ - 0.29, sz_ + 0.29, "#8E9AAC", kind="prop")
    scene.box(sx_ - 1.8, sx_ + 1.8, LANE_Y + 2.9, LANE_Y + 5.0, sz_ + 0.29, sz_ + 0.42, "#0B1322", kind="prop")
    scene.box(sx_ - 2.3, sx_ + 2.3, LANE_Y + 5.64, LANE_Y + 5.8, sz_ + 0.27, sz_ + 0.42, accent, emit=1.5, kind="neon")
    scene.box(-224.65, -223.35, LANE_Y, LANE_Y + 2.2, gz - 42.65, gz - 41.35, accent, kind="prop")
    scene.box(-140.65, -139.35, LANE_Y, LANE_Y + 1.6, gz - 53.8, gz - 50.2, accent, kind="prop")
    scene.box(-141.1, -138.9, LANE_Y, LANE_Y + 2.4, gz - 151.1, gz - 148.9, accent, kind="prop")
    scene.box(-140.8, -139.2, LANE_Y + 2.4, LANE_Y + 3.1, gz - 150.8, gz - 149.2, "#3F9B4A", kind="prop")
    for entry in data["repeatProps"]:
        prop_proxy(scene, entry, accent, second)
    # Buried card spot (BuriedCard_pN at (-175.5, 16.9, gz - 21)): small card glow + ring dashes.
    bz = gz - 21.0
    for i in range(8):
        ang = math.radians(i * 45.0)
        obox(scene, -175.5 + 2.6 * math.sin(ang), 16.25, bz + 2.6 * math.cos(ang), 1.3, 0.05, 0.16, BURIED[zone_id], yaw_deg=-i * 45.0, emit=0.7, kind="neon")
    scene.box(-175.85, -175.15, 16.3, 16.95, bz - 0.4, bz + 0.4, BURIED[zone_id], emit=0.85, kind="neon")
    if include_landmark:
        landmark_proxy(scene, zone_id, accent, second)
    # Next gate (real gate line is at GATE_Z[zone_id + 1] = gz - 200): portal frame with a
    # coloured glow strip under its top beam, softened by fog, that marks the next zone.
    next_id = zone_id + 1 if zone_id < 6 else None
    next_glow = RENDER_LOOK[f"p{zone_id}"]["next_glow"]
    g2 = gz - 200.0
    if next_id is not None:
        post_col = GATE_POST[next_id]
        scene.box(-264.5, -258.0, 16.2, 38.4, g2 - 2.0, g2 + 2.0, post_col, kind="part")
        scene.box(-109.0, -102.5, 16.2, 38.4, g2 - 2.0, g2 + 2.0, post_col, kind="part")
        scene.box(-264.5, -102.5, 34.2, 38.4, g2 - 2.0, g2 + 2.0, post_col, kind="part")
        scene.box(-258.0, -109.0, 33.4, 34.1, g2 + 2.0, g2 + 2.3, next_glow, emit=1.0, kind="neon")
    else:
        # p6 end: the spire's red glow line lies low across the lane end.
        scene.box(-240.0, -127.0, 16.6, 17.2, z0 + 0.5, z0 + 0.9, next_glow, emit=1.0, kind="neon")


def add_player_proxy(scene: Scene, x: float, z: float):
    col = "#E8F2FF"
    trim = "#F2B93B"
    y = LANE_Y
    for sx in (-0.45, 0.45):
        scene.box(x + sx - 0.35, x + sx + 0.35, y, y + 2.4, z - 0.4, z + 0.4, col, kind="player")
    scene.box(x - 1.0, x + 1.0, y + 2.4, y + 4.3, z - 0.5, z + 0.5, col, kind="player")
    for sx in (-1.28, 1.28):
        scene.box(x + sx - 0.28, x + sx + 0.28, y + 2.3, y + 4.2, z - 0.4, z + 0.4, col, kind="player")
    scene.box(x - 0.5, x + 0.5, y + 4.35, y + 5.45, z - 0.5, z + 0.5, col, kind="player")
    scene.box(x - 1.03, x + 1.03, y + 3.0, y + 3.38, z + 0.5, z + 0.6, trim, emit=0.5, kind="player")


def add_guardian_proxy(scene: Scene, x: float, z: float, accent: str):
    col = "#1C2238"
    edge = "#2A3352"
    y = LANE_Y
    for sx in (-0.55, 0.55):
        scene.box(x + sx - 0.4, x + sx + 0.4, y, y + 3.2, z - 0.45, z + 0.45, col, kind="guardian")
    scene.box(x - 1.35, x + 1.35, y + 3.2, y + 5.9, z - 0.6, z + 0.6, col, kind="guardian")
    for sx in (-1.95, 1.95):
        scene.box(x + sx - 0.45, x + sx + 0.45, y + 3.3, y + 6.1, z - 0.55, z + 0.55, edge, kind="guardian")
        scene.box(x + sx - 0.5, x + sx + 0.5, y + 5.7, y + 6.25, z - 0.62, z + 0.62, accent, emit=1.0, kind="guardian")
    scene.box(x - 0.75, x + 0.75, y + 5.9, y + 7.2, z - 0.65, z + 0.65, col, kind="guardian")
    # glowing eye bar facing the camera (+Z)
    scene.box(x - 0.55, x + 0.55, y + 6.5, y + 6.72, z + 0.62, z + 0.72, accent, emit=2.2, kind="guardian")
    scene.box(x - 0.9, x + 0.9, y + 7.2, y + 7.64, z - 0.5, z + 0.5, edge, kind="guardian")


def lights_for(zone_key: str, include: tuple[str, ...]):
    out = []
    for spec in LIGHTS:
        if spec["zone"] in include:
            out.append(dict(pos=np.array([spec["x"], spec["y"], spec["z"]], dtype=np.float32),
                            color=hx(spec["color"]), brightness=float(spec["brightness"]), range=float(spec["range"])))
    return out


def zone_scene(zone_id: int, slow: bool = False, old: bool = False):
    data = json.loads((ZONEDIR / f"zone_p{zone_id}.json").read_text(encoding="utf-8"))
    accent, second = data["accent"], data["second"]
    scene = Scene()
    add_lane_geometry(scene, zone_id, accent, second)
    gz = GATE_Z[zone_id]
    add_player_proxy(scene, CX, gz - 62.0)
    add_guardian_proxy(scene, CX - 7.0, gz - 74.0, accent)
    lights = []
    if not slow and not old:
        lights += lights_for(f"p{zone_id}", (f"p{zone_id}",))
    # Existing lights in the place: ZD_Light_pN (1.4 / range 70) and BuriedCard_pN (1.4 / range 11).
    lights.append(dict(pos=np.array([CX, 26.2, LANE_CENTER_Z[zone_id] - 1.0], dtype=np.float32), color=hx(accent), brightness=float(DATA.get("zoneLightBrightness", 1.0)), range=70.0, existing=True))
    lights.append(dict(pos=np.array([-175.5, 16.9, gz - 21.0], dtype=np.float32), color=hx(BURIED[zone_id]), brightness=1.4, range=11.0, existing=True))
    cam = (np.array([CX, LANE_Y + 7.5, gz + 8.0], dtype=np.float32), np.array([CX, LANE_Y + 4.5, gz - 100.0], dtype=np.float32), 96.7)
    return scene, lights, cam


def safe_scene(slow: bool = False):
    """Spawn plaza view looking toward the safe zone line, the front wall and lane p1."""
    scene = Scene()
    p1 = json.loads((ZONEDIR / "zone_p1.json").read_text(encoding="utf-8"))
    # Yard floor and spawn plaza (real coordinates from inspect_layout.luau).
    scene.box(-508.0, 148.0, 14.0, 16.1, 376.0, 768.0, "#68C660", kind="floor")
    scene.box(-236.5, -130.5, 16.1, 16.2, 388.0, 436.0, "#E7E0CF", kind="floor")
    scene.box(-236.5, -130.5, 16.1, 16.2, 376.2, 388.0, "#E7E0CF", kind="floor")
    scene.box(-201.0, -166.0, 16.1, 16.2, 436.0, 652.0, "#E7E0CF", kind="floor")
    scene.box(-185.6, -181.4, 16.2, 16.3, 437.0, 645.0, "#C8BEAA", kind="floor")
    # Spawn plaza borders.
    scene.box(-236.0, -131.0, 16.2, 16.24, 434.7, 435.5, "#C8BEAA", kind="floor")
    scene.box(-236.0, -131.0, 16.2, 16.24, 388.5, 389.3, "#C8BEAA", kind="floor")
    scene.box(-236.0, -235.2, 16.2, 16.24, 388.5, 435.5, "#C8BEAA", kind="floor")
    scene.box(-131.8, -131.0, 16.2, 16.24, 388.5, 435.5, "#C8BEAA", kind="floor")
    # Safe zone border band and glow lines (SafeBorder z 381..391, SafeGlowFront z=381, Back z=391).
    scene.box(-508.0, 148.0, 16.15, 16.45, 381.0, 391.0, "#00D4FF", emit=0.28, kind="floor")
    scene.box(-508.0, 148.0, 16.45, 16.55, 380.65, 381.35, "#F5FAFF", emit=1.6, kind="neon")
    scene.box(-508.0, 148.0, 16.45, 16.55, 390.65, 391.35, "#F5FAFF", emit=1.6, kind="neon")
    # SpawnLocation pad and the two Neon rings (SpawnRing pink outer blue ring, inner cyan Neon).
    scene.box(-192.0, -184.0, 16.1, 17.1, 412.0, 420.0, "#F4F8FF", kind="floor")
    ring_cx, ring_cz = -188.0, 416.0
    for i in range(22):
        ang = 2 * math.pi * i / 22
        seg = 2 * 7.6 * math.sin(math.pi / 22)
        obox(scene, ring_cx + 7.6 * math.sin(ang), 16.24, ring_cz + 7.6 * math.cos(ang), seg, 0.06, 1.0, "#1E90FF", yaw_deg=-math.degrees(ang), emit=0.35, kind="neon")
    for i in range(18):
        ang = 2 * math.pi * i / 18 + math.pi / 18
        seg = 2 * 5.6 * math.sin(math.pi / 18)
        obox(scene, ring_cx + 5.6 * math.sin(ang), 16.25, ring_cz + 5.6 * math.cos(ang), seg, 0.06, 0.45, "#00D4FF", yaw_deg=-math.degrees(ang), emit=1.7, kind="neon")
    # Front wall (z 368..376), wings, caps, wall glow strips and title banners (wordless).
    for x1, x2 in ((-341.5, -264.5), (-102.5, -24.0)):
        scene.box(x1, x2, 16.1, 34.1, 368.0, 376.0, "#183468", kind="wall")
        scene.box(x1 - 0.3, x2 + 0.3, 34.1, 35.6, 367.7, 376.3, "#183468", kind="wall")
        scene.box(x1 + 2.0, x2 - 2.0, 16.3, 16.7, 376.0, 376.3, "#00D4FF", emit=1.4, kind="neon")
    for bx, bw in ((-298.0, 56.0), (-56.0, 56.0)):
        scene.box(bx - bw / 2, bx + bw / 2, 18.6, 30.6, 376.0, 376.5, "#0A1932", kind="prop")
        scene.box(bx - bw / 2, bx + bw / 2, 18.45, 18.75, 375.9, 376.6, "#00D4FF", emit=1.0, kind="neon")
    # Lane p1 beyond the gate opening (same real geometry as the zone shot).
    add_lane_geometry(scene, 1, p1["accent"], p1["second"])
    # Player proxy near the spawn ring, facing the gate.
    add_player_proxy(scene, -188.0, 407.0)
    add_guardian_proxy(scene, CX + 9.0, GATE_Z[1] - 112.0, p1["accent"])
    lights = []
    if not slow:
        lights += lights_for("safe", ("safe",))
        lights += lights_for("p1", ("p1",))
    lights.append(dict(pos=np.array([CX, 26.2, LANE_CENTER_Z[1] - 1.0], dtype=np.float32), color=hx(p1["accent"]), brightness=float(DATA.get("zoneLightBrightness", 1.0)), range=70.0, existing=True))
    lights.append(dict(pos=np.array([-175.5, 16.9, GATE_Z[1] - 21.0], dtype=np.float32), color=hx(BURIED[1]), brightness=1.4, range=11.0, existing=True))
    cam = (np.array([-183.5, 23.2, 448.0], dtype=np.float32), np.array([-183.5, 19.4, 386.0], dtype=np.float32), 86.0)
    return scene, lights, cam


# ---------------------------------------------------------------- ray-cast renderer
def render(scene: Scene, lights, cam, profile, look, W: int, H: int, ss: float = 1.3, slow: bool = False, label: str = ""):
    cam_pos, target, hfov = cam
    Wr, Hr = int(round(W * ss)), int(round(H * ss))
    fwd = unit(target - cam_pos)
    up0 = np.array([0.0, 1.0, 0.0], dtype=np.float32)
    right = unit(np.cross(fwd, up0))
    upv = np.cross(right, fwd)
    tanh = math.tan(math.radians(hfov) * 0.5)
    tanv = tanh * Hr / Wr
    us = ((np.arange(Wr) + 0.5) / Wr * 2 - 1) * tanh
    vs = (1 - (np.arange(Hr) + 0.5) / Hr * 2) * tanv
    U, V = np.meshgrid(us, vs)
    dirs = (fwd[None, None, :] + U[..., None] * right[None, None, :] + V[..., None] * upv[None, None, :]).reshape(-1, 3)
    dirs = dirs / np.linalg.norm(dirs, axis=1, keepdims=True)
    dirs = dirs.astype(np.float32)
    o = cam_pos.astype(np.float32)
    N = dirs.shape[0]

    C, Hh, COL, EMIT, YAW, KINDS = scene.arrays()
    best_t = np.full(N, np.inf, np.float32)
    best_id = np.full(N, -1, np.int32)
    best_n = np.zeros((N, 3), np.float32)
    o2 = o[None, :]
    for i in range(len(C)):
        yaw = float(YAW[i])
        if abs(yaw) > 1e-6:
            cs, sn = math.cos(yaw), math.sin(yaw)
            dx, dz = o[0] - C[i, 0], o[2] - C[i, 2]
            lo = np.array([dx * cs - dz * sn, o[1] - C[i, 1], dx * sn + dz * cs], dtype=np.float32)
            ld = np.stack([dirs[:, 0] * cs - dirs[:, 2] * sn, dirs[:, 1], dirs[:, 0] * sn + dirs[:, 2] * cs], axis=1)
        else:
            lo = o - C[i]
            ld = dirs
        safe_ld = np.where(np.abs(ld) < 1e-7, np.copysign(1e-7, ld + 1e-9), ld)
        inv = 1.0 / safe_ld
        t0 = (-Hh[i] - lo) * inv
        t1 = (Hh[i] - lo) * inv
        tmin_a = np.minimum(t0, t1)
        tmax_a = np.maximum(t0, t1)
        tmin = tmin_a.max(axis=1)
        tmax = tmax_a.min(axis=1)
        mask = (tmax >= np.maximum(tmin, 0.0)) & (tmin > 1e-3) & (tmin < best_t)
        if not mask.any():
            continue
        idx = np.nonzero(mask)[0]
        best_t[idx] = tmin[idx]
        best_id[idx] = i
        axis = np.argmax(tmin_a[idx], axis=1)
        n_loc = np.zeros((idx.shape[0], 3), np.float32)
        n_loc[np.arange(idx.shape[0]), axis] = -np.sign(ld[idx, axis])
        if abs(yaw) > 1e-6:
            cs, sn = math.cos(yaw), math.sin(yaw)
            nx = n_loc[:, 0] * cs + n_loc[:, 2] * sn
            nz = -n_loc[:, 0] * sn + n_loc[:, 2] * cs
            n_w = np.stack([nx, n_loc[:, 1], nz], axis=1)
        else:
            n_w = n_loc
        best_n[idx] = n_w

    amb = hx(profile["ambient"])
    outd = hx(profile["outdoorAmbient"])
    fogc = hx(profile["fogColor"])
    atm = profile["atmosphere"]
    atm_col = hx(atm["color"])
    sky_top = hx(look["sky_top"])
    sky_hor = hx(look["sky_horizon"])
    sun_col = hx(look["sun_color"])
    az, el = math.radians(look["sun_azim"]), math.radians(look["sun_elev"])
    sundir = unit(np.array([math.sin(az) * math.cos(el), math.sin(el), -math.cos(az) * math.cos(el)], dtype=np.float32))
    sun_power = look["sun_power"]

    # Sky for every pixel first.
    elev = dirs[:, 1]
    t_sky = np.clip(elev / 0.55, 0.0, 1.0) ** 0.62
    img = sky_hor[None, :] * (1 - t_sky[:, None]) + sky_top[None, :] * t_sky[:, None]
    haze_band = ((1 - t_sky) ** 3) * (0.30 + 0.55 * atm["density"]) * atm["haze"]
    img = img + atm_col[None, :] * haze_band[:, None] * 0.30
    sun_dot = np.clip(dirs @ sundir, 0.0, 1.0)
    img = img + sun_col[None, :] * ((sun_dot ** 14) * (0.02 + 0.05 * sun_power) + (sun_dot ** 160) * 0.36 * min(1.0, sun_power + 0.25))[:, None] * np.array([1.0, 0.92, 0.82], dtype=np.float32)
    below = elev < 0
    if below.any():
        b = np.clip(-elev / 0.25, 0, 1)
        img[below] = (sky_hor * 0.55 + fogc * 0.45)[None, :] * (1 - b[below, None]) + fogc[None, :] * b[below, None]

    # Hits: shade in scene-linear-ish sRGB space.
    hit = np.nonzero(best_id >= 0)[0]
    if hit.size:
        bid = best_id[hit]
        t = best_t[hit]
        n = best_n[hit]
        p = o[None, :] + dirs[hit] * t[:, None]
        alb = COL[bid]
        em = EMIT[bid]
        hemi = 0.18 + 0.22 * (0.5 + 0.5 * n[:, 1])
        ndl = np.clip(n @ sundir, 0.0, 1.0)
        light = amb[None, :] * 0.40 + outd[None, :] * hemi[:, None] + sun_col[None, :] * (sun_power * 0.58 * ndl)[:, None]
        lin = alb * light
        for L in lights:
            if slow and not L.get("existing"):
                continue
            lv = L["pos"][None, :] - p
            dist = np.sqrt((lv * lv).sum(axis=1)) + 1e-4
            u = np.clip(1.0 - dist / L["range"], 0.0, 1.0)
            att = L["brightness"] * 0.74 * (u * u) * (0.2 + 0.8 * u)
            if not np.any(att > 0):
                continue
            ldir = lv / dist[:, None]
            ndl_l = np.clip((ldir * n).sum(axis=1), 0.0, 1.0)
            contrib = att * (0.30 + 0.70 * ndl_l)
            lin += (L["color"][None, :] * contrib[:, None]) * (alb * 0.82 + 0.18)
        lin = lin + alb * (em * 1.9)[:, None] + em[:, None] * 0.02
        # Fog + Atmosphere haze.
        fogf = np.clip((t - profile["fogStart"]) / max(1.0, profile["fogEnd"] - profile["fogStart"]), 0.0, 1.0)
        atmo = atm["density"] * atm["haze"] * 0.62 * np.clip((t - 60.0) / 520.0, 0.0, 0.9)
        f = (1 - (1 - fogf) * (1 - atmo))[:, None]
        fog_col = fogc * 0.80 + sky_hor * 0.20
        lin = lin * (1 - f) + fog_col[None, :] * f
        img[hit] = lin

    # Exposure and tonemap.
    gain = 0.98 + 0.45 * profile["exposure"]
    img = img * gain
    disp = 1.0 - np.exp(-img * 1.05)

    # Bloom: bright pass (bright pixels + emissive Neon), gaussian blur at render res, screen blend.
    bloom = profile["bloom"]
    if bloom.get("enabled", True) and not slow:
        thr = bloom["threshold"]
        lum = disp @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
        knee = np.clip((lum - thr * 0.70) / (1.0 - thr * 0.70 + 1e-4), 0.0, 1.0)
        neon = np.zeros(N, np.float32)
        if hit.size:
            neon[hit] = np.clip((EMIT[bid] - 0.6) / 0.8, 0.0, 1.0)
        bright = disp * np.maximum(knee, neon * 0.85)[:, None]
        bimg = np.clip(bright.reshape(Hr, Wr, 3) * 255.0, 0, 255).astype(np.uint8)
        radius = max(1.0, bloom["size"] * 0.55 * (Wr / 960.0))
        blurred = np.asarray(Image.fromarray(bimg, "RGB").filter(ImageFilter.GaussianBlur(radius=radius)), dtype=np.float32) / 255.0
        k = bloom["intensity"] * 0.52
        disp = 1.0 - (1.0 - disp.reshape(Hr, Wr, 3)) * (1.0 - np.clip(blurred * k, 0.0, 0.95))
        disp = disp.reshape(-1, 3)

    # ColorCorrection: brightness, contrast, saturation, tint (on render-res pixels).
    gr = profile["grade"]
    if gr.get("enabled", True):
        d = disp + gr["brightness"]
        d = (d - 0.40) * (1.0 + gr["contrast"]) + 0.40
        lum = (d @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32))[:, None]
        d = lum + (d - lum) * (1.0 + gr["saturation"])
        d = d * hx(gr["tintColor"])[None, :]
        disp = d
    disp = np.clip(disp, 0.0, 1.0)

    # Guardian visibility metric (render resolution).
    metrics = {}
    kinds = np.array(KINDS + ["sky"], dtype=object)
    kind_idx = np.where(best_id >= 0, best_id, len(KINDS))
    pix_kind = kinds[kind_idx]
    lum_all = disp @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    gmask = pix_kind == "guardian"
    if gmask.any():
        ys, xs = np.nonzero(gmask.reshape(Hr, Wr))
        y0, y1 = max(0, ys.min() - 6), min(Hr, ys.max() + 7)
        x0, x1 = max(0, xs.min() - 16), min(Wr, xs.max() + 17)
        window = np.zeros((Hr, Wr), dtype=bool)
        window[y0:y1, x0:x1] = True
        wmask = window.reshape(-1)
        body = np.zeros(N, bool)
        if hit.size:
            body[hit] = EMIT[bid] < 0.4
        g_body = gmask & body
        lr_mask = (pix_kind == "road") & wmask
        lr = float(lum_all[lr_mask].mean())
        lg_body = float(lum_all[g_body].mean()) if g_body.any() else float(lum_all[gmask].mean())
        hi, lo = max(lg_body, lr), min(lg_body, lr)
        metrics = dict(guardian_lum=round(lg_body, 3), road_lum=round(lr, 3), contrast=round((hi + 0.05) / (lo + 0.05), 2))
        gdist = float(np.median(best_t[gmask]))
        fogf = min(1.0, max(0.0, (gdist - profile["fogStart"]) / max(1.0, profile["fogEnd"] - profile["fogStart"])))
        metrics["guardian_distance"] = round(gdist, 1)
        metrics["fog_at_guardian"] = round(fogf, 3)
        metrics["emissive_lum"] = round(float(lum_all[gmask & ~body].mean()) if (gmask & ~body).any() else 0.0, 3)

    out = Image.fromarray((disp.reshape(Hr, Wr, 3) * 255.0 + 0.5).astype(np.uint8), "RGB")
    if out.size != (W, H):
        out = out.resize((W, H), Image.LANCZOS)
    return out, metrics


# ---------------------------------------------------------------- fonts / labels
def font(name: str, size: int):
    path = FONTS / name
    if path.exists():
        return ImageFont.truetype(str(path), size)
    return ImageFont.load_default()


def draw_label(img: Image.Image, zone_id: int, profile: dict, extra: str = ""):
    """Plain-text title block, no art or logos (same pattern as promo/zones_v2)."""
    d = ImageDraw.Draw(img, "RGBA")
    accent = hx_tuple(profile.get("accent", "#00D4FF"))
    w = img.width
    d.rectangle((0, 0, w, 86), fill=(5, 20, 40, 232))
    d.rectangle((0, 0, 8, 86), fill=accent)
    if profile.get("id") == "safe":
        head = "SAFE ZONE - SPAWN PLAZA"
        sub = profile["mood"]
    elif profile.get("id") == "slow":
        head = "ZONE p2 - BOOKSTORE ROW  |  SLOW MODE"
        sub = "Lookism - fixed low-cost profile, glow lights and bloom off, same walk speed"
    else:
        z = profile["zone"]
        head = f"ZONE p{z} - {profile['title'].upper()}  |  {profile['mood'].upper()}"
        sub = f"{profile['manhwa']}  -  {profile['identity']}  -  accent {profile['accent']}"
    d.text((22, 8), head, font=font("Rajdhani-Bold.ttf", 24), fill=WHITE)
    d.text((22, 38), sub, font=font("Rajdhani-Medium.ttf", 18), fill=accent if profile.get("id") not in ("safe", "slow") else (0, 212, 255))
    line = extra or (
        f"fog {profile['fogStart']}-{profile['fogEnd']}  |  ambient {profile['ambient']} / outdoor {profile['outdoorAmbient']}  |  "
        f"exposure +{profile['exposure']:.2f}  |  atmosphere {profile['atmosphere']['density']:.2f}"
    )
    d.text((22, 63), line, font=font("Rajdhani-Medium.ttf", 15), fill=MUTED)
    return img


def clock_hm(hours: float) -> str:
    total = int(round(hours * 60))
    return f"{total // 60:02d}:{total % 60:02d}"


# ---------------------------------------------------------------- main render jobs
def look_for(profile_id: str, old: bool = False, slow: bool = False):
    if old:
        return OLD_LOOK
    if slow:
        return RENDER_LOOK["slow"]
    return RENDER_LOOK[profile_id]


def do_render(jobs, ss: float):
    OUT.mkdir(parents=True, exist_ok=True)
    report = {}
    metrics_path = OUT / "render_metrics.json"
    if metrics_path.exists():
        report = json.loads(metrics_path.read_text(encoding="utf-8"))
    for job in jobs:
        kind = job
        if kind in ("p1", "p2", "p3", "p4", "p5", "p6"):
            z = int(kind[1])
            profile = PROFILES[kind]
            scene, lights, cam = zone_scene(z)
            look = look_for(kind)
            img, met = render(scene, lights, cam, profile, look, 960, 540, ss, label=kind)
            extra = (
                f"clock {clock_hm(profile['clockTime'])}  |  fog {profile['fogStart']}-{profile['fogEnd']}  |  bloom {profile['bloom']['intensity']:.2f}/{profile['bloom']['threshold']:.2f}  |  "
                f"grade sat {profile['grade']['saturation']:+.2f}  |  4 glow lights"
            )
            draw_label(img, z, profile, extra).save(OUT / f"{kind}.png")
            img2, met2 = render(scene, lights, cam, profile, look, 844, 390, ss, label=kind + "_phone")
            draw_label(img2, z, profile, extra).save(OUT / f"{kind}_844x390.png")
            report[kind] = dict(profile=profile, metrics=met, phone_metrics=met2)
            print(f"rendered {kind}: guardian lum {met.get('guardian_lum')} road {met.get('road_lum')} contrast {met.get('contrast')} fog@guardian {met.get('fog_at_guardian')}", flush=True)
        elif kind == "safe":
            profile = PROFILES["safe"]
            scene, lights, cam = safe_scene()
            look = look_for("safe")
            img, met = render(scene, lights, cam, profile, look, 960, 540, ss, label="safe")
            extra = (
                f"at spawn (-188, 16.6, 416)  |  safe line z 386  |  clock {clock_hm(profile['clockTime'])}  |  fog {profile['fogStart']}-{profile['fogEnd']}  |  "
                "cyan #00D4FF + blue #1E90FF lights"
            )
            draw_label(img, 0, profile, extra).save(OUT / "safe_spawn.png")
            img2, met2 = render(scene, lights, cam, profile, look, 844, 390, ss, label="safe_phone")
            draw_label(img2, 0, profile, extra).save(OUT / "safe_spawn_844x390.png")
            report["safe"] = dict(profile=profile, metrics=met, phone_metrics=met2)
            print(f"rendered safe spawn: guardian lum {met.get('guardian_lum')} road {met.get('road_lum')} contrast {met.get('contrast')}", flush=True)
        elif kind == "slow":
            profile = dict(SLOW_PROFILE)
            scene, lights, cam = zone_scene(2, slow=True)
            look = look_for("p2", slow=True)
            img, met = render(scene, lights, cam, profile, look, 960, 540, ss, slow=True, label="p2_slow")
            extra = (
                f"clock {clock_hm(profile['clockTime'])}  |  fog {profile['fogStart']}-{profile['fogEnd']}  |  bloom OFF  |  sun rays OFF  |  atmosphere {profile['atmosphere']['density']:.2f}  |  "
                "28 glow lights OFF  |  same walk speed"
            )
            draw_label(img, 2, profile, extra).save(OUT / "p2_slowmode.png")
            img2, met2 = render(scene, lights, cam, profile, look, 844, 390, ss, slow=True, label="p2_slow_phone")
            draw_label(img2, 2, profile, extra).save(OUT / "p2_slowmode_844x390.png")
            report["slow"] = dict(profile=profile, metrics=met, phone_metrics=met2)
            print(f"rendered p2 SLOW MODE: guardian lum {met.get('guardian_lum')} road {met.get('road_lum')} contrast {met.get('contrast')}", flush=True)
        elif kind == "before":
            scene, lights, cam = zone_scene(2, old=True)
            img, met = render(scene, lights, cam, OLD_PROFILE, OLD_LOOK, 844, 390, ss, label="before")
            img.save(OUT / "before_076_844x390.png")
            report["before"] = dict(profile=OLD_PROFILE, metrics=met)
            print(f"rendered BEFORE (0.76.0): guardian lum {met.get('guardian_lum')} road {met.get('road_lum')} contrast {met.get('contrast')}", flush=True)
    metrics_path.write_text(json.dumps(report, indent=1), encoding="utf-8")
    return report


# ---------------------------------------------------------------- sheets and report
def paste_hud_topbar(frame: Image.Image):
    """Paste the real 0.72.0 HUD top bar from promo/look_v72 onto a phone frame (844x390)."""
    src = Image.open(REPO / "promo" / "look_v72" / "hud_topbar_1480_844x390.png").convert("RGB")
    strip = src.crop((0, 26, 844, 106))
    frame.paste(strip, (0, 0))
    return frame


def make_before_after():
    """before/after against promo/look_v72: 844x390 phone frames with the real 0.72.0 HUD top bar."""
    w, fh = 844, 390
    before = Image.open(OUT / "before_076_844x390.png").convert("RGB")
    after = Image.open(OUT / "p2_844x390.png").convert("RGB")
    paste_hud_topbar(before)
    paste_hud_topbar(after)
    pad, head, cap, foot = 26, 96, 62, 150
    W = pad * 2 + w * 2 + 20
    H = head + fh + cap + foot + pad
    sheet = Image.new("RGB", (W, H), (5, 20, 40))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 16), "0.78.0 LIGHTING + ATMOSPHERE  -  BEFORE / AFTER AGAINST THE 0.72.0 HUD LOOK", font=font("Rajdhani-Bold.ttf", 30), fill=WHITE)
    d.text((pad, 54), "Zone p2 Bookstore Row (Lookism, plain text) from the same play camera with the real promo/look_v72 HUD top bar on top", font=font("Rajdhani-Medium.ttf", 19), fill=MUTED)
    for i, (frame, tag, tag_col, lines) in enumerate((
        (before, "BEFORE 0.76.0", (255, 178, 80), [
            "Lighting: 13:30 bright sky, Brightness 2.6, Fog #BAE2FF 340-1600",
            "Bloom 0.72 / Size 20 / Threshold 1.15, grade sat +0.12 warm tint",
            "Only 1 zone PointLight (1.4 / range 70); flat washed colours, pale sky",
            "The navy glass HUD sits on a bright blue world that does not match it",
        ]),
        (after, "AFTER 0.78.0", (120, 230, 160), [
            "Lighting: 18:15 blue hour, Brightness 2.35, Fog #0A2142 170-680",
            "Bloom 1.05 / Size 24 / Threshold 0.95, grade sat +0.18 cool tint",
            "Zone light 1.4 / 70 + 4 new glow lights: #00D4FF ground, #1E90FF edges",
            "Navy world, cyan and blue light: the same palette as the HUD",
        ]),
    )):
        x = pad + i * (w + 20)
        y = head
        sheet.paste(frame, (x, y))
        d.rectangle((x - 2, y - 2, x + w + 1, y + fh + 1), outline=(0, 212, 255) if i == 0 else (30, 144, 255), width=2)
        tw = d.textlength(tag, font=font("Rajdhani-Bold.ttf", 24))
        d.rectangle((x, y + fh + 8, x + tw + 26, y + fh + 46), fill=(10, 25, 50))
        d.text((x + 13, y + fh + 11), tag, font=font("Rajdhani-Bold.ttf", 24), fill=tag_col)
        cy = y + fh + 10
        for j, line in enumerate(lines):
            d.text((x + tw + 40, cy + j * 11 - 4 if j > 0 else cy - 4), line if j == 0 else "", font=font("Rajdhani-Medium.ttf", 17), fill=MUTED)
        # info block in the footer instead of over the tag
    fy = head + fh + cap + 6
    d.line((pad, fy, W - pad, fy), fill=PANEL_EDGE, width=1)
    tiles = ["settings_panel_844x390_s0.png", "speed_panel_lv2_844x390_s0.png", "units_panel_844x390_s0.png"]
    tx = pad
    for name in tiles:
        t = Image.open(REPO / "promo" / "look_v72" / name).convert("RGB").resize((384, 177), Image.LANCZOS)
        sheet.paste(t, (tx, fy + 14))
        d.rectangle((tx - 1, fy + 13, tx + 384, fy + 192), outline=PANEL_EDGE, width=1)
        tx += 400
    d.text((tx + 10, fy + 16), "Reference: promo/look_v72", font=font("Rajdhani-Bold.ttf", 22), fill=CYAN)
    d.text((tx + 10, fy + 48), "Dark navy glass #051428 / #0a1932", font=font("Rajdhani-Medium.ttf", 18), fill=WHITE)
    d.text((tx + 10, fy + 72), "Cyan edges #00d4ff, blue fill #1e90ff", font=font("Rajdhani-Medium.ttf", 18), fill=WHITE)
    d.text((tx + 10, fy + 96), "The 0.78.0 sky, fog, glow lights and grade", font=font("Rajdhani-Medium.ttf", 18), fill=MUTED)
    d.text((tx + 10, fy + 120), "reuse exactly these three colours.", font=font("Rajdhani-Medium.ttf", 18), fill=MUTED)
    sheet.save(OUT / "before_after.png")
    print("wrote promo/atmos_v78/before_after.png", sheet.size)


def make_contact_sheets(report: dict):
    # 1) Phone landscape sheet: six 844x390 tiles, 2 x 3.
    tile_w, tile_h = 844, 390
    pad, gap, cap_h, head, foot = 24, 20, 68, 120, 64
    cols, rows = 2, 3
    W = pad * 2 + cols * tile_w + (cols - 1) * gap
    H = head + rows * (tile_h + cap_h + gap) + foot
    sheet = Image.new("RGB", (W, H), (5, 20, 40))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 14), "STEAL A MANHWA PACK  -  0.78.0 LIGHTING + ATMOSPHERE", font=font("Rajdhani-Bold.ttf", 34), fill=WHITE)
    d.text((pad, 56), "Six zones at phone size 844x390  |  same play camera per zone  |  plain-text manhwa titles only, no cover art", font=font("Rajdhani-Medium.ttf", 20), fill=MUTED)
    d.text((pad, 84), "Dark navy sky and fog  |  cyan #00D4FF and blue #1E90FF safe hub  |  zone accent glow lights on ground and edges  |  fog never closer than 150 studs", font=font("Rajdhani-Medium.ttf", 19), fill=CYAN)
    for i in range(6):
        key = f"p{i + 1}"
        p = PROFILES[key]
        cx = pad + (i % cols) * (tile_w + gap)
        cy = head + (i // cols) * (tile_h + cap_h + gap)
        tile = Image.open(OUT / f"{key}_844x390.png").convert("RGB")
        sheet.paste(tile, (cx, cy))
        d.rectangle((cx - 2, cy - 2, cx + tile_w + 1, cy + tile_h + 1), outline=PANEL_EDGE, width=2)
        accent = hx_tuple(p["accent"])
        d.rectangle((cx, cy + tile_h + 6, cx + 10, cy + tile_h + cap_h - 6), fill=accent)
        d.text((cx + 20, cy + tile_h + 4), f"p{i + 1} {p['title']}  -  {p['mood']}", font=font("Rajdhani-Bold.ttf", 23), fill=WHITE)
        d.text((cx + 20, cy + tile_h + 34), f"{p['manhwa']}  |  accent {p['accent']}  |  fog {p['fogStart']}-{p['fogEnd']}  |  bloom {p['bloom']['intensity']:.2f}  |  clock {clock_hm(p['clockTime'])}",
               font=font("Rajdhani-Medium.ttf", 17), fill=MUTED)
    fy = H - foot + 8
    d.line((pad, fy, W - pad, fy), fill=PANEL_EDGE, width=1)
    d.text((pad, fy + 12), "Prototype ray-cast renders from the real place coordinates and zone prop lists, not in-engine screenshots. Settings: docs/ATMOS_V78.md  |  safe spawn + SLOW MODE in contact_sheet_390w.png", font=font("Rajdhani-Medium.ttf", 17), fill=MUTED)
    sheet.save(OUT / "contact_sheet.png")
    print("wrote promo/atmos_v78/contact_sheet.png", sheet.size)

    # 2) Phone portrait width sheet: 390 px wide (readable on a phone), 8 tiles (safe, p1..p6, slow mode).
    pw = 390
    tw, th = 390, 180
    hh, ch, ph, fh = 78, 46, 12, 46
    items = [("safe_spawn_844x390.png", "SAFE ZONE - spawn plaza", "Blue Hour Hub  |  cyan #00D4FF + blue #1E90FF  |  fog 210-900", (0, 212, 255)),
             ("p1_844x390.png", "p1 Newsstand Alley - Golden Hour Market", "The Sound of Your Heart  |  #FF8A2B  |  17:25", (255, 138, 43)),
             ("p2_844x390.png", "p2 Bookstore Row - Blue Hour Study Hall", "Lookism  |  #00D4FF  |  18:15", (0, 212, 255)),
             ("p3_844x390.png", "p3 Print House - Ink Press Dusk", "Wind Breaker  |  #C8F53A  |  18:35", (200, 245, 58)),
             ("p4_844x390.png", "p4 Webtoon Studio - Violet Gallery Night", "Noblesse  |  #5B33D6  |  18:55", (120, 96, 240)),
             ("p5_844x390.png", "p5 Archive Tower - Harbor Mist Teal", "Tower of God  |  #14C7B0  |  18:45", (20, 199, 176)),
             ("p6_844x390.png", "p6 Finale Spire - Crimson Rift Night", "Solo Leveling  |  #F0384B  |  19:20", (240, 56, 75)),
             ("p2_slowmode_844x390.png", "p2 SLOW MODE - same speed", "Bloom OFF, sun rays OFF, glow lights OFF, atmosphere 0.12", (160, 190, 220))]
    H2 = hh + len(items) * (th + ch + ph) + fh
    sheet2 = Image.new("RGB", (pw, H2), (5, 20, 40))
    d2 = ImageDraw.Draw(sheet2)
    d2.text((12, 8), "0.78.0 LIGHTING", font=font("Rajdhani-Bold.ttf", 22), fill=WHITE)
    d2.text((12, 32), "+ ATMOSPHERE", font=font("Rajdhani-Bold.ttf", 22), fill=CYAN)
    d2.text((12, 56), "Phone 844x390 tiles  |  see docs/ATMOS_V78.md", font=font("Rajdhani-Medium.ttf", 14), fill=MUTED)
    y = hh
    for name, title, sub, col in items:
        im = Image.open(OUT / name).convert("RGB").resize((tw, th), Image.LANCZOS)
        sheet2.paste(im, (0, y))
        d2.rectangle((0, y, 4, y + th), fill=col)
        d2.text((10, y + th + 4), title, font=font("Rajdhani-Bold.ttf", 17), fill=WHITE)
        d2.text((10, y + th + 24), sub, font=font("Rajdhani-Medium.ttf", 14), fill=MUTED)
        y += th + ch + ph
    d2.text((12, H2 - fh + 10), "Not an in-engine screenshot (no Studio in cloud chat).", font=font("Rajdhani-Medium.ttf", 14), fill=MUTED)
    sheet2.save(OUT / "contact_sheet_390w.png")
    print("wrote promo/atmos_v78/contact_sheet_390w.png", sheet2.size)


def write_report(report: dict):
    lines = []
    lines.append("ATMOSPHERE PASS 0.78.0 (Roblox v70) - prototype render report")
    lines.append("Ray-cast proxy renders from the real place coordinates and devtools/zonedetail/zone_p*.json.")
    lines.append("Not in-engine screenshots: no Roblox Studio in the cloud chat. Shadows are not modelled.")
    lines.append("")
    lines.append("Profiles (docs/ATMOS_V78.md tables are the same numbers):")
    for key in ("safe", "p1", "p2", "p3", "p4", "p5", "p6"):
        p = PROFILES[key]
        lines.append(
            f"  {key:4s} {p['mood']:22s} clock {clock_hm(p['clockTime'])}  brightness {p['brightness']:.2f}  ambient {p['ambient']}  outdoor {p['outdoorAmbient']}  "
            f"fog {p['fogColor']} {p['fogStart']}-{p['fogEnd']}  atm {p['atmosphere']['density']:.2f}/{p['atmosphere']['haze']:.2f}  "
            f"bloom {p['bloom']['intensity']:.2f}/{p['bloom']['size']}/{p['bloom']['threshold']:.2f}  grade {p['grade']['brightness']:+.2f}/{p['grade']['contrast']:.2f}/{p['grade']['saturation']:+.2f} {p['grade']['tintColor']}"
        )
    s = SLOW_PROFILE
    lines.append(
        f"  slow SLOW MODE              clock {clock_hm(s['clockTime'])}  brightness {s['brightness']:.2f}  ambient {s['ambient']}  outdoor {s['outdoorAmbient']}  "
        f"fog {s['fogColor']} {s['fogStart']}-{s['fogEnd']}  atm {s['atmosphere']['density']:.2f}/{s['atmosphere']['haze']:.2f}  bloom OFF  sun rays OFF  grade {s['grade']['brightness']:+.2f}/{s['grade']['contrast']:.2f}/{s['grade']['saturation']:+.2f}"
    )
    lines.append("")
    gd = 0.0
    for key in ("p1", "p2", "p3", "p4", "p5", "p6"):
        if report.get(key):
            gd = report[key]["metrics"].get("guardian_distance", 0.0)
            break
    lines.append(f"Guardian readability check in the renders (dark proxy {gd:.0f} studs ahead of the camera in the")
    lines.append("zone shots, 194 studs in the safe spawn shot; no shadows modelled):")
    lines.append("  zone  guardian_lum  road_lum  contrast_ratio  fog_at_guardian  fog_at_lane_end(198)  verdict")
    ok_all = True
    for key in ("p1", "p2", "p3", "p4", "p5", "p6", "slow"):
        entry = report.get(key)
        if not entry:
            continue
        m = entry["metrics"]
        p = entry["profile"]
        fog_end = max(0.0, min(1.0, (198.0 - p["fogStart"]) / max(1.0, p["fogEnd"] - p["fogStart"])))
        ok = (m.get("contrast", 0) >= 2.0) and (m.get("guardian_lum", 0) >= 0.10) and fog_end <= 0.15
        ok_all = ok_all and ok
        lines.append(
            f"  {key:4s}  {m.get('guardian_lum', 0):.3f}         {m.get('road_lum', 0):.3f}     {m.get('contrast', 0):.2f}            {m.get('fog_at_guardian', 0) * 100:.1f}%           {fog_end * 100:.1f}%                {'PASS' if ok else 'FAIL'}"
        )
    safe = report.get("safe")
    if safe:
        m = safe["metrics"]
        lines.append(f"  safe (spawn shot)  guardian_lum {m.get('guardian_lum', 0):.3f}  road_lum {m.get('road_lum', 0):.3f}  contrast {m.get('contrast', 0):.2f}  distance {m.get('guardian_distance', 0)} studs  fog_at_guardian {m.get('fog_at_guardian', 0) * 100:.1f}%  {'PASS' if (m.get('contrast', 0) >= 2.0 and m.get('guardian_lum', 0) >= 0.10 and m.get('fog_at_guardian', 0) <= 0.15) else 'FAIL'}")
    b = report.get("before")
    if b:
        m = b["metrics"]
        lines.append(f"  before 0.76.0 (p2): guardian_lum {m.get('guardian_lum', 0):.3f}  road_lum {m.get('road_lum', 0):.3f}  contrast {m.get('contrast', 0):.2f}  fog_at_guardian {m.get('fog_at_guardian', 0) * 100:.1f}%")
    lines.append(f"  readability check: {'PASS' if ok_all else 'FAIL'}")
    lines.append("")
    lines.append("Files:")
    for path in sorted(OUT.glob("*.png")):
        im = Image.open(path)
        lines.append(f"  {path.name:34s} {im.width}x{im.height}  {path.stat().st_size // 1024} KB")
    lines.append("")
    lines.append("Cost against docs/PERF_V67.md (expected after the publisher applies the pass):")
    lines.append("  parts: 2,027 -> 2,055 saved Workspace (+28 light hosts), +893 runtime = 2,948 / 3,000 cap")
    lines.append("  draw-call proxies: 2,949 / 3,000 cap (+0: the 28 host parts have Transparency 1)")
    lines.append("  saved Workspace lights: 13 -> 41 (28 new PointLights, all Shadows=false, Enabled=false at rest)")
    lines.append("  new lights enabled at once: 4 (8 near the safe zone line); 0 in SLOW MODE")
    lines.append("  per-frame loops: 5 / 5 (unchanged); new zone check is a 2 Hz task.wait timer")
    lines.append("  particle emitters: 12 peak / 12 (unchanged, none added); viewport frames: 6 / 6 (unchanged)")
    lines.append("  per-player bytes/s: 44 idle / 128 cap, 3,884 at 8 training players / 4,096 cap (unchanged)")
    lines.append("  post effects: Bloom + SunRays + ColorGrade + Atmosphere + Sky (already in the place); SLOW MODE: ColorGrade + Atmosphere 0.12 only")
    lines.append("")
    lines.append("New asset ids: none. The existing Sky skybox ids stay (6444884337, 6444884785, 6412503613, 6196665106, 6444320592).")
    (OUT / "report.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("wrote promo/atmos_v78/report.txt")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--stage", default="all", choices=["render", "sheets", "all"])
    ap.add_argument("--only", default="")
    ap.add_argument("--ss", type=float, default=1.3)
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    report = {}
    metrics_path = OUT / "render_metrics.json"
    if metrics_path.exists():
        report = json.loads(metrics_path.read_text(encoding="utf-8"))
    if args.stage in ("render", "all"):
        jobs = [x.strip() for x in args.only.split(",") if x.strip()] or ["p1", "p2", "p3", "p4", "p5", "p6", "safe", "slow", "before"]
        report = do_render(jobs, args.ss)
        report = json.loads(metrics_path.read_text(encoding="utf-8"))
    if args.stage in ("sheets", "all"):
        need = ["before_076_844x390.png", "p2_844x390.png"] + [f"p{i}_844x390.png" for i in range(1, 7)] + ["safe_spawn_844x390.png", "p2_slowmode_844x390.png"]
        missing = [n for n in need if not (OUT / n).exists()]
        if missing:
            raise SystemExit("missing tiles for sheets: " + ", ".join(missing))
        make_before_after()
        make_contact_sheets(report)
        write_report(report)


if __name__ == "__main__":
    main()
