#!/usr/bin/env python3
"""wire_uiv82.py - deterministic patcher for the V82 UI wiring round 2 (0.82.0).

Dry run by default. With --apply it writes three scripts into devtools/uiv82/:

  StarterGui.Hud.HudClient.luau                        <- devtools/uiv81/StarterGui.Hud.HudClient.luau
  StarterPlayer.StarterPlayerScripts.PropClient.luau   <- devtools/extracted/StarterPlayer.StarterPlayerScripts.PropClient.luau
  StarterPlayer.StarterPlayerScripts.TreadmillClient.luau <- devtools/extracted/...TreadmillClient.luau

Every anchor must match exactly once. Every image lookup goes through GuiTheme (imageUrl, slice,
Art.Wire). Each output gets a "-- V82 wiring" marker; if the marker is already in the output the
run is a no-op (idempotent). No Place1.rbxl edit.

Run from the repo root:  python3 devtools/uiv82/wire_uiv82.py [--apply]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
DEV = REPO / "devtools"
MARKER = "-- V82 wiring"

HUD_IN = DEV / "uiv81" / "StarterGui.Hud.HudClient.luau"
HUD_OUT = HERE / "StarterGui.Hud.HudClient.luau"
PROP_IN = DEV / "extracted" / "StarterPlayer.StarterPlayerScripts.PropClient.luau"
PROP_OUT = HERE / "StarterPlayer.StarterPlayerScripts.PropClient.luau"
TM_IN = DEV / "extracted" / "StarterPlayer.StarterPlayerScripts.TreadmillClient.luau"
TM_OUT = HERE / "StarterPlayer.StarterPlayerScripts.TreadmillClient.luau"

# ---------------------------------------------------------------- ARTW kit additions (HudClient)
KIT_ADD = """\t-- V82 art: toggle with a moving knob. The toggle PNG carries the knob, so the vector Knob
\t-- frame is dropped. The image slides in from the travel side when the state flips.
\t-- Returns false while the toggle ids are 0 (the vector knob path stays).
\tfunction kit.toggle(button, on)
\t\tif not wire or not button then
\t\t\treturn false
\t\tend
\t\tlocal def = wire.Button.toggle
\t\tif not def then
\t\t\treturn false
\t\tend
\t\tlocal asset = if on then def.on else def.off
\t\tlocal url = kit.url(asset)
\t\tif url == "" then
\t\t\treturn false
\t\tend
\t\tlocal img = button:FindFirstChild("Art")
\t\tif not (img and img:IsA("ImageLabel")) then
\t\t\timg = kit.glass(button, asset, button:GetAttribute("ArtFixed"))
\t\t\tif not img then
\t\t\t\treturn false
\t\t\tend
\t\tend
\t\tlocal prev = button:GetAttribute("ArtOn")
\t\timg.Image = url
\t\timg.Visible = true
\t\timg.ZIndex = 2
\t\tbutton:SetAttribute("Art", asset)
\t\tbutton:SetAttribute("ArtOn", on == true)
\t\tif prev ~= nil and prev ~= (on == true) then
\t\t\tlocal dx = 10
\t\t\timg.Position = UDim2.new(0.5, if on then -dx else dx, 0.5, 0)
\t\t\tlocal ti = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
\t\t\tTweenService:Create(img, ti, { Position = UDim2.new(0.5, 0, 0.5, 0) }):Play()
\t\tend
\t\treturn true
\tend

\t-- V82 art: coin pop over the cash chip: chip 9-slice + coin icon + "+$N" (13 px). It rises
\t-- 32 px and fades out. Returns false while the chip or coin id is 0 (popLabel stays).
\tfunction kit.coinPop(parent, text)
\t\tif not parent or kit.url("chip") == "" or kit.url("coin") == "" then
\t\t\treturn false
\t\tend
\t\tlocal old = parent:FindFirstChild("CoinPop")
\t\tif old then
\t\t\told:Destroy()
\t\tend
\t\tlocal pop = Instance.new("Frame")
\t\tpop.Name = "CoinPop"
\t\tpop.AnchorPoint = Vector2.new(0.5, 1)
\t\tpop.Position = UDim2.new(0.5, 0, 0, -4)
\t\tpop.Size = UDim2.fromOffset(112, 28)
\t\tpop.BackgroundTransparency = 1
\t\tpop.BorderSizePixel = 0
\t\tpop.ZIndex = 40
\t\tpop.Parent = parent
\t\tlocal chip = Instance.new("ImageLabel")
\t\tchip.Name = "Chip"
\t\tchip.BackgroundTransparency = 1
\t\tchip.BorderSizePixel = 0
\t\tchip.Image = kit.url("chip")
\t\tchip.ScaleType = Enum.ScaleType.Slice
\t\tchip.SliceCenter = sliceRect(wire.Frame.chip)
\t\tchip.Size = UDim2.fromScale(1, 1)
\t\tchip.ZIndex = 40
\t\tchip.Parent = pop
\t\tkit.icon(pop, "coin", UDim2.fromOffset(18, 14), UDim2.fromOffset(16, 16), P.green, 41)
\t\tlocal label = Instance.new("TextLabel")
\t\tlabel.Name = "Label"
\t\tlabel.BackgroundTransparency = 1
\t\tlabel.BorderSizePixel = 0
\t\tlabel.Position = UDim2.fromOffset(30, 0)
\t\tlabel.Size = UDim2.new(1, -34, 1, 0)
\t\tlabel.FontFace = FONT_HEADING
\t\tlabel.TextSize = MIN_TEXT_SIZE
\t\tlabel.TextColor3 = P.green
\t\tlabel.TextXAlignment = Enum.TextXAlignment.Left
\t\tlabel.TextYAlignment = Enum.TextYAlignment.Center
\t\tlabel.Text = text or ""
\t\tlabel.ZIndex = 41
\t\tlabel.Parent = pop
\t\tpop:SetAttribute("Art", "coin_pop")
\t\tTweenService:Create(pop, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
\t\t\tPosition = UDim2.new(0.5, 0, 0, -36),
\t\t}):Play()
\t\tTweenService:Create(label, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
\t\t\tTextTransparency = 1,
\t\t}):Play()
\t\ttask.delay(1.15, function()
\t\t\tif pop.Parent then
\t\t\t\tpop:Destroy()
\t\t\tend
\t\tend)
\t\treturn true
\tend

"""

# ---------------------------------------------------------------- world kit (PropClient + TreadmillClient)
W82_BLOCK = """-- ===== V82 world sign art (0.82.0) =====
-- 9-slice frames, chip tiles and icons from assets/ui_v81 for the world signs. Every lookup goes
-- through GuiTheme (imageUrl, slice, Art.Wire). While an id is 0 each helper returns nil and the
-- sign keeps its vector look.
local W82 = (function()
\tlocal fallback = {
\t\twire = nil,
\t\turl = function()
\t\t\treturn ""
\t\tend,
\t\tframe = function()
\t\t\treturn nil
\t\tend,
\t\ticon = function()
\t\t\treturn nil
\t\tend,
\t\ttile = function()
\t\t\treturn nil
\t\tend,
\t}
\tlocal ok, theme = pcall(require, ReplicatedStorage:WaitForChild("GuiTheme"))
\tif not ok or type(theme) ~= "table" or type(theme.imageUrl) ~= "function" then
\t\treturn fallback
\tend
\tlocal art = theme.Art
\tlocal wire = if art then art.Wire else nil
\tif not wire then
\t\treturn fallback
\tend
\tlocal kit = { wire = wire }

\tlocal function sliceRect(name)
\t\tlocal s = theme.slice(name)
\t\tif not s then
\t\t\treturn nil
\t\tend
\t\treturn Rect.new(s.center[1], s.center[2], s.center[3], s.center[4])
\tend

\t-- Roblox image URL for an asset stem; "" while the id is 0.
\tfunction kit.url(name)
\t\tif type(name) ~= "string" then
\t\t\treturn ""
\t\tend
\t\treturn theme.imageUrl(name)
\tend

\tlocal function quiet(frame)
\t\tframe.BackgroundTransparency = 1
\t\tlocal stroke = frame:FindFirstChildOfClass("UIStroke")
\t\tif stroke then
\t\t\tstroke.Transparency = 1
\t\tend
\t\tlocal grad = frame:FindFirstChild("Gradient")
\t\tif grad and grad:IsA("UIGradient") then
\t\t\tgrad.Enabled = false
\t\tend
\tend

\t-- 9-slice image child over an existing sign frame. nil while the id is 0.
\tfunction kit.frame(frame, name)
\t\tlocal url = kit.url(name)
\t\tif url == "" then
\t\t\treturn nil
\t\tend
\t\tlocal prev = frame:FindFirstChild("W82Art")
\t\tif prev then
\t\t\tif prev:GetAttribute("Asset") == name and prev.Image == url then
\t\t\t\treturn prev
\t\t\tend
\t\t\tprev:Destroy()
\t\tend
\t\tlocal img = Instance.new("ImageLabel")
\t\timg.Name = "W82Art"
\t\timg.BackgroundTransparency = 1
\t\timg.BorderSizePixel = 0
\t\timg.Image = url
\t\timg.ScaleType = Enum.ScaleType.Slice
\t\timg.SliceCenter = sliceRect(name)
\t\timg.Position = UDim2.fromOffset(0, 0)
\t\timg.Size = UDim2.fromScale(1, 1)
\t\timg.ZIndex = 0
\t\timg.Parent = frame
\t\timg:SetAttribute("Asset", name)
\t\tquiet(frame)
\t\tframe:SetAttribute("W82Art", name)
\t\treturn img
\tend

\t-- Square icon image; nil while the id is 0.
\tfunction kit.icon(parent, name, pos, size, tint, zIndex, anchor)
\t\tlocal url = kit.url(name)
\t\tif url == "" then
\t\t\treturn nil
\t\tend
\t\tlocal img = Instance.new("ImageLabel")
\t\timg.Name = "W82Icon"
\t\timg.BackgroundTransparency = 1
\t\timg.BorderSizePixel = 0
\t\timg.Image = url
\t\timg.ImageColor3 = tint or WHITE
\t\timg.Position = pos or UDim2.fromScale(0.5, 0.5)
\t\timg.Size = size or UDim2.fromOffset(18, 18)
\t\timg.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
\t\timg.ZIndex = zIndex or 2
\t\timg.Parent = parent
\t\treturn img
\tend

\t-- Chip tile: a square Frame with the chip 9-slice and one icon. nil while chip or icon id is 0.
\tfunction kit.tile(parent, name, iconName, pos, size, tint, zIndex)
\t\tif not parent or kit.url(iconName) == "" or kit.url(wire.Frame.chip) == "" then
\t\t\treturn nil
\t\tend
\t\tlocal old = parent:FindFirstChild(name)
\t\tif old then
\t\t\treturn old
\t\tend
\t\tlocal f = Instance.new("Frame")
\t\tf.Name = name
\t\tf.BackgroundTransparency = 1
\t\tf.BorderSizePixel = 0
\t\tf.Position = pos
\t\tf.Size = size
\t\tf.ZIndex = zIndex or 2
\t\tf.Parent = parent
\t\tkit.frame(f, wire.Frame.chip)
\t\tkit.icon(f, iconName, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.62, 0.62), tint or WHITE, (zIndex or 2) + 1)
\t\tlocal ratio = Instance.new("UIAspectRatioConstraint")
\t\tratio.Name = "Square"
\t\tratio.AspectRatio = 1
\t\tratio.Parent = f
\t\treturn f
\tend

\treturn kit
end)()
"""

# ---------------------------------------------------------------- PropClient decorators
PROP_DECOR = """
-- V82: world signs. One sign gets panel_frame on its window frame, panel_header on its top band,
-- accent_bar on its rule and a chip tile with an icon. Each sign is marked with a W82Art attribute
-- so a second call is a no-op.
local function w82Sign(window: Instance, iconName: string): boolean
\tif not (window and W82.wire) or window:GetAttribute("W82Art") ~= nil then
\t\treturn false
\tend
\tif not W82.frame(window, W82.wire.Frame.panel) then
\t\treturn false
\tend
\tfor _, side in ipairs({ "SideL", "SideR" }) do
\t\tlocal bar = window:FindFirstChild(side)
\t\tif bar and bar:IsA("Frame") then
\t\t\tbar.BackgroundTransparency = 1
\t\tend
\tend
\tlocal headBar = window:FindFirstChild("HeadBar")
\tif headBar and headBar:IsA("Frame") then
\t\tW82.frame(headBar, W82.wire.Frame.header)
\tend
\tlocal headerLine = window:FindFirstChild("HeaderLine")
\tif headerLine and headerLine:IsA("Frame") then
\t\tW82.frame(headerLine, W82.wire.Frame.accent)
\tend
\tlocal tile = W82.tile(window, "W82Chip", iconName, UDim2.fromScale(0.03, 0.12), UDim2.fromScale(0.11, 0.26), CYAN, 3)
\tif tile then
\t\tlocal zoneTag = window:FindFirstChild("ZoneTag")
\t\tif zoneTag and zoneTag:IsA("TextLabel") then
\t\t\tzoneTag.Position = UDim2.fromScale(0.17, zoneTag.Position.Y.Scale)
\t\t\tzoneTag.Size = UDim2.fromScale(0.34, zoneTag.Size.Y.Scale)
\t\tend
\tend
\treturn true
end

-- Gate speed prompt: chip 9-slice behind the "Needs N Speed" text with a speed icon in front.
local function w82GatePrompt(bb: Instance): boolean
\tif not (bb and W82.wire) or bb:GetAttribute("W82Art") ~= nil then
\t\treturn false
\tend
\tlocal label = bb:FindFirstChild("Label")
\tif not (label and label:IsA("TextLabel")) then
\t\treturn false
\tend
\tlocal chip = Instance.new("Frame")
\tchip.Name = "W82ChipFrame"
\tchip.BackgroundTransparency = 1
\tchip.BorderSizePixel = 0
\tchip.Size = UDim2.fromScale(1, 1)
\tchip.ZIndex = 0
\tchip.Parent = bb
\tif not W82.frame(chip, W82.wire.Frame.chip) then
\t\tchip:Destroy()
\t\treturn false
\tend
\tif not W82.icon(chip, "speed", UDim2.fromOffset(15, 22), UDim2.fromOffset(16, 16), CYAN, 2, Vector2.new(0, 0.5)) then
\t\tchip:Destroy()
\t\treturn false
\tend
\tlabel.Position = UDim2.fromOffset(28, 0)
\tlabel.Size = UDim2.new(1, -40, 1, 0)
\tbb:SetAttribute("W82Art", "speed_prompt")
\treturn true
end

local function decorateSigns(root: Instance)
\tif not W82.wire then
\t\treturn
\tend
\t-- Gate banners (panel_frame + lock tile) and gate speed prompts (chip + speed icon).
\tlocal gates = root:FindFirstChild("Gates")
\tif gates then
\t\tfor _, gate in ipairs(gates:GetChildren()) do
\t\t\tfor _, d in ipairs(gate:GetDescendants()) do
\t\t\t\tif d:IsA("SurfaceGui") and d.Name == "WindowGui" then
\t\t\t\t\tfor _, g in ipairs(d:GetChildren()) do
\t\t\t\t\t\tif g:IsA("Frame") then
\t\t\t\t\t\t\tw82Sign(g, "lock")
\t\t\t\t\t\tend
\t\t\t\t\tend
\t\t\t\telseif d:IsA("BillboardGui") and d.Name == "Label" then
\t\t\t\t\tw82GatePrompt(d)
\t\t\t\tend
\t\t\tend
\t\tend
\tend
\t-- Rebirth altar sign (panel_frame + rebirth tile).
\tlocal altar = root:FindFirstChild("RebirthAltar")
\tif altar then
\t\tfor _, d in ipairs(altar:GetDescendants()) do
\t\t\tif d:IsA("BillboardGui") and d.Name == "AltarSign" then
\t\t\t\tlocal window = d:FindFirstChild("Window")
\t\t\t\tif window then
\t\t\t\t\tw82Sign(window, "rebirth")
\t\t\t\tend
\t\t\tend
\t\tend
\tend
\t-- Plot boards (panel_frame + accent_bar rule + units tile).
\tlocal yard = root:FindFirstChild("PlotYard")
\tif yard then
\t\tfor _, d in ipairs(yard:GetDescendants()) do
\t\t\tif d:IsA("SurfaceGui") and d.Name == "WindowGui" and d.Parent and d.Parent.Name == "Board" then
\t\t\t\tfor _, g in ipairs(d:GetChildren()) do
\t\t\t\t\tif g:IsA("Frame") then
\t\t\t\t\t\tw82Sign(g, "units")
\t\t\t\t\tend
\t\t\t\tend
\t\t\tend
\t\tend
\tend
\t-- Zone labels (panel_frame + panel_header band + ranks tile).
\tlocal signs = root:FindFirstChild("Signs")
\tif signs then
\t\tfor _, d in ipairs(signs:GetDescendants()) do
\t\t\tif d:IsA("BillboardGui") and string.sub(d.Name, 1, 15) == "Label_ZoneLabel" then
\t\t\t\tlocal window = d:FindFirstChild("Window")
\t\t\t\tif window then
\t\t\t\t\tw82Sign(window, "ranks")
\t\t\t\tend
\t\t\tend
\t\tend
\tend
end

local signsQueued = false
local function queueSigns()
\tif signsQueued then
\t\treturn
\tend
\tsignsQueued = true
\ttask.defer(function()
\t\tsignsQueued = false
\t\tdecorateSigns(mapAdditions)
\tend)
end
task.defer(queueSigns)
mapAdditions.DescendantAdded:Connect(function(d)
\tif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Model") or d:IsA("BasePart") then
\t\tqueueSigns()
\tend
end)
"""

# ---------------------------------------------------------------- HudClient patches
HUD_PATCHES: list[tuple[str, str, str]] = []


def P(label: str, old: str, new: str) -> None:
    HUD_PATCHES.append((label, old, new))


P(
    "V82 kit helpers (toggle, coinPop)",
    "\treturn kit\nend)()\n",
    KIT_ADD + "\treturn kit\nend)()\n",
)

P(
    "toast panel_frame",
    "addCorner(toastLabel, L.cornerRadius)\naddStroke(toastLabel, 1.4, L.edge, 0.08)\nlocal toastPad = Instance.new(\"UIPadding\")\n",
    "addCorner(toastLabel, L.cornerRadius)\naddStroke(toastLabel, 1.4, L.edge, 0.08)\n-- V82 art: panel_frame 9-slice behind every toast; vector glass stays while the id is 0.\nARTW.glass(toastLabel, ARTW.wire and ARTW.wire.Frame.panel)\nlocal toastPad = Instance.new(\"UIPadding\")\n",
)

P(
    "daily banner panel_frame",
    "\tglassCard(root, \"DailyBanner\", UDim2.new(0.5, 0, 0, D.ActionsY), UDim2.fromOffset(300, 38), Vector2.new(0.5, 0), {\n\t\tradius = 10,\n\t\tstroke = P.green,\n",
    "\tglassCard(root, \"DailyBanner\", UDim2.new(0.5, 0, 0, D.ActionsY), UDim2.fromOffset(300, 38), Vector2.new(0.5, 0), {\n\t\tart = ARTW.wire and ARTW.wire.Frame.panel or nil,\n\t\tradius = 10,\n\t\tstroke = P.green,\n",
)

P(
    "daily banner tile and label",
    "local dailyBannerLabel = makeLabel(\n\tdailyBanner,\n\t\"DailyBannerText\",\n\t\"\",\n\tUDim2.fromOffset(8, 4),\n\tUDim2.new(1, -16, 1, -8),\n\tVector2.new(0, 0),\n\tFONT_HEADING,\n\t12,\n\tWHITE,\n\tEnum.TextXAlignment.Center,\n\t17\n)\nlocal dailyBannerToken = 0\nshowDailyBanner = function(text)\n\tdailyBannerToken += 1\n\tlocal myToken = dailyBannerToken\n\tdailyBannerLabel.Text = text\n\tfitLabel(dailyBannerLabel, 284, 30, 12, 10, 0.68)\n",
    "local dailyBannerLabel = makeLabel(\n\tdailyBanner,\n\t\"DailyBannerText\",\n\t\"\",\n\tUDim2.fromOffset(8, 4),\n\tUDim2.new(1, -16, 1, -8),\n\tVector2.new(0, 0),\n\tFONT_HEADING,\n\tMIN_TEXT_SIZE,\n\tWHITE,\n\tEnum.TextXAlignment.Center,\n\t17\n)\n-- V82 art: chip 9-slice + check icon in front of the banner text (empty while the ids are 0).\nlocal dailyBannerTextW = 284\ndo\n\tlocal tile = glassCard(dailyBanner, \"DailyBannerTile\", UDim2.fromOffset(8, 7), UDim2.fromOffset(24, 24), Vector2.new(0, 0), {\n\t\tradius = 8,\n\t\tcolor = P.bgInner,\n\t\ttransparency = 0.1,\n\t\tstroke = P.green,\n\t\tstrokeTransparency = 0.5,\n\t\tstrokeThickness = 1,\n\t\tticks = false,\n\t\tscanlines = false,\n\t})\n\ttile.ZIndex = 17\n\tif ARTW.wire and ARTW.tile(tile, \"check\", P.green) then\n\t\tlocal ico = tile:FindFirstChild(\"ArtIcon\")\n\t\tif ico then\n\t\t\tico.ZIndex = 19\n\t\tend\n\t\tdailyBannerLabel.Position = UDim2.fromOffset(38, 4)\n\t\tdailyBannerLabel.Size = UDim2.new(1, -46, 1, -8)\n\t\tdailyBannerTextW = 254\n\tend\nend\nlocal dailyBannerToken = 0\nshowDailyBanner = function(text)\n\tdailyBannerToken += 1\n\tlocal myToken = dailyBannerToken\n\tdailyBannerLabel.Text = text\n\tfitLabel(dailyBannerLabel, dailyBannerTextW, 30, MIN_TEXT_SIZE, 12, 0.68)\n",
)

P(
    "comeback card panel_frame",
    "\tglassCard(root, \"ComebackCard\", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(320, comebackCardH), Vector2.new(0.5, 0.5), {\n\t\tradius = 10,\n\t\tstroke = P.cyan,\n",
    "\tglassCard(root, \"ComebackCard\", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(320, comebackCardH), Vector2.new(0.5, 0.5), {\n\t\tart = ARTW.wire and ARTW.wire.Frame.panel or nil,\n\t\tradius = 10,\n\t\tstroke = P.cyan,\n",
)

P(
    "comeback card tile",
    "comebackCard.Visible = false\ncomebackCard.ZIndex = 18\nmakeLabel(\n\tcomebackCard,\n\t\"ComebackTitle\",\n",
    "comebackCard.Visible = false\ncomebackCard.ZIndex = 18\n-- V82 art: chip 9-slice + star icon beside the welcome-back title.\ndo\n\tlocal tile = glassCard(comebackCard, \"ComebackTile\", UDim2.fromOffset(16, 10), UDim2.fromOffset(28, 28), Vector2.new(0, 0), {\n\t\tradius = 8,\n\t\tcolor = P.bgInner,\n\t\ttransparency = 0.1,\n\t\tstroke = P.cyan,\n\t\tstrokeTransparency = 0.5,\n\t\tstrokeThickness = 1,\n\t\tticks = false,\n\t\tscanlines = false,\n\t})\n\ttile.ZIndex = 19\n\tif ARTW.wire and ARTW.tile(tile, \"star\", P.cyanSoft) then\n\t\tlocal title = comebackCard:FindFirstChild(\"ComebackTitle\")\n\t\tif title then\n\t\t\ttitle.Position = UDim2.fromOffset(52, 12)\n\t\t\ttitle.Size = UDim2.new(1, -68, 0, 24)\n\t\tend\n\tend\nend\nmakeLabel(\n\tcomebackCard,\n\t\"ComebackTitle\",\n",
)

P(
    "return card panel_frame",
    "\tUDim2.fromOffset(ReturnLogic.CardWidth, ReturnLogic.CardHeight),\n\tVector2.new(0, 0),\n\t{\n\t\tradius = 10,\n\t\tstroke = P.cyan,\n",
    "\tUDim2.fromOffset(ReturnLogic.CardWidth, ReturnLogic.CardHeight),\n\tVector2.new(0, 0),\n\t{\n\t\tart = ARTW.wire and ARTW.wire.Frame.panel or nil,\n\t\tradius = 10,\n\t\tstroke = P.cyan,\n",
)

P(
    "return card tile",
    "maybeShowReturn = function(st)\n",
    "-- V82 art: chip 9-slice + star icon beside the return card title.\ndo\n\tlocal tile = glassCard(returnCard, \"ReturnTile\", UDim2.fromOffset(16, 10), UDim2.fromOffset(24, 24), Vector2.new(0, 0), {\n\t\tradius = 8,\n\t\tcolor = P.bgInner,\n\t\ttransparency = 0.1,\n\t\tstroke = P.cyan,\n\t\tstrokeTransparency = 0.5,\n\t\tstrokeThickness = 1,\n\t\tticks = false,\n\t\tscanlines = false,\n\t})\n\ttile.ZIndex = 31\n\tif ARTW.wire and ARTW.tile(tile, \"star\", P.cyanSoft) then\n\t\treturnTitle.Position = UDim2.fromOffset(48, 12)\n\t\treturnTitle.Size = UDim2.new(1, -64, 0, 20)\n\tend\nend\n\nmaybeShowReturn = function(st)\n",
)

P(
    "coin pop on claim",
    "\t\tsfx(\"coin\")\n\t\tpopLabel(cashValue, 1.15)\n",
    "\t\tsfx(\"coin\")\n\t\t-- V82 art: coin pop (chip + coin icon + \"+$N\") over the cash chip; popLabel stays for id 0.\n\t\tif not ARTW.coinPop(cashChip, \"+$\" .. commaNumber(payout)) then\n\t\t\tpopLabel(cashValue, 1.15)\n\t\tend\n",
)

P(
    "slow switch sync with toggle art",
    "syncSlowModeUi = function()\n\tlocal knob = slowSwitch:FindFirstChild(\"Knob\")\n\tlocal artOnNow = slowSwitch:FindFirstChild(\"Art\") ~= nil\n\tif knob then\n\t\tlocal switchW = slowSwitch.Size.X.Offset\n\t\tlocal knobW = knob.Size.X.Offset\n\t\tknob.Position = slowMode and UDim2.fromOffset(math.max(2, switchW - knobW - 2), 11) or UDim2.fromOffset(2, 11)\n\t\tknob.BackgroundColor3 = slowMode and P.cyan or P.dim\n\t\tknob.Visible = not artOnNow\n\tend\n\tARTW.setToggle(slowSwitch, slowMode)\n\tapplyButtonStyle(slowSwitch, \"glass\", true)\n\tlocal grad = slowSwitch:FindFirstChild(\"Gradient\")\n\tif grad then\n\t\tgrad.Color = slowMode and ColorSequence.new(P.cyan, P.blue) or ColorSequence.new(P.bgCard, P.bgMid)\n\tend\nend\n",
    "syncSlowModeUi = function()\n\t-- V82: with the toggle art on, the PNG carries the knob (toggle_on / toggle_off). The vector\n\t-- Knob frame and the vector gradient are dropped and the image slides when the state flips.\n\tif ARTW.toggle(slowSwitch, slowMode) then\n\t\tlocal vectorKnob = slowSwitch:FindFirstChild(\"Knob\")\n\t\tif vectorKnob then\n\t\t\tvectorKnob:Destroy()\n\t\tend\n\t\tlocal gradOn = slowSwitch:FindFirstChild(\"Gradient\")\n\t\tif gradOn then\n\t\t\tgradOn.Enabled = false\n\t\tend\n\t\tapplyButtonStyle(slowSwitch, \"glass\", true)\n\t\treturn\n\tend\n\t-- id 0 fallback: the vector knob slides inside the vector pill.\n\tlocal knob = slowSwitch:FindFirstChild(\"Knob\")\n\tif knob then\n\t\tlocal switchW = slowSwitch.Size.X.Offset\n\t\tlocal knobW = knob.Size.X.Offset\n\t\tknob.Position = slowMode and UDim2.fromOffset(math.max(2, switchW - knobW - 2), 11) or UDim2.fromOffset(2, 11)\n\t\tknob.BackgroundColor3 = slowMode and P.cyan or P.dim\n\t\tknob.Visible = true\n\tend\n\tARTW.setToggle(slowSwitch, slowMode)\n\tapplyButtonStyle(slowSwitch, \"glass\", true)\n\tlocal grad = slowSwitch:FindFirstChild(\"Gradient\")\n\tif grad then\n\t\tgrad.Color = slowMode and ColorSequence.new(P.cyan, P.blue) or ColorSequence.new(P.bgCard, P.bgMid)\n\tend\nend\n",
)

P(
    "top bar panel_frame",
    "local topBar = glassCard(\n\troot,\n\t\"TopBar\",\n\tUDim2.new(0, D.Margin, 0, D.TopBarY),\n\tUDim2.new(1, -D.Margin * 2, 0, D.TopBarHeight),\n\tVector2.new(0, 0),\n\t{\n\t\tradius = 18,\n",
    "local topBar = glassCard(\n\troot,\n\t\"TopBar\",\n\tUDim2.new(0, D.Margin, 0, D.TopBarY),\n\tUDim2.new(1, -D.Margin * 2, 0, D.TopBarHeight),\n\tVector2.new(0, 0),\n\t{\n\t\tart = ARTW.wire and ARTW.wire.Frame.panel or nil,\n\t\tradius = 18,\n",
)

P(
    "speed chip art",
    "\tglassCard(topBar, \"SpeedChip\", UDim2.new(0, 6, 0, 5), UDim2.new(0.42, -8, 1, -10), Vector2.new(0, 0), {\n\t\tradius = 14,\n\t\tcolor = P.bgInner,\n",
    "\tglassCard(topBar, \"SpeedChip\", UDim2.new(0, 6, 0, 5), UDim2.new(0.42, -8, 1, -10), Vector2.new(0, 0), {\n\t\tart = ARTW.wire and ARTW.wire.Frame.chip or nil,\n\t\tradius = 14,\n\t\tcolor = P.bgInner,\n",
)

P(
    "cash chip art",
    "\tglassCard(topBar, \"CashChip\", UDim2.new(0.42, 2, 0, 5), UDim2.new(0.58, -48, 1, -10), Vector2.new(0, 0), {\n\t\tradius = 14,\n\t\tcolor = P.bgInner,\n",
    "\tglassCard(topBar, \"CashChip\", UDim2.new(0.42, 2, 0, 5), UDim2.new(0.58, -48, 1, -10), Vector2.new(0, 0), {\n\t\tart = ARTW.wire and ARTW.wire.Frame.chip or nil,\n\t\tradius = 14,\n\t\tcolor = P.bgInner,\n",
)

P(
    "goal card art",
    "local goalCard = glassCard(\n\troot,\n\t\"GoalCard\",\n\tUDim2.new(0, D.Margin, 0, FH.GoalY),\n\tUDim2.fromOffset(D.Width - D.Margin * 2, FH.GoalHeight),\n\tVector2.new(0, 0),\n\t{\n\t\tradius = 12,\n",
    "local goalCard = glassCard(\n\troot,\n\t\"GoalCard\",\n\tUDim2.new(0, D.Margin, 0, FH.GoalY),\n\tUDim2.fromOffset(D.Width - D.Margin * 2, FH.GoalHeight),\n\tVector2.new(0, 0),\n\t{\n\t\tart = ARTW.wire and ARTW.wire.Row.normal or nil,\n\t\tradius = 12,\n",
)

P(
    "slow hint panel_frame",
    "slowHint.Parent = root\naddCorner(slowHint, L.cornerRadius)\naddStroke(slowHint, 1.4, L.edge, 0.08)\n",
    "slowHint.Parent = root\naddCorner(slowHint, L.cornerRadius)\naddStroke(slowHint, 1.4, L.edge, 0.08)\n-- V82 art: panel_frame 9-slice for the slow mode hint card.\nARTW.glass(slowHint, ARTW.wire and ARTW.wire.Frame.panel)\n",
)

P(
    "result panel panel_frame",
    "addSystemTicks(resPanel, L.edge, 14, L.tickThickness, 0.05)\naddSystemScanlines(resPanel, resH)\nlocal resScale = Instance.new(\"UIScale\")\n",
    "addSystemTicks(resPanel, L.edge, 14, L.tickThickness, 0.05)\naddSystemScanlines(resPanel, resH)\n-- V82 art: panel_frame 9-slice on the result pop-up.\nARTW.glass(resPanel, ARTW.wire and ARTW.wire.Frame.panel)\nlocal resScale = Instance.new(\"UIScale\")\n",
)

P(
    "result header art and rule",
    "addCorner(resHeader, L.cornerRadius)\naddGradient(resHeader, L.headerTop, L.headerBottom, 90)\nlocal resHeaderLine = Instance.new(\"Frame\")\n",
    "addCorner(resHeader, L.cornerRadius)\naddGradient(resHeader, L.headerTop, L.headerBottom, 90)\n-- V82 art: panel_header 9-slice on the result header band.\nARTW.glass(resHeader, ARTW.wire and ARTW.wire.Frame.header)\nlocal resHeaderLine = Instance.new(\"Frame\")\n",
)

P(
    "result header rule accent",
    "addGradient(resHeaderLine, L.headerLineTop, L.headerLineBottom, 0)\n\nlocal resTitle = makeLabel(\n",
    "addGradient(resHeaderLine, L.headerLineTop, L.headerLineBottom, 0)\n-- V82 art: accent_bar 9-slice on the result header rule.\nif ARTW.wire then\n\tARTW.glass(resHeaderLine, ARTW.wire.Frame.accent)\nend\n\n-- V82 art: chip 9-slice + pack icon in the result header (stays empty while the ids are 0).\nlocal resTile = glassCard(resPanel, \"ResTile\", UDim2.fromOffset(12, 12), UDim2.fromOffset(32, 32), Vector2.new(0, 0), {\n\tradius = 8,\n\tcolor = P.bgInner,\n\ttransparency = 0.1,\n\tstroke = P.cyan,\n\tstrokeTransparency = 0.5,\n\tstrokeThickness = 1,\n\tticks = false,\n\tscanlines = false,\n})\nresTile.ZIndex = 3\nlocal resTileOn = ARTW.wire ~= nil and ARTW.tile(resTile, \"pack\", P.cyanSoft) ~= nil\nlocal resTileInset = if resTileOn then 36 else 0\nlocal resTitle = makeLabel(\n",
)

P(
    "result title and sub inset",
    "\t\"Pack opened\",\n\tUDim2.fromOffset(16, 7),\n\tUDim2.new(1, -32, 0, 24),\n\tVector2.new(0, 0),\n\tFONT_HEADING,\n\t13,\n\tWHITE,\n\tEnum.TextXAlignment.Left,\n\t3\n)\nfitLabel(resTitle, 280, 24, 13, 9, 0.68)\nlocal resSub = makeLabel(\n\tresPanel,\n\t\"ResSub\",\n\t\"\",\n\tUDim2.fromOffset(16, 33),\n\tUDim2.new(1, -32, 0, 18),\n\tVector2.new(0, 0),\n\tFONT_BODY,\n\t11,\n\tP.cyanSoft,\n\tEnum.TextXAlignment.Left,\n\t3\n)\nfitLabel(resSub, 280, 18, 11, 8, 0.52)\n",
    "\t\"Pack opened\",\n\tUDim2.fromOffset(16 + resTileInset, 7),\n\tUDim2.new(1, -32 - resTileInset, 0, 24),\n\tVector2.new(0, 0),\n\tFONT_HEADING,\n\tMIN_TEXT_SIZE,\n\tWHITE,\n\tEnum.TextXAlignment.Left,\n\t3\n)\nfitLabel(resTitle, 280 - resTileInset, 24, MIN_TEXT_SIZE, MIN_TEXT_SIZE, 0.68)\nlocal resSub = makeLabel(\n\tresPanel,\n\t\"ResSub\",\n\t\"\",\n\tUDim2.fromOffset(16 + resTileInset, 33),\n\tUDim2.new(1, -32 - resTileInset, 0, 18),\n\tVector2.new(0, 0),\n\tFONT_BODY,\n\tMIN_TEXT_SIZE,\n\tP.cyanSoft,\n\tEnum.TextXAlignment.Left,\n\t3\n)\nfitLabel(resSub, 280 - resTileInset, 18, MIN_TEXT_SIZE, 12, 0.52)\n",
)

P(
    "result tile list_item art",
    "\t\t\t{\n\t\t\t\tradius = 10,\n\t\t\t\ttop = Color3.fromRGB(18, 42, 80),\n",
    "\t\t\t{\n\t\t\t\tart = ARTW.wire and ARTW.wire.Row.normal or nil,\n\t\t\t\tradius = 10,\n\t\t\t\ttop = Color3.fromRGB(18, 42, 80),\n",
)

P(
    "result rarity accent bar",
    "\t\tbar.BorderSizePixel = 0\n\t\tbar.Parent = tile\n\t\taddCorner(bar, 100)\n",
    "\t\tbar.BorderSizePixel = 0\n\t\tbar.Parent = tile\n\t\taddCorner(bar, 100)\n\t\t-- V82 art: accent_bar 9-slice tinted with the rarity colour (vector bar stays while the id is 0).\n\t\tif ARTW.wire then\n\t\t\tlocal barArt = ARTW.glass(bar, ARTW.wire.Frame.accent)\n\t\t\tif barArt then\n\t\t\t\tbarArt.ImageColor3 = rarityColor\n\t\t\tend\n\t\tend\n",
)

P(
    "showResults label fit with tile inset",
    "\tfitLabel(resTitle, resW - 40, 24, 13, 9, 0.68)\n\tresSub.Text = #result.cards .. \" cards · \" .. table.concat(parts, \" · \")\n\tfitLabel(resSub, resW - 40, 18, 11, 8, 0.52)\n",
    "\tfitLabel(resTitle, resW - 40 - resTileInset, 24, MIN_TEXT_SIZE, MIN_TEXT_SIZE, 0.68)\n\tresSub.Text = #result.cards .. \" cards · \" .. table.concat(parts, \" · \")\n\tfitLabel(resSub, resW - 40 - resTileInset, 18, MIN_TEXT_SIZE, 12, 0.52)\n",
)

# ---------------------------------------------------------------- PropClient patches
PROP_PATCHES: list[tuple[str, str, str]] = []


def PP(label: str, old: str, new: str) -> None:
    PROP_PATCHES.append((label, old, new))


PP(
    "world kit block",
    "local mapAdditions = Workspace:WaitForChild(\"MapAdditions\")\n",
    "local mapAdditions = Workspace:WaitForChild(\"MapAdditions\")\n\n" + W82_BLOCK,
)
PP(
    "world signs decorator",
    "-- The plain-part board has no BoardScreen, so the loop stops early; the event catches the model when it arrives.\ntask.spawn(function()\n",
    PROP_DECOR + "\n-- The plain-part board has no BoardScreen, so the loop stops early; the event catches the model when it arrives.\ntask.spawn(function()\n",
)

# ---------------------------------------------------------------- TreadmillClient patches
TM_PATCHES: list[tuple[str, str, str]] = []


def TP(label: str, old: str, new: str) -> None:
    TM_PATCHES.append((label, old, new))


TP(
    "world kit block",
    "local plotYard = Workspace:WaitForChild(\"MapAdditions\"):WaitForChild(\"PlotYard\")\n",
    "local plotYard = Workspace:WaitForChild(\"MapAdditions\"):WaitForChild(\"PlotYard\")\n\n" + W82_BLOCK,
)
TP(
    "treadmill plate panel art",
    "\tstroke.Transparency = 0.15\n\tstroke.Parent = panel\n",
    "\tstroke.Transparency = 0.15\n\tstroke.Parent = panel\n\t-- V82 art: panel_frame 9-slice + chip tile with the speed icon (vector glass stays while the id is 0).\n\tW82.frame(panel, W82.wire and W82.wire.Frame.panel)\n\tW82.tile(panel, \"W82Chip\", \"speed\", UDim2.fromScale(0.04, 0.1), UDim2.fromScale(0.1, 0.26), CYAN, 3)\n",
)
TP(
    "treadmill bar track art",
    "\tbarStroke.Transparency = 0.2\n\tbarStroke.Parent = barBack\n",
    "\tbarStroke.Transparency = 0.2\n\tbarStroke.Parent = barBack\n\tW82.frame(barBack, W82.wire and W82.wire.Bars.track)\n",
)
TP(
    "treadmill bar fill art",
    "\tgrad.Color = ColorSequence.new(CYAN, BLUE)\n\tgrad.Parent = barFill\n",
    "\tgrad.Color = ColorSequence.new(CYAN, BLUE)\n\tgrad.Parent = barFill\n\tW82.frame(barFill, W82.wire and W82.wire.Bars.fill)\n\tif barFill:FindFirstChild(\"W82Art\") then\n\t\tgrad.Enabled = false\n\tend\n",
)
TP(
    "machine board panel art and tile",
    "\tstroke.Transparency = 0.16\n\tstroke.Parent = panel\n\tlocal labels = {}\n",
    "\tstroke.Transparency = 0.16\n\tstroke.Parent = panel\n\t-- V82 art: panel_frame 9-slice + chip tile (speed ring: speed icon, helper station: star icon).\n\tW82.frame(panel, W82.wire and W82.wire.Frame.panel)\n\tlocal tileIcon = if name == \"SpeedRingLabel\" then \"speed\" else \"star\"\n\tW82.tile(panel, \"W82Chip\", tileIcon, UDim2.fromScale(0.03, 0.08), UDim2.fromScale(0.13, 0.22), CYAN, 3)\n\tlocal labels = {}\n",
)


def apply_patches(src: str, patches: list[tuple[str, str, str]]) -> tuple[str, list[str]]:
    errors: list[str] = []
    out = src
    for label, old, new in patches:
        n = out.count(old)
        if n != 1:
            errors.append(f"{label}: anchor matched {n} times")
            continue
        out = out.replace(old, new, 1)
    return out, errors


def patch_hud(src: str) -> tuple[str, list[str]]:
    if MARKER in src:
        return src, []
    out, errors = apply_patches(src, HUD_PATCHES)
    if errors:
        return out, errors
    raw = [ln for ln in out.splitlines() if "rbxassetid" in ln and "AnimationId" not in ln]
    if raw:
        errors.append("raw rbxassetid in HudClient: " + raw[0].strip())
    if "local MIN_TEXT_SIZE = 13" not in out:
        errors.append("MIN_TEXT_SIZE is not 13 in HudClient")
    out = "-- V82 wiring: round 2 (toasts, result pop-up, coin pop, daily banner, welcome-back and\n-- return cards, SlowSwitch toggle art, small HUD chrome). See docs/UI_WIRE_V82.md.\n" + out
    return out, errors


def patch_prop(src: str) -> tuple[str, list[str]]:
    if MARKER in src:
        return src, []
    out, errors = apply_patches(src, PROP_PATCHES)
    if errors:
        return out, errors
    raw = [ln for ln in out.splitlines() if "rbxassetid" in ln]
    if raw:
        errors.append("raw rbxassetid in PropClient: " + raw[0].strip())
    if "theme.imageUrl(" not in out or "theme.slice(" not in out:
        errors.append("W82 does not look up art through GuiTheme")
    out = "-- V82 wiring: world sign art (gate, gate prompt, altar, plot board, zone labels). See docs/UI_WIRE_V82.md.\n" + out
    return out, errors


def patch_tm(src: str) -> tuple[str, list[str]]:
    if MARKER in src:
        return src, []
    out, errors = apply_patches(src, TM_PATCHES)
    if errors:
        return out, errors
    raw = [ln for ln in out.splitlines() if "rbxassetid" in ln]
    if raw:
        errors.append("raw rbxassetid in TreadmillClient: " + raw[0].strip())
    if "theme.imageUrl(" not in out or "theme.slice(" not in out:
        errors.append("W82 does not look up art through GuiTheme")
    out = "-- V82 wiring: treadmill plate, speed ring and helper station art. See docs/UI_WIRE_V82.md.\n" + out
    return out, errors


JOBS = [
    ("HudClient", HUD_IN, HUD_OUT, patch_hud),
    ("PropClient", PROP_IN, PROP_OUT, patch_prop),
    ("TreadmillClient", TM_IN, TM_OUT, patch_tm),
]


def main() -> int:
    apply = "--apply" in sys.argv
    force = "--force" in sys.argv
    failed = False
    for name, src_path, out_path, fn in JOBS:
        src = src_path.read_text(encoding="utf-8")
        if not force and out_path.exists() and MARKER in out_path.read_text(encoding="utf-8"):
            print(f"{name}: already wired ({out_path.relative_to(REPO)} has the V82 marker), unchanged")
            continue
        out, errors = fn(src)
        if errors:
            failed = True
            print(f"WIRE V82 PATCH FAILED ({name}):")
            for e in errors:
                print("  " + e)
            continue
        if apply:
            out_path.write_text(out, encoding="utf-8", newline="\n")
            status = "wired"
        else:
            status = "would be wired"
        print(f"{name}: {status} -> {out_path.relative_to(REPO)} ({len(src)} -> {len(out)} chars){'' if apply else ' (dry run, add --apply to write)'}")
    if failed:
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
