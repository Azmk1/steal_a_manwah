#!/usr/bin/env python3
"""wire_uiv81.py - deterministic patcher for the V81 UI wiring pass (0.81.0).

Reads devtools/extracted/StarterGui.Hud.HudClient.luau and writes the wired HUD to
devtools/uiv81/StarterGui.Hud.HudClient.luau. Every anchor must match exactly once; images are
only addressed through GuiTheme (imageUrl, slice, panelArt, Art.Wire). No Place1.rbxl edit.

Run from the repo root:  python3 devtools/uiv81/wire_uiv81.py [--check]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
SRC = REPO / "devtools" / "extracted" / "StarterGui.Hud.HudClient.luau"
OUT = HERE / "StarterGui.Hud.HudClient.luau"

sys.path.insert(0, str(HERE))
from uiv81_wire_block import BLOCK  # noqa: E402

ANCHOR_BLOCK = "-- SLOW MODE is the low-graphics toggle: scanline frames hide while it is on. Ticks and hairlines stay."

# (label, old, new) - old must occur exactly once in the extracted HudClient.
PATCHES: list[tuple[str, str, str]] = []


def P(label: str, old: str, new: str) -> None:
    PATCHES.append((label, old, new))


# ---------------------------------------------------------------- type floor
P(
    "text floor 13",
    "local MIN_TEXT_SIZE = 12\n",
    "local MIN_TEXT_SIZE = 13\n",
)

# ---------------------------------------------------------------- helper block
P("insert art helper block", ANCHOR_BLOCK, BLOCK + ANCHOR_BLOCK)

# ---------------------------------------------------------------- glassCard: opts.art
P(
    "glassCard art",
    "\taddCorner(f, radius)\n\tif opts.color then\n",
    "\taddCorner(f, radius)\n\tif opts.art then\n\t\tARTW.glass(f, opts.art)\n\tend\n\tif opts.color then\n",
)
P(
    "glassCard ticks off with art",
    "\tlocal h = if size.Y.Scale == 0 then size.Y.Offset else nil\n\tlocal wantTicks = opts.ticks\n\tif wantTicks == nil then\n\t\twantTicks = (h == nil) or h >= 34\n\tend\n",
    "\tlocal h = if size.Y.Scale == 0 then size.Y.Offset else nil\n\tlocal artOn = f:GetAttribute(\"Art\") ~= nil\n\tlocal wantTicks = opts.ticks\n\tif wantTicks == nil then\n\t\twantTicks = (h == nil) or h >= 34\n\tend\n\tif artOn then\n\t\twantTicks = false\n\tend\n",
)
P(
    "glassCard scanlines off with art",
    "\tlocal wantScan = opts.scanlines\n\tif wantScan == nil then\n\t\twantScan = h ~= nil and h >= L.scanlineMinHeight\n\tend\n",
    "\tlocal wantScan = opts.scanlines\n\tif wantScan == nil then\n\t\twantScan = h ~= nil and h >= L.scanlineMinHeight\n\tend\n\tif artOn then\n\t\twantScan = false\n\tend\n",
)

# ---------------------------------------------------------------- applyButtonStyle: swap art by state
P(
    "button style art swap",
    "\tb:SetAttribute(\"Enabled\", enabledNow)\n\tb:SetAttribute(\"LookState\", stateName)\nend\n",
    "\tlocal artKind = b:GetAttribute(\"ArtKind\")\n\tlocal artImg = b:FindFirstChild(\"Art\")\n\tif artKind and artImg and artImg:IsA(\"ImageLabel\") then\n\t\tlocal asset = ARTW.buttonAsset(b, stateName)\n\t\tlocal url = if asset then ARTW.url(asset) else \"\"\n\t\tif url ~= \"\" then\n\t\t\tartImg.Image = url\n\t\t\tb:SetAttribute(\"Art\", asset)\n\t\tend\n\tend\n\tb:SetAttribute(\"Enabled\", enabledNow)\n\tb:SetAttribute(\"LookState\", stateName)\nend\n",
)

# ---------------------------------------------------------------- newButton: 9-slice frame by style
P(
    "newButton art frame",
    "\taddGradient(b, L.glassTop, L.glassBottom, 90)\n\taddSystemTicks(b, nil, L.tickSmall, L.tickThin, 0.12)\n\n\tlocal btnW = size.X.Offset\n",
    "\taddGradient(b, L.glassTop, L.glassBottom, 90)\n\taddSystemTicks(b, nil, L.tickSmall, L.tickThin, 0.12)\n\t-- V81 art: the style picks the 9-slice frame (primary / secondary / tab / toggle). Id 0 keeps vector.\n\tlocal artKind = opts.artKind\n\tif not artKind then\n\t\tif style == \"primary\" or style == \"danger\" then\n\t\t\tartKind = \"primary\"\n\t\telseif style == \"secondary\" then\n\t\t\tartKind = \"secondary\"\n\t\telseif style == \"tab\" then\n\t\t\tartKind = \"tab\"\n\t\tend\n\tend\n\tlocal artOnlyLabel = false\n\tif artKind and ARTW.wire then\n\t\tlocal def = ARTW.wire.Button[artKind]\n\t\tif def then\n\t\t\tlocal first\n\t\t\tif def.on or def.off then\n\t\t\t\tfirst = if opts.artOn == true then def.on else def.off\n\t\t\telseif def.active and opts.artOn == true then\n\t\t\t\tfirst = def.active\n\t\t\telse\n\t\t\t\tfirst = def.normal\n\t\t\tend\n\t\t\tif ARTW.glass(b, first, opts.artFixed) then\n\t\t\t\tb:SetAttribute(\"ArtKind\", artKind)\n\t\t\t\tif opts.artOn ~= nil then\n\t\t\t\t\tb:SetAttribute(\"ArtOn\", opts.artOn == true)\n\t\t\t\tend\n\t\t\t\tartOnlyLabel = opts.artFixed ~= nil\n\t\t\tend\n\t\tend\n\tend\n\n\tlocal btnW = size.X.Offset\n",
)
P(
    "newButton art icon",
    "\tif opts.badgeText then\n\t\tlocal badge = Instance.new(\"Frame\")\n",
    "\tif artOnlyLabel then\n\t\tlabel.Text = \"\"\n\tend\n\tif opts.artIcon then\n\t\tlocal box = b:FindFirstChild(\"IconBox\")\n\t\tif box then\n\t\t\tlocal ico = ARTW.icon(box, opts.artIcon, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.78, 0.78), WHITE, 3)\n\t\t\tif ico then\n\t\t\t\tlocal glyph = box:FindFirstChild(\"Glyph\")\n\t\t\t\tif glyph then\n\t\t\t\t\tglyph.Text = \"\"\n\t\t\t\tend\n\t\t\tend\n\t\telseif opts.artIconOnly then\n\t\t\tlocal side = math.max(16, math.min(btnW, btnH) - 18)\n\t\t\tlocal ico = ARTW.icon(b, opts.artIcon, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(side, side), WHITE, 3)\n\t\t\tif ico then\n\t\t\t\tlabel.Text = \"\"\n\t\t\tend\n\t\tend\n\tend\n\tif opts.badgeText then\n\t\tlocal badge = Instance.new(\"Frame\")\n",
)

# ---------------------------------------------------------------- top bar tiles and round buttons
P(
    "top bar speed tile",
    "fitLabel(speedGlyph, 26, 26, 17, 10, 0.9)\nmakeLabel(\n\tspeedChip,\n",
    "fitLabel(speedGlyph, 26, 26, 17, 10, 0.9)\nif ARTW.tile(speedIcon, \"speed\", P.cyanSoft) then\n\tspeedGlyph.Text = \"\"\nend\nmakeLabel(\n\tspeedChip,\n",
)
P(
    "top bar cash tile",
    "fitLabel(cashGlyph, 26, 26, 17, 10, 0.9)\nlocal cashValue = makeLabel(\n",
    "fitLabel(cashGlyph, 26, 26, 17, 10, 0.9)\nif ARTW.tile(cashIcon, \"coin\", P.cyanSoft) then\n\tcashGlyph.Text = \"\"\nend\nlocal cashValue = makeLabel(\n",
)
P(
    "speed plus icon",
    "\t\tstyle = \"primary\",\n\t\tradius = 100,\n\t\tlabelSize = 16,\n\t\tminLabelSize = 12,\n\t\tstrokeThickness = 1.2,\n\t\tonClick = function()\n\t\t\topenPanel(\"treadmill\")\n",
    "\t\tstyle = \"primary\",\n\t\tartIcon = \"plus\",\n\t\tartIconOnly = true,\n\t\tradius = 100,\n\t\tlabelSize = 16,\n\t\tminLabelSize = 13,\n\t\tstrokeThickness = 1.2,\n\t\tonClick = function()\n\t\t\topenPanel(\"treadmill\")\n",
)
P(
    "settings gear icon",
    "\t\tstyle = \"secondary\",\n\t\tradius = 100,\n\t\tlabelSize = 17,\n\t\tminLabelSize = 11,\n\t\tstrokeThickness = 1.2,\n\t\tonClick = function()\n\t\t\topenPanel(\"settings\")\n",
    "\t\tstyle = \"secondary\",\n\t\tartIcon = \"settings\",\n\t\tartIconOnly = true,\n\t\tradius = 100,\n\t\tlabelSize = 17,\n\t\tminLabelSize = 13,\n\t\tstrokeThickness = 1.2,\n\t\tonClick = function()\n\t\t\topenPanel(\"settings\")\n",
)
P(
    "settings gear fallback glyph",
    "settingsButton.Label.FontFace = FONT_BODY\nsettingsButton.Label.Text = \"⚙\"\n",
    "settingsButton.Label.FontFace = FONT_BODY\nif settingsButton.Label.Text ~= \"\" then\n\tsettingsButton.Label.Text = \"⚙\"\nend\n",
)
P(
    "trails button icon",
    "\t\tstyle = \"secondary\",\n\t\ticon = \"\",\n\t\tlabelSize = 11,\n\t\tminLabelSize = 11,\n\t\tshadow = true,\n\t\tonClick = function()\n\t\t\topenPanel(\"trails\")\n",
    "\t\tstyle = \"secondary\",\n\t\ticon = \"\",\n\t\tartIcon = \"trails\",\n\t\tlabelSize = 13,\n\t\tminLabelSize = 13,\n\t\tshadow = true,\n\t\tonClick = function()\n\t\t\topenPanel(\"trails\")\n",
)
P(
    "summon button icon",
    "\t\tstyle = \"secondary\",\n\t\ticon = \"\",\n\t\tlabelSize = 11,\n\t\tminLabelSize = 11,\n\t\tshadow = true,\n\t\tonClick = function()\n\t\t\topenPanel(\"summons\")\n",
    "\t\tstyle = \"secondary\",\n\t\ticon = \"\",\n\t\tartIcon = \"summon\",\n\t\tlabelSize = 13,\n\t\tminLabelSize = 13,\n\t\tshadow = true,\n\t\tonClick = function()\n\t\t\topenPanel(\"summons\")\n",
)

# ---------------------------------------------------------------- slow mode switch (HUD)
P(
    "slow switch toggle",
    "local slowSwitch =\n\tnewButton(slowRow, \"SlowSwitch\", \"\", UDim2.fromOffset(7, 6), UDim2.fromOffset(52, 26), Vector2.new(0, 0), {\n\t\tstyle = \"glass\",\n\t\tpill = true,\n\t\tstrokeThickness = 1.2,\n\t\tlabelSize = 12,\n\t\tminLabelSize = 12,\n",
    "local slowSwitch =\n\tnewButton(slowRow, \"SlowSwitch\", \"\", UDim2.fromOffset(6, -3), UDim2.fromOffset(52, 44), Vector2.new(0, 0), {\n\t\tstyle = \"glass\",\n\t\tpill = true,\n\t\tartKind = \"toggle\",\n\t\tartOn = slowMode,\n\t\tartFixed = Vector2.new(48, 28),\n\t\tstrokeThickness = 1.2,\n\t\tlabelSize = 13,\n\t\tminLabelSize = 13,\n",
)
P(
    "slow knob y",
    "\tlocal knob = glassCard(slowSwitch, \"Knob\", UDim2.fromOffset(2, 2), UDim2.fromOffset(22, 22), Vector2.new(0, 0), {\n",
    "\tlocal knob = glassCard(slowSwitch, \"Knob\", UDim2.fromOffset(2, 11), UDim2.fromOffset(22, 22), Vector2.new(0, 0), {\n",
)
P(
    "slow switch sync",
    "syncSlowModeUi = function()\n\tlocal knob = slowSwitch:FindFirstChild(\"Knob\")\n\tif knob then\n\t\tlocal switchW = slowSwitch.Size.X.Offset\n\t\tlocal knobW = knob.Size.X.Offset\n\t\tknob.Position = slowMode and UDim2.fromOffset(math.max(2, switchW - knobW - 2), 2) or UDim2.fromOffset(2, 2)\n\t\tknob.BackgroundColor3 = slowMode and P.cyan or P.dim\n\tend\n\tapplyButtonStyle(slowSwitch, \"glass\", true)\n",
    "syncSlowModeUi = function()\n\tlocal knob = slowSwitch:FindFirstChild(\"Knob\")\n\tlocal artOnNow = slowSwitch:FindFirstChild(\"Art\") ~= nil\n\tif knob then\n\t\tlocal switchW = slowSwitch.Size.X.Offset\n\t\tlocal knobW = knob.Size.X.Offset\n\t\tknob.Position = slowMode and UDim2.fromOffset(math.max(2, switchW - knobW - 2), 11) or UDim2.fromOffset(2, 11)\n\t\tknob.BackgroundColor3 = slowMode and P.cyan or P.dim\n\t\tknob.Visible = not artOnNow\n\tend\n\tARTW.setToggle(slowSwitch, slowMode)\n\tapplyButtonStyle(slowSwitch, \"glass\", true)\n",
)

# ---------------------------------------------------------------- panel frame, header, close, scrollbar
P(
    "panel frame art",
    "addCorner(panel, L.cornerRadius)\nlocal panelStroke = addStroke(panel, D.Hairline, L.edge, L.edgeTransparency)\naddGradient(panel, L.glassTop, L.glassBottom, 90)\naddSystemTicks(panel, L.edge, 14, L.tickThickness, 0.05)\naddSystemScanlines(panel, panelH)\n",
    "addCorner(panel, L.cornerRadius)\nlocal panelStroke = addStroke(panel, D.Hairline, L.edge, L.edgeTransparency)\naddGradient(panel, L.glassTop, L.glassBottom, 90)\naddSystemTicks(panel, L.edge, 14, L.tickThickness, 0.05)\naddSystemScanlines(panel, panelH)\n-- V81 art: panel_frame 9-slice; the vector glass stays while the id is 0.\nARTW.glass(panel, ARTW.wire and ARTW.wire.Frame.panel)\n",
)
P(
    "header strip art",
    "local headerGradient = addGradient(headerStrip, L.headerTop, L.headerBottom, 90)\nlocal headerLine = Instance.new(\"Frame\")\n",
    "local headerGradient = addGradient(headerStrip, L.headerTop, L.headerBottom, 90)\nARTW.glass(headerStrip, ARTW.wire and ARTW.wire.Frame.header)\nlocal headerLine = Instance.new(\"Frame\")\n",
)
P(
    "panel title inset for icon tile",
    "\tUDim2.fromOffset(16, 0),\n\tUDim2.new(1, -70, 0, D.PanelHeader),\n",
    "\tUDim2.fromOffset(54, 0),\n\tUDim2.new(1, -112, 0, D.PanelHeader),\n",
)
P(
    "header icon tile",
    "\tEnum.TextXAlignment.Left,\n\t3\n)\nlocal closeButton =\n",
    "\tEnum.TextXAlignment.Left,\n\t3\n)\n-- V81 art: header icon tile (chip 9-slice + panel icon). It stays empty in vector fallback mode.\nARTW.panelArtTile = glassCard(panel, \"PanelArtTile\", UDim2.fromOffset(12, 9), UDim2.fromOffset(32, 32), Vector2.new(0, 0), {\n\tradius = 8,\n\tcolor = P.bgInner,\n\ttransparency = 0.1,\n\tstroke = P.cyan,\n\tstrokeTransparency = 0.5,\n\tstrokeThickness = 1,\n\tticks = false,\n\tscanlines = false,\n})\nARTW.panelArtTile.ZIndex = 3\nlocal closeButton =\n",
)
P(
    "close button 44 px and close icon",
    "local closeButton =\n\tnewButton(panel, \"CloseButton\", \"✕\", UDim2.new(1, -8, 0, 7), UDim2.fromOffset(36, 36), Vector2.new(1, 0), {\n\t\tstyle = \"secondary\",\n\t\tradius = 100,\n\t\tlabelSize = 14,\n\t\tminLabelSize = 10,\n\t\tstrokeThickness = 1.2,\n",
    "local closeButton =\n\tnewButton(panel, \"CloseButton\", \"✕\", UDim2.new(1, -6, 0, 3), UDim2.fromOffset(44, 44), Vector2.new(1, 0), {\n\t\tstyle = \"secondary\",\n\t\tartIcon = \"close\",\n\t\tartIconOnly = true,\n\t\tradius = 100,\n\t\tlabelSize = 14,\n\t\tminLabelSize = 13,\n\t\tstrokeThickness = 1.2,\n",
)
P(
    "panel content scrollbar thumb",
    "listPad.PaddingLeft = UDim.new(0, 8)\nlistPad.PaddingRight = UDim.new(0, 8)\nlistPad.Parent = content\n\nlocal rowOrder = 0\n",
    "listPad.PaddingLeft = UDim.new(0, 8)\nlistPad.PaddingRight = UDim.new(0, 8)\nlistPad.Parent = content\n-- V81 art: scrollbar_thumb 9-slice at the content right edge (vector scroll bar stays as fallback).\nARTW.scrollbar(panel, UDim2.new(1, -6, 0, D.PanelHeader + 14), 84)\n\nlocal rowOrder = 0\n",
)
P(
    "openPanel header icon",
    "\tpanelTitle.Text = panelTitles[kind] or \"Info\"\n",
    "\tpanelTitle.Text = panelTitles[kind] or \"Info\"\n\tARTW.syncPanel(ARTW.panelArtTile, kind)\n",
)

# ---------------------------------------------------------------- rows, leaderboard, accents
P(
    "addRow art state",
    "local function addRow(height, bg, plain)\n\tlocal f = Instance.new(\"Frame\")\n\tf.Name = \"Row\"\n\tf.Size = UDim2.new(1, -20, 0, height)\n\tf.BorderSizePixel = 0\n\trowOrder += 1\n\tf.LayoutOrder = rowOrder\n\tf.Parent = content\n\tif plain then\n\t\tf.BackgroundTransparency = 1\n\t\treturn f\n\tend\n\tf.BackgroundColor3 = CARD_FILL\n",
    "local function addRow(height, bg, plain, artState)\n\tlocal f = Instance.new(\"Frame\")\n\tf.Name = \"Row\"\n\tf.Size = UDim2.new(1, -20, 0, height)\n\tf.BorderSizePixel = 0\n\trowOrder += 1\n\tf.LayoutOrder = rowOrder\n\tf.Parent = content\n\tif plain then\n\t\tf.BackgroundTransparency = 1\n\t\treturn f\n\tend\n\t-- V81 art: list_item / list_item_selected / list_item_locked. Plain rows stay bare.\n\tlocal rowArt = artState or \"normal\"\n\tlocal rowAsset = if rowArt == \"well\" then (ARTW.wire and ARTW.wire.Frame.well) else (ARTW.wire and ARTW.wire.Row[rowArt])\n\tif rowAsset and ARTW.glass(f, rowAsset) then\n\t\treturn f\n\tend\n\tf.BackgroundColor3 = CARD_FILL\n",
)
P(
    "leaderboard row state",
    "\t\t\t\tVector2.new(0, 0),\n\t\t\t\t{\n\t\t\t\t\tcolor = P.bgCard,\n\t\t\t\t\ttransparency = 0.1,\n\t\t\t\t\tstroke = if isOwn then P.cyan else P.blue,\n",
    "\t\t\t\tVector2.new(0, 0),\n\t\t\t\t{\n\t\t\t\t\tart = ARTW.wire and (if isOwn then ARTW.wire.Row.selected else ARTW.wire.Row.normal) or nil,\n\t\t\t\t\tcolor = P.bgCard,\n\t\t\t\t\ttransparency = 0.1,\n\t\t\t\t\tstroke = if isOwn then P.cyan else P.blue,\n",
)
P(
    "leaderboard own footer selected",
    "\t\tVector2.new(0, 1),\n\t\t{\n\t\t\tcolor = P.bgCard,\n\t\t\ttransparency = 0.08,\n",
    "\t\tVector2.new(0, 1),\n\t\t{\n\t\t\tart = ARTW.wire and ARTW.wire.Row.selected or nil,\n\t\t\tcolor = P.bgCard,\n\t\t\ttransparency = 0.08,\n",
)
P(
    "leaderboard empty well",
    "\tleaderboardEmpty.Visible = false\n\tleaderboardEmpty.Parent = leaderboardView\n\tleaderboardEmptyTitle = makeLabel(\n",
    "\tleaderboardEmpty.Visible = false\n\tleaderboardEmpty.Parent = leaderboardView\n\t-- V81 art: empty_well 9-slice plus the ranks icon behind the empty text.\n\tARTW.glass(leaderboardEmpty, ARTW.wire and ARTW.wire.Frame.empty)\n\tif ARTW.wire then\n\t\tARTW.icon(leaderboardEmpty, \"ranks\", UDim2.new(0.5, 0, 0.2, 0), UDim2.fromOffset(28, 28), P.cyanSoft, 1)\n\tend\n\tleaderboardEmptyTitle = makeLabel(\n",
)
P(
    "leaderboard list scrollbar thumb",
    "\tlistPad.PaddingRight = UDim.new(0, 6)\n\tlistPad.Parent = leaderboardList\n",
    "\tlistPad.PaddingRight = UDim.new(0, 6)\n\tlistPad.Parent = leaderboardList\n\tARTW.scrollbar(leaderboardView, UDim2.new(1, -4, 0, 38), 60)\n",
)
P(
    "own rank accent bar",
    "\townBar.BackgroundColor3 = P.cyan\n\townBar.BorderSizePixel = 0\n\townBar.Parent = ownFooter\n\taddCorner(ownBar, L.cornerRadiusTiny)\n",
    "\townBar.BackgroundColor3 = P.cyan\n\townBar.BorderSizePixel = 0\n\townBar.Parent = ownFooter\n\taddCorner(ownBar, L.cornerRadiusTiny)\n\t-- V81 art: accent_bar 9-slice on the own-rank strip.\n\tif ARTW.wire then\n\t\tARTW.glass(ownBar, ARTW.wire.Frame.accent)\n\tend\n",
)
P(
    "colorBar accent bar",
    "\tbar.BackgroundColor3 = color\n\tbar.BorderSizePixel = 0\n\tbar.Parent = row\n\taddCorner(bar, L.cornerRadiusTiny)\n\treturn bar\n",
    "\tbar.BackgroundColor3 = color\n\tbar.BorderSizePixel = 0\n\tbar.Parent = row\n\taddCorner(bar, L.cornerRadiusTiny)\n\t-- V81 art: accent_bar 9-slice on selected rows (the rarity colour stays as fallback).\n\tif ARTW.wire then\n\t\tARTW.glass(bar, ARTW.wire.Frame.accent)\n\tend\n\treturn bar\n",
)

# ---------------------------------------------------------------- tabs
P(
    "speed and upgrades tabs",
    "\t\t\t{\n\t\t\t\tstyle = kind == activeKind and \"primary\" or \"tab\",\n\t\t\t\tfontFace = FONT_HEADING,\n\t\t\t\tlabelSize = 11,\n\t\t\t\tminLabelSize = 8,\n\t\t\t\tradius = 10,\n",
    "\t\t\t{\n\t\t\t\tstyle = kind == activeKind and \"primary\" or \"tab\",\n\t\t\t\tartKind = \"tab\",\n\t\t\t\tartOn = kind == activeKind,\n\t\t\t\tfontFace = FONT_HEADING,\n\t\t\t\tlabelSize = 13,\n\t\t\t\tminLabelSize = 13,\n\t\t\t\tradius = 10,\n",
)

# ---------------------------------------------------------------- units detail buttons
P(
    "units detail hide button eye icon",
    "\t\t\t{\n\t\t\t\tstyle = \"secondary\",\n\t\t\t\tradius = 8,\n\t\t\t\tlabelSize = 12,\n\t\t\t\tminLabelSize = 12,\n\t\t\t\tstrokeThickness = 1.1,\n\t\t\t\tonClick = function()\n\t\t\t\t\tif detailUnit then\n\t\t\t\t\t\tunitActionFlow(\"hide\", detailUnit.uid, not (detailUnit.hidden == true))\n",
    "\t\t\t{\n\t\t\t\tstyle = \"secondary\",\n\t\t\t\ticon = \"\",\n\t\t\t\tartIcon = \"eye\",\n\t\t\t\tradius = 8,\n\t\t\t\tlabelSize = 13,\n\t\t\t\tminLabelSize = 13,\n\t\t\t\tstrokeThickness = 1.1,\n\t\t\t\tonClick = function()\n\t\t\t\t\tif detailUnit then\n\t\t\t\t\t\tunitActionFlow(\"hide\", detailUnit.uid, not (detailUnit.hidden == true))\n",
)
P(
    "units detail sell button coin icon",
    "\t\t\t{\n\t\t\t\tstyle = \"danger\",\n\t\t\t\tradius = 8,\n\t\t\t\tlabelSize = 12,\n\t\t\t\tminLabelSize = 12,\n\t\t\t\tstrokeThickness = 1.1,\n\t\t\t\tonClick = function()\n\t\t\t\t\tif detailUnit then\n\t\t\t\t\t\tunitActionFlow(\"sell\", detailUnit.uid, nil)\n",
    "\t\t\t{\n\t\t\t\tstyle = \"danger\",\n\t\t\t\ticon = \"\",\n\t\t\t\tartIcon = \"coin\",\n\t\t\t\tradius = 8,\n\t\t\t\tlabelSize = 13,\n\t\t\t\tminLabelSize = 13,\n\t\t\t\tstrokeThickness = 1.1,\n\t\t\t\tonClick = function()\n\t\t\t\t\tif detailUnit then\n\t\t\t\t\t\tunitActionFlow(\"sell\", detailUnit.uid, nil)\n",
)

# ---------------------------------------------------------------- rebirth panel
P(
    "rebirth hero tile",
    "\tfitLabel(glyph, 36, 36, 22, 10, 0.9)\n\tmakeLabel(\n",
    "\tfitLabel(glyph, 36, 36, 22, 10, 0.9)\n\tif ARTW.tile(icon, \"rebirth\", P.cyanSoft) then\n\t\tglyph.Text = \"\"\n\tend\n\tmakeLabel(\n",
)
P(
    "rebirth speed bar",
    "\tlocal barBack = glassCard(hero, \"SpeedBar\", UDim2.fromOffset(12, 68), UDim2.new(1, -24, 0, 12), Vector2.new(0, 0), {\n\t\tradius = 100,\n\t\tcolor = P.bgInner,\n\t\tstroke = P.blue,\n\t\tstrokeTransparency = 0.5,\n\t\tstrokeThickness = 1,\n\t})\n\tif ratio > 0 then\n\t\tlocal fill = Instance.new(\"Frame\")\n\t\tfill.Name = \"Fill\"\n\t\tfill.Size = UDim2.fromScale(ratio, 1)\n\t\tfill.BackgroundColor3 = CARD_FILL\n\t\tfill.BorderSizePixel = 0\n\t\tfill.Parent = barBack\n\t\taddCorner(fill, 100)\n\t\taddGradient(fill, P.cyan, P.blue, 0)\n\tend\n",
    "\tlocal barBack = glassCard(hero, \"SpeedBar\", UDim2.fromOffset(12, 68), UDim2.new(1, -24, 0, 12), Vector2.new(0, 0), {\n\t\tart = ARTW.wire and ARTW.wire.Bars.track or nil,\n\t\tradius = 100,\n\t\tcolor = P.bgInner,\n\t\tstroke = P.blue,\n\t\tstrokeTransparency = 0.5,\n\t\tstrokeThickness = 1,\n\t})\n\tif ratio > 0 then\n\t\tlocal fill = Instance.new(\"Frame\")\n\t\tfill.Name = \"Fill\"\n\t\tfill.Size = UDim2.fromScale(ratio, 1)\n\t\tfill.BackgroundColor3 = CARD_FILL\n\t\tfill.BorderSizePixel = 0\n\t\tfill.Parent = barBack\n\t\taddCorner(fill, 100)\n\t\taddGradient(fill, P.cyan, P.blue, 0)\n\t\t-- V81 art: bar_fill 9-slice (vector gradient stays as fallback).\n\t\tif ARTW.wire then\n\t\t\tARTW.glass(fill, ARTW.wire.Bars.fill)\n\t\tend\n\tend\n",
)

# ---------------------------------------------------------------- treadmill panel
P(
    "treadmill level bar",
    "\tlocal barBack = glassCard(hero, \"LevelBar\", UDim2.fromOffset(14, 54), UDim2.new(1, -28, 0, 8), Vector2.new(0, 0), {\n\t\tradius = 100,\n\t\tcolor = P.bgInner,\n\t\tstroke = P.blue,\n\t\tstrokeTransparency = 0.5,\n\t\tstrokeThickness = 1,\n\t})\n\tif level > 0 then\n\t\tlocal fill = Instance.new(\"Frame\")\n\t\tfill.Name = \"Fill\"\n\t\tfill.Size = UDim2.fromScale(math.clamp(level / maxLevel, 0, 1), 1)\n\t\tfill.BackgroundColor3 = CARD_FILL\n\t\tfill.BorderSizePixel = 0\n\t\tfill.Parent = barBack\n\t\taddCorner(fill, 100)\n\t\taddGradient(fill, P.cyan, P.blue, 0)\n\tend\n",
    "\tlocal barBack = glassCard(hero, \"LevelBar\", UDim2.fromOffset(14, 54), UDim2.new(1, -28, 0, 8), Vector2.new(0, 0), {\n\t\tart = ARTW.wire and ARTW.wire.Bars.track or nil,\n\t\tradius = 100,\n\t\tcolor = P.bgInner,\n\t\tstroke = P.blue,\n\t\tstrokeTransparency = 0.5,\n\t\tstrokeThickness = 1,\n\t})\n\tif level > 0 then\n\t\tlocal fill = Instance.new(\"Frame\")\n\t\tfill.Name = \"Fill\"\n\t\tfill.Size = UDim2.fromScale(math.clamp(level / maxLevel, 0, 1), 1)\n\t\tfill.BackgroundColor3 = CARD_FILL\n\t\tfill.BorderSizePixel = 0\n\t\tfill.Parent = barBack\n\t\taddCorner(fill, 100)\n\t\taddGradient(fill, P.cyan, P.blue, 0)\n\t\t-- V81 art: bar_fill 9-slice (vector gradient stays as fallback).\n\t\tif ARTW.wire then\n\t\t\tARTW.glass(fill, ARTW.wire.Bars.fill)\n\t\tend\n\tend\n",
)
P(
    "open upgrade board chevron icon",
    "\t\t{\n\t\t\tstyle = \"secondary\",\n\t\t\tradius = 12,\n\t\t\tlabelSize = 12,\n\t\t\tminLabelSize = 12,\n\t\t\tonClick = function()\n\t\t\t\topenPanel(\"upgrades\", true)\n",
    "\t\t{\n\t\t\tstyle = \"secondary\",\n\t\t\ticon = \"\",\n\t\t\tartIcon = \"chevron\",\n\t\t\tradius = 12,\n\t\t\tlabelSize = 13,\n\t\t\tminLabelSize = 13,\n\t\t\tonClick = function()\n\t\t\t\topenPanel(\"upgrades\", true)\n",
)

# ---------------------------------------------------------------- upgrades panel: selected and locked rows
P(
    "upgrades row state",
    "\t\tlocal maxed = level >= maxLevel\n\t\tlocal cost = GameLogic.upgradeCost(name, level)\n\t\tlocal canAfford = (not maxed) and (st.coins or 0) >= cost\n\t\tnewButton(\n",
    "\t\tlocal maxed = level >= maxLevel\n\t\tlocal cost = GameLogic.upgradeCost(name, level)\n\t\tlocal canAfford = (not maxed) and (st.coins or 0) >= cost\n\t\t-- V81 art: a maxed row is selected, a row you cannot afford yet is locked (with a lock icon).\n\t\tif ARTW.wire then\n\t\t\tlocal rowArt = if maxed then ARTW.wire.Row.selected else (if not canAfford then ARTW.wire.Row.locked else ARTW.wire.Row.normal)\n\t\t\tif ARTW.glass(row, rowArt) and rowArt == ARTW.wire.Row.locked then\n\t\t\t\tARTW.icon(row, \"lock\", UDim2.new(1, -128, 0.5, 0), UDim2.fromOffset(16, 16), P.muted, 3)\n\t\t\tend\n\t\tend\n\t\tnewButton(\n",
)

# ---------------------------------------------------------------- settings panel
P(
    "settings slider track and icon",
    "\t\tlocal row = addRow(82)\n",
    "\t\tlocal row = addRow(82)\n\t\tlocal rowIcon = ({ Music = \"music\", Effects = \"effects\", Ambience = \"ambience\" })[caption]\n\t\tif rowIcon then\n\t\t\tARTW.icon(row, rowIcon, UDim2.new(1, -18, 0, 16), UDim2.fromOffset(20, 20), P.cyanSoft, 2)\n\t\tend\n",
)
P(
    "settings slider fill",
    "\t\t\t\tradius = 100,\n\t\t\t\tcolor = P.bgInner,\n\t\t\t\tstroke = P.blue,\n\t\t\t\tstrokeTransparency = 0.5,\n\t\t\t\tstrokeThickness = 1,\n\t\t\t})\n\t\tif value > 0 then\n\t\t\tlocal barFill = Instance.new(\"Frame\")\n\t\t\tbarFill.Name = \"Fill\"\n\t\t\tbarFill.Size = UDim2.fromScale(value, 1)\n\t\t\tbarFill.BackgroundColor3 = CARD_FILL\n\t\t\tbarFill.BorderSizePixel = 0\n\t\t\tbarFill.Parent = barBack\n\t\t\taddCorner(barFill, 100)\n\t\t\taddGradient(barFill, P.cyan, P.blue, 0)\n\t\tend\n",
    "\t\t\t\tart = ARTW.wire and ARTW.wire.Bars.track or nil,\n\t\t\t\tradius = 100,\n\t\t\t\tcolor = P.bgInner,\n\t\t\t\tstroke = P.blue,\n\t\t\t\tstrokeTransparency = 0.5,\n\t\t\t\tstrokeThickness = 1,\n\t\t\t})\n\t\tif value > 0 then\n\t\t\tlocal barFill = Instance.new(\"Frame\")\n\t\t\tbarFill.Name = \"Fill\"\n\t\t\tbarFill.Size = UDim2.fromScale(value, 1)\n\t\t\tbarFill.BackgroundColor3 = CARD_FILL\n\t\t\tbarFill.BorderSizePixel = 0\n\t\t\tbarFill.Parent = barBack\n\t\t\taddCorner(barFill, 100)\n\t\t\taddGradient(barFill, P.cyan, P.blue, 0)\n\t\t\t-- V81 art: bar_fill 9-slice.\n\t\t\tif ARTW.wire then\n\t\t\t\tARTW.glass(barFill, ARTW.wire.Bars.fill)\n\t\t\tend\n\t\tend\n",
)
P(
    "settings slow toggle art",
    "\t\t{\n\t\t\tstyle = slowMode and \"primary\" or \"secondary\",\n\t\t\tlabelSize = 12,\n\t\t\tminLabelSize = 12,\n\t\t\tonClick = function()\n\t\t\t\tchangeSlowMode(not slowMode)\n",
    "\t\t{\n\t\t\tstyle = slowMode and \"primary\" or \"secondary\",\n\t\t\tartKind = \"toggle\",\n\t\t\tartOn = slowMode,\n\t\t\tartFixed = Vector2.new(48, 28),\n\t\t\tlabelSize = 13,\n\t\t\tminLabelSize = 13,\n\t\t\tonClick = function()\n\t\t\t\tchangeSlowMode(not slowMode)\n",
)
P(
    "settings fps toggle art",
    "\t\t{\n\t\t\tstyle = fpsMeterOn and \"primary\" or \"secondary\",\n\t\t\tlabelSize = 12,\n\t\t\tminLabelSize = 12,\n\t\t\tonClick = function()\n\t\t\t\tsetFpsMeter(not fpsMeterOn)\n",
    "\t\t{\n\t\t\tstyle = fpsMeterOn and \"primary\" or \"secondary\",\n\t\t\tartKind = \"toggle\",\n\t\t\tartOn = fpsMeterOn,\n\t\t\tartFixed = Vector2.new(48, 28),\n\t\t\tlabelSize = 13,\n\t\t\tminLabelSize = 13,\n\t\t\tonClick = function()\n\t\t\t\tsetFpsMeter(not fpsMeterOn)\n",
)

# ---------------------------------------------------------------- HUD goal bar and daily goal bars
P(
    "hud goal bar art",
    "local goalBarBack = glassCard(\n\tgoalCard,\n\t\"GoalBar\",\n\tUDim2.fromOffset(14, FH.GoalBarY),\n\tUDim2.new(1, -28, 0, FH.GoalBarHeight),\n\tVector2.new(0, 0),\n\t{\n\t\tradius = 100,\n\t\tcolor = P.bgInner,\n\t\tstroke = P.blue,\n\t\tstrokeTransparency = 0.5,\n\t\tstrokeThickness = 1,\n\t}\n)\nlocal goalBarFill = Instance.new(\"Frame\")\ngoalBarFill.Name = \"Fill\"\ngoalBarFill.Size = UDim2.fromScale(0, 1)\ngoalBarFill.BackgroundColor3 = CARD_FILL\ngoalBarFill.BorderSizePixel = 0\ngoalBarFill.Parent = goalBarBack\naddCorner(goalBarFill, 100)\naddGradient(goalBarFill, P.cyan, P.blue, 0)\n",
    "local goalBarBack = glassCard(\n\tgoalCard,\n\t\"GoalBar\",\n\tUDim2.fromOffset(14, FH.GoalBarY),\n\tUDim2.new(1, -28, 0, FH.GoalBarHeight),\n\tVector2.new(0, 0),\n\t{\n\t\tart = ARTW.wire and ARTW.wire.Bars.track or nil,\n\t\tradius = 100,\n\t\tcolor = P.bgInner,\n\t\tstroke = P.blue,\n\t\tstrokeTransparency = 0.5,\n\t\tstrokeThickness = 1,\n\t}\n)\nlocal goalBarFill = Instance.new(\"Frame\")\ngoalBarFill.Name = \"Fill\"\ngoalBarFill.Size = UDim2.fromScale(0, 1)\ngoalBarFill.BackgroundColor3 = CARD_FILL\ngoalBarFill.BorderSizePixel = 0\ngoalBarFill.Parent = goalBarBack\naddCorner(goalBarFill, 100)\naddGradient(goalBarFill, P.cyan, P.blue, 0)\nif ARTW.wire then\n\tARTW.glass(goalBarFill, ARTW.wire.Bars.fill)\nend\n",
)
P(
    "daily goal bar art",
    "\t\tlocal bar =\n\t\t\tglassCard(row, \"GoalBar_\" .. i, UDim2.fromOffset(16, 30), UDim2.new(1, -140, 0, 8), Vector2.new(0, 0), {\n\t\t\t\tradius = 100,\n\t\t\t\tcolor = P.bgInner,\n\t\t\t\tstroke = P.blue,\n\t\t\t\tstrokeTransparency = 0.55,\n\t\t\t\tstrokeThickness = 1,\n\t\t\t\tticks = false,\n\t\t\t\tscanlines = false,\n\t\t\t})\n\t\tlocal fill = Instance.new(\"Frame\")\n\t\tfill.Name = \"Fill\"\n\t\tfill.Size = UDim2.fromScale(0, 1)\n\t\tfill.BackgroundColor3 = P.cyan\n\t\tfill.BorderSizePixel = 0\n\t\tfill.ZIndex = 3\n\t\tfill.Parent = bar\n\t\taddCorner(fill, 100)\n",
    "\t\tlocal bar =\n\t\t\tglassCard(row, \"GoalBar_\" .. i, UDim2.fromOffset(16, 30), UDim2.new(1, -140, 0, 8), Vector2.new(0, 0), {\n\t\t\t\tart = ARTW.wire and ARTW.wire.Bars.track or nil,\n\t\t\t\tradius = 100,\n\t\t\t\tcolor = P.bgInner,\n\t\t\t\tstroke = P.blue,\n\t\t\t\tstrokeTransparency = 0.55,\n\t\t\t\tstrokeThickness = 1,\n\t\t\t\tticks = false,\n\t\t\t\tscanlines = false,\n\t\t\t})\n\t\tlocal fill = Instance.new(\"Frame\")\n\t\tfill.Name = \"Fill\"\n\t\tfill.Size = UDim2.fromScale(0, 1)\n\t\tfill.BackgroundColor3 = P.cyan\n\t\tfill.BorderSizePixel = 0\n\t\tfill.ZIndex = 3\n\t\tfill.Parent = bar\n\t\taddCorner(fill, 100)\n\t\t-- V81 art: bar_fill 9-slice.\n\t\tif ARTW.wire then\n\t\t\tARTW.glass(fill, ARTW.wire.Bars.fill)\n\t\tend\n",
)
P(
    "daily claim button check icon",
    "\t\t\t{\n\t\t\t\tstyle = \"secondary\",\n\t\t\t\tradius = 10,\n\t\t\t\tlabelSize = 12,\n\t\t\t\tminLabelSize = 10,\n\t\t\t\tenabled = false,\n\t\t\t\tonClick = function()\n\t\t\t\t\tclaimDailyFlow(i)\n",
    "\t\t\t{\n\t\t\t\tstyle = \"secondary\",\n\t\t\t\ticon = \"\",\n\t\t\t\tartIcon = \"check\",\n\t\t\t\tradius = 10,\n\t\t\t\tlabelSize = 13,\n\t\t\t\tminLabelSize = 13,\n\t\t\t\tenabled = false,\n\t\t\t\tonClick = function()\n\t\t\t\t\tclaimDailyFlow(i)\n",
)

P(
    "settings note info icon",
    "\tlocal note = addRow(84, nil, true)\n\tlocal noteLabel = makeLabel(\n",
    "\tlocal note = addRow(84, \"well\", true)\n\tARTW.icon(note, \"info\", UDim2.new(1, -18, 0, 16), UDim2.fromOffset(16, 16), P.muted, 2)\n\tlocal noteLabel = makeLabel(\n",
)

# Label size literals below the 13 px floor become 13.
LABEL_SIZE_RE = re.compile(r"\b(minLabelSize|labelSize) = (?:[0-9]|1[0-2])\b")


def patch(src: str) -> tuple[str, list[str]]:
    errors: list[str] = []
    out = src
    for label, old, new in PATCHES:
        n = out.count(old)
        if n != 1:
            errors.append(f"{label}: anchor matched {n} times")
            continue
        out = out.replace(old, new, 1)
    out = LABEL_SIZE_RE.sub(lambda m: f"{m.group(1)} = 13", out)
    return out, errors


def main() -> int:
    check = "--check" in sys.argv
    src = SRC.read_text(encoding="utf-8")
    out, errors = patch(src)
    if errors:
        print("WIRE PATCH FAILED:")
        for e in errors:
            print("  " + e)
        return 1
    raw = [ln for ln in out.splitlines() if "rbxassetid" in ln and "AnimationId" not in ln]
    if raw:
        print("WIRE PATCH FAILED: raw rbxassetid string in wired HudClient:", raw[0].strip())
        return 1
    if "local MIN_TEXT_SIZE = 13" not in out:
        print("WIRE PATCH FAILED: MIN_TEXT_SIZE is not 13")
        return 1
    if check:
        print(f"wire check ok: {len(PATCHES)} anchors, {len(src)} -> {len(out)} bytes")
        return 0
    OUT.write_text(out, encoding="utf-8", newline="\n")
    print(f"wired HudClient: {OUT} {len(out.encode('utf-8'))} bytes ({len(PATCHES)} anchors, {len(src)} -> {len(out)} chars)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
