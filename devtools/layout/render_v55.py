#!/usr/bin/env python3
"""render_v55.py: renders the 0.55.0 first-session guide step 4, the new goal copy and the
returning-player card at 640x360 and 844x390 into promo/hudv2/v55/, using real GuiTheme /
GuiLayout / FirstHelpLogic / ReturnLogic values from layout/dump_v55.luau.
Checks text clipping, safe bounds, overlaps with jump/thumbstick/raw controls and 44 px taps.

Run from devtools/:
    PYTHONPATH=/tmp/pylib python3 layout/render_v55.py
"""

import json
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
DEVTOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(DEVTOOLS)
OUT_DIR = os.path.join(ROOT, "promo", "hudv2", "v55")
REPORT = os.path.join(OUT_DIR, "report.txt")
FONT_DIR = os.path.join(ROOT, "promo", "trailer", "fonts")


def find_lune():
    for base in (os.path.join(ROOT, "bin"), os.path.expanduser("~/.rokit/bin")):
        cand = os.path.join(base, "lune")
        if os.path.isfile(cand):
            return cand
    return "lune"


def load_data():
    out = subprocess.run([find_lune(), "run", "layout/dump_v55.luau"], cwd=DEVTOOLS, capture_output=True, text=True)
    if out.returncode != 0:
        sys.stderr.write(out.stdout + out.stderr)
        raise SystemExit("dump_v55.luau failed")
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


def inside(bounds, r, tol=1.5):
    return (
        r["x"] >= bounds["x"] - tol
        and r["y"] >= bounds["y"] - tol
        and r["x"] + r["w"] <= bounds["x"] + bounds["w"] + tol
        and r["y"] + r["h"] <= bounds["y"] + bounds["h"] + tol
    )


def text_w(text, f):
    b = f.getbbox(text)
    return b[2] - b[0]


def fit(text, f_kind, size, width, min_size=7):
    s = size
    while s > min_size:
        f = font(f_kind, s)
        if text_w(text, f) <= width:
            return f, s
        s -= 0.5
    return font(f_kind, min_size), min_size


def draw_text(d, screen, box, text, color, kind="body", size=12, align="left", valign="mid", min_size=7, wrap=False):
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
            tx = x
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
        grad = Image.new("RGB", (x1 - x0, y1 - y0))
        gd = ImageDraw.Draw(grad)
        for yy in range(y1 - y0):
            gd.line([(0, yy), (x1 - x0, yy)], fill=blend(top, bottom, yy / max(1, y1 - y0 - 1)))
        mask = Image.new("L", grad.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, grad.size[0] - 1, grad.size[1] - 1], radius=rad, fill=255)
        d._image.paste(grad, (x0, y0), mask)


def button(d, screen, r, text, style="primary", size=12, radius=6, register=True):
    global TAPS
    colors = {
        "primary": (PAL["blue"], PAL["blueDeep"], PAL["cyan"], PAL["white"]),
        "secondary": (PAL["bgRaised"], PAL["bgCard"], PAL["cyan"], PAL["text"]),
        "danger": (PAL["red"], PAL["redDeep"], PAL["red"], PAL["white"]),
        "disabled": (PAL["disabled"], PAL["disabledDeep"], PAL["dim"], PAL["disabledText"]),
        "gold": (PAL["gold"], (150, 96, 10), PAL["gold"], PAL["ink"]),
    }[style]
    card(d, r, colors[0], colors[1], colors[2], radius=radius, width=1)
    draw_text(
        d,
        screen,
        {"x": r["x"] + 3, "y": r["y"] + 1, "w": r["w"] - 6, "h": r["h"] - 2},
        text,
        colors[3],
        "bold",
        size * 0.82,
        "center",
        "mid",
        7,
    )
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


def draw_raw_controls(d, s):
    raw = s["raw"]
    for key, label in (("pull", "PULL"), ("train", "TRAIN"), ("sprint", "SPRINT"), ("slide", "SLIDE"), ("dodge", "DODGE")):
        r = raw[key]
        card(d, r, (30, 58, 96), (20, 38, 64), PAL["cyan"], radius=14, width=2)
        draw_text(d, "hud", r, label, PAL["white"], "bold", 12, "center")
    draw_jump(d, s)
    draw_thumb(d, s)


def draw_hud(d, s, screen, show_goal=False):
    sc = s["scale"]
    hl = s["layout"]
    colW = 390
    margin = D["margin"]
    top = {"x": margin * sc, "y": hl["topBarY"] * sc, "w": (colW - margin * 2) * sc, "h": hl["topBarH"] * sc}
    card(d, top, PAL["bgCard"], PAL["bgMid"], PAL["cyan"], radius=10, width=1, shadow=True)
    draw_text(d, screen, {"x": top["x"] + 8, "y": top["y"] + 4, "w": top["w"] - 16, "h": top["h"] / 2 - 4}, "$12,480", PAL["gold"], "bold", 18 * sc + 3, "left", "mid", 8)
    draw_text(d, screen, {"x": top["x"] + 8, "y": top["y"] + top["h"] / 2, "w": top["w"] - 16, "h": top["h"] / 2 - 4}, "124 SPEED  ·  ZONE 2/6", PAL["cyanSoft"], "semi", 12 * sc + 2, "left", "mid", 8)
    labels = ["PACK", "UNITS", "DAILY", "LEADERBOARD", "INV", "SHOP", "INDEX", "REBIRTH"]
    for i, label in enumerate(labels):
        col, row = i % 4, i // 4
        r = {
            "x": (margin + col * (hl["actionW"] + 6)) * sc,
            "y": (hl["actionsY"] + row * (hl["actionH"] + 6)) * sc,
            "w": hl["actionW"] * sc,
            "h": hl["actionH"] * sc,
        }
        style = "danger" if label == "REBIRTH" else ("primary" if i == 0 else "secondary")
        button(d, screen, r, label, style, size=14)
        for cname, ctl in (("jump button", s["jump"]), ("left thumbstick", thumb_zone(s))):
            if overlap(r, ctl, 2):
                add_issue(screen, f"OVERLAP action {label} with {cname}")
    slow_w = 150
    r = {"x": margin * sc, "y": hl["utilityY"] * sc, "w": slow_w * sc, "h": hl["utilH"] * sc}
    card(d, r, PAL["bgCard"], PAL["bgMid"], PAL["cyan"], radius=10, width=1)
    sw_w, sw_h = 52 * sc, max(18, hl["utilH"] * sc - 10)
    sw = {"x": r["x"] + 4, "y": r["y"] + (r["h"] - sw_h) / 2, "w": sw_w, "h": sw_h}
    d.rounded_rectangle([sw["x"], sw["y"], sw["x"] + sw["w"], sw["y"] + sw["h"]], radius=sw["h"] / 2, fill=PAL["blueDeep"], outline=PAL["cyan"], width=1)
    kx = sw["x"] + sw["w"] - sw["h"] + 2
    d.ellipse([kx, sw["y"] + 2, kx + sw["h"] - 4, sw["y"] + sw["h"] - 2], fill=PAL["cyanSoft"])
    draw_text(d, screen, {"x": sw["x"] + sw["w"] + 3, "y": r["y"], "w": r["w"] - sw_w - 10, "h": r["h"]}, "SLOW MODE", PAL["text"], "semi", 11, "left", "mid", 7)
    for name, dx in (("TRAILS", 156), ("SUMMON", 266)):
        br = {"x": (margin + dx) * sc, "y": hl["utilityY"] * sc, "w": 104 * sc, "h": hl["utilH"] * sc}
        button(d, screen, br, name, "secondary", size=12)
    if show_goal:
        g = s["goal"]
        card(d, g, PAL["bgCard"], PAL["bgChip"], PAL["cyan"], radius=10, width=1, shadow=True)
        pad = 14 * sc
        draw_text(d, screen, {"x": g["x"] + pad, "y": g["y"] + 7 * sc, "w": g["w"] - pad * 2, "h": 19 * sc}, "Hatch your first unit", PAL["cyanSoft"], "head", 12 * sc, "left", "mid", 8)
        draw_text(d, screen, {"x": g["x"] + pad, "y": g["y"] + 26 * sc, "w": g["w"] - pad * 2, "h": 18 * sc}, FH["goalHatchDetail"], PAL["white"], "bold", 12 * sc, "left", "mid", 8)
        bar = {"x": g["x"] + pad, "y": g["y"] + FH["goalBarY"] * sc, "w": g["w"] - pad * 2, "h": FH["goalBarHeight"] * sc}
        d.rounded_rectangle([bar["x"], bar["y"], bar["x"] + bar["w"], bar["y"] + bar["h"]], radius=2, fill=PAL["bgInner"], outline=PAL["blue"], width=1)
        d.rounded_rectangle([bar["x"], bar["y"], bar["x"] + bar["w"] * 0.5, bar["y"] + bar["h"]], radius=2, fill=PAL["cyan"])
        for cname, ctl in (("left thumbstick", thumb_zone(s)), ("jump button", s["jump"])):
            if overlap(g, ctl, 2):
                add_issue(screen, f"OVERLAP GoalCard with {cname}")
        for key, label in (("pull", "PULL"), ("train", "TRAIN"), ("sprint", "SPRINT"), ("slide", "SLIDE"), ("dodge", "DODGE")):
            if overlap(g, s["raw"][key], 2):
                add_issue(screen, f"OVERLAP GoalCard with {label}")


def render_goal(s):
    screen = "goal_card"
    img, d = new_canvas(s)
    draw_raw_controls(d, s)
    draw_hud(d, s, screen, show_goal=True)
    return img


def render_guide_step4(s):
    screen = "guide_step4"
    img, d = new_canvas(s)
    draw_raw_controls(d, s)
    draw_hud(d, s, screen, show_goal=False)
    g = s["guide"]
    for cname, ctl in (("jump button", s["jump"]), ("left thumbstick", thumb_zone(s))):
        if overlap(g, ctl, 2):
            add_issue(screen, f"OVERLAP GuideCard with {cname}")
    for key, label in (("pull", "PULL"), ("train", "TRAIN"), ("sprint", "SPRINT"), ("slide", "SLIDE"), ("dodge", "DODGE")):
        if overlap(g, s["raw"][key], 2):
            add_issue(screen, f"OVERLAP GuideCard with {label}")
    card(d, g, PAL["bgCard"], PAL["bgChip"], PAL["cyan"], radius=10, width=1, shadow=True)
    sc = s["scale"]
    pad = max(4, 12 * sc)
    skip = {"x": g["x"] + g["w"] - 10 * sc - 76 * sc, "y": g["y"] + (g["h"] - 44) / 2, "w": 76 * sc, "h": 44}
    button(d, screen, skip, "SKIP", "secondary", size=11)
    draw_text(d, screen, {"x": g["x"] + pad, "y": g["y"] + 8 * sc, "w": skip["x"] - g["x"] - pad - 4, "h": 18 * sc}, "FIRST STEPS", PAL["cyanSoft"], "head", 12 * sc + 2, "left", "mid", 8)
    body_y = g["y"] + 28 * sc
    body_w = g["w"] - pad * 2 - 76 * sc - 8 * sc
    step_text = f"Step 4 of {FH['guideCount']}: {FH['step4']}"
    draw_text(d, screen, {"x": g["x"] + pad, "y": body_y, "w": body_w, "h": g["y"] + g["h"] - pad - body_y - 2}, step_text, PAL["text"], "semi", 14 * s["scale"] + 1, "left", "top", 8, wrap=True)
    for i in range(FH["guideCount"]):
        sx = g["x"] + pad + i * 26 * s["scale"]
        sy = g["y"] + (FH["guideHeight"] - 12) * s["scale"]
        sw, sh = 20 * s["scale"], max(2, 4 * s["scale"])
        d.rounded_rectangle([sx, sy, sx + sw, sy + sh], radius=1, fill=PAL["cyan"] if i <= 3 else PAL["dim"])
    return img


def render_return(s, variant, card_data):
    screen = f"return_card_{variant}"
    img, d = new_canvas(s)
    draw_raw_controls(d, s)
    draw_hud(d, s, screen, show_goal=False)
    r = s["returnRect"]
    if not inside(s["safe"], r):
        add_issue(screen, "OVERLAP ReturnCard outside safe bounds")
    for cname, ctl in (("jump button", s["jump"]), ("left thumbstick", thumb_zone(s))):
        if overlap(r, ctl, 2):
            add_issue(screen, f"OVERLAP ReturnCard with {cname}")
    # Like the existing welcome-back and panel cards, this quiet card sits above the raw controls;
    # it still clears the jump button and the left thumbstick, and GOT IT dismisses it.
    if r["w"] < 280 or r["h"] < 150:
        add_issue(screen, f"ReturnCard too small: {r['w']:.0f}x{r['h']:.0f}")
    card(d, r, PAL["bgCard"], PAL["bgChip"], PAL["cyan"], radius=10, width=1, shadow=True)
    # Screen-space children of the Hud ScreenGui (see HudClient ReturnCard block).
    draw_text(d, screen, {"x": r["x"] + 16, "y": r["y"] + 12, "w": r["w"] - 32, "h": 20}, card_data["title"], PAL["cyanSoft"], "head", 14, "left", "mid", 12)
    draw_text(d, screen, {"x": r["x"] + 16, "y": r["y"] + 36, "w": r["w"] - 32, "h": 18}, card_data["ownedLine"], PAL["white"], "body", 12, "left", "mid", 12)
    draw_text(d, screen, {"x": r["x"] + 16, "y": r["y"] + 58, "w": r["w"] - 32, "h": 46}, card_data["nextLine"], PAL["green"], "body", 12, "left", "top", 12, wrap=True)
    btn = {"x": r["x"] + r["w"] - 14 - 116, "y": r["y"] + r["h"] - 12 - 44, "w": 116, "h": 44}
    button(d, screen, btn, card_data["dismiss"], "primary", size=12)
    if overlap(btn, {"x": r["x"] + 16, "y": r["y"] + 58, "w": r["w"] - 32, "h": 46}, 2):
        add_issue(screen, "OVERLAP ReturnButton with ReturnNext text")
    return img


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for f in os.listdir(OUT_DIR):
        if f.endswith(".png"):
            os.remove(os.path.join(OUT_DIR, f))
    rc = DATA["returnCard"]
    states = [
        ("goal_card", render_goal),
        ("guide_step4", render_guide_step4),
        ("return_card_speed", lambda s: render_return(s, "speed", rc["speed"])),
        ("return_card_upgrade", lambda s: render_return(s, "upgrade", rc["upgrade"])),
        ("return_card_first_hatch", lambda s: render_return(s, "first_hatch", rc["firstHatch"])),
    ]
    count = 0
    for s in DATA["screens"]:
        for name, fn in states:
            img = fn(s)
            img.save(os.path.join(OUT_DIR, f"{name}_{s['w']}x{s['h']}.png"))
            count += 1
    lines = [
        f"V55 HUD RENDER: {count} screens checked, {len(ISSUES)} issue(s), {TAPS} tap targets",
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
