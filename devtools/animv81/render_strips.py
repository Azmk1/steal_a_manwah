#!/usr/bin/env python3
"""render_strips.py: side-view contact sheets for every ANIM_V81 clip (stages 1, 2 and 3), 8 frames each.

Run from the repo root:
    python3 devtools/animv81/render_strips.py
Needs Pillow (pip install pillow) and lune. Runs `lune run animv81/export_poses.luau` (from
devtools/) to sample devtools/animv81/anim_v81_sampled.json, then renders the standard R15 boxes
with simple forward kinematics on the rest pivots from anim/clips/unit_animations.clips.json.
Side view: forward (-Z) points right, up (Y) points up. Output: promo/anim_v81/<clip>_contact.png
(4x2 grid).
"""
import json
import math
import os
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
DEV = ROOT / "devtools"
OUT = ROOT / "promo" / "anim_v81"

FPS = 30
CELL_W, CELL_H = 260, 300
COLS, ROWS = 4, 2
HEADER = 56
SCALE = 46.0  # pixels per stud
GROUND_FRAC = 0.86


def load_json(path):
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def rot_x(deg):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return ((1.0, 0.0, 0.0), (0.0, c, -s), (0.0, s, c))


def mat_mul(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def mat_vec(m, v):
    return tuple(sum(m[i][k] * v[k] for k in range(3)) for i in range(3))


def vec_add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def vec_sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def build_fk(rest, joints, pose):
    """World rotation + pivot position for every R15 part at one sampled pose."""
    joint_of = {j["part1"]: j["name"] for j in joints}
    world_rot, world_pivot = {}, {}
    root = rest["HumanoidRootPart"]
    world_rot["HumanoidRootPart"] = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
    world_pivot["HumanoidRootPart"] = tuple(root["pivot"])

    order = ["LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
             "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg",
             "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
    for part in order:
        info = rest[part]
        parent = info["parent"]
        p_rot = world_rot[parent]
        p_pivot = world_pivot[parent]
        prel = tuple(info["pivot"][i] - rest[parent]["pivot"][i] for i in range(3))
        pivot = vec_add(p_pivot, mat_vec(p_rot, prel))
        joint = joint_of[part]
        j = pose["joints"][joint]
        local_rot = rot_x(j["x"])
        if joint == "Root":
            pivot = vec_add(pivot, (0.0, pose["offset"]["y"], pose["offset"]["z"]))
        world_rot[part] = mat_mul(p_rot, local_rot)
        world_pivot[part] = pivot
    return world_rot, world_pivot


def box_corners(rest, part, world_rot, world_pivot):
    info = rest[part]
    center_local = vec_sub(tuple(info["position"]), tuple(info["pivot"]))
    center = vec_add(world_pivot[part], mat_vec(world_rot[part], center_local))
    hy = info["size"][1] / 2.0
    hz = info["size"][2] / 2.0
    corners = []
    for sy, sz in ((-hy, -hz), (-hy, hz), (hy, hz), (hy, -hz)):
        off = mat_vec(world_rot[part], (0.0, sy, sz))
        corners.append((center[2] + off[2], center[1] + off[1]))  # (-Z right, Y up)
    return corners


PART_COLORS = {
    "LowerTorso": (78, 120, 170),
    "UpperTorso": (96, 148, 204),
    "Head": (236, 198, 160),
    "HumanoidRootPart": (0, 0, 0),
}


def part_color(name):
    if name in PART_COLORS:
        return PART_COLORS[name]
    if name.startswith("Left"):
        return (120, 190, 140)
    return (214, 140, 120)


def draw_frame(draw, rest, joints, frame_data, cell_x, cell_y, label, ground_y):
    pose = {"joints": frame_data["joints"], "offset": frame_data["offset"]}
    world_rot, world_pivot = build_fk(rest, joints, pose)
    cx = cell_x + CELL_W / 2
    parts = ["RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
             "LowerTorso", "UpperTorso", "RightUpperArm", "RightLowerArm", "RightHand",
             "LeftUpperArm", "LeftLowerArm", "LeftHand", "Head"]
    for name in parts:
        corners = box_corners(rest, name, world_rot, world_pivot)
        pts = [(cx + z * SCALE, ground_y - y * SCALE) for (z, y) in corners]
        draw.polygon(pts, fill=part_color(name), outline=(20, 28, 40))
    draw.text((cell_x + 8, cell_y + CELL_H - 22), label, fill=(225, 232, 240))


def render_clip(rest, joints, clip, font, small_font):
    frames_total = clip["frames"]
    picks = [round(i * frames_total / 8) for i in range(8)]
    sheet = Image.new("RGB", (CELL_W * COLS, HEADER + CELL_H * ROWS), (16, 22, 34))
    draw = ImageDraw.Draw(sheet)
    title = f"{clip['name']}  |  {frames_total} frames at {FPS} fps  |  side view, forward = right  |  8 of {frames_total} frames"
    draw.text((14, 16), title, fill=(240, 244, 250), font=font)
    for idx, frame_no in enumerate(picks):
        col, row = idx % COLS, idx // COLS
        cell_x = col * CELL_W
        cell_y = HEADER + row * CELL_H
        ground_y = cell_y + CELL_H * GROUND_FRAC
        draw.line([(cell_x + 10, ground_y), (cell_x + CELL_W - 10, ground_y)], fill=(70, 86, 110), width=2)
        draw.rectangle([cell_x + 2, cell_y + 2, cell_x + CELL_W - 3, cell_y + CELL_H - 3], outline=(38, 50, 70))
        fd = clip["frameData"][frame_no]
        label = f"f{frame_no:02d}  {fd['time']:.2f}s"
        draw_frame(draw, rest, joints, fd, cell_x, cell_y, label, ground_y)
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{clip['name']}_contact.png"
    # Small palette PNG: flat colours keep each contact sheet under 20 KB.
    sheet.quantize(colors=32, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(path, optimize=True)
    return path


def sample_poses():
    lune = os.environ.get("LUNE") or shutil.which("lune")
    if lune:
        subprocess.run([lune, "run", "animv81/export_poses.luau"], cwd=DEV, check=True)
        return
    sampled_path = DEV / "animv81" / "anim_v81_sampled.json"
    if not sampled_path.is_file():
        raise SystemExit("lune not found and anim_v81_sampled.json is missing; install lune 0.11.2 from devtools/rokit.toml")


def main():
    sample_poses()
    sampled = load_json(DEV / "animv81" / "anim_v81_sampled.json")
    rig = load_json(ROOT / "anim" / "clips" / "unit_animations.clips.json")
    rest = rig["rest"]
    joints = rig["joints"]
    try:
        font = ImageFont.truetype("DejaVuSans-Bold.ttf", 17)
        small_font = ImageFont.truetype("DejaVuSans.ttf", 14)
    except OSError:
        font = ImageFont.load_default()
        small_font = font
    for clip in sampled["clips"]:
        path = render_clip(rest, joints, clip, font, small_font)
        print("wrote", path.relative_to(ROOT))


if __name__ == "__main__":
    main()
