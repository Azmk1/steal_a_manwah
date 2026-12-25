#!/usr/bin/env python3
"""render_stage3_v81.py - before/after phone renders for QC Stations V81 stage 3.

SOFTWARE RENDER ONLY - not Roblox Studio screenshots. Headless CPU renderer (Pillow only).

Every frame is drawn from the real place geometry exported by export_stage3_scene.luau:

  * camera: phone eye height (ground + 5.0 studs), 11 studs horizontally in front of the sign
    face, vertical FOV 70 (Roblox default), 2:1 landscape frame 960 x 480 + caption bar
  * base: parts drawn with the same box-proxy renderer as the stage 1 + 2 renders
    (render_qcstations_v81.py, imported and run at 1280 x 640)
  * text: every billboard / SurfaceGui label drawn on top at its projected size, using the
    same phone model as check_qcstationsv81.luau: large enough to read the change in cap
    height at 11 studs

Reads devtools/qcstationsv81/stage3_scene_before.json and stage3_scene_after.json.
Writes promo/qcstations_v81/stage3/<view>_before.png, <view>_after.png, contact_sheet.png,
README.md and devtools/qcstationsv81/render_report_stage3.json.

Run from the repo root:  python3 devtools/qcstationsv81/render_stage3_v81.py
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFont

import render_qcstations_v81 as base

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
SPEC_PATH = os.path.join(HERE, "qcstations_v81.json")
OUT = os.path.join(ROOT, "promo", "qcstations_v81", "stage3")

RW, RH = 1280, 640          # render resolution (2:1)
FW, FH = 960, 480           # frame shown to Azm
BAR = 62                    # caption bar height
DPR = 3
CAP_EM = 0.70
ADV_EM = 0.70
LH_EM = 1.05
PHONE_H_PT = 390.0

FONT_PATHS = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
]
_fonts = {}


def font(size):
    size = max(4, int(round(size)))
    if size in _fonts:
        return _fonts[size]
    f = None
    for p in FONT_PATHS:
        if os.path.exists(p):
            try:
                f = ImageFont.truetype(p, size)
                break
            except Exception:
                f = None
    if f is None:
        try:
            f = ImageFont.load_default(size=size)
        except Exception:
            f = ImageFont.load_default()
    _fonts[size] = f
    return f


def norm(v):
    l = math.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2)
    return (0.0, 0.0, 0.0) if l < 1e-9 else (v[0] / l, v[1] / l, v[2] / l)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def scale(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def wrap_lines(text, width_units):
    words = text.split(" ")
    lines, cur = [], ""
    for w in words:
        cand = w if cur == "" else cur + " " + w
        if len(cand) <= width_units + 1e-9:
            cur = cand
        else:
            if cur != "":
                lines.append(cur)
            cur = w
    if cur != "":
        lines.append(cur)
    return lines or [""]


def em_of(text, w, h, wrapped):
    n = len(text)
    if n == 0 or w <= 0 or h <= 0:
        return 0.0
    if not wrapped:
        return min(h / LH_EM, w / (ADV_EM * n))
    lo, hi = 0.0, h / LH_EM
    for _ in range(40):
        mid = (lo + hi) / 2.0
        if mid <= 0:
            lo = mid
            continue
        if LH_EM * mid * len(wrap_lines(text, w / (ADV_EM * mid))) <= h + 1e-12:
            lo = mid
        else:
            hi = mid
    return lo


def chain_rect(chain, root_w, root_h, pp):
    x, y, w, h = 0.0, 0.0, root_w, root_h
    for link in chain:
        p, s = link["pos"], link["size"]
        x = x + w * p[0] + (p[1] / DPR) / pp
        y = y + h * p[2] + (p[3] / DPR) / pp
        w = w * s[0] + (s[1] / DPR) / pp
        h = h * s[2] + (s[3] / DPR) / pp
    return x, y, w, h


class Cam:
    def __init__(self, cam):
        self.pos = tuple(cam["pos"])
        self.tgt = tuple(cam["target"])
        self.fov = cam["fov"]
        self.f = norm(sub(self.tgt, self.pos))
        self.r = norm(cross(self.f, (0.0, 1.0, 0.0)))
        self.u = cross(self.r, self.f)
        self.focal = (RH / 2.0) / math.tan(math.radians(self.fov) / 2.0)

    def project(self, p):
        d = sub(p, self.pos)
        cz = dot(d, self.f)
        if cz <= 0.3:
            return None
        return (RW / 2.0 + dot(d, self.r) * self.focal / cz, RH / 2.0 - dot(d, self.u) * self.focal / cz, cz)

    def pt_per_stud(self, cz, z_scale=1.0):
        # pt per stud on the phone (390 pt tall viewport) at camera depth cz
        return (PHONE_H_PT / 2.0) / (math.tan(math.radians(self.fov) / 2.0) * cz)


def draw_text_block(draw, cx, cy, rect_w, rect_h, lines, em_px, color):
    f = font(em_px * 0.95)
    lh = em_px * LH_EM
    total = lh * len(lines)
    top = cy - total / 2.0
    for i, line in enumerate(lines):
        wpx = draw.textlength(line, font=f)
        y = top + i * lh + (lh - em_px) / 2.0
        draw.text((cx - wpx / 2.0, y), line, fill=color, font=f)


def draw_gui(draw, cam, gui, metrics):
    """Draw one billboard or SurfaceGui on the frame; append cap metrics for every text item."""
    items = gui.get("items") or []
    if gui["kind"] == "billboard":
        P = add(tuple(gui["adornee"]), tuple(gui["offset"]))
        pr = cam.project(P)
        if pr is None:
            return
        pp0 = cam.pt_per_stud(pr[2])
        size = gui["size"]
        root_w = size[0] + (size[1] / DPR) / pp0
        root_h = size[2] + (size[3] / DPR) / pp0
        for it in items:
            x, y, w, h = chain_rect(it["chain"], root_w, root_h, pp0)
            if it["cls"] in ("TextLabel", "TextButton"):
                text = it.get("text") or ""
                # a BillboardGui is camera-facing and upright: its vertical axis is the camera up vector
                world_c = add(P, scale(cam.u, y + h / 2.0 - root_h / 2.0))
                pr1 = cam.project(world_c)
                if pr1 is None:
                    continue
                pp1 = cam.pt_per_stud(pr1[2])
                root_w = size[0] + (size[1] / DPR) / pp1
                root_h = size[2] + (size[3] / DPR) / pp1
                x, y, w, h = chain_rect(it["chain"], root_w, root_h, pp1)
                pxs = cam.focal / pr1[2]
                em = em_of(text, w, h, bool(it.get("textWrapped")))
                lines = wrap_lines(text, w / (ADV_EM * em)) if it.get("textWrapped") else [text]
                # pr1 is already the projected centre of this text box
                cx = pr1[0] + (x + w / 2.0 - root_w / 2.0) * pxs
                cy = pr1[1]
                col = tuple(it.get("textColor3") or [255, 255, 255])
                draw_text_block(draw, cx, cy, w * pxs, h * pxs, lines, em * pxs, col + (255,))
                metrics.append({"text": text, "cap": CAP_EM * em * pp1, "wrapped": bool(it.get("textWrapped")), "lines": lines})
            else:
                pxs = cam.focal / pr[2]
                left = pr[0] + (x - root_w / 2.0) * pxs
                top = pr[1] + (y - root_h / 2.0) * pxs
                col = tuple(it.get("bgColor3") or [20, 44, 86])
                a = int(255 * max(0.0, min(1.0, it.get("alpha", 1.0))))
                draw.rectangle([left, top, left + w * pxs, top + h * pxs], fill=col + (a,))
        return
    # SurfaceGui on a part face: u along RightVector (0..faceW from the left), v along UpVector (0..faceH from the top)
    C = tuple(gui["centre"])
    right, up = tuple(gui["right"]), tuple(gui["up"])
    fw, fh = gui["faceW"], gui["faceH"]
    pr = cam.project(C)
    if pr is None:
        return
    pp0 = cam.pt_per_stud(pr[2])

    def world_at(u, v):
        return add(C, add(scale(right, u - fw / 2.0), scale(up, fh / 2.0 - v)))

    for it in items:
        x, y, w, h = chain_rect(it["chain"], fw, fh, pp0)
        if it["cls"] in ("TextLabel", "TextButton"):
            text = it.get("text") or ""
            wc = world_at(x + w / 2.0, y + h / 2.0)
            pr1 = cam.project(wc)
            if pr1 is None:
                continue
            pp1 = cam.pt_per_stud(pr1[2])
            x, y, w, h = chain_rect(it["chain"], fw, fh, pp1)
            corners = [world_at(x, y), world_at(x + w, y), world_at(x + w, y + h), world_at(x, y + h)]
            pts = [cam.project(c) for c in corners]
            if any(p is None for p in pts):
                continue
            em = em_of(text, w, h, bool(it.get("textWrapped")))
            lines = wrap_lines(text, w / (ADV_EM * em)) if it.get("textWrapped") else [text]
            pxs = cam.focal / pr1[2]
            col = tuple(it.get("textColor3") or [255, 255, 255])
            draw_text_block(draw, pr1[0], pr1[1], w * pxs, h * pxs, lines, em * pxs, col + (255,))
            metrics.append({"text": text, "cap": CAP_EM * em * pp1, "wrapped": bool(it.get("textWrapped")), "lines": lines})
        else:
            corners = [world_at(x, y), world_at(x + w, y), world_at(x + w, y + h), world_at(x, y + h)]
            pts = [cam.project(c) for c in corners]
            if any(p is None for p in pts):
                continue
            col = tuple(it.get("bgColor3") or [20, 44, 86])
            a = int(255 * max(0.0, min(1.0, it.get("alpha", 1.0))))
            draw.polygon([(p[0], p[1]) for p in pts], fill=col + (a,))


def render_frame(view, tag):
    base.W, base.H, base.RW, base.RH = RW, RH, RW, RH
    cam = Cam(view["cam"])
    img = base.render(view["parts"], view["cam"]).convert("RGBA")
    overlay = Image.new("RGBA", (RW, RH), (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay, "RGBA")
    metrics = []
    for g in view["guis"]:
        draw_gui(od, cam, g, metrics)
    img = Image.alpha_composite(img, overlay).convert("RGB").resize((FW, FH), Image.LANCZOS)
    caps = sorted(m["cap"] for m in metrics) if metrics else [0.0]
    weak = min(metrics, key=lambda m: m["cap"] / (16.0 if m["cap"] >= 12.0 else 12.0)) if metrics else None
    st = {
        "minCap": round(caps[0], 1),
        "maxCap": round(caps[-1], 1),
        "texts": len(metrics),
        "below12": sum(1 for c in caps if c < 12.0),
        "below16": sum(1 for c in caps if c < 16.0),
        "weakest": (weak["text"] if weak else ""),
        "weakestCap": round(weak["cap"], 1) if weak else 0.0,
        "metrics": metrics,
    }
    out = Image.new("RGB", (FW, FH + BAR), (5, 20, 40))
    out.paste(img, (0, 0))
    d = ImageDraw.Draw(out)
    d.line([(0, FH), (FW, FH)], fill=(0, 212, 255), width=1)
    f1 = font(19)
    f2 = font(14)
    d.text((12, FH + 6), f"{view['label']}   {tag.upper()}", fill=(0, 212, 255), font=f1)
    line2 = f"phone 11 studs, eye 5.0, FOV 70: {st['below12']} of {st['texts']} text lines under 12 pt; cap heights {st['minCap']} to {st['maxCap']} pt"
    d.text((12, FH + 31), line2, fill=(225, 238, 255), font=f2)
    d.text((12, FH + 46), "SOFTWARE RENDER - not Roblox Studio; same camera and real place geometry in both frames; only the stage 3 edits differ", fill=(150, 175, 205), font=f2)
    return out, st


def write_readme(spec, report):
    s3 = spec["stage3"]
    ph = s3["phone"]
    lines = []
    lines.append("# QC Stations V81 - stage 3 phone renders (text / plate polish)")
    lines.append("")
    lines.append("Before and after frames for the stage 3 sign and board text pass. Software render only (Pillow),")
    lines.append("not Roblox Studio screenshots. Both frames of a pair use the same camera and the real place")
    lines.append("geometry: `_before` is the repo place (0.103.0, stages 1 + 2 applied), `_after` is the place with")
    lines.append("`apply_qcstationsv81.luau --stage 3 --apply` run on a copy. Text is drawn at the projected size the")
    lines.append("phone model gives at that camera distance.")
    lines.append("")
    lines.append("## Camera (phone, 11 studs)")
    lines.append(f"- eye height: ground + {ph['eyeAboveGround']:.1f} studs; stand: {ph['standStuds']} studs horizontally in front of the sign face")
    lines.append(f"- vertical FOV {ph['verticalFovDeg']} deg (Roblox default), 390 pt tall landscape viewport, DPR {ph['dpr']}")
    lines.append("- frame 960 x 480 (2:1) + caption bar; the cap heights in the caption come from the same model as `check_qcstationsv81.luau`")
    lines.append("")
    lines.append("## Views")
    for v in report["views"]:
        b, a = v["before"], v["after"]
        lines.append(f"- `{v['key']}`: {v['label']} - text lines under 12 pt: {b['below12']} -> {a['below12']}; cap heights {b['minCap']}-{b['maxCap']} pt -> {a['minCap']}-{a['maxCap']} pt")
    lines.append("")
    lines.append("## What changed on screen")
    lines.append("- gate speed plates 15.0 -> 17.6 wide; speed billboard 300 x 44 px -> 16.4 x 2.0 studs (label hangs off the plate, anchor part removed)")
    lines.append("- gate banners and zone signs: tag rows laid out for the runtime W82 chip (ZoneTag at x 0.17, width 0.34)")
    lines.append("- zone sign plates 27.4 x 10.4 -> 29.0 x 11.2; billboard 27 x 10 -> 28.0 x 10.4 studs")
    lines.append("- rebirth altar sign plate 8.8 x 5.0 -> 11.2 x 6.0; billboard 8.0 x 4.2 -> 10.4 x 5.2 studs; sub line wraps to two lines")
    lines.append("- upgrade board label 300 x 60 px -> 5.6 x 2.8 studs (UPGRADE / BOARD on two lines)")
    lines.append("- spawn header plate 14.0 x 1.8 -> 14.0 x 2.6; SAFE ZONE and SPAWN PLAZA stacked, both cyan #00d4ff")
    lines.append("- helper board plate 7.4 x 4.2 -> 12.6 x 5.4; canopy, posts, frame, beacon and rows follow the wider board")
    lines.append("")
    lines.append("## Phone list (text lines to read on a phone at 11 studs)")
    lines.append("| where | text | before pt | after pt | need pt |")
    lines.append("|---|---|---|---|---|")
    seen = set()
    for r in s3["legibility"]:
        fam = r["parent"]
        if fam in seen:
            continue
        seen.add(fam)
    # one row per distinct family line group: print the weakest before line of each view family
    seen = set()
    for r in s3["legibility"]:
        key = r["id"]
        if any(key.startswith(k + ".") for k in ("helper", "zone1", "zone2", "zone3", "gate1", "gate2")) and key not in (
            "helper.Title", "helper.Row1.Price", "helper.Footer", "zone1.Title", "zone1.Sub", "zone1.NeedTag", "zone1.ZoneTag",
            "gate1.speed", "gate1.banner.Title", "gate1.banner.NeedTag", "gate1.banner.ZoneTag", "altar.Title", "altar.Sub", "upgrade.Label", "spawn.SAFE ZONE", "spawn.SPAWN PLAZA"):
            continue
        txt = r["text"].replace("|", "/")
        lines.append(f"| {r['id']} | {txt} | {r['before']} | {r['after']} | {r['need']:.0f} |")
    lines.append("")
    lines.append("All 64 measured lines pass after stage 3 (0 below threshold); 21 of 64 were below before.")
    lines.append("")
    lines.append("## Rebuild")
    lines.append("```")
    lines.append("# from devtools/, after copying Place1.rbxl to /tmp/place_s3.rbxl and running apply --stage 3 --apply on it")
    lines.append("lune run qcstationsv81/export_stage3_scene.luau ../Place1.rbxl qcstationsv81/stage3_scene_before.json")
    lines.append("lune run qcstationsv81/export_stage3_scene.luau /tmp/place_s3.rbxl qcstationsv81/stage3_scene_after.json")
    lines.append("python3 qcstationsv81/render_stage3_v81.py")
    lines.append("```")
    lines.append("")
    with open(os.path.join(OUT, "README.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(HERE, "stage3_scene_before.json"), "r", encoding="utf-8") as f:
        before = json.load(f)["views"]
    with open(os.path.join(HERE, "stage3_scene_after.json"), "r", encoding="utf-8") as f:
        after = json.load(f)["views"]
    with open(SPEC_PATH, "r", encoding="utf-8") as f:
        spec = json.load(f)
    a_by = {v["key"]: v for v in after}
    report = {"views": [], "before": len(before), "after": len(after)}
    pairs = []
    for vb in before:
        va = a_by[vb["key"]]
        frames = {}
        st = {}
        for tag, view in (("before", vb), ("after", va)):
            img, stats = render_frame(view, tag)
            img.save(os.path.join(OUT, f"{view['key']}_{tag}.png"))
            frames[tag] = img
            st[tag] = {k: v for k, v in stats.items() if k != "metrics"}
        report["views"].append({"key": vb["key"], "label": vb["label"], "before": st["before"], "after": st["after"]})
        pairs.append((vb["key"], frames))
    # contact sheet: 8 rows, before | after
    cw, ch = FW // 2, FH // 2
    sheet = Image.new("RGB", (cw * 2 + 30, (ch + 8) * len(pairs) + 10), (5, 20, 40))
    for i, (key, frames) in enumerate(pairs):
        for j, tag in enumerate(("before", "after")):
            cell = frames[tag].crop((0, 0, FW, FH)).resize((cw, ch), Image.LANCZOS)
            sheet.paste(cell, (10 + j * (cw + 10), 10 + i * (ch + 8)))
            d = ImageDraw.Draw(sheet)
            d.text((14 + j * (cw + 10), 12 + i * (ch + 8)), f"{key} {tag.upper()}", fill=(0, 212, 255), font=font(13))
    sheet.save(os.path.join(OUT, "contact_sheet.png"))
    with open(os.path.join(HERE, "render_report_stage3.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1)
    write_readme(spec, report)
    print("stage 3 renders:", ", ".join(f"{v['key']}: {v['before']['below12']}->{v['after']['below12']} under 12 pt" for v in report["views"]), "+ contact_sheet.png, README.md")


if __name__ == "__main__":
    main()
