"""look_v64_screens.py -- extra 0.64.0 look-set screens drawn on the render_v63 R class.

Screens: UNITS grid, UNITS detail page, first-run guide (4 steps), the daily
WELCOME BACK card, the quiet returning-player WELCOME BACK card, and SETTINGS.
Geometry and strings come from layout/dump_v63.luau (live extracted modules).
"""
from __future__ import annotations

import math

from PIL import Image, ImageDraw

import render_v63 as base

COL = base.COL
RARITY = base.RARITY
rect = base.rect
outside = base.outside
fmt_rate = base.fmt_rate


class LookScreens:
    def card_check(self, tag, r, box):
        o = outside(r, box)
        if o > 0.5:
            self.issue(f"{tag} sticks out {o:.1f}px of its {'panel' if self.mode == 'panel' else 'card'}")

    def units_panel(self, st):
        vw = st["w"]
        name = f"units_panel_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self._close_raw = self.close_size(s, 36)
        self.panel_frame(self.d["units"]["panelTitle"], 50)
        p = self.panel
        view = rect(p["x"] + 14, p["y"] + 58, p["w"] - 28, p["h"] - 70)
        hd = rect(view["x"], view["y"], view["w"], 78)
        self.card(hd["x"], hd["y"], hd["w"], hd["h"], COL["bgCard"], COL["bgChip"], COL["cyan"], radius=10, width=1.0)
        su = self.d["units"]["summary"]
        self.label(hd["x"] + 12, hd["y"] + 5, hd["w"] * 0.3, 20, f"TOTAL {su['total']}", COL["white"], "bold", 13, "left",
                   fit=(100, 20, 13, 9, 0.52), static=True)
        self.label(hd["x"] + hd["w"] * 0.34, hd["y"] + 5, hd["w"] * 0.28, 20, f"SHOWN {su['shown']}", COL["cyanSoft"], "bold", 13, "left",
                   fit=(100, 20, 13, 9, 0.52), static=True)
        self.label(hd["x"] + hd["w"] * 0.62, hd["y"] + 5, hd["w"] * 0.38 - 12, 20, "+$" + fmt_rate(su["incomePerSecond"]) + "/s",
                   COL["green"], "bold", 13, "right", fit=(100, 20, 13, 9, 0.52), static=True)
        self.label(hd["x"] + 12, hd["y"] + 29, hd["w"] - 24, 38, self.d["units"]["headerHint"], COL["muted"], "body", 10, "left",
                   fit=(300, 38, 12, 12, 0.5), wrap=True, static=True)
        grid = rect(view["x"], view["y"] + 86, view["w"], view["h"] - 86)
        u = st["units"]
        cols, cellW, btnH, tileH = int(u["cols"]), float(u["cellW"]), float(u["btnH"]), float(u["tileH"])
        gap, pad = 8.0, 8.0
        cards = self.d["units"]["cards"]
        rows = math.ceil(len(cards) / cols)
        self.start_content(grid)
        for i, c in enumerate(cards):
            col, r_i = i % cols, i // cols
            tx = grid["x"] + pad + col * (cellW + gap)
            ty = grid["y"] + pad + r_i * (tileH + gap)
            if col == 0:
                self.anchors.append(pad + r_i * (tileH + gap))
            acc = RARITY.get(c["rarity"], COL["cyan"])
            hidden = bool(c["hidden"])
            self.card(tx, ty, cellW, tileH, COL["bgCard"], COL["bgInner"], acc, radius=10, width=1.0)
            host = rect(tx + 6, ty + 6, max(40.0, cellW - 12), 96.0)
            self.card(host["x"], host["y"], host["w"], host["h"], COL["bgInner"], COL["bgInner"], acc, radius=8, width=1.2)
            self.label(host["x"], host["y"], host["w"], host["h"], "3D", COL["cyanSoft"], "heading", 14, "center")
            tagW = min(88.0, max(58.0, cellW - 24.0))
            tbx, tby = host["x"] + host["w"] - 5 - tagW, host["y"] + 5
            self.card(tbx, tby, tagW, 18, COL["bgInner"], COL["bgInner"], acc, radius=4, width=1.0)
            self.label(tbx, tby, tagW - 6, 16, c["tier"], COL["muted"] if hidden else acc, "heading", 12, "center",
                       fit=(tagW - 6, 16, 12, 12, 0.72))
            self.bar(tx + 5, ty + 108, 3, max(0.0, tileH - 122), acc, 1)
            self.label(tx + 10, ty + 105, cellW - 18, 32, c["name"], COL["muted"] if hidden else COL["white"], "bold", 12, "left",
                       fit=(cellW - 20, 32, 13, 12, 0.52), wrap=True)
            self.label(tx + 10, ty + 138, cellW - 18, 14, c["tier"], COL["dim"] if hidden else acc, "heading", 12, "left",
                       fit=(cellW - 20, 14, 12, 12, 0.72))
            self.label(tx + 10, ty + 154, 0.55 * cellW - 8, 16, c["stars"], COL["gold"], "bold", 12, "left")
            self.label(tx + 0.55 * cellW, ty + 154, 0.45 * cellW - 10, 16, "+$" + fmt_rate(c["perSecond"]) + "/s", COL["green"],
                       "bold", 12, "right", fit=(max(40, math.floor(cellW * 0.45) - 12), 16, 12, 12, 0.52))
            by = ty + tileH - btnH - 6
            hideW = max(50.0, math.floor((cellW - 22) / 2) if c["duplicate"] else (cellW - 16))
            self.button("HideBtn_" + str(c["uid"]), tx + 8, by, hideW, btnH, "SHOW" if hidden else "HIDE", "secondary", True,
                        "heading", 12, 12, 0.68, radius=8)
            if c["duplicate"]:
                sellW = max(50.0, cellW - 22 - hideW)
                self.button("SellBtn_" + str(c["uid"]), tx + 8 + hideW + 6, by, sellW, btnH, "SELL", "danger", True,
                            "heading", 12, 12, 0.68, radius=8)
            if tx + cellW > grid["x"] + grid["w"] - 4 + 0.5:
                self.issue(f"PANEL EDGE: unit tile '{c['name'][:26]}' ends x {tx + cellW:.0f}, grid well ends x {grid['x'] + grid['w'] - 4:.0f} (cell {cellW:.0f}px, {cols} cols)")
            if tx + cellW > p["x"] + p["w"] - 14 + 0.5:
                self.issue(f"PANEL EDGE: unit tile '{c['name'][:26]}' crosses the panel inner edge by {tx + cellW - (p['x'] + p['w'] - 14):.0f}px")
        self.content_h = 8 + rows * (tileH + gap) - gap + 8
        offs = base.page_offsets(self.content_h, grid["h"], self.anchors)
        self.pages = len(offs)
        self.finish_pages(offs)

    def units_detail(self, st):
        vw = st["w"]
        name = f"units_detail_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self._close_raw = self.close_size(s, 36)
        self.panel_frame(self.d["units"]["panelTitle"], 50)
        p = self.panel
        view = rect(p["x"] + 14, p["y"] + 58, p["w"] - 28, p["h"] - 70)
        card = rect(view["x"], view["y"] + 86, view["w"], view["h"] - 86)
        self.card(card["x"], card["y"], card["w"], card["h"], COL["bgInner"], COL["bgInner"], COL["blue"], radius=8, width=1.0)
        du = self.d["units"]["detail"]
        acc = RARITY.get(du["rarity"], COL["cyan"])
        detailH = float(card["h"])
        cardW = float(card["w"])
        innerW = max(120.0, cardW - 20.0)
        btnH = 44.0
        side = detailH < 300
        compact = detailH < 180
        if compact:
            pad = 8.0
            innerH = float(math.floor(detailH - pad * 2))
            viewer = min(max(innerH, 40.0), 96.0)
            topY = pad + float(math.floor((innerH - viewer) / 2))
            vx, vy = card["x"] + 12, card["y"] + topY
            btnAreaW = 182.0
            rightX = 12 + viewer + 12
            rightW = max(96.0, cardW - rightX - 12 - btnAreaW - 12)
            infoY = topY + float(math.floor((viewer - 44) / 2))
            halfW = float(math.floor(rightW * 0.5))
            nx, ny, nw = card["x"] + rightX, card["y"] + infoY, rightW
            sx, sy, sw = nx, ny + 26, halfW
            ix, iy, iw = nx + halfW, ny + 26, rightW - halfW
            hx, hy, hw = nx, ny, rightW
            btnX, btnW = card["x"] + cardW - 8 - btnAreaW, btnAreaW
            btnY = card["y"] + pad + float(math.floor((innerH - btnH) / 2))
        elif side:
            widthCap = max(80.0, cardW - 12 - 14 - 12 - 250.0)
            viewer = min(max(min(math.floor(detailH - 24), widthCap), 80.0), 170.0)
            infoBlockH = 88.0
            contentH = max(viewer, infoBlockH + btnH + 2.0)
            topY = max(8.0, float(math.floor((detailH - contentH) / 2)))
            vx, vy = card["x"] + 12, card["y"] + topY
            rightX = 12 + viewer + 14
            rightW = max(120.0, cardW - rightX - 12)
            infoY = topY + 4
            halfW = float(math.floor(rightW * 0.5))
            nx, ny, nw = card["x"] + rightX, card["y"] + infoY, rightW
            sx, sy, sw = nx, ny + 46, halfW
            ix, iy, iw = nx + halfW, ny + 46, rightW - halfW
            hx, hy, hw = nx, ny + 66, rightW
            btnX, btnW, btnY = card["x"] + rightX, rightW, card["y"] + topY + infoBlockH + 2
        else:
            viewer = float(min(max(math.floor(detailH - 150), 120), 196))
            infoH = 88.0
            totalH = viewer + infoH + 10 + btnH
            topY = max(10.0, float(math.floor((detailH - totalH) / 2)))
            vx = card["x"] + card["w"] / 2 - viewer / 2
            vy = card["y"] + topY
            infoY = topY + viewer + 4
            nx, ny, nw = card["x"] + 16, card["y"] + infoY, card["w"] - 32
            sx, sy, sw = card["x"] + 16, ny + 46, 0.5 * card["w"] - 16
            ix, iy, iw = card["x"] + 0.5 * card["w"], ny + 46, 0.5 * card["w"] - 16
            hx, hy, hw = card["x"] + 16, ny + 66, card["w"] - 32
            btnX, btnW, btnY = card["x"] + 10, innerW, card["y"] + infoY + infoH
        host = rect(vx, vy, viewer, viewer)
        self.card(host["x"], host["y"], host["w"], host["h"], COL["bgInner"], COL["bgInner"], acc, radius=10, width=1.4)
        self.label(host["x"], host["y"], host["w"], host["h"], "3D", COL["cyanSoft"], "heading", 22, "center", static=True)
        hidden = bool(du["hidden"])
        self.label(nx, ny, nw, 24, du["name"], COL["muted"] if hidden else COL["white"], "bold", 16, "left",
                   fit=(nw, 24, 16, 12, 0.52), static=True)
        info = f"{du['tier']}  ·  RANK {du['rank']}/{self.d.get('maxCardRank', 5)}" + ("  ·  HIDDEN" if hidden else "")
        if not compact:
            self.label(nx, ny + 26, nw, 18, info, COL["dim"] if hidden else acc, "heading", 12, "left",
                       fit=(nw, 18, 12, 12, 0.72), static=True)
        self.label(sx, sy, sw, 18, du["stars"], COL["gold"], "bold", 14, "left", static=True)
        self.label(ix, iy, iw, 18, "+$" + fmt_rate(du["perSecond"]) + "/s", COL["green"], "bold", 14, "right",
                   fit=(max(80, math.floor(nw * 0.5)), 18, 14, 12, 0.52), static=True)
        if not compact:
            self.label(hx, hy, hw, 16, "SLOW MODE · RENDERED STILL", COL["muted"], "body", 12, "center",
                       fit=(nw, 16, 12, 12, 0.5), static=True)
        gap = 6.0
        backW = max(56.0, float(math.floor(btnW * 0.3)))
        dup = bool(du["duplicate"])
        sellW = max(56.0, float(math.floor(btnW * 0.32))) if dup else 0.0
        hideW = max(56.0, btnW - backW - sellW - (gap * 2 if dup else gap))
        self.button("DetailBackBtn", btnX, btnY, backW, btnH, "BACK", "secondary", True, "heading", 12, 12, 0.68, static=True, radius=8)
        self.button("DetailHideBtn", btnX + backW + gap, btnY, hideW, btnH, "SHOW" if hidden else "HIDE", "secondary", True,
                    "heading", 12, 12, 0.68, static=True, radius=8)
        if dup:
            self.button("DetailSellBtn", btnX + backW + gap + hideW + gap, btnY, sellW, btnH, "SELL", "danger", True,
                        "heading", 12, 12, 0.68, static=True, radius=8)
        for tag, r in (("viewer", host), ("name", rect(nx, ny, nw, 24)), ("buttons", rect(btnX, btnY, btnW, btnH))):
            self.card_check("UNITS detail " + tag, r, card)
        for t in self.taps:
            if t.get("static"):
                continue
            tr = t["rect"]
            if outside(tr, card) > 0.5:
                self.issue(f"UNITS detail {t['name']} sticks out {outside(tr, card):.1f}px of the detail card")
        self.pages = 1
        self.save(f"{name}.png", self.img)
        self.check_all()

    def firsthelp_screen(self, st, step):
        vw, vh = st["w"], st["h"]
        name = f"firsthelp_guide_step{step}_{vw}x{vh}"
        self.begin(name, vw, vh)
        fh = self.d["firstHelp"]
        c = fh["card"]
        dw, dh = float(c["guideWidth"]), float(c["guideHeight"])
        raw = st["guide"]
        s = raw["w"] / dw
        self.mode = "card"
        self.board_rect = rect(0, 0, dw, dh)
        self.card_raw = rect(raw["x"], raw["y"], raw["w"], raw["h"])
        self.tap_scale = s
        self.main_dr = self.draw
        self.layer = Image.new("RGBA", (int(round(dw)), int(round(dh))), (0, 0, 0, 0))
        self.ld = ImageDraw.Draw(self.layer)
        self.draw = self.ld
        self.card(0, 0, dw, dh, COL["bgCard"], COL["bgChip"], COL["cyan"], radius=14, width=1.5)
        pad, skipW = float(c["guidePad"]), float(c["skipWidth"])
        textW = dw - (pad * 2 + skipW + 8)
        self.label(pad, 8, textW, 18, f"STEP {step} OF {fh['guideCount']}", COL["cyanSoft"], "heading", 12, "left", static=True)
        steps = fh["steps"]
        text = steps[step - 1]["text"] if 1 <= step <= len(steps) else ""
        self.label(pad, 28, textW, 44, text, COL["white"], "bold", 14, "left", wrap=True, static=True, valign="top")
        skipH = float(math.ceil(max(44.0, 44.0 / s)))
        self.button("SkipButton", dw - 10 - skipW, dh / 2 - skipH / 2, skipW, skipH, fh["skip"], "secondary", True,
                    "heading", 12, 12, 0.68, static=True, radius=10)
        for i in range(1, int(fh["guideCount"]) + 1):
            self.bar(pad + (i - 1) * 26, dh - 12, 20, 4, COL["cyan"] if i <= step else COL["dim"], 2)
        self.draw = self.main_dr
        sc = self.layer.resize((int(round(raw["w"])), int(round(raw["h"]))), Image.LANCZOS)
        self.img.paste(sc, (int(round(raw["x"])), int(round(raw["y"]))), sc)
        self.pages = 1
        self.save(f"{name}.png", self.img)
        self.check_all()

    def welcome_back_comeback(self, st):
        vw, vh = st["w"], st["h"]
        name = f"welcome_back_daily_{vw}x{vh}"
        self.begin(name, vw, vh)
        cb = self.d["comeback"]
        s = st["scale"]
        dw = float(cb["width"])
        btnH = float(math.ceil(max(44.0, 44.0 / s)))
        dh = max(178.0, 74.0 + 42.0 + 8.0 + btnH + 12.0)
        rx, ry = vw / 2 - dw * s / 2, vh / 2 - dh * s / 2
        self.mode = "card"
        self.board_rect = rect(0, 0, dw, dh)
        self.card_raw = rect(rx, ry, dw * s, dh * s)
        self.tap_scale = s
        self.main_dr = self.draw
        self.layer = Image.new("RGBA", (int(round(dw)), int(round(dh))), (0, 0, 0, 0))
        self.ld = ImageDraw.Draw(self.layer)
        self.draw = self.ld
        self.card(0, 0, dw, dh, COL["bgCard"], COL["bgChip"], COL["cyan"], radius=10, width=1.5)
        self.label(16, 12, dw - 32, 24, cb["title"], COL["cyanSoft"], "heading", 16, "left", static=True)
        self.label(16, 40, dw - 32, 28, cb["amount"], COL["green"], "heading", 20, "left", static=True)
        self.label(16, 74, dw - 32, 42, cb["line"], COL["white"], "body", 12, "left", fit=(288, 42, 12, 10, 0.52), wrap=True, static=True)
        self.button("ComebackButton", dw - 16 - 150, dh - 12 - btnH, 150, btnH, cb["button"], "primary", True,
                    "heading", 12, 12, 0.68, static=True, radius=10)
        self.draw = self.main_dr
        sc = self.layer.resize((int(round(dw * s)), int(round(dh * s))), Image.LANCZOS)
        self.img.paste(sc, (int(round(rx)), int(round(ry))), sc)
        self.pages = 1
        self.save(f"{name}.png", self.img)
        self.check_all()

    def welcome_back_return(self, st):
        vw = st["w"]
        name = f"welcome_back_return_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        rk = self.d["returnHook"]
        rc = st["returnCard"]
        card = rect(rc["x"], rc["y"], rc["w"], rc["h"])
        self.panel = card
        self.mode = "panel"
        self.card(card["x"], card["y"], card["w"], card["h"], COL["bgCard"], COL["bgChip"], COL["cyan"], radius=10, width=1.5)
        self.label(card["x"] + 16, card["y"] + 12, card["w"] - 32, 20, rk["title"], COL["cyanSoft"], "heading", 14, "left", static=True)
        self.label(card["x"] + 16, card["y"] + 36, card["w"] - 32, 18, rk["ownedLine"], COL["white"], "body", 12, "left", static=True)
        self.label(card["x"] + 16, card["y"] + 58, card["w"] - 32, 46, rk["nextLine"], COL["green"], "body", 12, "left",
                   wrap=True, static=True, valign="top")
        self.button("ReturnButton", card["x"] + card["w"] - 14 - 116, card["y"] + card["h"] - 12 - 44, 116, 44, rk["dismiss"],
                    "primary", True, "heading", 12, 12, 0.68, static=True, radius=10)
        self.pages = 1
        self.save(f"{name}.png", self.img)
        self.check_all()

    def settings_panel(self, st):
        vw = st["w"]
        name = f"settings_panel_{vw}x{st['h']}"
        self.begin(name, vw, st["h"])
        s = st["scale"]
        self.panel = dict(st["panel"])
        self._close_raw = self.close_size(s, 36)
        self.panel_frame(self.d["settings"]["panelTitle"], 50)
        self.start_content(self.well)
        se = self.d["settings"]
        rW = self.row_w
        self.row(22, plain=True, anchor=False)
        self.label(self.cx + 4, self.cy, rW - 8, 22, "SOUND SETTINGS", COL["cyanSoft"], "heading", 12, "left", fit=(280, 22, 12, 12, 0.68))
        self.cy += 30
        row = self.row(64)
        rx, ry, rw = row["x"], row["y"], row["w"]
        self.label(rx + 14, ry, rw - 164, 64, "Mute all music and sound", COL["text"], "bold", 12, "left", fit=(140, 34, 12, 9, 0.52))
        muteH = 44.0
        self.button("MuteToggle", rx + rw - 10 - 132, ry + 32 - muteH / 2, 132, muteH, "SOUND: OFF" if se["muted"] else "SOUND: ON",
                    "danger" if se["muted"] else "primary", True, "heading", 12, 12, 0.68)
        self.row(26, plain=True, anchor=False)
        self.label(self.cx + 14, self.cy + 4, 180, 18, "VOLUME BALANCE", COL["cyanSoft"], "heading", 12, "left")
        self.cy += 34
        for cap, key, val in (("MUSIC", "music", se["music"]), ("EFFECTS", "effects", se["effects"]), ("AMBIENCE", "ambience", se["ambience"])):
            row = self.row(82)
            rx, ry, rw = row["x"], row["y"], row["w"]
            self.label(rx + 14, ry + 4, 160, 18, cap, COL["cyanSoft"], "heading", 12, "left")
            self.label(rx + 14, ry + 21, 100, 24, f"{int(math.floor(val * 100 + 0.5))}%", COL["white"], "heading", 17, "left")
            bar = rect(rx + 14, ry + 52, rw - 152, 18)
            self.card(bar["x"], bar["y"], bar["w"], bar["h"], COL["bgInner"], COL["bgInner"], COL["blue"], radius=9, width=1.0)
            if val > 0:
                self.bar(bar["x"], bar["y"], bar["w"] * val, bar["h"], COL["cyan"], 9)
            self.button(key + "Down", rx + rw - 108 - 44, ry + 39, 44, 44, "−", "secondary", True, "heading", 18, 12, 0.68, radius=12)
            self.button(key + "Up", rx + rw - 10 - 44, ry + 39, 44, 44, "+", "secondary", True, "heading", 18, 12, 0.68, radius=12)
        self.row(24, plain=True, anchor=False)
        self.label(self.cx + 4, self.cy, rW - 8, 24, "PERFORMANCE", COL["cyanSoft"], "heading", 12, "left", fit=(280, 24, 12, 12, 0.68))
        self.cy += 32
        for cap, key, on, h in ((se["slowLabel"], "SlowModeToggle", se["slowMode"], 70), (se["fpsLabel"], "FpsMeterToggle", se["fpsOn"], 74)):
            row = self.row(h)
            rx, ry, rw = row["x"], row["y"], row["w"]
            self.label(rx + 14, ry, rw - 132, h, cap, COL["text"], "bold", 12, "left",
                       fit=(226, 60 if h == 70 else 64, 12, 12, 0.5), wrap=True)
            self.button(key, rx + rw - 10 - 108, ry + h / 2 - 22, 108, 44, "ON" if on else "OFF", "primary" if on else "secondary",
                        True, "heading", 12, 12, 0.68)
        note = self.row(84, plain=True)
        self.label(note["x"] + 4, note["y"], note["w"] - 8, 84, se["note"], COL["muted"], "body", 12, "left",
                   fit=(296, 84, 12, 12, 0.5), wrap=True)
        self.row(24, plain=True, anchor=False)
        self.label(self.cx + 4, self.cy, rW - 8, 24, "HELP", COL["cyanSoft"], "heading", 12, "left", fit=(280, 24, 12, 12, 0.68))
        self.cy += 32
        row = self.row(64)
        rx, ry, rw = row["x"], row["y"], row["w"]
        self.label(rx + 14, ry, rw - 184, 64, se["helpCaption"], COL["text"], "bold", 12, "left",
                   fit=(150, 44, 12, 12, 0.52), wrap=True)
        helpH = float(math.ceil(max(44.0, 44.0 / s)))
        self.button("ShowHelpAgain", rx + rw - 10 - 160, ry + 32 - helpH / 2, 160, helpH, se["helpButton"], "secondary", True,
                    "heading", 12, 12, 0.68, radius=12)
        vl = se["versionLayout"]
        row = self.row(vl["height"], plain=True)
        rx, ry, rw = row["x"], row["y"], row["w"]
        self.label(rx + vl["caption"]["x"], ry + vl["caption"]["y"], rw - 28, vl["caption"]["h"], "GAME VERSION", COL["cyanSoft"],
                   "heading", 12, "left", fit=(260, vl["caption"]["h"], 12, 12, 0.68))
        self.label(rx + vl["version"]["x"], ry + vl["version"]["y"], rw - 28, vl["version"]["h"], str(self.d["version"]), COL["white"],
                   "bold", 14, "left", fit=(260, vl["version"]["h"], 14, 12, 0.54))
        self.label(rx + vl["link"]["x"], ry + vl["link"]["y"], rw - 28, vl["link"]["h"], str(self.d["gameLink"]), COL["cyanSoft"],
                   "body", 12, "left", fit=(260, vl["link"]["h"], 12, 12, 0.54))
        offs = self.end_rows()
        self.pages = len(offs)
        self.finish_pages(offs)
