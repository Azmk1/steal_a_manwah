#!/usr/bin/env python3
"""render_rc2.py: renders every 0.54.0 HUD screen and panel at 640x360 and 844x390 into
promo/hudv2/v54/, using the real GuiTheme / GuiLayout / GameConfig values from
layout/dump_rc2.luau. Checks text clipping, overlaps with the jump button, left thumbstick and
raw touch buttons, and tap targets under 44 px.

Run from devtools/:
    PYTHONPATH=/tmp/pylib python3 layout/render_rc2.py
"""

import json
import os
import re
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
DEVTOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(DEVTOOLS)
OUT_DIR = os.path.join(ROOT, "promo", "hudv2", "v54")
REPORT = os.path.join(OUT_DIR, "report.txt")
FONT_DIR = os.path.join(ROOT, "promo", "trailer", "fonts")


def find_lune():
    for base in (os.path.join(ROOT, "bin"), os.path.expanduser("~/.rokit/bin")):
        cand = os.path.join(base, "lune")
        if os.path.isfile(cand):
            return cand
    return "lune"


def load_data():
    out = subprocess.run([find_lune(), "run", "layout/dump_rc2.luau"], cwd=DEVTOOLS, capture_output=True, text=True)
    if out.returncode != 0:
        sys.stderr.write(out.stdout + out.stderr)
        raise SystemExit("dump_rc2.luau failed")
    return json.loads(out.stdout.strip().splitlines()[-1])


DATA = load_data()
PAL = {k: tuple(v) for k, v in DATA["palette"].items()}
D = DATA["design"]
FH = DATA["firstHelp"]

_fonts = {}


def font(kind, size):
    name = {
        "head": "Michroma-Regular.ttf",
        "bold": "Rajdhani-Bold.ttf",
        "semi": "Rajdhani-SemiBold.ttf",
        "body": "Rajdhani-Medium.ttf",
    }[kind]
    key = (kind, int(round(size * 2)))
    if key not in _fonts:
        _fonts[key] = ImageFont.truetype(os.path.join(FONT_DIR, name), max(6, int(round(size))))
    return _fonts[key]


def blend(a, b, t):
    return tuple(int(round(a[i] * (1 - t) + b[i] * t)) for i in range(3))


ISSUES = []
TAPS = 0


def add_issue(screen, msg):
    ISSUES.append(f"{screen}: {msg}")


def overlap(a, b, gap=0):
    return not (
        a["x"] + a["w"] + gap <= b["x"]
        or b["x"] + b["w"] + gap <= a["x"]
        or a["y"] + a["h"] + gap <= b["y"]
        or b["y"] + b["h"] + gap <= a["y"]
    )


def text_w(text, f):
    b = f.getbbox(text)
    return b[2] - b[0]


def fit(text, f_kind, size, width, min_size=7):
    """Largest font size <= size that fits width on one line."""
    s = size
    while s > min_size:
        f = font(f_kind, s)
        if text_w(text, f) <= width:
            return f, s
        s -= 0.5
    f = font(f_kind, min_size)
    return f, min_size


def draw_text(d, screen, box, text, color, kind="body", size=12, align="left", valign="mid", min_size=7, wrap=False):
    """Draw text inside box dict; shrink then wrap; record CLIPPED if it cannot fit."""
    x, y, w, h = box["x"], box["y"], box["w"], box["h"]
    if w <= 1 or h <= 1:
        add_issue(screen, f"zero box for text '{text[:18]}'")
        return
    f, used = fit(text, kind, size, w, min_size)
    if text_w(text, f) > w + 0.5 and wrap:
        words = text.split()
        lines, cur = [], ""
        for word in words:
            cand = (cur + " " + word).strip()
            if text_w(cand, f) <= w or not cur:
                cur = cand
            else:
                lines.append(cur)
                cur = word
        if cur:
            lines.append(cur)
        line_h = used * 1.08
        if len(lines) * line_h > h + 0.5:
            add_issue(screen, f"CLIPPED text '{text[:26]}' ({len(lines)} lines > {h:.0f}px)")
        for i, line in enumerate(lines):
            if i * line_h + line_h > h + 1:
                break
            ty = y + i * line_h
            tx = x if align == "left" else (x + w / 2 if align == "center" else x + w)
            tx = max(x, min(tx, x + w - text_w(line, f)))
            if align == "center":
                tx = x + (w - text_w(line, f)) / 2
            elif align == "right":
                tx = x + w - text_w(line, f)
            d.text((tx, ty), line, font=f, fill=color)
        return
    tw = text_w(text, f)
    if tw > w + 0.5:
        add_issue(screen, f"CLIPPED text '{text[:26]}' ({tw:.0f} > {w:.0f}px)")
    if tw > w:
        # last resort: trim with ellipsis so render stays clean
        while len(text) > 1 and text_w(text + "..", f) > w:
            text = text[:-1]
        text += ".."
        tw = text_w(text, f)
    tx = x
    if align == "center":
        tx = x + (w - tw) / 2
    elif align == "right":
        tx = x + w - tw
    ty = y
    if valign == "mid":
        ty = y + (h - used * 1.05) / 2
    elif valign == "bottom":
        ty = y + h - used * 1.1
    d.text((tx, ty), text, font=f, fill=color)


def card(d, r, top, bottom, outline=None, radius=8, width=1, shadow=False):
    x0, y0 = int(round(r["x"])), int(round(r["y"]))
    x1, y1 = int(round(r["x"] + r["w"])), int(round(r["y"] + r["h"]))
    rad = int(round(radius))
    wd = max(1, int(round(width)))
    if shadow:
        d.rounded_rectangle([x0 + 2, y0 + 2, x1 + 2, y1 + 2], radius=rad + 1, fill=PAL["shadow"])
    d.rounded_rectangle([x0, y0, x1, y1], radius=rad, fill=blend(top, bottom, 0.5))
    d.rounded_rectangle([x0, y0, x1, y1], radius=rad, outline=outline or PAL["cyan"], width=wd)
    if top != bottom and x1 > x0 and y1 > y0:
        # simple vertical gradient overlay
        grad = Image.new("RGB", (x1 - x0, y1 - y0))
        gd = ImageDraw.Draw(grad)
        for yy in range(y1 - y0):
            gd.line([(0, yy), (x1 - x0, yy)], fill=blend(top, bottom, yy / max(1, y1 - y0 - 1)))
        mask = Image.new("L", grad.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, grad.size[0] - 1, grad.size[1] - 1], radius=rad, fill=255)
        d._image.paste(grad, (x0, y0), mask)


def button(d, screen, r, text, style="primary", kind="bold", size=12, radius=6, register=True):
    global TAPS
    colors = {
        "primary": (PAL["blue"], PAL["blueDeep"], PAL["cyan"], PAL["white"]),
        "secondary": (PAL["bgRaised"], PAL["bgCard"], PAL["cyan"], PAL["text"]),
        "danger": (PAL["red"], PAL["redDeep"], PAL["red"], PAL["white"]),
        "disabled": (PAL["disabled"], PAL["disabledDeep"], PAL["dim"], PAL["disabledText"]),
        "gold": (PAL["gold"], (150, 96, 10), PAL["gold"], PAL["ink"]),
    }[style]
    card(d, r, colors[0], colors[1], colors[2], radius=radius, width=1)
    draw_text(d, screen, {"x": r["x"] + 3, "y": r["y"] + 1, "w": r["w"] - 6, "h": r["h"] - 2}, text, colors[3], kind, size * 0.82, "center", "mid", 7)
    if register:
        TAPS += 1
        if r["w"] < 43.5 or r["h"] < 43.5:
            add_issue(screen, f"TAP target under 44 px: '{text}' {r['w']:.1f}x{r['h']:.1f}")


def new_canvas(s):
    img = Image.new("RGB", (s["w"], s["h"]), PAL["bgDeep"])
    d = ImageDraw.Draw(img)
    for y in range(s["h"]):
        d.line([(0, y), (s["w"], y)], fill=blend((5, 20, 40), (10, 25, 50), y / max(1, s["h"] - 1)))
    return img, d


def thumb_zone(s):
    return {"x": 10, "y": s["h"] - 120, "w": 150, "h": 110}


def draw_jump(d, s):
    j = s["jump"]
    d.ellipse([j["x"], j["y"], j["x"] + j["w"], j["y"] + j["h"]], fill=(40, 48, 64), outline=(230, 214, 150), width=3)
    draw_text(d, "hud", {"x": j["x"], "y": j["y"], "w": j["w"], "h": j["h"]}, "JUMP", (235, 225, 190), "semi", 11, "center")


def draw_thumb(d, s):
    t = thumb_zone(s)
    cx, cy = t["x"] + 64, t["y"] + 56
    d.ellipse([cx - 56, cy - 56, cx + 56, cy + 56], fill=(18, 28, 44), outline=(110, 130, 160), width=2)
    d.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], fill=(60, 76, 100), outline=(180, 196, 220), width=2)


def draw_raw_controls(d, s, dim=False):
    raw = s["raw"]
    names = [("pull", "PULL"), ("train", "TRAIN"), ("sprint", "SPRINT"), ("slide", "SLIDE"), ("dodge", "DODGE")]
    for key, label in names:
        r = raw[key]
        card(d, r, (45, 68, 100) if dim else (30, 58, 96), (20, 38, 64), (100, 130, 170) if dim else PAL["cyan"], radius=14, width=2)
        draw_text(d, "hud", {"x": r["x"], "y": r["y"], "w": r["w"], "h": r["h"]}, label, PAL["muted"] if dim else PAL["white"], "bold", 12, "center")
    draw_jump(d, s)
    draw_thumb(d, s)


def draw_hud(d, s, screen, show_goal=True, dim=False):
    sc = s["scale"]
    hl = s["layout"]
    colW = 390
    margin = D["margin"]
    # top bar
    top = {"x": margin * sc, "y": hl["topBarY"] * sc, "w": (colW - margin * 2) * sc, "h": hl["topBarH"] * sc}
    card(d, top, PAL["bgCard"], PAL["bgMid"], PAL["dim"] if dim else PAL["cyan"], radius=10, width=1, shadow=True)
    draw_text(d, screen, {"x": top["x"] + 8, "y": top["y"] + 4, "w": top["w"] - 16, "h": top["h"] / 2 - 4}, "$12,480", PAL["gold"], "bold", 18 * sc + 3, "left", "mid", 8)
    draw_text(d, screen, {"x": top["x"] + 8, "y": top["y"] + top["h"] / 2, "w": top["w"] - 16, "h": top["h"] / 2 - 4}, "124 SPEED  ·  ZONE 2/6", PAL["cyanSoft"], "semi", 12 * sc + 2, "left", "mid", 8)
    # action grid (4 x 2)
    labels = ["PACK", "UNITS", "DAILY", "LEADERBOARD", "INV", "SHOP", "INDEX", "REBIRTH"]
    for i, label in enumerate(labels):
        col = i % 4
        row = i // 4
        r = {
            "x": (margin + col * (hl["actionW"] + 6)) * sc,
            "y": (hl["actionsY"] + row * (hl["actionH"] + 6)) * sc,
            "w": hl["actionW"] * sc,
            "h": hl["actionH"] * sc,
        }
        button(d, screen if not dim else "hud_bg", r, label, "disabled" if dim else ("danger" if label == "REBIRTH" else ("primary" if i == 0 else "secondary")), size=14, register=not dim)
        if show_goal and label == "UNITS":
            pass
    # utility row: SLOW MODE pill + TRAILS + SUMMON
    slow_w = 150
    r = {"x": margin * sc, "y": hl["utilityY"] * sc, "w": slow_w * sc, "h": hl["utilH"] * sc}
    card(d, r, PAL["bgCard"], PAL["bgMid"], PAL["dim"] if dim else PAL["cyan"], radius=10, width=1)
    sw_w, sw_h = 52 * sc, max(18, hl["utilH"] * sc - 10)
    sw = {"x": r["x"] + 4, "y": r["y"] + (r["h"] - sw_h) / 2, "w": sw_w, "h": sw_h}
    d.rounded_rectangle([sw["x"], sw["y"], sw["x"] + sw["w"], sw["y"] + sw["h"]], radius=sw["h"] / 2, fill=PAL["blueDeep"], outline=PAL["cyan"], width=1)
    kx = sw["x"] + sw["w"] - sw["h"] + 2
    d.ellipse([kx, sw["y"] + 2, kx + sw["h"] - 4, sw["y"] + sw["h"] - 2], fill=PAL["cyanSoft"])
    draw_text(d, screen if not dim else "hud_bg", {"x": sw["x"] + sw["w"] + 3, "y": r["y"], "w": r["w"] - sw_w - 10, "h": r["h"]}, "SLOW MODE", PAL["text"], "semi", 11, "left", "mid", 7)
    for name, dx in (("TRAILS", 156), ("SUMMON", 266)):
        br = {"x": (margin + dx) * sc, "y": hl["utilityY"] * sc, "w": 104 * sc, "h": hl["utilH"] * sc}
        button(d, screen if not dim else "hud_bg", br, name, "disabled" if dim else "secondary", size=12, register=not dim)
    # goal card
    if show_goal and not dim:
        g = s["goal"]
        card(d, g, PAL["bgCard"], PAL["bgChip"], PAL["cyan"], radius=10, width=1, shadow=True)
        pad = 14 * sc
        draw_text(d, screen, {"x": g["x"] + pad, "y": g["y"] + 7 * sc, "w": g["w"] - pad * 2, "h": 19 * sc}, "Hatch your first unit", PAL["cyanSoft"], "head", 12 * sc, "left", "mid", 6)
        draw_text(d, screen, {"x": g["x"] + pad, "y": g["y"] + 26 * sc, "w": g["w"] - pad * 2, "h": 18 * sc}, "Steal a card and tap your plot.", PAL["white"], "bold", 12 * sc, "left", "mid", 6)
        bar = {"x": g["x"] + pad, "y": g["y"] + FH["goalBarY"] * sc, "w": g["w"] - pad * 2, "h": FH["goalBarHeight"] * sc}
        d.rounded_rectangle([bar["x"], bar["y"], bar["x"] + bar["w"], bar["y"] + bar["h"]], radius=2, fill=PAL["bgInner"], outline=PAL["blue"], width=1)
        d.rounded_rectangle([bar["x"], bar["y"], bar["x"] + bar["w"] * 0.5, bar["y"] + bar["h"]], radius=2, fill=PAL["cyan"])
        thumb = thumb_zone(s)
        jump = s["jump"]
        for ctl_name, ctl in (("left thumbstick", thumb), ("jump button", jump)):
            if overlap(g, ctl, 2):
                add_issue(screen, f"OVERLAP GoalCard with {ctl_name}")
        for key, label in (("pull", "PULL"), ("train", "TRAIN"), ("sprint", "SPRINT"), ("slide", "SLIDE"), ("dodge", "DODGE")):
            if overlap(g, s["raw"][key], 2):
                add_issue(screen, f"OVERLAP GoalCard with {label}")
    # action/utility overlap checks against thumb / jump
    if not dim:
        thumb = thumb_zone(s)
        jump = s["jump"]
        for i, label in enumerate(labels):
            col, row = i % 4, i // 4
            r = {"x": (margin + col * (hl["actionW"] + 6)) * sc, "y": (hl["actionsY"] + row * (hl["actionH"] + 6)) * sc, "w": hl["actionW"] * sc, "h": hl["actionH"] * sc}
            if overlap(r, jump, 2):
                add_issue(screen, f"OVERLAP action {label} with jump button")
            if overlap(r, thumb, 2):
                add_issue(screen, f"OVERLAP action {label} with left thumbstick")
        if overlap(r, thumb, 2):
            add_issue(screen, "OVERLAP utility row with left thumbstick")


def draw_backdrop_panel(s, screen, title, rows, footer=None, custom=None, empty=None):
    img, d = new_canvas(s)
    draw_hud(d, s, "bg_" + screen, show_goal=False, dim=True)
    p = s["panel"]
    card(d, p, PAL["bgMid"], PAL["bgDeep"], PAL["cyan"], radius=10, width=1.5, shadow=True)
    header_h = max(26, D["panelHeader"] * s["scale"])
    d.line([(p["x"] + 10, p["y"] + header_h), (p["x"] + p["w"] - 10, p["y"] + header_h)], fill=PAL["cyan"], width=1)
    pad = max(6, D["margin"] * s["scale"])
    close = {"x": p["x"] + p["w"] - pad - 44, "y": p["y"] + max(2, (header_h - 44) / 2), "w": 44, "h": 44}
    title_box = {"x": p["x"] + pad + 2, "y": p["y"] + 4, "w": close["x"] - p["x"] - pad - 8, "h": header_h - 8}
    draw_text(d, screen, title_box, title, PAL["white"], "head", 16 * s["scale"] + 3, "left", "mid", 8)
    button(d, screen, close, "X", "secondary", size=12)
    if overlap(p, s["jump"], 1):
        add_issue(screen, "OVERLAP panel with jump button")
    content = {"x": p["x"] + pad, "y": p["y"] + header_h + pad, "w": p["w"] - pad * 2, "h": p["h"] - header_h - pad * 2}
    if empty:
        card(d, content, PAL["bgChip"], PAL["bgInner"], PAL["dim"], radius=8, width=1)
        draw_text(d, screen, {"x": content["x"] + pad, "y": content["y"] + content["h"] * 0.2, "w": content["w"] - pad * 2, "h": content["h"] * 0.28}, empty[0], PAL["cyanSoft"], "head", 14 * s["scale"] + 3, "center", "mid", 8)
        draw_text(d, screen, {"x": content["x"] + pad, "y": content["y"] + content["h"] * 0.48, "w": content["w"] - pad * 2, "h": content["h"] * 0.4}, empty[1], PAL["muted"], "body", 13 * s["scale"] + 2, "center", "top", 8, wrap=True)
        return img
    if custom:
        custom(d, screen, content, pad)
        return img
    row_h = max(50, 62 * s["scale"])
    y = content["y"]
    shown = 0
    total = len(rows)
    for row in rows:
        if y + row_h > content["y"] + content["h"] + row_h * 0.35:
            break
        r = {"x": content["x"], "y": y, "w": content["w"], "h": row_h - 4}
        card(d, r, PAL["bgCard"], PAL["bgChip"], blend(PAL["bgRaised"], PAL["cyan"], 0.35), radius=8, width=1)
        btn_list = row.get("buttons") or []
        right_w = 0
        for text, style, bw in btn_list:
            right_w += bw + 4
        text_w_avail = max(20, r["w"] - 12 - right_w - 8)
        draw_text(d, screen, {"x": r["x"] + 8, "y": r["y"] + 3, "w": text_w_avail, "h": min(20, r["h"] * 0.48)}, row["title"], PAL["text"], "bold", 14 * s["scale"] + 3, "left", "mid", 7)
        if row.get("sub"):
            draw_text(d, screen, {"x": r["x"] + 8, "y": r["y"] + r["h"] * 0.46, "w": text_w_avail, "h": r["h"] * 0.5}, row["sub"], PAL["muted"], "body", 12 * s["scale"] + 2, "left", "mid", 7, wrap=True)
        bx = r["x"] + r["w"] - 6
        bh = max(44, r["h"] - 6)
        if bh > r["h"] - 2:
            bh = max(44, r["h"] - 2)
        for text, style, bw in reversed(btn_list):
            br = {"x": bx - bw, "y": r["y"] + (r["h"] - bh) / 2, "w": bw, "h": min(bh, r["h"] - 2)}
            button(d, screen, br, text, style, size=12)
            bx -= bw + 4
        y += row_h
        shown += 1
    if shown < total:
        sb = {"x": p["x"] + p["w"] - 5, "y": content["y"], "w": 3, "h": content["h"]}
        d.rounded_rectangle([sb["x"], sb["y"], sb["x"] + sb["w"], sb["y"] + sb["h"]], radius=1, fill=PAL["bgInner"])
        th = max(16, sb["h"] * shown / total)
        d.rounded_rectangle([sb["x"], sb["y"], sb["x"] + sb["w"], sb["y"] + th], radius=1, fill=PAL["cyan"])
    if footer:
        draw_text(d, screen, {"x": p["x"] + pad, "y": p["y"] + p["h"] - pad - 10 * s["scale"] - 2, "w": p["w"] - pad * 2, "h": 10 * s["scale"] + 2}, footer, PAL["muted"], "body", 11 * s["scale"] + 2, "center", "mid", 7)
    return img


def money(v):
    return "$" + f"{int(v):,}"


def btn_w(text, base=64):
    return max(64, 22 + len(text) * 8)


# ===== screens =====

def render_hud(s, name="hud"):
    img, d = new_canvas(s)
    draw_raw_controls(d, s)
    draw_hud(d, s, name, show_goal=True)
    return img


def render_hud_toast(s):
    img, d = new_canvas(s)
    draw_raw_controls(d, s)
    draw_hud(d, s, "hud_toast", show_goal=False)
    t = s["toast"]
    g = s["goal"]
    if overlap(t, g, 2):
        add_issue("hud_toast", "OVERLAP toast with goal card")
    for cname, ctl in (("jump button", s["jump"]), ("left thumbstick", thumb_zone(s))):
        if overlap(t, ctl, 2):
            add_issue("hud_toast", f"OVERLAP toast with {cname}")
    card(d, t, PAL["bgCard"], PAL["bgChip"], PAL["cyan"], radius=8, width=1, shadow=True)
    draw_text(d, "hud_toast", {"x": t["x"] + 8, "y": t["y"] + 2, "w": t["w"] - 16, "h": t["h"] - 4}, "Pack secured! Tap your plot to open it.", PAL["white"], "semi", 13 * s["scale"] + 2, "center", "mid", 7)
    return img


def render_guide(s):
    img, d = new_canvas(s)
    draw_raw_controls(d, s)
    draw_hud(d, s, "guide", show_goal=False)
    g = s["guide"]
    for cname, ctl in (("jump button", s["jump"]), ("left thumbstick", thumb_zone(s))):
        if overlap(g, ctl, 2):
            add_issue("guide", f"OVERLAP GuideCard with {cname}")
    for key, label in (("pull", "PULL"), ("train", "TRAIN"), ("sprint", "SPRINT"), ("slide", "SLIDE"), ("dodge", "DODGE")):
        if overlap(g, s["raw"][key], 2):
            add_issue("guide", f"OVERLAP GuideCard with {label}")
    card(d, g, PAL["bgCard"], PAL["bgChip"], PAL["cyan"], radius=10, width=1, shadow=True)
    sc = s["scale"]
    pad = max(4, 12 * sc)
    skip = {"x": g["x"] + g["w"] - 10 * sc - 76 * sc, "y": g["y"] + (g["h"] - 44) / 2, "w": 76 * sc, "h": 44}
    button(d, "guide", skip, "SKIP", "secondary", size=11)
    draw_text(d, "guide", {"x": g["x"] + pad, "y": g["y"] + 8 * sc, "w": skip["x"] - g["x"] - pad - 4, "h": 18 * sc}, "FIRST STEPS", PAL["cyanSoft"], "head", 12 * sc + 2, "left", "mid", 7)
    body_y = g["y"] + 28 * sc
    body_w = g["w"] - pad * 2 - 76 * sc - 8 * sc
    draw_text(d, "guide", {"x": g["x"] + pad, "y": body_y, "w": body_w, "h": g["y"] + g["h"] - pad - body_y - 2}, "Step 2 of 4: Hold PULL on a card pack.", PAL["text"], "semi", 14 * s["scale"] + 1, "left", "top", 8, wrap=True)
    # step segments (filled up to the current step)
    for i in range(4):
        sx = g["x"] + pad + i * 26 * s["scale"]
        sy = g["y"] + (FH["guideHeight"] - 12) * s["scale"]
        sw, sh = 20 * s["scale"], max(2, 4 * s["scale"])
        d.rounded_rectangle([sx, sy, sx + sw, sy + sh], radius=1, fill=PAL["cyan"] if i <= 1 else PAL["dim"])
    return img


def rows_settings(d, screen, content, pad):
    sc = DATA["screens"][0]["scale"]
    rows = [
        ("SOUND SETTINGS", None, []),
        ("Mute all music and sound", "All music, effects and ambience", [("SOUND: ON", "primary", btn_w("SOUND: ON"))]),
        ("VOLUME BALANCE", "Music 70%  ·  Effects 80%  ·  Ambience 60%", [("MUSIC 70%", "secondary", btn_w("MUSIC 70%", 80))]),
        ("PERFORMANCE", "Less graphics, same speed", [("SLOW MODE: ON", "primary", btn_w("SLOW MODE: ON", 96)), ("FPS METER: OFF", "secondary", btn_w("FPS METER: OFF", 96))]),
        ("HELP", "Need the first steps again?", [("SHOW HELP AGAIN", "secondary", btn_w("SHOW HELP AGAIN", 110))]),
        ("GAME VERSION", DATA["version"] + "  ·  " + DATA["gameLink"], []),
    ]
    # compact rows with 44px buttons; two buttons per row need room
    row_h = max(52, 60 * sc)
    y = content["y"]
    for title, sub, buttons in rows:
        if y + row_h > content["y"] + content["h"] + 8:
            break
        r = {"x": content["x"], "y": y, "w": content["w"], "h": row_h - 5}
        card(d, r, PAL["bgCard"], PAL["bgChip"], blend(PAL["bgRaised"], PAL["cyan"], 0.3), radius=8, width=1)
        text_w = r["w"] - 16
        if buttons:
            bh = max(44, r["h"] - 4)
            bx = r["x"] + r["w"] - 5
            for text, style, bw in reversed(buttons):
                bw = min(bw, max(44, (r["w"] - 12) * 0.5))
                br = {"x": bx - bw, "y": r["y"] + (r["h"] - min(bh, r["h"] - 2)) / 2, "w": bw, "h": min(bh, r["h"] - 2)}
                button(d, screen, br, text, style, size=10)
                bx -= bw + 3
            text_w = max(20, bx - r["x"] - 8)
        draw_text(d, screen, {"x": r["x"] + 8, "y": r["y"] + (2 if sub else 0), "w": text_w, "h": (r["h"] * 0.5 if sub else r["h"]) - 2}, title, PAL["cyanSoft"] if title.isupper() else PAL["text"], "head" if title.isupper() else "bold", 12 * sc + 2, "left", "mid", 7)
        if sub:
            draw_text(d, screen, {"x": r["x"] + 8, "y": r["y"] + r["h"] * 0.48, "w": text_w, "h": r["h"] * 0.48}, sub, PAL["muted"], "body", 11 * sc + 2, "left", "mid", 7)
        y += row_h


def rows_units(s, empty=False):
    if empty:
        return [], None
    return [
        {"title": "Solo Leveling  ·  Mythic", "sub": "Income $150/s  ·  Rank 2  ·  x1.2", "buttons": [("HIDE", "secondary", 64), ("SELL $1,500", "gold", 96)]},
        {"title": "Tower of God  ·  Legendary", "sub": "Income $70/s  ·  Rank 1  ·  x1.0", "buttons": [("HIDE", "secondary", 64), ("SELL $700", "gold", 86)]},
        {"title": "Noblesse  ·  Epic", "sub": "Income $30/s  ·  Rank 3  ·  x1.45", "buttons": [("HIDE", "secondary", 64), ("SELL $435", "gold", 86)]},
        {"title": "Lookism  ·  Rare", "sub": "Income $15/s  ·  Rank 1  ·  x1.0", "buttons": [("HIDE", "secondary", 64), ("SELL $150", "gold", 86)]},
        {"title": "The Sound of Your Heart  ·  Common", "sub": "Income $5/s  ·  Rank 1  ·  x1.0", "buttons": [("HIDE", "secondary", 64), ("SELL $50", "gold", 80)]},
    ], None


def rows_daily():
    return [
        {"title": "DAILY STREAK  ·  3 DAYS", "sub": "7-day bonus earned. Your streak keeps counting.", "buttons": []},
        {"title": "Open 3 packs", "sub": "Progress 2 / 3  ·  Reward $300", "buttons": [("CLAIM", "disabled", 70)]},
        {"title": "Steal 2 packs", "sub": "Progress 2 / 2  ·  Reward $450", "buttons": [("CLAIM", "gold", 70)]},
        {"title": "Earn $500", "sub": "Progress 300 / 500  ·  Reward $600", "buttons": [("CLAIM", "disabled", 70)]},
        {"title": "New goals 00:00 UTC", "sub": "Streak bonus: day 3 +$300, day 7 +$700", "buttons": []},
    ]


def rows_leaderboard(empty=False):
    if empty:
        return [], ("NO SCORES YET", "Open a pack, hatch a unit and place it on your plot to claim a rank.")
    return [
        {"title": "1.  ManhwaKing", "sub": "Income $420/s  ·  Rebirth 2", "buttons": []},
        {"title": "2.  PackHunter", "sub": "Income $310/s  ·  Rebirth 1", "buttons": []},
        {"title": "3.  SeoulReader", "sub": "Income $255/s  ·  Rebirth 1", "buttons": []},
        {"title": "8.  YOU", "sub": "Income $124/s  ·  Rebirth 0", "buttons": []},
    ], None


def rows_trails():
    rows = []
    for t in DATA["trails"]:
        owned = t["id"] == "dust"
        rows.append({
            "title": f"{t['name']}  ·  {t['tier']}",
            "sub": f"{t['blurb']}  ·  {money(t['price'])}",
            "buttons": [("EQUIPPED" if owned else "BUY " + money(t["price"]), "gold" if owned else "primary", 90), ("EQUIP", "secondary", 64)],
        })
    return rows


def rows_summons(locked=False):
    rows = []
    for sm in DATA["summons"]:
        owned = (not locked) and sm["id"] == "merc"
        if owned:
            status = "ACTIVE 17s" if sm["id"] == "merc" else "READY IN 42s"
            buttons = [("CALL", "secondary", 64)]
        elif locked:
            status = "LOCKED"
            buttons = [("BUY " + money(sm["price"]), "disabled", 86)]
        else:
            status = "PRICE " + money(sm["price"])
            buttons = [("BUY " + money(sm["price"]), "primary", 86)]
        rows.append({"title": f"{sm['name']}  ·  {sm['tier']}", "sub": f"{sm['blurb']}  ·  {status}", "buttons": buttons})
    return rows


def rows_helpers():
    rows = []
    for i, h in enumerate(DATA["helpers"]):
        owned = i == 0
        rows.append({
            "title": f"{h['Name']}  ·  +${h['Income']}/s",
            "sub": f"Upgrade helper income  ·  {money(h['Price'])}",
            "buttons": [("OWNED" if owned else "BUY " + money(h["Price"]), "secondary" if owned else "primary", 86)],
        })
    return rows


def rows_treadmill():
    rows = [
        {"title": "TREADMILL  ·  LV 3 / 25", "sub": "Speed +59 now  ·  Training +0.32 Speed/s", "buttons": []},
        {"title": "UPGRADE TREADMILL", "sub": "14,800 coins for +16 Speed. Each level adds Speed at once.", "buttons": [("UPGRADE $14,800", "primary", 112)]},
        {"title": "TRAINING", "sub": "Hold TRAIN on your plot treadmill to train. Key: E", "buttons": []},
        {"title": "OPEN UPGRADE BOARD", "sub": "Spend coins on Grip, Luck and Shelf upgrades", "buttons": [("OPEN UPGRADE BOARD", "secondary", 130)]},
    ]
    return rows


def rows_rebirth():
    return [
        {"title": "SPEED NEEDED  ·  1000", "sub": "Now 124 / 1000  ·  Next income multiplier x1.25", "buttons": [("READY" if False else "NEED 876 SPEED", "disabled", 120)]},
        {"title": "KEEPS", "sub": "Cards and ranks · Units · Treadmill level · Packs opened · Helper · Rebirth count", "buttons": []},
        {"title": "RESETS", "sub": "Speed · coins · all 4 upgrades", "buttons": []},
    ]


def rows_upgrades():
    rows = []
    for name in DATA["upgradeOrder"]:
        u = DATA["upgrades"][name]
        if name == "Treadmill":
            effect = "+0.02 Speed/s training per level"
            lvl, cost = 3, 100 * 2 ** 3
        elif name == "Grip":
            effect = "Less carry slowdown (-5% per level)"
            lvl, cost = 1, 150 * 2 ** 1
        elif name == "Luck":
            effect = "+5% rare chance per level"
            lvl, cost = 0, 200
        else:
            effect = "+12% income per card per level"
            lvl, cost = 2, int(400 * 1.6 ** 2)
        rows.append({"title": f"{u['Name']}  ·  Lv {lvl}/{u['MaxLevel']}", "sub": effect, "buttons": [("BUY " + money(cost), "primary", 92)]})
    return rows


def rows_pack():
    return [
        {"title": "Zone 1  ·  Newsstand Alley", "sub": "5 cards  ·  Shape: Standard  ·  Odds: C 69.5% / R 25% / E 5% / L 0.45% / M 0.05%", "buttons": [("OPEN $0", "primary", 78)]},
        {"title": "Zone 2  ·  Bookstore Row", "sub": "5 cards  ·  Shape: Long  ·  Odds: C 49% / R 35% / E 13% / L 2.8% / M 0.2%", "buttons": [("OPEN $0", "primary", 78)]},
        {"title": "Zone 3  ·  Print House", "sub": "5 cards  ·  Shape: Wide  ·  Odds: C 29% / R 38% / E 24% / L 8% / M 1%", "buttons": [("OPEN $0", "primary", 78)]},
    ]


def rows_shop():
    rows = [
        {"title": "Wallet", "sub": "$12,480  ·  +$124/s income", "buttons": []},
        {"title": "FREE PACKS  ·  Zone 1", "sub": "Stand near a buried pack in a zone lane and hold PULL", "buttons": [("FREE", "secondary", 58)]},
        {"title": "SELL DUPLICATES", "sub": "Sell a duplicate unit for 25% of its hatch value (card income x 40)", "buttons": [("SELL $50", "gold", 80)]},
        {"title": "SELL DUPLICATES  ·  Solo Leveling", "sub": "Duplicate · Mythic · Income $150/s · Sell $1,500", "buttons": [("SELL $1,500", "gold", 96)]},
    ]
    return rows


def rows_inventory():
    return [
        {"title": "Hands empty", "sub": "Carrying: nothing. Go to a zone lane and hold PULL on a pack.", "buttons": []},
        {"title": "Plot 5", "sub": "Shared plot · Units hatched: 7 · 4 placed", "buttons": []},
    ]


def rows_index():
    rows = []
    for i, (zname, title, speed) in enumerate(zip(DATA["zones"], DATA["zoneTitles"], DATA["zoneSpeed"])):
        state = "OPEN" if i <= 1 else f"NEEDS {speed} SPEED"
        rows.append({"title": f"Zone {i + 1}  ·  {zname}", "sub": f"{title}  ·  Featured guardian and card pool", "buttons": [(state, "secondary" if i <= 1 else "disabled", 96)]})
    return rows


def detail_rows():
    return [
        {"title": "Solo Leveling  ·  Mythic", "sub": "Income $150/s  ·  Rank 2  ·  x1.2  ·  Hatch value $6,000", "buttons": [("HIDE", "secondary", 64), ("SELL $1,500", "gold", 96)]},
        {"title": "Card bonuses", "sub": "Sell pays 25% of hatch value (card income x 40). Hidden units keep earning.", "buttons": []},
        {"title": "Rank up", "sub": "Rank 1 x1.0 · Rank 2 x1.2 · Rank 3 x1.45 · Rank 4 x1.75 · Rank 5 x2.1", "buttons": []},
    ]


SCREENS = [
    ("hud", lambda s: render_hud(s), None),
    ("hud_toast", lambda s: render_hud_toast(s), None),
    ("guide", lambda s: render_guide(s), None),
    ("settings", lambda s: draw_backdrop_panel(s, "settings", "SETTINGS", [], custom=rows_settings), None),
    ("units_list", lambda s: draw_backdrop_panel(s, "units_list", "UNITS", rows_units(s)[0]), None),
    ("units_empty", lambda s: draw_backdrop_panel(s, "units_empty", "UNITS", [], empty=("NO UNITS YET", "Go to a zone lane, hold PULL on a card pack, then tap your plot.")), None),
    ("units_detail", lambda s: draw_backdrop_panel(s, "units_detail", "UNITS", detail_rows()), None),
    ("daily", lambda s: draw_backdrop_panel(s, "daily", "DAILY GOALS", rows_daily()), None),
    ("leaderboard", lambda s: draw_backdrop_panel(s, "leaderboard", "LEADERBOARD", rows_leaderboard()[0]), None),
    ("leaderboard_empty", lambda s: draw_backdrop_panel(s, "leaderboard_empty", "LEADERBOARD", [], empty=rows_leaderboard(True)[1]), None),
    ("trails", lambda s: draw_backdrop_panel(s, "trails", "TRAILS", rows_trails()), None),
    ("summon", lambda s: draw_backdrop_panel(s, "summon", "SUMMON", rows_summons()), None),
    ("summon_locked", lambda s: draw_backdrop_panel(s, "summon_locked", "SUMMON", rows_summons(locked=True)), None),
    ("helpers", lambda s: draw_backdrop_panel(s, "helpers", "STUDIO ASSISTANTS", rows_helpers()), None),
    ("treadmill", lambda s: draw_backdrop_panel(s, "treadmill", "SPEED", rows_treadmill()), None),
    ("rebirth", lambda s: draw_backdrop_panel(s, "rebirth", "REBIRTH", rows_rebirth()), None),
    ("upgrades", lambda s: draw_backdrop_panel(s, "upgrades", "UPGRADE BOARD", rows_upgrades()), None),
    ("pack", lambda s: draw_backdrop_panel(s, "pack", "PACK INFO", rows_pack()), None),
    ("shop", lambda s: draw_backdrop_panel(s, "shop", "SHOP & SELL", rows_shop()), None),
    ("inventory", lambda s: draw_backdrop_panel(s, "inventory", "INVENTORY", rows_inventory()), None),
    ("index", lambda s: draw_backdrop_panel(s, "index", "INDEX", rows_index()), None),
]


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    # clear old renders for this version
    for f in os.listdir(OUT_DIR):
        if f.endswith(".png"):
            os.remove(os.path.join(OUT_DIR, f))
    count = 0
    for s in DATA["screens"]:
        for name, fn, _ in SCREENS:
            before = len(ISSUES)
            img = fn(s)
            img.save(os.path.join(OUT_DIR, f"{name}_{s['w']}x{s['h']}.png"))
            for issue in ISSUES[before:]:
                pass
            count += 1
    lines = [
        f"RC2 HUD RENDER: {count} screens checked, {len(ISSUES)} issue(s), {TAPS} tap targets",
        f"out: {os.path.relpath(OUT_DIR, ROOT)}",
    ] + [f"ISSUE {i}" for i in ISSUES]
    with open(REPORT, "w") as fh:
        fh.write("\n".join(lines) + "\n")
    print("\n".join(lines[:2]))
    for i in ISSUES:
        print("  ISSUE", i)
    if ISSUES:
        sys.exit(1)


if __name__ == "__main__":
    main()
